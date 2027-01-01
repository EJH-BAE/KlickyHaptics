'use strict'

const find = selector => document.querySelector(selector)
const reduced = matchMedia('(prefers-reduced-motion: reduce)')
const tau = 2 * Math.PI

function waveKey(index, tag) {
  const key = document.createElement(tag)
  key.style.setProperty('--tone', profiles[index][7])
  key.innerHTML = '<span></span><svg viewBox="0 0 450 100" preserveAspectRatio="none" aria-hidden="true"><path/></svg>'
  key.querySelector('span').textContent = profiles[index][0]
  const { tones, level } = sample(index, 50)
  plot(key.querySelector('path'), tones, level)
  if (tag === 'button') {
    key.type = 'button'
    key.value = index
  } else {
    key.href = 'switches.html#switch=' + index
  }
  return key
}

function setupIcon() {
  const canvas = find('#model')
  if (!canvas) return
  const pad = find('#try-key')
  const hint = pad.querySelector('.tap span')
  const fallback = find('.object img')
  const scene = find('.scene')
  const hero = find('.hero')
  const scroll = find('.scroll')
  const intro = find('.intro')
  const story = find('.story')
  const steps = story.querySelectorAll('li')
  const mac = find('.mac')
  const screenPlot = mac.querySelector('.mac-plot')
  const guides = find('.guides')
  const narrative = find('.narrative')
  const short = matchMedia('(max-height: 499px), (max-width: 760px) and (max-height: 567px)')
  const clamp = n => Math.max(0, Math.min(1, n))
  function smooth(x, a = 0, b = 1) {
    const t = clamp((x - a) / (b - a))
    return t * t * (3 - 2 * t)
  }
  let render, raf, turnStart, pressStart, hintTimer
  let progress = 0, staticStory = false, picked = false
  const dark = matchMedia('(prefers-color-scheme: dark)')
  const audition = find('.audition')
  const ripples = find('.ripples')
  const heroWave = find('#hero-wave-path')
  const heroWaveLabel = find('.hero-wave-label')
  for (let i = 0; i < 32; i++) {
    const line = document.createElementNS(ripples.namespaceURI, 'path')
    line.setAttribute('d', `M0 ${405 + i * 3} C400 ${370 + i * 8} 445 ${620 - i * 12} 660 ${345 + i * 3} S920 ${15 + i * 13} 1060 ${205 + i * 5}`)
    ripples.append(line)
  }
  let selected = 2
  function showProfile(index) {
    selected = index
    for (const key of audition.children) key.setAttribute('aria-pressed', Number(key.value) === index)
    const name = profiles[index][0]
    for (const link of [story.querySelector('a'), find('.catalog .text-link')]) {
      link.hash = 'switch=' + index
      link.textContent = '실험실에서 ' + name + ' 조절하기 →'
    }
    find('.texture').textContent = name + ' · ' + profiles[index][8]
    const { tones, level } = sample(index, 50)
    plot(mac.querySelector('.mac-wave'), tones, level)
    if (heroWave) plot(heroWave, tones, level)
    if (heroWaveLabel) heroWaveLabel.textContent = name + ' · 누름 파형'
    pad.setAttribute('aria-label', name + ' 키 입력 애니메이션 보기')
    ripples.style.setProperty('--tone', profiles[index][7])
    scene.style.setProperty('--tone', profiles[index][7])
    fallback.style.setProperty('--hue', ['130deg', '170deg', '0deg'][index])
  }
  for (const index of [0, 1, 2]) {
    const key = waveKey(index, 'button')
    key.addEventListener('click', () => {
      picked = true
      showProfile(index)
      pad.click()
    })
    audition.append(key)
  }
  showProfile(selected)
  dark.addEventListener('change', requestFrame)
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
    const fixed = reduced.matches || short.matches
    if (staticStory !== fixed) {
      staticStory = fixed
      scene.classList.toggle('static', fixed)
      screenPlot.setAttribute('x', fixed ? 69 : 207)
      screenPlot.setAttribute('width', fixed ? 402 : 264)
      if (fixed) {
        scene.append(story)
        story.querySelector('.destination').append(mac)
      } else {
        narrative.append(story)
        guides.after(mac)
      }
      progress = -1
    }
    const px = Math.max(1, Math.round(canvas.clientWidth * Math.min(2, devicePixelRatio)))
    if (canvas.width !== px) canvas.width = canvas.height = px
    updateScroll()
    requestFrame()
  }
  scroll.addEventListener('click', event => {
    if (!story.hidden || reduced.matches || event.metaKey || event.ctrlKey || event.shiftKey) return
    event.preventDefault()
    window.scrollTo({ top: scene.offsetTop + (scene.offsetHeight - hero.offsetHeight) * .4, behavior: 'smooth' })
  })
  function updateScroll() {
    const distance = Math.max(0, scene.offsetHeight - hero.offsetHeight)
    const next = distance && !staticStory ? clamp(-scene.getBoundingClientRect().top / distance) : 0
    if (progress !== next) {
      progress = next
      const showStory = progress >= .32
      const output = progress >= .73
      scene.classList.toggle('output', output)
      if (!picked) {
        const index = progress < .85 ? 2 : progress < .93 ? 0 : 1
        if (index !== selected) showProfile(index)
      }
      scroll.querySelector('span').textContent = showStory ? '24가지 축 보기' : '스크롤로 스위치 분해하기'
      if (intro.inert !== showStory) intro.inert = showStory
      const focusStory = showStory && story.hidden && document.activeElement === scroll
      story.hidden = !showStory && !staticStory
      if (focusStory) story.querySelector('a').focus({preventScroll: true})
      intro.style.visibility = showStory ? 'hidden' : ''
      const active = progress < .51 ? 0 : progress < .61 ? 1 : 2
      steps.forEach((step, i) => {
        step.classList.toggle('active', !staticStory && i === active)
        guides.children[i].classList.toggle('active', i === active)
      })
      guides.style.opacity = smooth(progress, .36, .4) - smooth(progress, .67, .71)
      const reveal = smooth(progress, .68, .77)
      pad.style.setProperty('--reveal', reveal)
      mac.style.setProperty('--signal', staticStory ? 1 : smooth(progress, .73, .8))
      requestFrame()
    }
  }
  function draw(now) {
    raf = 0
    // Settle into the socket, then let scroll position control the assembly.
    const t = turnStart == null ? 1 : clamp((now - turnStart) / 900)
    const angle = -.35 * (1 - t) ** 3
    const arc = Math.sin(t * Math.PI)
    const gallery = smooth(progress, .68, .77)
    const open = smooth(progress, .29, .46) - gallery
    const board = render ? 1 - smooth(progress, .27, .41) : 0
    const wave = pressStart == null ? smooth(progress, .215, .32) : clamp((now - pressStart) / 530)
    const depth = smooth(wave, 0, .14) - smooth(wave, .15, .43) -
      .085 * (smooth(wave, .43, .56) - smooth(wave, .56, .78))
    const push = .43 * (smooth(progress, .48, .56) - smooth(progress, .56, .66)) +
      (open * .35 + gallery * .2) * depth
    const yaw = -.46 + angle - open * .63 - board * .02
    const pitch = -.33 - arc * .075 + open * .045 - board * .35
    const roll = -.15 + arc * .11 + open * .29 + board * .23
    const zoom = .92 + smooth(progress, .28, .41) * .21 - open * .12
    if (render) {
      render({yaw, pitch, roll, zoom, open, push, board, depth, wave, selected, dark: dark.matches})
    } else {
      fallback.style.transform = 'perspective(900px) rotateZ(' + roll + 'rad) rotateX(' +
        pitch + 'rad) rotateY(' + (angle - .2) + 'rad) scale(' + zoom * (1 - .09 * depth) + ')'
    }
    if (t === 1) turnStart = null
    if (wave === 1) pressStart = null
    if (t < 1 || pressStart != null) requestFrame()
  }
  pad.disabled = false
  pad.addEventListener('click', () => {
    if (!reduced.matches) {
      pressStart = performance.now()
    }
    requestFrame()
    pad.dataset.hit = pad.dataset.hit === '1' ? '2' : '1'
    hint.textContent = profiles[selected][0] + ' · ' + ['가볍게', '둥글게', '선명하게'][selected]
    if (heroWaveLabel) heroWaveLabel.textContent = profiles[selected][0] + ' · 파형 미리 보기'
    if (heroWave) {
      const { tones, level } = sample(selected, 50)
      plot(heroWave, tones, level, true)
    }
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
    const graph = path.closest('.plot, .pair-card, .hero-wave')
    if (!graph) return
    graph.classList.remove('sweep')
    void graph.offsetWidth
    graph.classList.add('sweep')
  }
}

