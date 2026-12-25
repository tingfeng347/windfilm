// Preferences apply to this viewer only. Observations never share this storage.
globalThis.ChaochiPreferences = (() => {
  const key = 'windworld.chaochi.appearance.v1'
  const materials = {
    '清透': {transparency: 82, blur: 4, refraction: 75, roundness: 100},
    '柔雾': {transparency: 62, blur: 16, refraction: 28, roundness: 85},
    '高对比': {transparency: 12, blur: 0, refraction: 0, roundness: 50}
  }
  const defaults = {...materials['清透'], spring: 70, motion: true, ambience: true, scale: 100}
  const ranges = {
    transparency: ['组件透明度', 0, 100, '%'],
    blur: ['背景模糊', 0, 24, ' px'],
    refraction: ['边缘折射', 0, 100, '%'],
    roundness: ['圆角程度', 0, 100, '%'],
    spring: ['水滴弹性', 0, 100, '%'],
    scale: ['渲染分辨率', 50, 150, '%', 25]
  }

  function sanitize(input) {
    const out = {...defaults}
    for (const field of Object.keys(defaults)) {
      const value = input?.[field]
      if (typeof defaults[field] === 'boolean') {
        if (typeof value === 'boolean') out[field] = value
      } else if (Number.isFinite(value)) {
        const [, min, max, , step = 1] = ranges[field]
        out[field] = Math.min(max, Math.max(min, Math.round(value / step) * step))
      }
    }
    return out
  }

  function mount(trigger, change, {onOpen = () => {}, preview = false} = {}) {
    const reduced = matchMedia('(prefers-reduced-motion: reduce)')
    const store = preview ? key + '.preview' : key
    let state = sanitize()
    let memoryOnly = false
    try { state = sanitize(JSON.parse(localStorage.getItem(store))) }
    catch { memoryOnly = true }

    const panel = document.createElement('section')
    panel.hidden = true
    panel.id = 'preferences'
    panel.setAttribute('aria-labelledby', 'pref-heading')
    trigger.setAttribute('aria-controls', panel.id)
    trigger.setAttribute('aria-expanded', 'false')
    trigger.setAttribute('aria-label', '界面设置')
    trigger.title = '界面设置'
    trigger.innerHTML = `<svg viewBox="0 0 24 24" aria-hidden="true">
      <path d="m9.52 4.22.57-2.03h3.82l.57 2.03 1.76.8 1.98-1 2.7 2.7-1 1.98.8 1.76 2.03.57v3.82l-2.03.57-.8 1.76 1 1.98-2.7 2.7-1.98-1-1.76.8-.57 2.03h-3.82l-.57-2.03-1.76-.8-1.98 1-2.7-2.7 1-1.98-.8-1.76-2.03-.57v-3.82l2.03-.57.8-1.76-1-1.98 2.7-2.7 1.98 1Z" transform="translate(.72 .35) scale(.94 .90)"/>
      <circle cx="12" cy="12" r="3.48"/></svg>`
    const slider = name => {
      const [title, min, max, , step = 1] = ranges[name]
      return `<label class="pref-field" for="pref-${name}"><span>${title}</span>
        <output for="pref-${name}"></output>
        <input id="pref-${name}" name="${name}" aria-label="${title}" min="${min}" max="${max}" step="${step}" type="range">
      </label>`
    }
    const toggle = (name, text) => `<label class="pref-field switch">
      <span>${text}</span><input type="checkbox" role="switch" name="${name}"></label>`
    panel.innerHTML = `<div class="pref-heading">
      <h2 id="pref-heading">界面设置</h2>
      <button class="pref-close" aria-label="关闭设置"><svg viewBox="0 0 24 24">
        <path d="m6 6 12 12M6 18 18 6"/></svg></button>
      </div>
      <div class="pref-main">
        <div role="group" aria-label="组件样式" class="pref-picks">
          ${Object.keys(materials).map(name => `<button data-material="${name}">${name}</button>`).join('')}
        </div>
        ${['transparency', 'blur', 'refraction', 'roundness'].map(slider).join('')}
        <div class="pref-rule"></div>
        ${toggle('motion', '切换动效')}
        ${slider('spring')}
        ${preview ? '' : toggle('ambience', '场景动效') + slider('scale')}
        <p class="system-motion">系统已启用减弱动态效果，动画已暂停。</p>
        <div class="pref-actions"><small aria-live="polite"></small><button class="pref-reset">恢复默认</button></div>
      </div>`
    document.body.appendChild(panel)
    const input = name => panel.querySelector('input[name="' + name + '"]')
    const close = panel.querySelector('.pref-close')

    function apply(persist) {
      if (persist) {
        try { localStorage.setItem(store, JSON.stringify(state)); memoryOnly = false }
        catch { memoryOnly = true }
      }
      const prefs = {...state, motion: state.motion && !reduced.matches, ambience: state.ambience && !reduced.matches}
      for (const item of panel.querySelectorAll('input')) {
        const value = state[item.name]
        if (item.type === 'checkbox') item.checked = value
        else {
          const [, min, max, unit] = ranges[item.name]
          item.value = value
          item.style.setProperty('--progress', (value - min) / (max - min) * 100 + '%')
          item.setAttribute('aria-valuetext', value + unit)
          item.previousElementSibling.value = value + unit
        }
      }
      for (const button of panel.querySelectorAll('[data-material]')) {
        const preset = materials[button.dataset.material]
        const match = Object.keys(preset).every(k => preset[k] === state[k])
        button.setAttribute('aria-pressed', String(match))
      }
      panel.querySelector('.system-motion').hidden = !reduced.matches
      input('spring').disabled = !prefs.motion
      input('motion').disabled = reduced.matches
      if (!preview) input('ambience').disabled = reduced.matches
      panel.querySelector('small').textContent = memoryOnly ? '仅在本页生效' : '自动保存在本机'
      const root = document.documentElement
      root.classList.toggle('still-controls', !prefs.motion)
      root.style.setProperty('--opacity', 1 - prefs.transparency / 100)
      root.style.setProperty('--blur', prefs.blur + 'px')
      root.style.setProperty('--curve', prefs.roundness / 100)
      root.style.setProperty('--shine', .18 + prefs.refraction * .008)
      change(Object.freeze(prefs))
    }

    function show(open) {
      if (open) onOpen()
      panel.hidden = !open
      trigger.setAttribute('aria-expanded', String(open))
      if (open) close.focus({preventScroll: true})
    }
    trigger.addEventListener('click', () => show(panel.hidden))
    close.addEventListener('click', () => { show(false); trigger.focus({preventScroll: true}) })
    panel.querySelector('.pref-reset').addEventListener('click', () => { state = sanitize(); apply(true) })
    for (const button of panel.querySelectorAll('[data-material]')) {
      button.addEventListener('click', () => {
        Object.assign(state, materials[button.dataset.material])
        apply(true)
      })
    }
    panel.addEventListener('input', ({target}) => {
      if (!(target instanceof HTMLInputElement)) return
      state[target.name] = target.type === 'checkbox' ? target.checked : target.valueAsNumber
      apply(true)
    })
    document.addEventListener('keydown', event => {
      if (event.key === 'Escape' && !panel.hidden) {
        event.preventDefault()
        event.stopImmediatePropagation()
        show(false)
        trigger.focus({preventScroll: true})
      }
    }, true)
    document.addEventListener('pointerdown', event => {
      if (!panel.hidden && !panel.contains(event.target) && !trigger.contains(event.target)
          && !event.target.closest('#dock')) show(false)
    })
    reduced.addEventListener('change', () => apply(false))
    apply(false)
    return {show, panel}
  }
  return {mount, sanitize}
})()
