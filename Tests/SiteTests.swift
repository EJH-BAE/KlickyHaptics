import AppKit
import WebKit

// Run from the site root with swift Tests/SiteTests.swift on macOS.
@MainActor func checkSite() async throws {
  NSApplication.shared.setActivationPolicy(.prohibited)
  var failed = false
  for (width, height) in [(1440, 900), (1024, 768), (768, 700), (390, 844), (320, 568)] {
    for page in ["index", "switches", "technology", "install"] {
      let frame = NSRect(x: 0, y: 0, width: width, height: height)
      let config = WKWebViewConfiguration()
      let setup = """
        window.errors = []
        addEventListener('error', e => errors.push(e.message + ' @' + e.filename + ':' + e.lineno +
          ' target=' + e.target?.tagName + ':' + e.target?.src))
        if (innerWidth === 320) {
          HTMLCanvasElement.prototype.getContext = () => null
          window.matchMedia = () => ({ matches: true, addEventListener() {} })
        }
        """
      config.userContentController.addUserScript(
        WKUserScript(source: setup, injectionTime: .atDocumentStart, forMainFrameOnly: true))
      let view = WKWebView(frame: frame, configuration: config)
      let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
      window.appearance = NSAppearance(named: width == 390 || width == 1024 ? .darkAqua : .aqua)
      window.contentView = view
      let file = URL(fileURLWithPath: page + ".html")
      let url = page == "switches" ? URL(string: file.absoluteString + "#switch=2&attack=71")! : file
      view.loadFileURL(url, allowingReadAccessTo: file.deletingLastPathComponent())
      for _ in 0..<150 {
        try await Task.sleep(nanoseconds: 20_000_000)
        if !view.isLoading { break }
      }
      let test = """
        (() => {
          const q = selector => document.querySelector(selector)
          const all = selector => [...document.querySelectorAll(selector)]
          const check = (ok, name) => { if (!ok) errors.push(name) }
          check(document.documentElement.scrollWidth <= innerWidth, 'overflow')
          check(all('nav a').slice(0, 3).every(a => a.offsetWidth > 0), 'navigation')
          if (q('#model')) {
            const pad = q('#try-key')
            pad.click()
            check(pad.dataset.hit, 'key')
            check(q('#hero-wave-path').getAttribute('d')?.length > 100 && q('.hero-wave-label').textContent.includes('파형'),
              'interactive hero waveform')
            const reduceMotion = matchMedia('(prefers-reduced-motion: reduce)').matches
            check(q('.hero-loop').autoplay === !reduceMotion && q('.hero-loop').loop && q('.hero-loop').muted &&
              q('.hero-loop').playsInline && q('.hero-loop source').src.endsWith('/KlickyHaptics-Pro-preview.mp4'),
              'muted hero loop')
            const watch = q('#watch')
            const player = q('#intro-video')
            check(watch.href.endsWith('/KlickyHaptics-Pro-Website-16x9.mp4') &&
              q('.hero-loop').poster.endsWith('/KlickyHaptics-Pro-preview.jpg') &&
              player.textContent.includes('준비 중'), 'Pro film, poster and trial status')
            check(watch.contains(q('.hero-loop')) && watch.getBoundingClientRect().bottom <= innerHeight &&
              watch.offsetHeight >= 44, 'visible video preview action')
            check(getComputedStyle(q('.sticky-download')).visibility === 'hidden', 'unobstructed preview')
            check(!q('#intro-video video').hasAttribute('src'), 'load full video on demand')
            watch.click()
            check(player.open && q('#intro-video video').src === watch.href && q('.hero-loop').paused,
              'open full video and pause preview')
            q('#intro-video button').click()
            check(!player.open, 'close full video')
            check(!reduceMotion || all('.reveal').every(item => getComputedStyle(item).opacity !== '0'),
              'reduced motion content visibility')
            check(q('.hero .download').textContent.includes('v1.4.0 DMG') &&
              q('.hero-points').textContent.includes('입력 내용 저장·전송 없음'), 'hero action and trust copy')
            check(q('.trial-cta')?.disabled && q('.trial-cta').textContent.includes('준비 중'), 'trial unavailable')
            check(q('.tap').getBoundingClientRect().top >= q('#model').getBoundingClientRect().bottom, 'hint overlap')
            const buttons = all('.audition button')
            check(buttons.length === 3, 'switch preview')
            check(all('.catalog .bank a').length === 24, 'catalog')
            check(q('#model').dataset.renderer === (innerWidth === 320 ? 'fallback' : 'webgl'), 'renderer')
            const distance = q('.scene').offsetHeight - q('.hero').offsetHeight
            const seek = progress => {
              scrollTo(0, distance * progress)
              dispatchEvent(new Event('scroll'))
            }
            if (innerWidth !== 320) {
              const previews = new Set()
              for (const progress of [.8, .88, .97]) {
                seek(progress)
                previews.add(q('.mac-wave').getAttribute('d'))
              }
              check(previews.size === 3, 'scroll gallery')
              seek(0)
            }
            buttons.forEach(b => {
              b.click()
              check(b.getAttribute('aria-pressed') === 'true' && q('.story a').hash === '#switch=' + b.value &&
                q('.scene').style.getPropertyValue('--tone') === b.style.getPropertyValue('--tone'), 'selected switch theme')
            })
            check(q('.preview-note')?.offsetHeight > 0, 'visual preview notice')
            check(q('.intro small').getBoundingClientRect().bottom <= innerHeight, 'compatibility visible')
            if (innerWidth <= 700) {
              const share = q('.share-install .copy-link')
              check(!q('.intro .download').offsetWidth && share.offsetWidth &&
                share.getBoundingClientRect().bottom <= innerHeight, 'mobile install link visible')
            }
            if (innerWidth === 320) {
              buttons[1].click()
              check(!q('.story').hidden && q('.intro').offsetHeight && !q('.intro').inert &&
                q('.story li').offsetHeight && q('.story a').hash === '#switch=1' &&
                getComputedStyle(q('.hero')).position !== 'sticky', 'static story and switch link')
            } else {
              const originalScroll = window.scrollTo
              window.scrollTo = options => originalScroll.call(window, 0, options.top)
              q('.scroll').focus()
              q('.scroll').click()
              window.scrollTo = originalScroll
              dispatchEvent(new Event('scroll'))
              check(!q('.story').hidden && q('.story li').classList.contains('active'), 'first impact')
              check(document.activeElement === q('.story a'), 'keyboard handoff')
              seek(.55)
              check(q('.story li:nth-child(2)').classList.contains('active'), 'bottom impact')
              seek(.65)
              check(q('.story li:last-child').classList.contains('active'), 'release')
              seek(.8)
              check(q('.scene').classList.contains('output') && q('.mac-wave')?.hasAttribute('d'), 'trackpad')
              seek(1)
              check(document.body.classList.contains('show-sticky-download') &&
                getComputedStyle(q('.sticky-download')).visibility === 'visible', 'sticky download')
              check(q('.catalog a').hash === '#switch=2' && q('.story a').hash === '#switch=2', 'lab handoff')
              seek(0)
              check(q('.story').hidden && !q('.intro').inert, 'return to keyboard')
            }
          } else if (q('#switch')) {
            const picker = q('#switch'), attack = q('#attack')
            const choose = i => { picker.value = i; picker.dispatchEvent(new Event('change')) }
            check(picker.value === '2' && attack.value === '71', 'shared setting')
            const pinned = q('#trace').getAttribute('d')
            q('#pin')?.click()
            choose(0)
            check(attack.value === '50', 'independent settings')
            check(q('#reference')?.getAttribute('d') === pinned && q('#trace').getAttribute('d') !== pinned, 'pin')
            check(q('#pair-a-name').textContent.includes('청축') && q('#pair-b-name').textContent.includes('적축') &&
              q('#pair-a-wave').getAttribute('d') === pinned && q('#pair-b-wave').getAttribute('d') === q('#trace').getAttribute('d'),
              'side by side comparison')
            q('#pin')?.click()
            check(q('#reference')?.hasAttribute('hidden'), 'clear pin')
            choose(2)
            check(attack.value === '71' && location.pathname.endsWith('/switches.html'), 'restore and URL')
            q('#reset').click()
            check(attack.value === '50', 'reset')
            attack.value = '64'
            for (const type of ['input', 'change']) attack.dispatchEvent(new Event(type))
            check(location.hash === '#switch=2&attack=64', 'slider URL')
            history.replaceState(null, '', '#main')
            dispatchEvent(new Event('hashchange'))
            check(attack.value === '64', 'skip link')
            history.replaceState(null, '', '#switch=99&space=-2&release=&attack=NaN')
            dispatchEvent(new Event('hashchange'))
            check(picker.value === '1' && attack.value === '50' && q('#space').value === '100' &&
              q('#release').value === '100', 'invalid settings')
            q('.picker').open = true
            check(document.documentElement.scrollWidth <= innerWidth, 'bank overflow')
            check(all('.bank button').length === 24, 'profile bank')
            const waves = new Set()
            for (const b of all('.bank button')) {
              b.click()
              check(picker.value === b.value, 'profile sync')
              check(q('.lab').style.getPropertyValue('--tone') === b.style.getPropertyValue('--tone'), 'profile color theme')
              waves.add(q('#trace').getAttribute('d'))
            }
            check(waves.size === 24, 'distinct profiles')
            q('#keyboard [data-code="Space"]').click()
            check(q('#sample').textContent.includes('스페이스바'), 'keyboard')
            const key = q('#keyboard [data-code="KeyK"]')
            key.focus()
            key.dispatchEvent(new KeyboardEvent('keydown', { code: 'ArrowRight', bubbles: true }))
            check(document.activeElement.dataset.code === 'KeyL', 'keyboard navigation')
            key.dispatchEvent(new KeyboardEvent('keydown', { code: 'KeyQ', bubbles: true }))
            check(q('.instrument').dataset.phase === 'down' && q('[data-code="KeyQ"]').getAttribute('aria-pressed') === 'true',
              'physical key and phase')
            const path = id => q(id).getAttribute('d')
            const restore = hash => {
              history.replaceState(null, '', hash)
              dispatchEvent(new Event('hashchange'))
            }
            restore('#switch=0&attack=34&space=82&release=0&key=Space&base=2&baseAttack=71&baseSpace=120&baseRelease=210')
            check(q('#pinned').textContent.includes('청축') && q('#sample').textContent.includes('적축') &&
              q('#sample').textContent.includes('스페이스바'), 'comparison labels')
            check(path('#return-trace').split(' L').every(point => point.endsWith(',50.00')) &&
              path('#return-reference') !== path('#return-trace'), 'independent release')
            const spaceWave = path('#reference')
            key.click()
            check(path('#reference') === pinned && spaceWave !== pinned, 'same key on both sides')
            choose(3)
            check(path('#reference') === pinned && q('#sample').textContent.includes('K'), 'keep key on profile change')
            q('[data-code="Space"]').click()
            choose(0)
            check(path('#reference') === spaceWave && location.hash.includes('baseRelease=210'), 'restore space comparison')
            let copied
            Object.defineProperty(navigator, 'clipboard', { configurable: true, value: { writeText: url => { copied = url } } })
            q('#copy').click()
            check(copied === location.href, 'copy comparison')
            restore('#base=99&key=Enter&release=301')
            check(q('#reference').hasAttribute('hidden') && q('#sample').textContent.includes('K') &&
              q('#release').value === '100', 'invalid comparison')
            restore(new URL(copied).hash)
            check(path('#reference') === spaceWave && attack.value === '34' && q('#space').value === '82' &&
              q('#release').value === '0', 'shared comparison round trip')
            q('.picker').open = true
            q('[data-filter="click"]').click()
            check(all('.bank button').filter(b => b.offsetWidth).length === 5, 'feel filter')
            q('#quiz').open = true
            for (const field of all('#quiz fieldset')) field.querySelector('input').click()
            check(!q('#apply').disabled && picker.value === '0', 'suggest before applying')
            q('#apply').click()
            check(attack.value === '30' && q('#space').value === '80' && q('#release').value === '0' &&
              path('#reference') === spaceWave, 'apply suggestion and preserve reference')
            q('#quiz').open = true
            for (const field of all('#quiz fieldset')) field.querySelector('label:last-child input').click()
            check(document.documentElement.scrollWidth <= innerWidth, 'expanded lab overflow')
            q('#apply').click()
            check(picker.value === '2' && attack.value === '75' && q('#space').value === '125' &&
              q('#release').value === '170' && path('#reference') === spaceWave, 'different settings on same switch')
            restore('#base=2&baseAttack=-1&baseRelease=999&baseSpace=151&switch=2&key=KeyQ')
            check(path('#reference') === path('#trace') && path('#return-reference') === path('#return-trace') &&
              q('#sample').textContent.includes('Q'), 'invalid reference settings')
            q('#space').value = '0'
            q('#space').dispatchEvent(new Event('input'))
            check(q('#sample').textContent.includes('스페이스바') && q('#pinned').textContent.includes('스페이스바') &&
              path('#trace') !== path('#reference'), 'space adjustment previews both')
            Object.defineProperty(navigator, 'clipboard', { value: undefined })
            q('#copy').click()
            check(!q('#manual-link').hidden && q('#manual-link').value === location.href, 'clipboard fallback')
            let shared
            Object.defineProperty(navigator, 'share', { configurable: true, value: data => { shared = data; return Promise.resolve() } })
            q('#share').click()
            check(shared?.url === location.href && shared.title.includes('내 KlickyHaptics'), 'custom feel share')
          } else if (q('#compare')) {
            const curves = new Set()
            for (const b of all('.modes button')) {
              b.click()
              curves.add(q('.scope path').getAttribute('d'))
            }
            check(curves.size === 8, 'Pro')
            q('#compare').click()
            check(q('#compare').getAttribute('aria-pressed') === 'true', 'comparison')
            check(new Set(all('.signals path').map(p => p.getAttribute('d'))).size === 2, 'down and up')
            const marks = all('.signals .onset')
            check(marks.length === 3 && marks.every((mark, i) => {
              const graph = mark.closest('.plot').getBoundingClientRect()
              return Math.abs(mark.getBoundingClientRect().left - graph.left - graph.width * [0, 2.75, 0][i] / 9) < 1
            }), 'signal timing')
            check(all('.modes path').length === 8 && all('.modes path').every(p =>
              p.getBoundingClientRect().width > 0 && curves.has(p.getAttribute('d'))), 'Pro previews')
            check(q('.trial-cta').disabled && q('.trial-cta').textContent.includes('준비 중'), 'Pro trial pending')
            check(q('.modes').offsetHeight <= innerHeight, 'Pro overview height')
            q('#compare').click()
            check(q('.modes button:last-child').getAttribute('aria-pressed') === 'true', 'restore Pro')
            const steps = all('.flow button')
            check(steps.length === 4, 'signal flow')
            const details = new Set()
            for (const step of steps) {
              step.click()
              details.add(q('#flow-detail').textContent)
              check(step.getAttribute('aria-pressed') === 'true', 'flow selection')
            }
            check(details.size === 4, 'flow details')
            q('#replay')?.click()
            const still = matchMedia('(prefers-reduced-motion: reduce)').matches
            check(q(still ? '.outputs.still' : '.outputs.playing') && !q('audio'), 'visual comparison')
            check(all('.outputs g').every(g => (getComputedStyle(g).animationName === 'none') === still), 'motion preference')
            const controls = all('.sensitivity input')
            check(controls.length === 5, 'sensitivity groups')
            check(all('.key-map span').every(key =>
              getComputedStyle(key.querySelector('small')).color === getComputedStyle(key).color), 'key level color')
            for (const control of controls) {
              const keys = all('.key-map [data-group="' + control.id + '"]')
              const before = keys.map(key => getComputedStyle(key).backgroundColor)
              control.value = control.value === '1' ? '5' : '1'
              control.dispatchEvent(new Event('input'))
              check(keys.length && keys.every((key, i) => key.textContent.endsWith(control.value) &&
                getComputedStyle(key).backgroundColor !== before[i]), 'key sensitivity')
            }
          } else {
            check(all('.install-steps article').length === 4 &&
              q('.trust-card').textContent.includes('SHA-256') &&
              q('.trust-card').textContent.includes('실행하지 마세요') &&
              q('.system-settings-card').textContent.includes('그래도 열기'), 'visual install trust')
            q('#show-guide').focus()
            q('#show-guide').click()
            check(q('#install-guide').open && q('#install-guide .guide-transfer'), 'guide')
            check(q('.page-hero .guide-transfer'), 'install preview')
            check(['v1.2.0', 'v1.3.0', 'v1.4.0', 'GitHub Latest', '직접'].every(
              term => q('.page-hero').textContent.includes(term)), 'manual update guidance')
            const guide = q('#install-guide')
            for (const first of [q('.install details'), q('#install-guide li')]) {
              check(first.querySelector('a[href$="/releases/tag/v1.4.0"]') &&
                first.querySelector('a[href$="/SHA256SUMS"]') &&
                first.textContent.includes('shasum -a 256 KlickyHaptics-arm64.dmg') &&
                first.textContent.includes('설치를 중단'), 'verify before opening')
            }
            check(guide.scrollWidth <= guide.clientWidth, 'guide overflow')
            guide.close()
            check(document.activeElement === q('#show-guide'), 'restore guide focus')
            const download = q('a.download')
            check(download.href === q('.guide-foot a').href && download.href.endsWith('/v1.4.0/KlickyHaptics-arm64.dmg'), 'DMG')
            download.addEventListener('click', event => {
              check(!event.defaultPrevented, 'native download')
              event.preventDefault()
            })
            download.dispatchEvent(new MouseEvent('click', { cancelable: true, ctrlKey: true }))
            check(!guide.open, 'modified click')
            download.click()
            check(guide.open && document.activeElement === q('.guide-head button'), 'dialog focus')
            q('.guide-head button').click()
            check(!guide.open, 'close dialog')
            const copy = q('.share-install .copy-link')
            check(copy?.offsetWidth && !!download.offsetWidth === (innerWidth > 700), 'mobile sharing')
            if (copy) {
              const installUrl = new URL('install.html', location.href).href
              let shared
              Object.defineProperty(navigator, 'share', { value: ({ url }) => {
                shared = url
                throw new Error('blocked')
              } })
              const field = q('.share-install input')
              q('.share-install button').click()
              check(shared === installUrl && !field.hidden, 'share fallback')
              let copied
              Object.defineProperty(navigator, 'clipboard', { value: { writeText(url) {
                copied = url
                throw new Error('blocked')
              } } })
              copy.click()
              check(copied === installUrl && field.value === copied &&
                document.activeElement === field && field.selectionEnd === copied.length, 'manual copy')
            }
          }
          return errors.join(', ')
        })()
        """
      let errors = try await view.evaluateJavaScript(test) as? String ?? "no result"
      if !errors.isEmpty {
        print(page, width, errors)
        failed = true
      }
    }
  }
  print(failed ? "Failed" : "Passed 4 pages at 5 sizes")
  exit(failed ? 1 : 0)
}

Task { @MainActor in
  do { try await checkSite() }
  catch { print(error); exit(1) }
}
RunLoop.main.run()