function setupKeyboard() {
  const select = find('#switch')
  if (!select) return
  const keyboard = find('#keyboard')
  const sliders = [...document.querySelectorAll('.panel input')]
  const settings = new Map()
  const keys = new Map()
  const pin = find('#pin')
  const pinned = find('#pinned')
  const help = pinned.textContent
  const copyStatus = find('#copy-status')
  const manualLink = find('#manual-link')
  const pairAName = find('#pair-a-name')
  const pairBName = find('#pair-b-name')
  const pairAWave = find('#pair-a-wave')
  const pairBWave = find('#pair-b-wave')
  let baseline = null
  let selectedKey = 'KeyK'
  pin.addEventListener('click', () => {
    baseline = baseline ? null : { index: select.selectedIndex, values: settings.get(select.value) }
    preview()
    saveURLState()
  })
  const instrument = find('.instrument')
  let flash, rebound, restore
  for (const [index, [name]] of profiles.entries()) {
    const option = new Option(name, index)
    select.add(option)
  }
  const bank = find('.bank')
  const picker = find('.picker')
  for (const index of profiles.keys()) {
    const key = waveKey(index, 'button')
    key.addEventListener('click', () => {
      select.value = index
      choose()
      picker.open = false
      picker.querySelector('summary').focus()
    })
    bank.append(key)
  }
  const filters = document.querySelectorAll('[data-filter]')
  for (const filter of filters) {
    filter.addEventListener('click', () => {
      const group = filter.dataset.filter
      for (const button of filters) button.setAttribute('aria-pressed', button === filter)
      for (const button of bank.children) {
        const [name, texture] = profiles[button.value]
        button.hidden = group !== 'all' && !group.split(' ').includes(texture) &&
          !(group === 'quiet' && name.startsWith('저소음'))
      }
    })
  }

  const quiz = find('#quiz')
  const apply = find('#apply')
  let suggestion
  quiz.addEventListener('change', () => {
    const answers = quiz.querySelectorAll('input:checked')
    if (answers.length !== 3) return
    const [index, wide, up] = [...answers].map(input => input.value)
    const sharpness = ['30', '50', '75'][index]
    suggestion = { index, values: [sharpness, wide, up] }
    find('#suggestion').textContent = `추천은 ${profiles[index][0]}입니다. 첫 타격 ${sharpness}% · 스페이스바 ${wide}% · 복귀 ${up}%`
    apply.disabled = false
  })
  apply.addEventListener('click', () => {
    select.value = suggestion.index
    settings.set(select.value, suggestion.values)
    choose()
    quiz.open = false
    select.focus()
  })

  const baseNames = ['baseAttack', 'baseSpace', 'baseRelease']
  function loadSettings() {
    if (location.hash === '#main' && settings.size) return
    const params = new URLSearchParams(location.hash.slice(1))
    const validIndex = value => /^\d+$/.test(value) && select.options[value]?.value === value
    const values = base => sliders.map((input, i) => {
      const value = params.get(base ? baseNames[i] : input.id)
      return /^\d+$/.test(value) && Number(value) <= Number(input.max || 100)
        ? String(Number(value)) : input.defaultValue
    })
    const base = params.get('base')
    baseline = validIndex(base) ? { index: Number(base), values: values(true) } : null
    const code = params.get('key')
    selectedKey = keys.has(code) ? code : 'KeyK'
    const index = params.get('switch')
    select.value = validIndex(index) ? index : '1'
    settings.set(select.value, values(false))
    choose(location.hash !== '#main')
  }
  function saveURLState() {
    const params = new URLSearchParams()
    if (select.value !== '1') params.set('switch', select.value)
    sliders.forEach((input, i) => {
      if (input.value !== input.defaultValue) params.set(input.id, input.value)
      if (baseline && baseline.values[i] !== input.defaultValue) params.set(baseNames[i], baseline.values[i])
    })
    if (baseline) params.set('base', baseline.index)
    if (selectedKey !== 'KeyK') params.set('key', selectedKey)
    const url = new URL(location.href)
    url.hash = params.toString()
    if (url.href !== location.href) history.replaceState(null, '', url.href)
    copyStatus.textContent = ''
    manualLink.hidden = true
  }
  async function copyCurrentLink(link) {
    try {
      await navigator.clipboard.writeText(link)
      if (link === location.href) copyStatus.textContent = '링크를 복사했어요.'
    } catch {
      if (link !== location.href) return
      copyStatus.textContent = '자동 복사가 차단됐어요. 아래 주소를 직접 복사해 주세요.'
      manualLink.value = link
      manualLink.hidden = false
      manualLink.select()
    }
  }
  find('#copy').addEventListener('click', async () => {
    saveURLState()
    await copyCurrentLink(location.href)
  })
  find('#share').addEventListener('click', async () => {
    saveURLState()
    const url = location.href
    try {
      if (typeof navigator.share !== 'function') throw new Error('Web Share API is unavailable')
      await navigator.share({ title: '내 KlickyHaptics 타건감', text: '내가 고른 스위치와 타격 설정을 확인해 보세요.', url })
      copyStatus.textContent = '내 타건감 링크를 공유했어요.'
    } catch (error) {
      if (error?.name === 'AbortError') return
      await copyCurrentLink(url)
    }
  })

  function draw(index, [attack, space, release], base, sweep) {
    const wide = selectedKey === 'Space'
    const gain = wide ? space / 100 : 1
    const down = sample(index, Number(attack), selectedKey)
    const up = sample(index, Number(attack), selectedKey, true)
    plot(find(base ? '#reference' : '#trace'), down.tones, down.level * gain, sweep)
    plot(find(base ? '#return-reference' : '#return-trace'), up.tones, up.level * gain * release / 100)
    const pairCard = find(base ? '.pair-a' : '.pair-b')
    const pairWave = base ? pairAWave : pairBWave
    const pairName = base ? pairAName : pairBName
    if (pairCard && pairWave && pairName) {
      pairCard.style.setProperty('--pair-tone', profiles[index][7])
      pairName.textContent = profiles[index][0] + (wide ? ' · 스페이스바' : '')
      plot(pairWave, down.tones, down.level * gain, sweep)
    }
    // The body follows the initial pulse (two pulses for click switches).
    const gap = down.tones[down.tones.length === 4 ? 2 : 1][1]
    find(base ? '#base-bottom' : '#bottom').style.left = gap / 9 * 100 + '%'
    const label = base ? 'A 고정' : 'B 현재'
    const key = wide ? '스페이스바' : selectedKey.slice(3)
    const strength = wide ? ` · 세기 ${space}%` : ''
    const status = !gain ? '세기 0%' : `첫 타격 ${attack}%${strength} · 바닥 ${gap} ms · 복귀 ${release === '0' ? '꺼짐' : release + '%'}`
    const line = base ? pinned : find('#sample')
    line.textContent = `${label} · ${profiles[index][0]} · ${key} · ${status}`
  }
  function preview(sweep = false) {
    for (const [code, key] of keys) key.setAttribute('aria-pressed', code === selectedKey)
    pin.setAttribute('aria-pressed', !!baseline)
    pin.textContent = baseline ? 'A 고정 해제' : '현재 축을 A로 고정'
    for (const id of ['#reference', '#return-reference', '#base-bottom']) {
      find(id).toggleAttribute('hidden', !baseline)
    }
    if (baseline) draw(baseline.index, baseline.values, true, false)
    else {
      pinned.textContent = help
      pairAName.textContent = '아직 고정하지 않았어요'
      pairAWave.removeAttribute('d')
      find('.pair-a').style.removeProperty('--pair-tone')
    }
    draw(select.selectedIndex, settings.get(select.value), false, sweep)
  }
  function clearStrike() {
    clearTimeout(flash)
    clearTimeout(rebound)
    clearTimeout(restore)
    delete instrument.dataset.phase
    keyboard.querySelector('.hit')?.classList.remove('hit')
  }
  function tune() {
    clearStrike()
    const values = sliders.map(input => {
      input.previousElementSibling.value = input.value + '%'
      return input.value
    })
    settings.set(select.value, values)
    preview()
  }
  function choose(save = true) {
    find('#feel').textContent = profiles[select.selectedIndex][8]
    find('.lab').style.setProperty('--tone', profiles[select.selectedIndex][7])
    for (const key of bank.children) key.setAttribute('aria-pressed', key.value === select.value)
    sliders.forEach((slider, i) => {
      slider.value = settings.get(select.value)?.[i] ?? slider.defaultValue
    })
    tune()
    if (save) saveURLState()
  }
  select.addEventListener('change', () => choose())
  sliders.forEach(input => {
    input.addEventListener('input', () => {
      if (input.id === 'space') selectedKey = 'Space'
      tune()
    })
    input.addEventListener('change', saveURLState)
  })
  find('#reset').addEventListener('click', () => {
    settings.delete(select.value)
    choose()
  })
  function strike(code) {
    clearStrike()
    keys.get(code).classList.add('hit')
    selectedKey = code
    instrument.dataset.phase = 'down'
    preview(true)
    saveURLState()
  }
  function bounce(code) {
    const key = keys.get(code)
    if (!key?.classList.contains('hit')) return
    flash = setTimeout(() => key.classList.remove('hit'), 125)
    rebound = setTimeout(() => { instrument.dataset.phase = 'up' }, 150)
    restore = setTimeout(clearStrike, 525)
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
  window.addEventListener('hashchange', loadSettings)
  loadSettings()
}

function setupComparison() {
  if (!find('#compare')) return
  document.querySelectorAll('.signals path').forEach((path, i) => {
    const { tones, level } = sample(1, 50, 'KeyK', i === 1)
    plot(path, tones, level)
  })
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
  let selected = 0
  function show(basic, sweep = true) {
    const mode = modes[selected]
    modes.forEach((button, i) => button.setAttribute('aria-pressed', !basic && i === selected))
    compare.setAttribute('aria-pressed', basic)
    compare.textContent = basic ? 'Pro로 돌아가기' : '기본과 비교'
    find('.scope h3 span').textContent = basic ? '기본' : mode.textContent
    find('#character').textContent = basic ? profiles[1][8] : descriptions[selected]
    const tones = basic ? sample(1, 50).tones : JSON.parse(mode.dataset.tones)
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
  const transfer = find('.package .guide-transfer').cloneNode(true)
  transfer.querySelector('defs').remove()
  guide.querySelector('li').append(find('.verification').cloneNode(true))
  guide.querySelector('li:nth-child(2)').append(transfer)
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
  const watch = find('#watch')
  const preview = find('.hero-loop')
  if (!dialog || !watch || !preview) return
  const video = dialog.querySelector('video')
  const updatePreview = () => {
    preview.autoplay = !reduced.matches && !dialog.open && !watch.closest('[inert]')
    if (!preview.autoplay || document.hidden) return preview.pause()
    preview.play().catch(error => {
      if (error.name !== 'AbortError') console.warn('영상 미리 보기를 재생할 수 없습니다.', error)
    })
  }
  watch.addEventListener('click', event => {
    if (!dialog.showModal || event.metaKey || event.ctrlKey || event.shiftKey) return
    event.preventDefault()
    if (!video.src) video.src = watch.href
    dialog.showModal()
    updatePreview()
    video.play().catch(error => {
      if (dialog.open) {
        console.warn('영상 재생 버튼을 눌러 주세요.', error)
        video.controls = true
      }
    })
  })
  dialog.addEventListener('close', () => {
    video.pause()
    updatePreview()
  })
  reduced.addEventListener('change', updatePreview)
  document.addEventListener('visibilitychange', updatePreview)
  new MutationObserver(updatePreview).observe(watch.closest('.intro'), {attributeFilter: ['inert']})
  updatePreview()
}

function setupStickyDownload() {
  const cta = find('.sticky-download')
  const hero = find('.hero')
  if (!cta || !hero) return
  const update = () => document.body.classList.toggle('show-sticky-download', scrollY > hero.offsetHeight * .45)
  addEventListener('scroll', update, {passive: true})
  addEventListener('resize', update)
  update()
}

function setupReveals() {
  if (reduced.matches || !('IntersectionObserver' in window)) return
  const items = document.querySelectorAll('.reveal')
  if (!items.length) return
  const observer = new IntersectionObserver(entries => {
    for (const entry of entries) {
      if (entry.isIntersecting) {
        entry.target.classList.add('is-visible')
        observer.unobserve(entry.target)
      }
    }
  }, { threshold: .12, rootMargin: '0px 0px -24px 0px' })
  document.documentElement.classList.add('reveal-ready')
  items.forEach(item => observer.observe(item))
  reduced.addEventListener('change', () => {
    if (reduced.matches) {
      document.documentElement.classList.remove('reveal-ready')
      items.forEach(item => item.classList.add('is-visible'))
      observer.disconnect()
    }
  })
}

const catalog = find('.catalog .bank')
if (catalog) {
  for (const index of profiles.keys()) catalog.append(waveKey(index, 'a'))
}
setupInstallGuide()
setupIcon()
setupKeyboard()
setupComparison()
setupVideo()
setupStickyDownload()
setupReveals()
