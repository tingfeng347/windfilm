globalThis.ChaochiData = (() => {
  'use strict';
  const MINUTE = 60000;
  const INTERVAL_MS = 5 * MINUTE;
  const STALE_MS = 15 * MINUTE;
  const CSV = 'https://data.weather.gov.hk/weatherAPI/hko_data/tide/ALL_sc.csv';
  const ARCHIVE = 'https://app.data.gov.hk/v1/historical-archive/get-file?url=' + encodeURIComponent(CSV);

  // Hong Kong uses UTC+8 throughout this dataset, independent of the browser's locale.
  const hkt = time => new Date(new Date(time).getTime() + 8 * 3600000).toISOString();
  const date = time => hkt(time).slice(0, 10);
  const clock = time => hkt(time).slice(11, 16);
  const stamp = time => `${date(time)} ${clock(time)}`;
  const received = time => `${date(time)} ${hkt(time).slice(11, 19)}`;

  function checkInstant(value, field) {
    const local = typeof value === 'string' ? value.slice(0, 19) : '';
    const wall = Date.parse(local + 'Z');
    if (typeof value !== 'string' ||
        !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})$/.test(value) ||
        !Number.isFinite(wall) || new Date(wall).toISOString().slice(0, 19) !== local ||
        !Number.isFinite(Date.parse(value))) throw new Error(`${field}需要带时区的完整时间`);
  }

  function parseTime(day, hm, line) {
    const local = `${day}T${hm}`;
    const time = Date.parse(`${local}:00+08:00`);
    // Date.parse normalizes invalid dates, e.g. February 30 or 24:00.
    if (!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/.test(local) || day.startsWith('0000') ||
        !Number.isFinite(time) || hkt(time).slice(0, 16) !== local)
      throw new Error(`第 ${line} 行观测日期或时间无效`);
    return time;
  }

  function centimetres(text, line) {
    if (text === '---' || text === '----') return null;
    if (!/^-?\d{1,3}(?:\.\d{1,2})?$/.test(text)) throw new Error(`第 ${line} 行高度格式不符`);
    // Keep published hundredths exact, including values below the chart datum.
    const [whole, fraction = ''] = text.replace(/^-/, '').split('.');
    const amount = Number(whole) * 100 + Number(fraction.padEnd(2, '0'));
    return text.startsWith('-') && amount ? -amount : amount;
  }

  function parse(stations, source) {
    // Keep the row's evidence independent of the caller's mutable response object.
    source = Object.freeze({...source});
    const {raw, version, receivedAt, url} = source;
    checkInstant(receivedAt, '接收时间');
    let expected = CSV;
    if (version !== null) {
      checkInstant(version, '档案版本');
      if (Date.parse(version) > Date.parse(receivedAt)) throw new Error('档案版本晚于接收时间');
      const key = date(version).replaceAll('-', '') + '-' + clock(version).replace(':', '');
      expected = `${ARCHIVE}&time=${key}`;
    }
    if (url !== expected) throw new Error('来源地址与资料版本不符');
    if (typeof raw !== 'string' || raw.length > 65536 || new TextEncoder().encode(raw).length > 65536)
      throw new Error('潮汐资料应为不超过 64 KiB 的 UTF-8 文本');
    const lines = raw.replace(/^\uFEFF/, '').split(/\r?\n/);
    if (lines[lines.length - 1] === '') lines.pop();
    const split = row => row.split(',').map(value => value.replace(/^[ \t]+|[ \t]+$/g, ''));
    if (!lines.length || split(lines[0]).join(',') !== '潮汐站,日期,时间,高度（米）')
      throw new Error('潮汐资料表头或单位已变化，请复核');
    const names = new Map(stations.map(s => [s.sourceName ?? s.name, s]));
    if (names.size !== stations.length || new Set(stations.map(s => s.id)).size !== stations.length)
      throw new Error('站点目录含重复标识或源站名');
    const rows = new Map();
    const latest = Date.parse(version ?? receivedAt);
    for (let i = 1; i < lines.length; ++i) {
      const line = i + 1;
      const fields = split(lines[i]);
      if (fields.length !== 4 || /[\r"]/.test(lines[i])) throw new Error(`第 ${line} 行应为四列`);
      const [name, day, hm, height] = fields;
      const station = names.get(name);
      if (!station) throw new Error(`第 ${line} 行有未识别站名，请复核`);
      if (rows.has(station.id)) throw new Error(`第 ${line} 行重复列出${name}`);
      const time = parseTime(day, hm, line);
      if (time > latest) throw new Error(`第 ${line} 行观测晚于${version ? '档案版本' : '接收时间'}`);
      const cm = centimetres(height, line);
      rows.set(station.id, {
        ...station, time, cm, value: cm === null ? null : cm / 100, missing: cm === null,
        raw: lines[i], line, source
      });
    }
    const absent = stations.filter(s => !rows.has(s.id));
    if (absent.length) throw new Error(`资料缺少${absent.map(s => s.name).join('、')}的记录`);
    return {...source, rows: stations.map(s => rows.get(s.id))};
  }

  // Replay the visible prefix only. Order versions by publication time and live
  // responses by receipt time. A delayed observation can fill a gap without
  // moving the latest observation backwards.
  function histories(stations, feeds) {
    const points = new Map(stations.map(s => [s.id, new Map()]));
    for (const feed of feeds) {
      for (const row of feed.rows) {
        const series = points.get(row.id);
        const old = series.get(row.time);
        const revisions = old?.revisions ?? [];
        const changed = old && old.cm !== row.cm;
        series.set(row.time, {
          ...row,
          firstSeen: !old || changed ? row.source : old.firstSeen,
          revisions: changed ? [...revisions, old.original] : revisions,
          original: row
        });
      }
    }
    const trend = {};
    for (const [id, series] of points) {
      const rows = [...series.values()].sort((a, b) => a.time - b.time);
      trend[id] = rows.map(({original, ...row}, i) => ({
        ...row,
        gap: i > 0 && (row.missing || rows[i-1].missing || row.time - rows[i-1].time > INTERVAL_MS)
      }));
    }
    return trend;
  }

  function statistics(rows) {
    const counts = new Map();
    for (const row of rows) {
      if (!row.missing) counts.set(row.time, (counts.get(row.time) ?? 0) + 1);
    }
    // Most frequently observed time among numeric rows. Prefer the newer time on a tie.
    const [referenceTime, aligned] = [...counts].sort((a, b) => b[1] - a[1] || b[0] - a[0])[0] ?? [null, 0];
    const valid = rows.filter(row => !row.missing).length;
    for (const row of rows) row.offTime = !row.missing && row.time !== referenceTime;
    return {
      total: rows.length, valid, missing: rows.length - valid, referenceTime, aligned,
      offTime: valid - aligned, stale: rows.filter(row => row.stale).length
    };
  }

  function compare(a, b, trend, at) {
    const valid = row => !row.missing && row.time < Math.max(a.time, b.time);
    const times = new Set(trend[b.id].filter(valid).map(r => r.time));
    const common = trend[a.id].filter(row => valid(row) && times.has(row.time));
    const previousAt = common.length ? common[common.length - 1].time : null;
    const result = {a, b, at, previousAt, deltaCm: null};
    if (a.missing || b.missing) return {...result, status: 'missing', label: '有站点缺测，暂不比较'};
    if (a.stale || b.stale) return {...result, status: 'stale', label: '观测过期，暂不比较'};
    if (a.time !== b.time) return {...result, status: 'mismatch', label: '时刻不同，暂不比较'};
    const deltaCm = b.cm - a.cm;
    const difference = deltaCm === 0 ? '两站公布值相同' :
      `${deltaCm > 0 ? b.name : a.name}高 ${Math.abs(deltaCm)} 厘米`;
    return {...result, status: 'ok', deltaCm, label: `同为 ${clock(a.time)}，${difference}`};
  }

  function view(stations, feeds, options = {}) {
    const {index = feeds.length - 1, a = 'qby', b = 'tai_o', at = null, now = Date.now(), sources} = options;
    if (!Number.isInteger(index) || index < 0 || index >= feeds.length)
      throw new Error('没有可查看的资料版本');
    if (a === b || !stations.some(s => s.id === a) || !stations.some(s => s.id === b))
      throw new Error('请选择两个不同的已知站点');
    if (!Number.isFinite(now)) throw new Error('当前时间无效');
    const live = feeds[index].version === null;
    const order = feed => Date.parse(feed.version ?? feed.receivedAt);
    const visible = feeds.slice(0, index + 1);
    if (visible.some(feed => (feed.version === null) !== live))
      throw new Error('不能混用联网记录和历史档案');
    if (!live && visible.some(feed => order(feed) > order(feeds[index])))
      throw new Error('历史档案版本顺序异常');
    visible.sort((l, r) => order(l) - order(r));
    const snapshot = visible[visible.length - 1];
    const trend = histories(stations, visible);
    const rows = stations.map(station => {
      const points = trend[station.id];
      const row = at === null ? points[points.length - 1] : points.find(point => point.time === at);
      if (!row) return {
        ...station, unavailable: true, time: at, cm: null, value: null, missing: true,
        source: null, raw: null, line: null, revisions: [], stale: false
      };
      const stale = live && at === null && !row.missing && now - row.time > STALE_MS;
      return {...row, stale, unavailable: false};
    });
    const byId = Object.fromEntries(rows.map(r => [r.id, r]));
    if (at !== null && (byId[a].missing || byId[b].missing))
      throw new Error('此版无两站在该时刻的共同数值');
    const stats = statistics(rows);
    const comparison = compare(byId[a], byId[b], trend, at);
    const result = {snapshot, rows, byId, trend, stats, comparison};
    return {...result, summary: handover(result, visible, sources)};
  }

  // Include the actual observations, version boundary and references in the text
  // so a recipient can recheck it without sharing the application state.
  function handover({snapshot, rows, comparison}, visible, sources) {
    const {a, b, at, status, label, deltaCm} = comparison;
    const title = snapshot.version ? `历史回看 · 档案 ${stamp(snapshot.version)}` :
      `联网记录 · 本版接收 ${received(snapshot.receivedAt)}`;
    const lines = [`${title}（香港时间，UTC+8）`];
    if (at !== null) lines.push(`主动回看两站共同观测时刻 ${stamp(at)}。`);
    const refs = new Map();
    const reference = source => {
      const key = source.version ?? source.receivedAt;
      if (!refs.has(key)) refs.set(key, source);
      return source.version ? `档案 ${stamp(key)}` : `接收 ${received(key)}`;
    };
    const value = row => row.missing ? '缺测' : `${row.value.toFixed(2)} 米`;
    for (const row of [a, b]) {
      lines.push(`${row.name} ${value(row)}${row.stale ? '（过期）' : ''}，观测 ${stamp(row.time)}，` +
        `${reference(row.source)} 第 ${row.line} 行。`);
      if (row.revisions.length) {
        const previous = row.revisions[row.revisions.length - 1];
        lines.push(`${row.name} 本时刻有 ${row.revisions.length} 次修订，` +
          `前值为${value(previous)}（${reference(previous.source)} 第 ${previous.line} 行）。`);
      }
    }
    lines.push('潮位均相对海图基准面。');
    if (status === 'ok' && deltaCm !== 0) {
      const high = deltaCm > 0 ? b : a;
      const amount = (Math.abs(deltaCm) / 100).toFixed(2);
      lines.push(`按两站同刻公布读数，${high.name}高 ${amount} 米（${Math.abs(deltaCm)} 厘米）。`);
    } else lines.push(`${label}。`);

    if (status === 'ok' && snapshot.version) {
      for (const [row, other] of [[a, b], [b, a]]) {
        const first = visible.findIndex(s => s.version === row.firstSeen.version);
        if (first < 1) continue;
        const prior = visible[first - 1];
        const earlier = prior.rows.find(r => r.id === row.id);
        const peer = prior.rows.find(r => r.id === other.id);
        if (earlier.time < row.time && peer.time === row.time && !peer.missing) {
          lines.push(`${reference(row.firstSeen)} 已列出${row.name} ${clock(row.time)} 的读数，` +
            `${reference(prior)} 尚未列出。不能据此推断两版之间的水位变化。`);
        }
      }
    }
    for (const row of rows) {
      if (!row.missing || row === a || row === b || row.unavailable) continue;
      lines.push(`${row.name} ${stamp(row.time)} 缺测（${reference(row.source)} 第 ${row.line} 行）。`);
    }
    if (rows.some(row => row.missing && !row.unavailable)) lines.push('资料无法说明缺测原因。');
    lines.push('公布值之差不代表仪器测量精度。');
    lines.push(sources?.tides?.credit ?? '潮位资料来自香港特别行政区政府香港天文台及 DATA.GOV.HK。');
    reference(snapshot);
    for (const source of refs.values()) {
      const version = source.version ? `档案 ${stamp(source.version)}，` : '滚动接口，';
      lines.push(`${version}获取 ${received(source.receivedAt)}  ${source.url}`);
    }
    if (sources?.coordinates) {
      const {credit, url, receivedAt} = sources.coordinates;
      lines.push(`${credit}，获取 ${received(receivedAt)}  ${url}`);
    }
    lines.push(sources?.rights ?? '资料及其副本的知识产权归香港特别行政区政府及有关机构所有。');
    lines.push(sources?.notice ?? '仅供资料核对和教学使用，不提供航行、工程或防灾决策依据。');
    return lines.join('\n');
  }

  return Object.freeze({parse, view, date, clock, STALE_MS, INTERVAL_MS});
})();
