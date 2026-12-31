import { springFlight } from './spring-flight.js'
import { actionLabel, setHidden } from './action-label.js'
import { kneelLegs } from './petting.js'
import * as T from 'three'
import { createDomestic } from './domestic.js'
import { createAnimal } from './enemy-skins.js'
import { islands, distance } from './flight.js'
import { height as elevation } from './terrain.js'
import { frameFox } from './fox-space.js'
import { places, peacefulSpecies } from './journey.js'

const { sin, cos, atan2, PI } = Math
const { smoothstep, lerp } = T.MathUtils
const turn = (a,b,w) => a + atan2(sin(b-a),cos(b-a))*w
// Greeting, response to touch, invitation to play, height of the back.
const habits = {
  고양이: ['천천히 눈을 깜빡여요','등을 손에 비벼요','손끝 톡톡',.42],
  강아지: ['손 냄새를 맡아요','꼬리를 흔들어요','앞발 내밀기',.51],
  산토끼: ['귀를 쫑긋 세워요','귀를 살포시 내려요','깡충 뛰기',.32],
  산새: ['고개를 갸웃해요','깃을 부풀려요','날갯짓',.29],
  붉은여우: ['코를 가까이 대요','눈을 가늘게 떠요','꼬리 흔들기',.53],
  늑대: ['고개를 낮춰요','갈기를 손에 기대요','놀이 인사',1.08],
  호랑이: ['천천히 눈을 감아요','볼을 비벼요','고개 따라 돌리기',1.13],
  표범: ['꼬리 끝을 말아요','턱을 들어요','손끝 쫓기',1],
  반달가슴곰: ['코를 들어 킁킁거려요','어깨를 기울여요','몸 흔들기',1.25],
  멧돼지: ['풀 냄새를 맡아요','짧은 꼬리를 흔들어요','코로 툭툭',.96],
  물고기: ['손가락 곁으로 헤엄쳐 와요','지느러미가 손을 스쳐요','손 따라 헤엄치기',0],
}

export function canBond(p,j) {
  const f = j.foes[p.ground]
  return !p.auto && !j.phase && !j.slash && !j.hurt && !j.dodge && !j.harvest &&
    !f?.active && !f?.wind && !f?.swing && !f?.hit && !f?.broken && !f?.block &&
    Math.hypot(p.vx,p.vz) < .65 && (p.ground >= 0 || !!(p.swim && p.y < -15.45))
}

