// The page owns navigation, archive selection and per-station expiry. This module only
// publishes snapshots that the local read-only service actually received.
globalThis.ChaochiSync = (() => {
  'use strict';
  const source = 'https://data.weather.gov.hk/weatherAPI/hko_data/tide/ALL_sc.csv';
  const retry = 30;
  const stamp = value => typeof value === 'string'
    && /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}\+08:00$/.test(value)
    && Number.isFinite(Date.parse(value));

  function update(stations, state, packet) {
    if (!packet || typeof packet !== 'object') throw Error('本机服务响应格式异常');
    const {snapshots, lastSuccess, error, retryAfter} = packet;
    if (!Array.isArray(snapshots) || snapshots.length > 72 ||
        (snapshots.length ? !stamp(lastSuccess) : (lastSuccess !== null || !error)) ||
        (error !== null && (typeof error !== 'string' || !error || error.length > 256)) ||
        !Number.isInteger(retryAfter) || retryAfter < 1 || retryAfter > 300) {
      throw Error('本机服务响应格式异常，请核对网页与服务版本');
    }
    if (!snapshots.length) return {error};
    if (state.lastSuccess && lastSuccess < state.lastSuccess) {
      throw Error('本机服务返回了较早的快照，已保留上次结果');
    }
    // Preserve recent points if the server restarts while the page stays open.
    const history = new Map(state.snapshots.map(item => [item.receivedAt, item]));
    let previous = '';
    for (const item of snapshots) {
      if (!item || item.version !== null || item.url !== source || !stamp(item.receivedAt) ||
          typeof item.raw !== 'string' || item.receivedAt > lastSuccess || item.receivedAt <= previous) {
        throw Error('本机服务快照来源或时间异常');
      }
      previous = item.receivedAt;
      const known = history.get(previous);
      if (known && known.raw !== item.raw) throw Error('相同接收时刻对应的原始资料不一致');
      if (!known) history.set(previous, globalThis.ChaochiData.parse(stations, item));
    }
    const ordered = [...history.keys()].sort().slice(-72).map(key => history.get(key));
    return {snapshots: ordered, lastSuccess, error};
  }

  function start(stations, onChange) {
    const enabled = location.protocol === 'http:' && location.hostname === '127.0.0.1' &&
      !!document.querySelector('meta[name="chaochi-service"][content="1"]');
    let state = {enabled, loading: false, snapshots: [], lastSuccess: null, error: null, nextCheck: null};
    let stopped = false, timer, active, disconnected = navigator.onLine === false;
    const interrupted = '网络连接已中断，稍后重试';
    const emit = patch => {
      state = {...state, ...patch};
      onChange(state);
    };
    function schedule(patch, seconds = retry) {
      clearTimeout(timer);
      timer = setTimeout(refresh, seconds * 1000);
      emit({...patch, loading: false, nextCheck: new Date(Date.now() + seconds * 1000).toISOString()});
    }
    function cancel() {
      clearTimeout(timer);
      if (active) {
        clearTimeout(active.watchdog);
        active.controller.abort();
        active = null;
      }
    }
    async function request(job) {
      let patch, seconds = retry;
      try {
        const result = await fetch('/api/tides', {
          signal: job.controller.signal, cache: 'no-store', redirect: 'error',
          mode: 'same-origin', credentials: 'omit'
        });
        if (!result.ok) throw Error('本机服务未就绪（HTTP ' + result.status + '）');
        const packet = await result.json();
        if (active !== job) return;
        patch = update(stations, state, packet);
        seconds = packet.retryAfter;
      } catch (error) {
        if (active !== job) return;
        patch = {error: error instanceof TypeError ? '未能连接本机潮汐服务' :
          error instanceof SyntaxError ? '本机服务未返回潮汐资料' : error.message};
      }
      clearTimeout(job.watchdog);
      active = null;
      if (disconnected) {
        patch.error = interrupted;
        seconds = retry;
      }
      schedule(patch, seconds);
    }
    function refresh() {
      if (!enabled || stopped) return;
      if (active) return active.promise;
      clearTimeout(timer);
      const job = active = {controller: new AbortController()};
      job.watchdog = setTimeout(() => {
        if (active !== job) return;
        cancel();
        schedule({error: '本机潮汐服务响应超时，稍后重试'});
      }, 15000);
      job.promise = request(job);
      emit({loading: true, nextCheck: null});
      return job.promise;
    }
    function offline() {
      disconnected = true;
      cancel();
      schedule({error: interrupted});
    }
    function online() {
      disconnected = false;
      refresh();
    }
    function visible() {
      if (document.visibilityState === 'visible') refresh();
    }
    function stop() {
      stopped = true;
      cancel();
      window.removeEventListener('offline', offline);
      window.removeEventListener('online', online);
      document.removeEventListener('visibilitychange', visible);
    }
    if (enabled) {
      window.addEventListener('offline', offline);
      window.addEventListener('online', online);
      document.addEventListener('visibilitychange', visible);
    }
    queueMicrotask(() => {
      if (!stopped) enabled ? refresh() : emit({});
    });
    return {enabled, refresh, stop};
  }

  return {start};
})();
