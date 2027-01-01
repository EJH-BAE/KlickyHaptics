'use strict'

document.querySelectorAll('.signals .plot').forEach((graph, index) => {
  const { tones } = sample(1, 50, 'KeyK', index === 1)
  const labels = index === 0 ? ['첫 타격', '바닥 타격'] : ['복귀']
  labels.forEach((label, i) => {
    const mark = document.createElement('b')
    mark.className = 'onset'
    mark.style.left = tones[i][1] / 9 * 100 + '%'
    mark.textContent = label
    graph.append(mark)
  })
})

for (const mode of document.querySelectorAll('.modes button')) {
  const preview = find('.scope .plot svg').cloneNode(true)
  plot(preview.querySelector('path'), JSON.parse(mode.dataset.tones))
  mode.append(preview)
}

const steps = document.querySelectorAll('.flow button')
const detail = find('#flow-detail')
const explanations = [
  detail.textContent,
  '무료 축 24개 중 고른 프로필에 따라 타격의 리듬과 울림이 달라집니다. 첫 타격의 선명도도 조절할 수 있어요.',
  '일반 키와 스페이스바, Return, Delete, Tab에 각각 설정한 감도를 적용합니다.',
  '내장 Force Touch 트랙패드가 누름과 뗌에 맞춰 진동합니다. 스피커를 꺼도 손끝으로 느낄 수 있어요.'
]
steps.forEach((step, index) => step.addEventListener('click', () => {
  steps.forEach(button => button.setAttribute('aria-pressed', step === button))
  detail.textContent = explanations[index]
}))

const groups = { Delete: 'delete', Tab: 'tab', Return: 'enter', 스페이스바: 'space' }
for (const row of [[...'1234567890', 'Delete'], ['Tab', ...'QWERTYUIOP'],
  [...'ASDFGHJKL', 'Return'], [...'ZXCVBNM'], ['스페이스바']]) {
  const strip = document.createElement('div')
  for (const name of row) {
    const key = document.createElement('span')
    key.dataset.group = groups[name] || 'letters'
    key.append(name, document.createElement('small'))
    strip.append(key)
  }
  find('.key-map').append(strip)
}

for (const control of document.querySelectorAll('.sensitivity input')) {
  const keys = document.querySelectorAll('.key-map [data-group="' + control.id + '"]')
  function update() {
    for (const key of keys) {
      key.dataset.level = control.value
      key.querySelector('small').textContent = control.value
    }
  }
  control.addEventListener('input', update)
  update()
}

const outputs = find('.outputs')
find('#replay').addEventListener('click', () => {
  outputs.classList.remove('playing')
  void outputs.offsetWidth
  outputs.classList.toggle('still', reduced.matches)
  outputs.classList.toggle('playing', !reduced.matches)
  find('#replay').textContent = '다시 비교하기'
})
