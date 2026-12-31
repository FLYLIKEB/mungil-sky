// Keep the full label's layout box even when only the action is shown.
export function actionLabel(button, before, key, after = '') {
  const full = before + key + after
  if (!key) {
    button.textContent = full
    return
  }
  if (button.firstElementChild?.dataset.full === full) return
  const box = document.createElement('span')
  box.className = 'actionLabel'
  box.dataset.full = full
  const label = document.createElement('span')
  const hint = document.createElement('span')
  hint.textContent = key
  label.append(before, hint, after)
  box.append(label)
  button.replaceChildren(box)
}

// Per-frame visibility. Re-hiding a hidden element still restyles it.
export function setHidden(element, hidden) {
  if (element.hidden !== hidden) element.hidden = hidden
}

export function trackInput() {
  const touch = on => document.documentElement.classList.toggle('touchInput', on)
  touch(matchMedia('(pointer: coarse)').matches)
  window.addEventListener('pointerdown', e => touch(e.pointerType === 'touch'), true)
  window.addEventListener('keydown', () => touch(false), true)
}
