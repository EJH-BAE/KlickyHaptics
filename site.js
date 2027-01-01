'use strict'

const find = selector => document.querySelector(selector)
const reduced = matchMedia('(prefers-reduced-motion: reduce)')
const tau = 2 * Math.PI

function setupIcon() {
  const canvas = find('#model')
  const pad = find('#try-key')
  const hint = pad.querySelector('.tap span')
  const fallback = find('.object img')
  const scene = find('.scene')
  const hero = find('.hero')
  const intro = find('.intro')
  const story = find('.story')
  const steps = story.querySelectorAll('li')
  const clamp = n => Math.max(0, Math.min(1, n))
  function smooth(x, a = 0, b = 1) {
    const t = clamp((x - a) / (b - a))
    return t * t * (3 - 2 * t)
  }
  let render, raf, turnStart, pressStart, hintTimer
  let progress = 0
  function useRenderer(draw) {
    render = draw
    canvas.dataset.renderer = render ? 'webgl' : 'fallback'
    fallback.hidden = Boolean(render)
  }
  function prepare() {
    try {
      useRenderer(createKlickyModel(canvas))
    } catch (error) {
      console.warn('3D 아이콘을 불러올 수 없습니다.', error)
      useRenderer(null)
    }
  }
  function requestFrame() {
    if (!raf) raf = requestAnimationFrame(draw)
  }
  function layout() {
    const px = Math.max(1, Math.round(canvas.clientWidth * Math.min(2, devicePixelRatio)))
    if (canvas.width !== px) canvas.width = canvas.height = px
    updateScroll()
    requestFrame()
  }
  function updateScroll() {
    const distance = Math.max(0, scene.offsetHeight - hero.offsetHeight)
    const next = distance ? clamp(-scene.getBoundingClientRect().top / distance) : 0
    if (progress !== next) {
      progress = next
      const showStory = progress >= .25
      intro.inert = showStory
      story.hidden = !showStory
      intro.style.visibility = showStory ? 'hidden' : ''
      const active = progress < .56 ? 0 : (progress < .79 ? 1 : 2)
      steps.forEach((step, i) => step.classList.toggle('active', i === active))
      requestFrame()
    }
  }
  function draw(now) {
    raf = 0
    // One smooth revolution on entry. Scroll changes the assembly, never the clock.
    const t = turnStart == null ? 1 : clamp((now - turnStart) / 1560)
    const angle = t === 1 ? 0 : tau * (1 - (1 - t) ** 3 * (1 + 3 * t))
    const arc = Math.sin(t * Math.PI)
    const open = smooth(progress, .18, .58)
    const board = render ? 1 - smooth(progress, .02, .32) : 0
    const wave = pressStart == null ? 1 : clamp((now - pressStart) / 530)
    const depth = smooth(wave, 0, .14) - smooth(wave, .15, .43) -
      .085 * (smooth(wave, .43, .56) - smooth(wave, .56, .78))
    const push = .43 * (smooth(progress, .52, .72) - smooth(progress, .72, .94)) +
      open * .35 * depth
    const yaw = -.46 + angle - open * .63 - board * .02
    const pitch = -.33 - arc * .075 + open * .045 - board * .35
    const roll = -.15 + arc * .11 + open * .29 + board * .23
    // Leave room for the far corner when turning and zooming at the same time.
    const zoom = 1.025 + smooth(progress, 0, .32) * (.18 - arc * .10) - open * .12
    if (render) {
      render({yaw, pitch, roll, zoom, open, push, board, depth, wave})
    } else {
      fallback.style.transform = 'perspective(900px) rotateZ(' + roll + 'rad) rotateX(' +
        pitch + 'rad) rotateY(' + (angle - .2) + 'rad) scale(' + zoom * (1 - .09 * depth) + ')'
    }
    if (t === 1) turnStart = null
    if (wave === 1) pressStart = null
    if (t < 1 || wave < 1) requestFrame()
  }
  pad.disabled = false
  pad.addEventListener('click', () => {
    if (!reduced.matches) {
      pressStart = performance.now()
      requestFrame()
    }
    pad.dataset.hit = pad.dataset.hit === '1' ? '2' : '1'
    hint.textContent = pad.dataset.hit === '1' ? '도각!' : '톡!'
    clearTimeout(hintTimer)
    hintTimer = setTimeout(() => {
      delete pad.dataset.hit
      hint.textContent = '키를 눌러보세요'
    }, 1100)
  })
  canvas.addEventListener('webglcontextlost', event => {
    event.preventDefault()
    useRenderer(null)
    requestFrame()
  })
  canvas.addEventListener('webglcontextrestored', () => { prepare(); layout() })
  scene.classList.add('interactive')
  reduced.addEventListener('change', () => {
    if (reduced.matches) turnStart = pressStart = null
    layout()
  })
  window.addEventListener('pageshow', layout)
  window.addEventListener('resize', layout)
  window.addEventListener('scroll', updateScroll, { passive: true })
  prepare()
  layout()
  cancelAnimationFrame(raf)
  if (!reduced.matches && scrollY === 0) turnStart = performance.now()
  draw(turnStart ?? 0)
}

