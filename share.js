'use strict'

for (const panel of document.querySelectorAll('.share-install')) {
  const url = new URL('install.html', location.href).href
  panel.innerHTML = `
    <button type="button">Mac으로 설치 링크 공유</button>
    <button type="button" class="copy-link">링크 복사</button>
    <span role="status"></span>
    <input type="text" aria-label="Mac용 설치 링크" readonly hidden>`
  const [share, copy] = panel.querySelectorAll('button')
  const status = panel.querySelector('[role=status]')
  const field = panel.querySelector('input')
  field.value = url
  if (typeof navigator.share !== 'function') {
    share.hidden = true
    copy.textContent = 'Mac용 설치 링크 복사'
  }

  let busy = false
  panel.addEventListener('click', async event => {
    const button = event.target
    if (busy || (button !== share && button !== copy)) return
    busy = true
    field.hidden = true
    status.textContent = ''
    try {
      if (button === share) {
        await navigator.share({ title: 'KlickyHaptics 설치 안내', url })
      } else {
        await navigator.clipboard.writeText(url)
        status.textContent = '설치 링크를 복사했어요.'
      }
    } catch (error) {
      if (button === share && error?.name === 'AbortError') return
      status.textContent = '아래 설치 링크를 직접 복사하세요.'
      field.hidden = false
      field.focus()
      field.select()
    } finally {
      busy = false
    }
  })
}
