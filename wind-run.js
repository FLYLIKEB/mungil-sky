// Distances are metres along the Soljae – Dew – Pine Wind ridge.
export const spacing = 14
export function gate(i) {
  const wind = [1,-1,-1,1,-1,1][i]
  return { wind, stone: [1,-1,1,-1,-1,1][i], at: (i+1)*spacing,
    safe: 1.96-i*.12, narrow: 1.15-i*.09 }
}
export function launch(ally, tool) {
  return { ally, tool, phase:'fly', i:0, x:0, s:0, aim:0, time:0, lift:0,
    dew:2, combo:0, rescue:true, free:false, burst:0, pulse:false, trace:[],
    message:'좌우로 길 선택 · 금빛 순간에 백합', until:1.6 }
}
function note(r,msg) {
  r.message=msg
  r.until=r.time+1.45
}
export function bloom(r) {
  if (r.phase!=='fly' || r.burst>0) return
  if (!r.free && !r.dew) return note(r,'이슬 부족 · 넓은 문으로')
  if (!r.free) r.dew--
  r.free=false
  r.burst=1.15
  r.pulse=gate(r.i).at-r.s<=2.5
  note(r,r.pulse?'꽃이 열렸다!':'바람을 눌렀다 · 박자가 일러요')
}
export function steer(r,side) {
  if (r.phase==='fly') r.aim=side
}
export function fly(r,dt) {
  if (r.phase!=='fly') return
  const g=gate(r.i)
  r.time+=dt
  r.burst=Math.max(0,r.burst-dt)
  const gust=g.wind*(r.ally===0 && g.wind<0?.32:r.ally===1 && g.wind>0?.32:1.06)
  const target=r.aim*2.18+(r.burst?0:gust)
  r.x+=(target-r.x)*(1-Math.exp(-4.9*dt))
  r.s=Math.min(g.at,r.s+dt*(r.shortcut && r.s<59?10:r.burst?6.4:4.65))
  // A brewed sail catches the rising current over the third arch.
  const high=r.tool && r.i===2 && r.aim===g.stone && r.burst>0
  const overCloud=r.shortcut && r.i===4 && r.s<59
  r.lift+=((overCloud?4.4:high?3.4:r.burst?.46:0)-r.lift)*(1-Math.exp(-8*dt))
  if (!r.trace.length || r.time-r.trace.at(-1)[0]>=.08) r.trace.push([r.time,r.x,r.s,r.lift])
  if (r.s<g.at) return
  const dx=r.x*g.stone
  const hard=dx>0, miss=Math.abs(dx-(hard?2.18:-2.18))-(hard?g.narrow:g.safe)
  const secret=high && r.lift>2.5 && miss<=0
  if (miss>0) {
    const why=(r.i+1)+'문 · '+(r.x<(hard?1:-1)*g.stone*2.18?'오른쪽':'왼쪽')+'으로 '+miss.toFixed(2)+'m 부족'
    if (!r.rescue) {
      r.phase='lost'
      r.message=why
      return
    }
    r.rescue=false
    r.combo=0
    r.free=true
    note(r,why+' · 반요의 꼬리로 한 번 구출')
  } else {
    const perfect=r.pulse && Math.abs(Math.abs(dx)-2.18)<.48
    r.combo=perfect?r.combo+1:0
    const gift=perfect && r.combo===2
    const gain=(hard?4:1)+(perfect?r.combo*(r.ally===2?2:1):0)+(gift?3:0)+(secret?4:0)
    r.dew+=gain
    r.free=perfect
    note(r,(secret?'구름샘 발견! ':gift?'산새가 꿀을 놓고 갔다! ':hard?'돌문 ':'능선 ')+(perfect?'완벽 ×'+r.combo+' · 다음 꽃 무료 ':'')+'+'+gain)
  }
  if (secret) {r.i++;r.shortcut=true}
  r.pulse=false
  if (++r.i===6) r.phase='land'
  else if (r.i===2 || r.i===4) r.phase='rest'
}
export function bank(r,record) {
  if (r.phase!=='land') return record
  r.phase='done'
  const best=r.i===6 && (!record.trace || r.time<record.time)
  return {tool:record.tool || r.dew>=3, high:Math.max(record.high,r.dew),
    time:best?r.time:record.time,trace:best?r.trace:record.trace}
}