// Match Pattern.swift at standard pressure and the app's default tone color.
// Name, texture, body Hz, click Hz, edge ratio, travel ms, gain, accent, description.
const profiles = [
  ['적축', 'linear', 450, 825, 0.21, 0, 0.73, '#c32f4b', '걸림 없이 한 번에 사뿐하게 내려가요.'],
  ['갈축', 'tactile', 525, 740, 0.26, 2.75, 0.9, '#97512a', '살짝 걸린 뒤, 둥글게 내려앉아요.'],
  ['청축', 'click', 600, 1390, 0.69, 3.85, 0.98, '#1163df', '클릭과 바닥음이 선명하게 갈라져요.'],
  ['흑축', 'linear', 292, 550, 0.17, 0, 1, '#233550', '한 번에 깊고 묵직하게 떨어져요.'],
  ['은축', 'linear', 850, 1320, 0.53, 0, 0.77, '#47638a', '짧고 밝은 타격이 바로 전해져요.'],
  ['녹축', 'click', 425, 935, 0.54, 3.12, 1, '#00765e', '묵직한 바닥음 앞에 클릭이 튀어요.'],
  ['연갈축', 'tactile', 610, 855, 0.19, 1.45, 0.7, '#946443', '작은 걸림이 가볍고 빠르게 지나가요.'],
  ['진갈축', 'tactile', 360, 795, 0.46, 2.6, 1, '#71402a', '낮고 단단한 바닥음이 뒤따라요.'],
  ['자축', 'tactile', 620, 1160, 0.59, 1.94, 0.95, '#7841c6', '날카로운 첫 타격이 또렷하게 남아요.'],
  ['백축', 'tactile', 495, 650, 0.43, 3.55, 0.97, '#506684', '긴 간격 뒤에 부드럽게 내려앉아요.'],
  ['황축', 'rounded', 430, 870, 0.24, 1.16, 0.89, '#a46100', '둥근 타격 뒤에 짧은 반동이 따라와요.'],
  ['회축', 'tactile', 310, 505, 0.38, 1.66, 0.94, '#515c73', '낮고 묵직한 걸림이 손끝에 남아요.'],
  ['경쾌한 클릭', 'click', 760, 1410, 0.63, 2.22, 0.79, '#237092', '가벼운 고음이 짧게 두 번 튀어요.'],
  ['고음 클릭', 'click', 880, 1530, 0.76, 3.62, 0.89, '#2855dc', '높고 가는 클릭이 길게 갈라져요.'],
  ['건식 클릭', 'click', 650, 1040, 0.55, 1.68, 0.94, '#9d3c55', '빠르고 건조한 클릭이 도드라져요.'],
  ['조약돌', 'rounded', 675, 1020, 0.4, 0.6, 0.91, '#006d7b', '작은 돌이 톡 튀듯 반동이 이어져요.'],
  ['저음 공명', 'rounded', 395, 620, 0.29, 0.91, 1, '#174682', '낮은 바닥음에 더 낮은 울림이 포개져요.'],
  ['팝', 'pop', 725, 1210, 0.46, 0.48, 0.93, '#b82870', '짧은 타격 끝에 높은 소리가 솟아요.'],
  ['저소음 적축', 'linear', 475, 695, 0.16, 0, 0.33, '#aa445b', '가장 작은 힘으로 사뿐하게 내려가요.'],
  ['저소음 갈축', 'tactile', 455, 670, 0.23, 2.28, 0.43, '#885842', '가벼운 걸림만 조용히 남아요.'],
  ['저소음 흑축', 'linear', 320, 490, 0.22, 0, 0.47, '#3d536b', '작고 낮은 타격이 한 번에 전해져요.'],
  ['크리미', 'cushioned', 425, 790, 0.25, 0.46, 0.64, '#8a5d2d', '끝이 푹신하게 눌리며 천천히 풀려요.'],
  ['무접점', 'rounded', 480, 705, 0.2, 1.45, 0.63, '#007a75', '부드럽게 눌리고 둥글게 반발해요.'],
  ['사각', 'quiet', 625, 1150, 0.38, 0.2, 0.4, '#5a6179', '가느다란 첫 터치가 짧게 스쳐요.']
]