export function createBond(scene, space, announce, save) {
  const $ = id => document.getElementById(id)
  const small = scene.userData.wildAnimals.slice(1)
  for (const a of small) a.name = a.fox ? '붉은여우' : a.bird ? '산새' : '산토끼'
  const pets = scene.userData.domestics = ['고양이','강아지'].map((name,i) => {
    const a = createDomestic(i === 1)
    const home = new T.Vector3(i ? .3 : 4.6, islands[0].y, i ? 5 : -.35)
    a.root.position.copy(home)
    a.root.rotation.y = i ? PI : -PI/2
    scene.add(a.root)
    return {...a, name, island:0, home}
  })
  const fish = {name:'물고기',root:scene.userData.visitor,island:-1}
  const group = new T.Group()
  scene.add(group)
  // This render rig has no combat state, hitbox, loot, or turn in journey.tick.
  const render = createAnimal(group)
  const resident = {name:'',island:-1,root:new T.Object3D()}
  const goal = new T.Vector3(), down = new T.Vector3(0,-1,0), aim = new T.Quaternion()
  let target, session, pose, arm, cuff, start, yaw, useG = false, kind = '', age = 0, elapsed = 0, trust = 0
  function resetReach() {
    if (arm) arm.scale.set(1,1,1)
    if (cuff) cuff.scale.set(1,1,1)
    cuff = null
  }
  // On the near side of the wing display, walk around the player, never
  // through the bird. Keep the same point until this invitation ends.
  let birdSeat = null
  function besideWings(p) {
    const friend = scene.userData.wildAnimals[0]
    if (p.ground !== 0 || friend.island !== p.ground) return null
    const from = friend.root.position
    const side = atan2(from.x-p.x,from.z-p.z)-pose.heading
    if (sin(side) > -.78) return null
    const angle = pose.heading + PI + .22
    const seat = {x:p.x+1.7*sin(angle),z:p.z+1.7*cos(angle)}
    const tail = {x:p.x+2.6*sin(angle),z:p.z+2.6*cos(angle)}
    const dx = seat.x-from.x, dz = seat.z-from.z
    const k = T.MathUtils.clamp(((p.x-from.x)*dx+(p.z-from.z)*dz)/(dx*dx+dz*dz),0,1)
    if (Math.hypot(from.x+dx*k-p.x,from.z+dz*k-p.z)<.95 ||
        !space.safe(p.ground,seat) || !space.clear(p.ground,from,seat) ||
        !space.clear(p.ground,tail,p)) return null
    return seat
  }
  let farewell, flight
  function stop(finished=false) {
    farewell = finished && target?.bird && target.island===0 && kind==='play' && trust===2 && age>=.83 ? target : null
    flight = null
    birdSeat = null
    resetReach()
    if (watching) watching.head.position.y = restHeight
    watching = null
    if (target && kind) {
      target.alarm = 0
      target.cooldown = 1.8
      if (target.bird) target.body.scale.setScalar(1)
    }
    fish.root.visible = false
    target = arm = null
    kind = ''
    trust = age = elapsed = 0
    document.body.classList.remove('bonding')
  }
  function act(p,j,play=false) {
    if (!target || session !== j || !canBond(p,j) || (kind && age < .8) || (play && trust < 2)) return
    if (target === resident && peacefulSpecies(p.ground,j.foes[p.ground]) !== target.name) return
    const next = play ? 'play' : !kind && !trust ? 'greet' : 'stroke'
    const pos = target.root.position
    const nextPose = target === fish ? {heading:yaw} : space.pose(p,pos,next)
    if (!nextPose) return
    // A touch swimmer need not hit a second button during a one-second dive.
    if (target === fish) p.dive = .58
    flight = null
    start = pos.clone()
    if (target !== fish) yaw = target.root.rotation.y
    pose = nextPose
    kind = next
    birdSeat = play && target.bird && j.pet?.tamed ? besideWings(p) : null
    age = 0
    trust = Math.min(2,trust+1)
    const name = target.name
    j.animalTrust ??= {}
    j.animalTrust[name] = trust
    announce(name+' · '+habits[name][play ? 2 : kind === 'greet' ? 0 : 1]+'  '+trust+'/2')
    save()
  }
  function idlePet(a,p,t,dt) {
    const pos = a.root.position, dog = a === pets[1]
    const gap = distance(p,pos)
    const curious = p.ground === 0 && distance(p,a.home) < 3.6 && Math.hypot(p.vx,p.vz)<.65
    const dest = curious ? p : a.home
    const via = space.waypoint(0,pos,dest)
    let speed = 0
    if (via && distance(pos,dest) > (curious ? (dog ? 1.12 : 1.65) : .07)) {
      const dir = atan2(via.x-pos.x,via.z-pos.z)
      a.root.rotation.y = turn(a.root.rotation.y,dir,Math.min(1,dt*6))
      speed = Math.min(dog ? 1.48 : .84, distance(pos,via)*3)*Math.max(0,cos(dir-a.root.rotation.y))
      const next = goal.copy(pos)
      next.x += sin(a.root.rotation.y)*speed*dt
      next.z += cos(a.root.rotation.y)*speed*dt
      if (space.safe(0,next) && space.clear(0,pos,next)) pos.copy(next)
    } else if (gap < 4) a.root.rotation.y = turn(a.root.rotation.y,atan2(p.x-pos.x,p.z-pos.z),Math.min(1,dt*4))
    a.animate(t,speed,'',0)
  }
  function update(t,dt,p,j,hero,camera,allowed,foxNear) {
    resetReach()
    const i = p.ground, name = peacefulSpecies(i,j.foes[i])
    if (session !== j) {
      stop()
      session = j
      for (const a of pets) a.root.position.copy(a.home)
    }
    if (kind && (!allowed || !canBond(p,j) || target.island !== i || age > 6 ||
        (target === resident && name !== target.name) ||
        (target !== fish && (!space.safe(i,pose.base) || !space.clear(i,p,pose.base))))) stop(age>6 && allowed && canBond(p,j))
    if (farewell && allowed && canBond(p,j)) flight = springFlight(farewell,p,j,space)
    farewell = null
    if (flight && (!allowed || !flight(t,dt))) flight = null
    group.visible = !!name
    if (!name) resident.island = -1
    if (name) {
      const den = places[i].den
      const home = space.safe(i,den) ? den : {...den,...space.clearing(i,den)}
      const pos = resident.root.position
      if (resident.island !== i) pos.copy(home)
      else if (!kind || target !== resident) {
        const next = space.waypoint(i,pos,home)
        if (next) {
          const w = Math.min(1,dt/Math.max(.01,distance(next,pos)))
          pos.x = lerp(pos.x,next.x,w)
          pos.z = lerp(pos.z,next.z,w)
        }
      }
      resident.name = name
      resident.island = i
    }
    for (const a of pets) {
      a.root.visible = distance(p,a.home)<48
      if (a.root.visible && (!kind || a !== target)) idlePet(a,p,t,dt)
    }
    if (!kind) {
      target = null
      if (allowed && canBond(p,j)) {
        if (p.swim) {
          target = fish
          yaw = camera ? atan2(camera.position.x-p.x,camera.position.z-p.z)-1.1 : hero.root.rotation.y
        } else {
          let best = 4.1
          for (const a of [...pets,...small,...(name ? [resident] : [])]) {
            if (a.island !== i || a.alarm > 0) continue
            const gap = distance(p,a.root.position)
            if (gap >= best || (a.animate && gap > 2.6) || !space.pose(p,a.root.position,'back')) continue
            target = a
            best = gap
          }
          if (!target) target = scene.userData.brook?.(p)
          if (target?.brook && !space.pose(p,target.root.position,'back')) target = null
        }
      }
      trust = j.animalTrust?.[target?.name] || 0
    }
    if (!kind) useG = pets.includes(target) && !foxNear
    const domestic = useG
    const prompt = domestic ? $('pet') : $('bond')
    setHidden($('bond'), !target || domestic)
    setHidden($('bondExit'), !kind)
    setHidden($('bondPlay'), !target || trust < 2)
    document.body.classList.toggle('bonding',!!kind)
    if (target) {
      if (kind && !domestic) $('pet').hidden = true
      prompt.hidden = false
      actionLabel(prompt, '', domestic ? 'G ' : '', target.name + ' · ' +
        (target === fish && !kind && p.y >= -16.6 ? '잠수해 만나기' :
         !trust ? '손 내밀기' : target.name === '물고기' ? '살짝 만지기' : '쓰다듬기'))
      if ($('bondPlay').textContent !== habits[target.name][2]) $('bondPlay').textContent = habits[target.name][2]
    }
    if (name) {
      render(t,p,j,{...resident.root.position,hp:1,type:name},places[i].den.y)
      resident.root = group.children[0]
    }
    birdGlance(p,dt)
    if (!kind) return
    age += dt
    elapsed += dt
    const a = target, pos = a.root.position, wet = a === fish, big = a === resident
    const hare = a.name === '산토끼'
    const playing = kind === 'play', w = smoothstep(age,0,.83)
    const reach = smoothstep(elapsed,0,.7), beat = sin(t*5), lift = Math.max(0,beat)
    const {pivot,torso,limbs,head} = hero.teaRig
    hero.root.rotation.y = turn(hero.root.rotation.y,pose.heading,reach)
    const height = habits[a.name][3]
    if (!wet) {
      const crouch = reach * (big ? .09 : 1)
      pivot.position.y -= .37*crouch
      torso.rotation.x += .51*crouch
      head.rotation.x += .22*reach
      for (const limb of limbs) kneelLegs(limb,crouch)
      pos.set(lerp(start.x,pose.base.x,w),p.y,lerp(start.z,pose.base.z,w))
      pos.y = elevation(islands[i],pos.x,pos.z)
      a.root.rotation.y = turn(yaw,pose.facing,w)
      if (a.animate) a.animate(t,Math.sin(PI*w)*1.4,kind,w)
      else if (big) {
        const face = a.root.getObjectByName('head')
        const trunk = a.root.getObjectByName('trunk')
        const tail = a.root.getObjectByName('tail0')
        const move = playing ? w*beat : 0
        face.rotation.z += .18*w
        face.getObjectByName('eyes').scale.y *= 1-(playing ? .08 : .74)*w
        if (name === '늑대') trunk.rotation.x += .22*lift*Number(playing)
        if (name === '호랑이') face.rotation.y += .43*move+.18*w
        if (name === '반달가슴곰') trunk.rotation.z += .14*move-.06*w
        if (name === '표범') face.rotation.x -= .19*w+.26*move
        if (name === '멧돼지') face.rotation.x += .23*w+.31*move
        if (tail) tail.rotation.y += .36*w*sin(t*(playing ? 11 : 5))
      } else if (!a.brook) {
        a.alarm = 0
        a.cooldown = 2
        a.body.position.y = playing ? lift*(a.bird ? .46 : .21)*w : 0
        a.head.rotation.set(-.12,.13*beat,.17*w)
        if (a.bird) {
          a.body.position.y += a.lift*(1-w)
          a.body.scale.setScalar(1+(playing ? 0 : .06*w))
          a.wings.forEach((wing,n)=>wing.rotation.z=(n?1:-1)*(playing ? 1+sin(t*20) : .07))
        } else if (a.fox) a.tail.rotation.y = .7*sin(t*9)
        else a.ears.forEach(ear=>ear.rotation.x = kind==='greet' ? 0 : (-.72+.17*beat)*w)
      }
      // Leave room for the larger residents while retaining the shared visibility test.
      if (camera && !a.brook) frameFox(camera,space,p,pos,kind,playing ? -.37 : hare ? -.46 : .68,reach*(big ? .63 : 1))
    }
    arm = limbs[1].arm
    if (wet) {
      // Extend the palm past the swimmer's head and let the visitor track the fingertips.
      const side = .38+(playing ? .3 : .06)*beat
      goal.set(side,.67+.09*cos(t*5),1.04).applyAxisAngle(T.Object3D.DEFAULT_UP,pose.heading).add(hero.root.position)
      torso.worldToLocal(goal).sub(arm.position)
      arm.quaternion.setFromUnitVectors(down,goal.normalize())
      arm.localToWorld(goal.set(0,-.46,0))
      a.root.visible = true
      a.root.scale.setScalar(.57)
      a.root.rotation.y = pose.heading-PI/2+.35*beat
      pos.copy(goal)
      pos.y -= .14+(playing ? .08*lift : 0)
      pos.x += sin(pose.heading)*(1-reach)*2
      pos.z += cos(pose.heading)*(1-reach)*2
    } else {
      goal.copy(pos)
      if (playing) goal.lerp(hero.root.position,big ? .2 : .43)
      goal.y += height+.02+(playing ? .13*lift : 0)
      goal.x += sin(pose.facing)*(.14+.11*beat)
      goal.z += cos(pose.facing)*(.14+.11*beat)
      if (hare && !playing) {
        // Follow the outer edge as the ear folds. Gather the cloth independently
        // so that the palm keeps its full size and remains visible at the cuff.
        const stroke = kind === 'stroke' ? w : 0
        const h = .085 + .026*beat*stroke
        a.ears[1].localToWorld(goal.set(.137 - .036*stroke,h,-.014))
        cuff = limbs[1].sleeve
        cuff.scale.set(1-.44*reach,1-.045*reach,1-.48*reach)
      }
      torso.worldToLocal(goal).sub(arm.position)
      arm.scale.y = lerp(1,T.MathUtils.clamp(goal.length()/(hare && !playing ? .476 : .47),hare ? .52 : .75,1.48),reach)
      arm.quaternion.slerp(aim.setFromUnitVectors(down,goal.normalize()),reach)
    }
  }
  // Wildlife restores the feeding pose each frame. Only glance up once per
  // opportunity, after the action bar has chosen between the bird and other uses.
  let watching, restHeight, glance = 0, gaze = 0
  function birdGlance(p,dt) {
    const bird = !kind && target?.bird && target.lift < .08 && target.cooldown <= 0 &&
      $('bond').dataset.slot === 'action' && !(/** @type {HTMLDialogElement} */ ($('petals'))).open ? target : null
    if (watching !== bird) {
      if (watching) watching.head.position.y = restHeight
      watching = bird
      if (bird) restHeight = bird.head.position.y
      glance = 0
      gaze = 0
    }
    if (!bird || glance >= 1.25) return
    glance += dt
    const w = smoothstep(glance,0,.22)*(1-smoothstep(glance,.85,1.25))
    const {position,rotation} = bird.root
    const toward = atan2(p.x-position.x,p.z-position.z)
    const yaw = turn(rotation.y,toward,1)-rotation.y
    gaze += T.MathUtils.clamp(T.MathUtils.clamp(yaw,-1.45,1.45)-gaze,-dt*7,dt*7)
    const head = bird.head.rotation
    bird.head.position.y = restHeight + .043*w
    head.set(lerp(head.x,-.45,w),lerp(head.y,gaze,w),.44*w,'YXZ').reorder('XYZ')
  }
  return {update,act,stop,birdSeat:()=>birdSeat,domestic:()=>useG && !!target,diving:()=>target===fish && !!kind,
    state:()=>({name:target?.name || '',kind,trust,age})}
}
