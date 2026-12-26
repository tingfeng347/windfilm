// ChaochiData.view has already applied the archive cutoff, station identity and revision rules.
// All geometry below uses integer centimetres. The display unit is always metres.
globalThis.ChaochiCharts = (() => {
  'use strict';
  const metres = cm => (cm / 100).toFixed(2);
  const pct = n => n + '%';
  const clamp = (n, lo, hi) => Math.max(lo, Math.min(hi, n));

  function svg(parent, tag, attributes, text) {
    const node = document.createElementNS('http://www.w3.org/2000/svg', tag);
    for (const [key, value] of Object.entries(attributes)) node.setAttribute(key, value);
    if (text !== undefined) node.textContent = text;
    parent.append(node);
    return node;
  }
  function html(parent, tag, className, text) {
    const node = document.createElement(tag);
    node.className = className;
    if (text !== undefined) node.textContent = text;
    parent.append(node);
    return node;
  }
  function line(parent, x1, x2, y1, className, y2 = y1) {
    return svg(parent, 'line', {x1: pct(x1), x2: pct(x2), y1, y2, class: className});
  }
  function label(parent, x, y, value, className = '') {
    return svg(parent, 'text', {x: pct(x), y, class: className}, value);
  }

  function scale(values, zoom) {
    if (!values.length) return {low: 0, high: 400, step: 100};
    const min = Math.min(...values), max = Math.max(...values);
    const span = zoom ? Math.max(20, max - min + 4) : Math.max(400, max) - Math.min(0, min);
    const power = 10 ** Math.floor(Math.log10(span / 5));
    const step = [1, 2, 5, 10].map(n => n * power).find(n => n * 5 >= span);
    if (!zoom) return {
      low: Math.floor(Math.min(0, min) / step) * step,
      high: Math.ceil(Math.max(400, max) / step) * step,
      step
    };
    const middle = (min + max) / 2;
    const low = Math.floor((middle - span / 2) / step) * step;
    return {low, high: Math.ceil((middle + span / 2) / step) * step, step};
  }

  function describe(row) {
    const {clock, date} = ChaochiData;
    const value = row.unavailable ? '无记录' : row.missing ? '缺测' : metres(row.cm) + ' 米';
    const revisions = row.revisions.length;
    return row.name + '，香港时间 ' + date(row.time) + ' ' + clock(row.time) + '，' + value +
      (row.stale ? '，已过期' : '') + (revisions ? '，修订 ' + revisions + ' 次' : '');
  }

  function gauges(container, view, zoom = false) {
    const {a, b, label: result} = view.comparison;
    const rows = [a, b], values = rows.filter(r => !r.missing).map(r => r.cm);
    const full = scale(values, false);
    const local = zoom ? scale(values, true) : full;
    // Widely separated readings may already fill the entire scale.
    const cropped = local.high - local.low < full.high - full.low;
    const {low, high, step} = cropped ? local : full;
    const mode = cropped ? '局部放大' : zoom && values.length ? '已满尺' : '全尺';
    const {date, clock} = ChaochiData;
    const day = date(view.snapshot.version ?? view.snapshot.receivedAt);
    const showDate = rows.some(row => date(row.time) !== day);
    const top = 40, bottom = 170;
    const y = cm => top + (high - cm) * (bottom - top) / (high - low);
    const focused = container.contains(document.activeElement);
    const root = document.createElement('div');
    root.className = 'cc-gauges';
    root.tabIndex = 0;
    root.setAttribute('role', 'img');
    root.setAttribute('aria-label', mode + '读数示意，两尺共用海图基准面，范围 ' + metres(low) +
      ' 至 ' + metres(high) + ' 米。A ' + describe(a) + '。B ' + describe(b) + '。' + result);
    const plot = svg(root, 'svg', {'aria-hidden': 'true', class: 'cc-gauge-plot'});
    label(plot, 50, 17, mode, 'cc-mode');

    // Both rails read from the same scale. A magnified window needn't include zero.
    const divisions = step === 5 ? 5 : 10;
    const tick = cropped && Math.max(-low, high) >= 10000 ? 4 : 6;
    for (let i = 0; i <= (high - low) / step * divisions; i++) {
      const cm = low + i * step / divisions;
      const major = i % divisions === 0;
      const len = major ? tick : i % 5 === 0 ? 3 : 1.6;
      const kind = major ? 'cc-major' : 'cc-minor';
      line(plot, 35, 35 + len, y(cm), kind);
      line(plot, 65 - len, 65, y(cm), kind);
      if (major) label(plot, 50, y(cm) + 4, cropped ? metres(cm) : cm / 100, 'cc-mark');
    }
    for (const [index, row] of rows.entries()) {
      const x = index ? 68 : 32, point = index ? 87 : 13;
      const key = index ? 'B' : 'A';
      const group = svg(plot, 'g', {class: 'cc-' + key + (row.stale ? ' cc-stale' : '')});
      label(group, index ? 78 : 22, 18, key + '  ' + row.name, 'cc-station');
      const rail = {x: pct(x - 3), y: top, width: '6%', height: bottom - top};
      svg(group, 'rect', {...rail, class: row.missing ? 'cc-rail cc-empty' : 'cc-rail'});
      const detail = [showDate ? date(row.time).slice(5) : '', clock(row.time),
        row.stale && '已过期', row.revisions.length && '已修订'].filter(Boolean);
      const measured = row.missing ? (top + bottom) / 2 : y(row.cm);
      const readAt = clamp(measured, top + 11, bottom - 15 * detail.length);
      if (!row.missing) {
        // Do not draw a fictitious water column down to zero in a cropped window.
        svg(group, 'rect', {...rail, y: measured, height: bottom - measured, class: 'cc-water'});
        line(group, x - 3, x + 3, measured, 'cc-level');
        line(group, index ? 71 : 29, index ? 75 : 25, measured, 'cc-leader', readAt - 5);
      }
      const value = row.unavailable ? '无记录' : row.missing ? '缺测' : metres(row.cm);
      label(group, point, readAt, value, 'cc-number' + (value.length > 5 ? ' cc-wide' : ''));
      detail.forEach((text, i) => label(group, point, readAt + 16 + i * 15, text, 'cc-clock'));
    }
    label(plot, 50, 193, '读数示意 · 相对海图基准面（米）', 'cc-unit');
    html(root, 'div', 'cc-gauge-result', result);
    container.replaceChildren(root);
    if (focused) root.focus({preventScroll: true});
  }

  function trend(container, view, id, onPick) {
    const rows = view.trend[id];
    if (!rows?.length) {
      container.textContent = '暂无可见记录';
      return;
    }
    const {clock, date, INTERVAL_MS} = ChaochiData;
    const selected = view.byId[id];
    const previous = container.contains(document.activeElement) && document.activeElement;
    const wasFocused = previous && previous.dataset.station === id;
    const focusTime = wasFocused ? Number(previous.dataset.time) : selected.time;
    let cursor = rows.findIndex(r => r.time === focusTime);
    if (cursor < 0) cursor = rows.length - 1;
    const root = document.createElement('div');
    const key = view.comparison.b.id === id ? 'B' : view.comparison.a.id === id ? 'A' : '';
    root.className = 'cc-trend cc-' + (key || 'neutral');
    root.setAttribute('role', 'group');
    root.setAttribute('aria-label', selected.name + '潮位趋势，共 ' + rows.length +
      ' 条记录，单位米，左右键选观测，回车查看原始行');
    const header = html(root, 'div', 'cc-trend-key');
    const body = html(root, 'div', 'cc-trend-body');
    const axis = html(body, 'div', 'cc-trend-axis');
    axis.setAttribute('aria-hidden', 'true');
    const scroll = html(body, 'div', 'cc-trend-window');
    const strip = html(scroll, 'div', 'cc-trend-strip');
    const plot = svg(strip, 'svg', {'aria-hidden': 'true', class: 'cc-trend-plot'});

    // Reserve a separate row for unavailable readings. Never assign them a zero.
    const cm = rows.filter(r => !r.missing).map(r => r.cm);
    const {low, high} = scale(cm, true);
    const top = 10, bottom = rows.some(r => r.missing) ? 54 : 69;
    if (cm.length) {
      for (const [value, pos] of [[high, top], [low, bottom]]) {
        html(axis, 'span', '', metres(value)).style.top = pos + 'px';
        line(plot, 0, 100, pos, 'cc-grid');
      }
    }
    if (cm.length < rows.length) html(axis, 'span', '', '缺测').style.top = '71px';
    if (!cm.length) label(plot, 50, 38, '该时段均缺测', 'cc-mode');
    const y = row => row.missing ? 71 : top + (high - row.cm) * (bottom - top) / (high - low);

    // Keep points individually tappable even in a live session with dozens of samples.
    // A long absence takes two intervals with a visible break.
    const marks = [0];
    let spacing = INTERVAL_MS;
    for (let i = 1; i < rows.length; ++i) {
      const dt = rows[i].time - rows[i-1].time;
      spacing = Math.min(spacing, dt);
      marks.push(marks[i-1] + (dt > INTERVAL_MS ? 2 * INTERVAL_MS : dt));
    }
    const span = marks[marks.length - 1];
    strip.style.minWidth = 36 * span / spacing + 'px';
    const x = i => span ? 100 * marks[i] / span : 50;
    const crossDay = date(rows[0].time) !== date(view.snapshot.version ?? view.snapshot.receivedAt);
    if (crossDay) strip.style.height = '113px';
    const buttons = [];
    function detail(i) {
      const row = rows[i];
      header.replaceChildren();
      html(header, 'strong', '', key ? key + ' ' + row.name : row.name);
      const time = (crossDay ? date(row.time).slice(5) + ' ' : '') + clock(row.time);
      html(header, 'span', '', time);
      html(header, 'b', '', row.missing ? '缺测' : metres(row.cm) + ' 米');
      if (row.revisions.length) html(header, 'span', '', '修订 ' + row.revisions.length + ' 次');
      if (selected.stale && selected.time === row.time) html(header, 'span', '', '已过期');
      buttons.forEach((button, k) => button.classList.toggle('cc-current', k === i));
    }
    function reveal(i) {
      const x = buttons[i].offsetLeft + 20;
      if (x < scroll.scrollLeft + 20) scroll.scrollLeft = x - 20;
      else if (x > scroll.scrollLeft + scroll.clientWidth - 20) scroll.scrollLeft = x - scroll.clientWidth + 20;
    }
    function select(i) {
      buttons[cursor].tabIndex = -1;
      buttons[i].tabIndex = 0;
      cursor = i;
      detail(i);
      reveal(i);
    }
    rows.forEach((row, i) => {
      if (i && !row.gap && !row.missing && !rows[i-1].missing)
        line(plot, x(i-1), x(i), y(rows[i-1]), 'cc-segment', y(row));
      const gap = i && marks[i] - marks[i-1] > INTERVAL_MS;
      if (gap) label(plot, (x(i-1) + x(i))/2, 39, '∕∕', 'cc-break');
      label(plot, x(i), 93, clock(row.time), 'cc-time');
      if (crossDay && (!i || date(row.time) !== date(rows[i-1].time)))
        label(plot, x(i), 107, date(row.time).slice(5), 'cc-time');
      const button = html(strip, 'button', 'cc-point');
      buttons.push(button);
      button.type = 'button';
      button.style.left = pct(x(i));
      button.style.top = y(row) + 'px';
      button.tabIndex = i === cursor ? 0 : -1;
      button.dataset.time = row.time;
      button.dataset.station = id;
      if (row.missing) button.classList.add('cc-absent');
      if (row.revisions.length) button.classList.add('cc-revised');
      button.title = describe({...row, stale: selected.stale && selected.time === row.time}) +
        (gap ? '，与上次记录相隔超过五分钟' : '') + '，查看原始行';
      button.setAttribute('aria-label', button.title);
      button.onpointerenter = () => detail(i);
      button.onpointerleave = () => detail(cursor);
      button.onfocus = () => select(i);
      button.onclick = () => { select(i); onPick(row); };
      button.onkeydown = e => {
        const destination = {ArrowLeft: i-1, ArrowRight: i+1, Home: 0, End: rows.length-1}[e.key];
        if (destination === undefined) return;
        e.stopPropagation();
        e.preventDefault();
        buttons[clamp(destination, 0, rows.length-1)].focus();
      };
    });
    detail(cursor);
    container.replaceChildren(root);
    reveal(cursor);
    if (wasFocused) buttons[cursor].focus({preventScroll: true});
  }

  return Object.freeze({gauges, trend});
})();