function sample(index, attack, key = 'KeyK', up = false) {
  const space = key === 'Space'
  if (space && index === 21) index = 16 // cream → deep
  if (space && index === 17) index = 8  // pop → purple
  const [, texture, bodyHz, clickHz, edgeRatio, gap, gain] = profiles[index]
  const letter = key.slice(3)
  const scale = space ? .83 : 'QWERTYUIOP'.includes(letter) ? 1.025 : 'ZXCVBNM'.includes(letter) ? .975 : 1
  const body = bodyHz * scale * (1 + .12 * .13)
  const click = clickHz * (1 + (scale - 1) * .4) * (1 + .12 * .19)
  const natural = edgeRatio + .12 * .20
  const bias = up ? 0 : (attack / 100 - .5) * 1.4
  const edge = natural + bias * (bias > 0 ? 1 - natural : natural)
  const base = 1 - edge
  const pulse = (hz, delay, weight) => [hz, delay, 1000 / hz, weight]
  const first = pulse(click, 0, edge)
  let tones, level = gain * .815
  if (up) {
    if (texture === 'tactile' || texture === 'click') {
      tones = [pulse(click * 1.08, 0, edge), pulse(body * 1.45, .48, base)]
      level = gain * (texture === 'click' ? .15 : .17)
    } else if (texture === 'pop' || texture === 'rounded') {
      tones = [first, pulse(body * 1.25, .27, base)]
      level = gain * .11
    } else {
      tones = [pulse(body * 1.22, 0, base), pulse(click, .09, edge)]
      level = gain * .07
    }
  } else if (texture === 'click') {
    tones = [pulse(click, 0, edge * .84), pulse(click * 1.27, .1, edge * .16),
      pulse(body, gap, base * .83), pulse(body * 1.57, gap, base * .17)]
  } else if (texture === 'rounded') {
    const rebound = index === 22 ? .4 : .29
    tones = [first, pulse(body, gap, base * (1 - rebound)),
      pulse(body * .90, gap * 1.6 + .55, base * rebound)]
  } else if (texture === 'tactile') {
    tones = [first, pulse(body, gap, base * .88), pulse(body * 1.35, gap + .23, base * .12)]
  } else if (texture === 'pop' || texture === 'cushioned') {
    const pop = texture === 'pop'
    tones = [first, pulse(body, gap, base * (pop ? .73 : .85)),
      pulse(body * (pop ? 1.67 : 1.24), gap + (pop ? .15 : .28), base * (pop ? .27 : .15))]
  } else {
    tones = [first, pulse(body, gap, base)]
  }
  return { tones, level }
}

// Delay and duration are in milliseconds. Only draw the signal, never play audio.
function plot(path, tones, level = 1, sweep = false) {
  const points = Array.from({ length: 451 }, (_, x) => {
    const y = tones.reduce((sum, [hz, delay, duration, weight]) => {
      const t = x / 50 - delay
      return t < 0 || t >= duration ? sum : sum + weight * Math.sin(tau * hz * t / 1000)
    }, 0)
    return x + ',' + (50 - y * level * 48).toFixed(2)
  })
  path.setAttribute('d', 'M' + points.join(' L'))
  if (sweep && !reduced.matches) {
    const graph = path.closest('.plot')
    graph.classList.remove('sweep')
    void graph.offsetWidth
    graph.classList.add('sweep')
  }
}

