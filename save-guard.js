// Only a missing key is empty. Keep the original bytes for a second check
// before replacing a checkpoint, including while the confirmation is open.
export function inspectSave(raw) {
  if (raw === null) return { raw, data: null }
  try {
    const d = JSON.parse(raw)
    const j = d.j
    const island = i => Number.isInteger(i) && i >= 0 && i < 6
    if (d.version !== 2 || !island(d.home) || !island(d.stage) || d.stage > 3 ||
        !Number.isFinite(d.elapsed) || d.elapsed < 0 || !Number.isFinite(d.hour) ||
        !Array.isArray(j.foes) || j.foes.length !== 6 ||
        !j.foes.every(f => [f.x, f.z, f.hp].every(Number.isFinite)) ||
        !Array.isArray(j.felled) || !j.felled.every(Number.isInteger) ||
        !Array.isArray(j.regrow) || j.regrow.length !== 6 || !j.regrow.every(Number.isFinite) ||
        ![j.hp, j.cups, j.build, j.leaves, j.water, j.timber, j.kills].every(Number.isFinite) ||
        (d.party !== undefined && typeof d.party?.enabled !== 'boolean') ||
        (d.split !== undefined && typeof d.split !== 'boolean')) return
    return { raw, data: d }
  } catch {
    // Truncated JSON or missing nested records are protected as well.
  }
}
