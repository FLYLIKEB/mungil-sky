class_name WebLayer
extends Node
## Draws Hud with the original's own DOM over the Godot web canvas: the styles
## and body snapshots in res://ui/web/ (tools/ref/dom.cjs), so fonts and layout
## are exactly the browser's. Draws only: buttons and the stick report back to
## Hud.press / Hud.move_stick.

const GLUE := """
window.mgUi = (() => {
  const style = document.createElement('style'), root = document.createElement('div')
  root.id = 'mgUi'
  document.head.append(style)
  document.body.append(root)
  // action-label.js trackInput
  const touch = (on) => document.documentElement.classList.toggle('touchInput', on)
  touch(matchMedia('(pointer: coarse)').matches)
  addEventListener('pointerdown', (e) => touch(e.pointerType === 'touch'), true)
  addEventListener('keydown', () => touch(false), true)
  let send = null, stickId = null
  // night-ui 18: a keycap in each button's corner, button id -> key from GameInput.BUTTONS (a lily
  // petal goes by its data-pick). styles.css shows them only without touchInput.
  let caps = {}
  const cap = (b) => {
    const v = caps[b.id] ?? caps[b.dataset.pick]
    let k = b.querySelector(':scope>.mgCap')
    if (!v) return k?.remove()
    if (!k) { k = document.createElement('i'); k.className = 'mgCap'; k.setAttribute('aria-hidden', 'true'); b.append(k) }
    if (k.textContent !== v) { k.textContent = v; k.classList.toggle('bar', v === '␣') }
  }
  const capIn = (el) => { if (el.matches('button')) cap(el); for (const b of el.querySelectorAll('button')) cap(b) }
  const canvas = () => document.getElementById('canvas')
  root.addEventListener('click', (e) => {
    const b = e.target.closest('button')
    if (b && b.id && send) send('press', b.id)
    canvas()?.focus()
  })
  const stickAt = (e) => {
    const s = document.getElementById('stick'), b = s.getBoundingClientRect()
    send && send('stick', e.clientX - b.left - b.width / 2, e.clientY - b.top - b.height / 2, 1)
  }
  // press-and-hold buttons (prologue ◀ ▶): data-hold
  root.addEventListener('pointerdown', (e) => {
    const b = e.target.closest('button[data-hold]')
    if (!b || b.disabled || !send) return
    b.setPointerCapture(e.pointerId)
    send('hold', b.id, 1)
    b.addEventListener('lostpointercapture', () => send('hold', b.id, 0), { once: true })
  })
  root.addEventListener('pointerdown', (e) => {
    const s = e.target.closest('#stick')
    if (!s) return
    s.setPointerCapture(e.pointerId)
    stickId = e.pointerId
    stickAt(e)
  })
  root.addEventListener('pointermove', (e) => { if (e.pointerId === stickId) stickAt(e) })
  const release = (e) => { if (e.pointerId === stickId) { stickId = null; send && send('stick', 0, 0, 0) } }
  root.addEventListener('pointerup', release)
  root.addEventListener('pointercancel', release)
  root.addEventListener('lostpointercapture', release)
  return {
    css(text) { style.textContent = text },
    mount(html) { root.innerHTML = html; capIn(root) },
    caps(json) { caps = JSON.parse(json); capIn(root) },
    listen(f) { send = (...a) => f(...a) },
    put(id, prop, value) {
      const el = document.getElementById(id)
      if (!el) return
      if (prop === 'text') { el.textContent = value; capIn(el) }
      else if (prop === 'html') { el.innerHTML = value; capIn(el) }
      else if (prop === 'hidden') el.hidden = !!value
      else if (prop === 'modal') { if (value && !el.open) el.showModal(); else if (!value && el.open) el.close() }
      else if (prop.startsWith('class:')) el.classList.toggle(prop.slice(6), !!value)
      else if (prop.startsWith('attr:')) value === null ? el.removeAttribute(prop.slice(5)) : el.setAttribute(prop.slice(5), value)
      else if (prop.startsWith('style:')) el.style.setProperty(prop.slice(6), value)
    },
  }
})()
"""

var _ui: JavaScriptObject
var _cb: JavaScriptObject


func _ready() -> void:
	JavaScriptBridge.eval(GLUE, true)
	_ui = JavaScriptBridge.get_interface("mgUi")
	_ui.css(FileAccess.get_file_as_string("res://ui/web/styles.css") + FileAccess.get_file_as_string("res://ui/web/lily.css") + FileAccess.get_file_as_string("res://ui/web/garden_making.css") + FileAccess.get_file_as_string("res://ui/web/combat_turn.css") + FileAccess.get_file_as_string("res://ui/web/guest_tea.css"))
	_cb = JavaScriptBridge.create_callback(_from_js)
	_ui.listen(_cb)
	var hud := get_parent()
	hud.screen.connect(_on_screen)
	hud.changed.connect(_on_changed)


func _on_screen(name: String) -> void:
	_ui.caps(JSON.stringify(GameInput.caps()))  # night-ui 18
	_ui.mount(FileAccess.get_file_as_string("res://ui/web/%s.html" % name) + (FileAccess.get_file_as_string("res://ui/web/garden_making.html") + FileAccess.get_file_as_string("res://ui/web/combat_turn.html") + FileAccess.get_file_as_string("res://ui/web/guest_tea.html") if name == "play" else ""))


func _on_changed(id: String, prop: String, value: Variant) -> void:
	_ui.put(id, prop, value)


## main.js: sound.unlock() on any pointerdown/touchend/keydown, then cue('select') after a button's own click.
func _from_js(args: Array) -> void:
	Audio.unlock()
	match str(args[0]):
		"press":
			Hud.press(str(args[1]))
			Audio.cue("select")
		"hold":
			Hud.hold(str(args[1]), float(args[2]) > 0.0)
		"stick":
			Hud.move_stick(Vector2(float(args[1]), float(args[2])), float(args[3]) > 0.0)