function setupKeyboard() {
  const select = find('#switch')
  const keyboard = find('#keyboard')
  const sliders = [...document.querySelectorAll('.panel input')]
  const [attack, space, release] = sliders
  const settings = new Map()
  const keys = new Map()
  let flash, rebound, restore
  for (const [index, [name]] of profiles.entries()) {
    const option = new Option(name, index)
    select.add(option)
  }
  select.value = '1'
  const pin = find('#pin')
  const reference = find('#reference')
  pin.addEventListener('click', () => {
    const pinned = pin.getAttribute('aria-pressed') !== 'true'
    pin.setAttribute('aria-pressed', pinned)
    reference.toggleAttribute('hidden', !pinned)
    reference.setAttribute('d', find('#trace').getAttribute('d'))
    pin.textContent = pinned ? find('#sample').textContent + ' 점선 해제' : '이 파형을 점선으로 고정'
  })
  function preview(code = 'KeyK', up = false, sweep = false) {
    const index = select.selectedIndex
    const { tones, level } = sample(index, Number(attack.value), code, up)
    const wide = code === 'Space'
    const gain = (wide ? space.value / 100 : 1) * (up ? release.value / 100 : 1)
    find('#sample').textContent = profiles[index][0] + ' · ' + (up ? '복귀음' : wide ? '스페이스바' : '일반 키')
    plot(find('#trace'), tones, Math.min(1, level * gain), sweep)
    if (!sweep) {
      const end = Math.max(...tones.map(([, delay, duration]) => delay + duration))
      find('#wave-info').textContent = gain === 0 ? '진동 꺼짐' :
        '진동 성분 ' + tones.length + '개 · 마지막 진동 종료 ' + end.toFixed(2) + ' ms'
    }
  }
  function clearStrike() {
    clearTimeout(flash)
    clearTimeout(rebound)
    clearTimeout(restore)
    keyboard.querySelector('.hit')?.classList.remove('hit')
  }
  function restoreLink() {
    const params = new URLSearchParams(location.hash.slice(1))
    if (!params.has('switch') && !sliders.some(input => params.has(input.id))) return false
    const index = params.get('switch') ?? '1'
    if (!/^[0-9]+$/.test(index) || !profiles[Number(index)]) return false
    const values = sliders.map(input => params.get(input.id) ?? input.defaultValue)
    if (!values.every((value, i) => /^[0-9]+$/.test(value) && Number(value) <= Number(sliders[i].max || 100))) return false
    select.selectedIndex = Number(index)
    settings.set(select.value, values)
    choose()
    return true
  }
  function saveLink() {
    if (location.protocol === 'file:') return
    const params = new URLSearchParams({switch: select.value})
    sliders.forEach(input => params.set(input.id, input.value))
    history.replaceState(history.state, '', '#' + params)
  }
  function tune(slider) {
    clearStrike()
    const values = sliders.map(input => {
      input.previousElementSibling.value = input.value + '%'
      return input.value
    })
    settings.set(select.value, values)
    preview(slider === space ? 'Space' : 'KeyK', slider === release)
  }
  function choose() {
    const [, , , , , , , accent, feel] = profiles[select.selectedIndex]
    find('.lab').style.setProperty('--accent', accent)
    find('#feel').textContent = feel
    sliders.forEach((slider, i) => {
      slider.value = settings.get(select.value)?.[i] ?? slider.defaultValue
    })
    tune()
  }
  select.addEventListener('change', () => { choose(); saveLink() })
  sliders.forEach(input => {
    input.addEventListener('input', () => tune(input))
    input.addEventListener('change', saveLink)
  })
  find('#reset').addEventListener('click', () => {
    settings.delete(select.value)
    choose()
    saveLink()
  })
  function strike(code) {
    clearStrike()
    keys.get(code).classList.add('hit')
    preview(code, false, true)
  }
  function bounce(code) {
    const key = keys.get(code)
    if (!key?.classList.contains('hit')) return
    flash = setTimeout(() => key.classList.remove('hit'), 125)
    if (Number(release.value) === 0) return
    rebound = setTimeout(() => preview(code, true), 185)
    restore = setTimeout(() => preview(code), 525)
  }
  for (const letters of ['QWERTYUIOP', 'ASDFGHJKL', 'ZXCVBNM', ['Space']]) {
    const row = document.createElement('div')
    for (const letter of letters) {
      const code = letter === 'Space' ? letter : 'Key' + letter
      const key = document.createElement('button')
      key.type = 'button'
      key.textContent = letter === 'Space' ? 'space' : letter
      key.dataset.code = code
      key.tabIndex = letter === 'K' ? 0 : -1
      key.addEventListener('click', () => {
        key.focus({preventScroll: true})
        strike(code)
        bounce(code)
      })
      key.addEventListener('focus', () => {
        keyboard.querySelector('[tabindex="0"]').tabIndex = -1
        key.tabIndex = 0
      })
      row.append(key)
      keys.set(code, key)
    }
    keyboard.append(row)
  }
  // Listen only inside this control, never to text typed elsewhere on the page.
  keyboard.addEventListener('keydown', event => {
    if (event.metaKey || event.ctrlKey || event.altKey) return
    if (keys.has(event.code)) {
      event.preventDefault()
      if (!event.repeat) strike(event.code)
    } else if (['ArrowLeft', 'ArrowRight', 'ArrowDown', 'ArrowUp'].includes(event.code)) {
      event.preventDefault()
      const row = event.target.parentElement
      const column = [...row.children].indexOf(event.target)
      let next = event.code === 'ArrowLeft' ? event.target.previousElementSibling : event.target.nextElementSibling
      if (event.code === 'ArrowUp' || event.code === 'ArrowDown') {
        const other = event.code === 'ArrowUp' ? row.previousElementSibling : row.nextElementSibling
        next = other && other.children[Math.min(column, other.childElementCount - 1)]
      }
      next?.focus()
    }
  })
  keyboard.addEventListener('keyup', event => bounce(event.code))
  keyboard.addEventListener('focusout', event => {
    if (!keyboard.contains(event.relatedTarget)) clearStrike()
  })
  window.addEventListener('blur', clearStrike)
  window.addEventListener('hashchange', restoreLink)
  if (!restoreLink()) choose()
}

function setupComparison() {
  const modes = [...document.querySelectorAll('.modes button')]
  const compare = find('#compare')
  const descriptions = [
    '바닥에 닿은 뒤 낮고 묵직한 울림이 남아요.',
    '단단하고 밝은 타격이 짧게 끊겨요.',
    '바닥에 닿기 전에 두 번 또렷하게 튀어요.',
    '끝에 가는 스프링 떨림이 이어져요.',
    '구슬이 구르듯 낮아지는 반동이 이어져요.',
    '첫 타격과 바닥음 사이가 짧고 단단해요.',
    '폭신한 반발이 조금 늦게 올라와요.',
    '고음을 눌러 여운을 짧게 남겨요.'
  ]
  const select = find('#pro-switch')
  profiles.forEach(([name], index) => select.add(new Option(name, index)))
  select.value = '1'
  select.addEventListener('change', () => show(compare.getAttribute('aria-pressed') === 'true'))
  let selected = 0
  function show(basic, sweep = true) {
    const mode = modes[selected]
    modes.forEach((button, i) => button.setAttribute('aria-pressed', !basic && i === selected))
    compare.setAttribute('aria-pressed', basic)
    compare.textContent = basic ? 'Pro로 돌아가기' : '기본과 비교'
    const index = select.selectedIndex
    find('.scope h3 span').textContent = profiles[index][0] + ' / ' + (basic ? '기본' : mode.textContent)
    find('#character').textContent = basic ? profiles[index][8] : descriptions[selected]
    const tones = basic ? sample(index, 50).tones : JSON.parse(mode.dataset.tones)[index]
    plot(find('.scope path'), tones, 1, sweep)
  }
  modes.forEach((button, index) => button.addEventListener('click', () => {
    selected = index
    show(false)
  }))
  compare.addEventListener('click', () => show(compare.getAttribute('aria-pressed') !== 'true'))
  show(false, false)
}

function setupInstallGuide() {
  const guide = find('#install-guide')
  if (!guide?.showModal) return
  const reopen = find('#show-guide')
  reopen.hidden = false
  // Keep the normal link action so the same click starts the GitHub download.
  for (const trigger of document.querySelectorAll('a.download, #show-guide')) {
    trigger.setAttribute('aria-haspopup', 'dialog')
    trigger.setAttribute('aria-controls', guide.id)
    trigger.addEventListener('click', event => {
      if (event.defaultPrevented || event.metaKey || event.ctrlKey || event.shiftKey ||
          event.altKey || event.button > 0 || guide.open) return
      guide.showModal()
      guide.scrollTop = 0
    })
  }
  guide.addEventListener('click', event => {
    if (event.target === guide) guide.close()
  })
}

function setupVideo() {
  const dialog = find('#intro-video')
  const video = dialog.querySelector('video')
  find('#watch').addEventListener('click', event => {
    if (!dialog.showModal || event.metaKey || event.ctrlKey || event.shiftKey) return
    event.preventDefault()
    dialog.showModal()
    video.play().catch(error => {
      if (dialog.open) {
        console.warn('영상 재생 버튼을 눌러 주세요.', error)
        video.controls = true
      }
    })
  })
  dialog.addEventListener('close', () => video.pause())
}

setupInstallGuide()
setupIcon()
setupKeyboard()
setupComparison()
setupVideo()
