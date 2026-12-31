# 문길 → Godot 이식 지도 (PORT.md)

기준 원본: 공용 본 게임 `Mungil-Tea.html` **a10e3dec** (2027-01-01, 781571d9 그래픽 통합 + 실시간 대사 낭독).
보관본: `/Users/jwp/Developer-Previews/mungil-godot/reference/` (`Mungil-Tea-a10e3dec.html`, `src-a10e3dec/`, 이전 기준 `80c2c6f7`·`781571d9`).
원본 폴더 `/Users/jwp/Developer/mungil-sky`는 읽기 전용이다. 원본이 바뀌면 총괄이 새 sha를 알려 주고, 보관본을 새로 뜬 뒤 이 문서 맨 위 sha와 `core/look.gd`의 `BASELINE`을 함께 고친다.

Godot 4.8.stable.official.6b1d9928d. GDScript는 타입을 모두 적고(경고를 오류로 둠), 장면·리소스는 텍스트(`.tscn`/`.tres`)로 둔다.

---

## 0. 완료 기준 (모든 묶음 공통, 가장 중요)

1. **보이는 화면이 원본과 같다.** 외곽선(먹갈색 윤곽선), 색, 조명, 그림자, 안개, 물, 풀, 하늘, 화면 효과, UI 글꼴·배치까지 포함한다. Godot 기본 모습으로 대체하지 않고 원본 셰이더·수치·색을 옮긴다.
2. 확인은 **원본 대 Godot 나란히 캡처**로 한다. 같은 저장 상태, 위치, 시각(hour), 카메라(yaw·pitch·zoom), 화면 크기(1280x800, 390x844)에서 찍고 `sh tools/check.sh compare`로 차이 수치(평균 색차, 차이 큰 화소 비율)와 차이 그림을 남긴다.
3. 동작(조작·카메라·물리·이야기 진행·저장)은 원본 수치를 그대로 쓰고, 원본 JS 함수 값과 Godot 값을 표본 입력으로 대조하는 **골든 검사**를 둔다(§6).
4. 똑같이 못 하는 것은 숨기지 않고 §8 목록에 적는다.

---

## 1. 결정 기록 (그대로 지킨다)

출처: Orca 항목 1~53(`orca bot item show <n>`), 총괄 메모 `/Users/jwp/.orca/bots/bot/MEMORY.md`·`memory/`, 총괄 대화 기록, 원본 문서. 기록과 원본 코드가 다르면 원본 a10e3dec의 실제 화면·동작이 기준이다.

**정체성·세계관**
- 게임 이름은 **문길**이다(이전 "백합의 하늘"은 쓰지 않음). 무차우는 이야기 속 인물이자 원작 이름으로 남는다(#46).
- 구미호는 문길뿐이고 여우 꼬리 한 가닥을 그대로 둔다. NPC는 모두 사람이고 수인은 없다. 동물은 말하지 않는 그냥 동물이다.
- 문길을 포함한 모든 인물·동물은 **지금 게임 모습 그대로** 둔다. 새 모델이나 얼굴·재질 변경은 하지 않는다(#47 취소, 소유자: "괜히 새로 만드는 게 더 이상해").
- 분위기: 동양적이되 사무라이와 센리큐 느낌, 와비사비. 과도한 벚꽃색은 쓰지 않는다.

**화면**
- 보통 굵기의 먹갈색 외곽선과 따뜻한 음영(#25, `contour.js`).
- 표면 질감·노멀·거칠기·접촉 그림자(#26, `surfaces.js`), 시간대별 하늘빛·부드러운 그림자·물 반사·투과광(#27, `sky-light.js`·`sea-mirror.js`), 숲 빛줄기·계절 입자·비행 속도감·색 보정(#28, `sunlight.js`·`atmosphere.js`).
- 풍경·밤 조명 손질(#41)이 781571d9로 본 게임에 들어갔다. 풍경 색·조명 수치는 `core/look.gd` 한 곳에 모아 원본이 바뀌면 갈아 끼운다.

**UI·조작** (#24, #39, 스킬 `game-ui-hud`)
- 평소 화면에 글자를 거의 두지 않는다. 가까이 갔을 때만 뜨는 맥락 행동 버튼, 아이콘 위주 메뉴, 작은 목표 표식.
- 4초 동안 입력이 없으면 조작부를 흐리게 하고, 안내는 6초 뒤 사라진다. 터치 기기에서는 키 안내를 숨기고 키보드를 쓰면 다시 보인다.
- 대화창은 한 줄과 아이콘 버튼으로 된다. 세로 화면에서도 버튼과 문길이 늑대의 머리·어깨를 가리지 않는다(#34).

**이야기·대사·소리**
- 서막(#21): 측면으로 웅크린 채 깨어나고, 1.8초 기상, 양손 찻잔, 체력 2→4→6. 다섯 비트(`prologue.js beats`) 문구는 그대로 쓴다.
- 대사는 제작 중 계속 바뀌므로 **미리 녹음하지 않고 실시간으로 읽는다**(#50, a10e3dec `live-voice.js`). 녹음 파일이 있는 줄(기존 voices.json 74개)은 녹음을 먼저 쓴다.
- 표정: 11명 74대사와 서막 7개 표정이 문장에 맞춰 바뀌고 듣는 사람이 반응한다(#30).
- 음악: Gemini로 만든 원곡 `Morning Tea and Iron`(#6).

**동물·전투 세부(원본 수치 그대로)**
- 늑대는 공격 0.58초 전에 앞어깨를 14.2cm 낮추고 시선을 든다(#33).
- 선택된 산새만 고개를 들고 갸웃한다(#35). 날갯짓 놀이 때만 여우가 옆으로 비킨다(#36). 친해진 산새는 샘 쪽으로 날아가 돌아본다(#37).
- 솔재 찻집 단서: 왼쪽 오르막의 남색 두 잎 천(#32).
- 동행 여우가 문길 다리를 통과하는 문제(#38)는 원본에서도 진행 중이다. 원본에서 고쳐지면 그 동작을 옮긴다.

**저장·운영**
- 저장 키 `mungil.tea.v2`, 버전 2. 예상과 다른 저장은 덮어쓰지 않는다(`save-guard.js`, `writable` 확인, #10).
- 50900 모바일 서버와 사용자 저장은 건드리지 않는다. 커밋·푸시·PR·외부 업로드·유료 도구·계정은 쓰지 않는다.
- 시험 휴대폰은 아이폰이다. 모바일 확인은 아이폰 Safari 기준이고 실기기 결과와 모사 결과를 나눠 적는다.

**나중에 이식 대상에 추가될 원본 작업 (자리만 잡음)**
- 물고기 상호작용(#52) → `systems/wildlife/fish/` 자리.
- 실시간 대사 낭독 AI 목소리 단계(#50 2단계) → `systems/sound/voice/` 자리.
- 코드 정리·성능 최적화(#44) → 원본 sha가 바뀌면 다시 비교.
- 안개산 장(#49)은 글 단계이고 게임에는 아직 없다.

---

## 2. 원본 시스템 목록 (a10e3dec, 테스트 제외 약 25,500줄)

| 영역 | 파일(줄) | 역할 |
|---|---|---|
| 진입·상태 | main.js(2038+), shell.html(UI·CSS) | 장면 구성, 모드(intro·prologue·play·talk·closet·end), 입력, 카메라, 저장, HUD 갱신 |
| 저장 | save-guard.js(22) | 저장 검사 규칙 |
| 서막 | prologue.js(314) | 폐허 장면(별도 Scene·카메라 43°), 다섯 비트, 이어하기 |
| 이야기 | story.js(137), narrative.js(286), chronicle.js(170), quests.js(111), witnesses.js(51) | 쪽, 장면 대사, 연대기, 의뢰 |
| 대사·소리 | sound.js(458), music.js(52), live-voice.js(101), voices.json, expression.js(136), expression-score.js(151) | 효과음·음악·녹음 대사·실시간 낭독·표정 |
| UI | action-label.js(25), tea-ui.js(164), lily.js(243), field-guide.js(238) | 행동 버튼, 차 화면, 백합 메뉴, 도감 |
| 이동·비행 | flight.js(408), wind.js(94), wind-course.js(244), wind-run.js(78), spring-flight.js(61), lab.js(526) | 걷기·점프·활공·잠수·수영·오르기, 상승기류, 이슬 비행 |
| 지형 | terrain.js(145), cliffs.js(116), beaches.js(62), land-measure.js(44) | 섬 높이 함수, 절벽, 모래톱 |
| 풍경 | world.js(865), scenery.js(584), homes.js(69), home-details.js(361), environment.js(481), grove.js(231), meadow.js(209), meadow-models.js(395), camp.js(625), room.js(75), trails.js(57) | 하늘·태양·숲·집·마을·풀·다실 |
| 화면 효과 | contour.js(65), surfaces.js(138), sky-light.js(103), sunlight.js(160), atmosphere.js(244), sea-mirror.js(83), effects.js(240), waterfall.js(154), underwater.js(356) | 외곽선, 질감, 하늘빛, 빛줄기, 색 보정, 반사, 물 |
| 인물 | character.js(1113), mungil-tail.js(83), companion.js(115), villagers.js(243), domestic.js(219), daimyo·father·merchant·oribe·potter·rikyu·snow-monk·tea-master·yeoni.js(각 300~500) | 문길·지우·NPC 조형과 자세 |
| 동물 | wildlife.js(360), fox-model.js(240), enemy-skins.js(361), forest-models.js(408), predator-models.js(284), fox-space.js(194), bond.js(325), petting.js(329), affection.js(67) | 동물 조형·교감·쓰다듬기 |
| 전투·여정 | combat-space.js(289), journey.js(508), teamwork.js(250) | 전투 공간, 적, 여정 상태 |
| 다도 | ceremony.js(175), teaware.js(596) | 다도 동작, 다구 |
| 자동·협동 | autoplay.js(335), coop.js(679) | 자동 여행(P), 두 사람 분할 화면 |

원본 검사: `npm test`(19개 파일), 브라우저 검사 `*-check.cjs` 약 50개. 각 묶음은 자기 영역의 검사를 Godot 쪽 검사로 옮긴다.

---

## 3. Godot 구조와 공용 규칙 (뼈대, 병렬 작업 충돌 방지)

```
godot/
  project.godot          이름 "문길", 시작 장면 game/boot.tscn
  PORT.md README.md
  core/                  자동 로드(공용, 바꿀 땐 PORT.md에 적는다)
    look.gd              Look: 기준 sha, 풍경 색·조명·안개·카메라 수치를 한 곳에
    game_input.gd        GameInput: 원본 키 배치 그대로의 입력 이름, 터치 가상 입력
    save_store.gd        SaveStore: mungil.tea.v2 형식·검사·이어받기
    probe.gd             Probe: 캡처·성능·골든 검사용 명령행 인자
  render/three/          three r187 호환 셰이더(§5)와 재질 변환
  baked/<영역>/          원본에서 구운 GLB와 인스턴스 표(손으로 고치지 않음, manifest.json에 원본 sha)
  game/                  boot(모드 전환), 공용 장면
  systems/<영역>/        묶음별 코드·장면(아래 §7의 파일 범위)
  ui/                    Control 장면, 글꼴, 아이콘
  tools/check.sh         검사 명령 하나
  tools/ref/             원본 HTML 조작·캡처·굽기(Node + Playwright, 원본 node_modules를 읽기만)
  tools/imgdiff.gd       나란히 비교 수치
```

규칙
- 한 묶음은 자기 `systems/<영역>/`과 `baked/<영역>/`만 고친다. `core/`·`render/three/`·`game/`을 바꿔야 하면 PORT.md "공용 변경" 절에 적고 해당 담당과 맞춘다.
- 원본 수치·색은 원본 파일과 줄을 주석으로 단다(`# world.js:72`).
- 단위: 미터, +Z 앞, Y 위. 원본 three 좌표를 그대로 쓴다(변환 없음). 시간은 초.
- 물리 틱 60Hz(원본이 보통 60fps에서 dt=1/60로 돈다), 화면 보간 켬.
- 화면 배율: CSS 픽셀과 같게 `content_scale_factor = 화면 배율`, 3D는 원본처럼 `min(배율, 1.5)` 해상도.
- 저장 형식은 원본 JSON과 키·값이 같다(§4.3). Godot 전용 값은 `godot` 하위 객체에만 둔다.
- 검사: `sh tools/check.sh lint|play|shots|compare|golden|export`.

---

## 4. 반드시 답할 것

### 4.1 아이폰 Safari 실행 방식·용량·로딩
- Godot 4.8 웹은 Compatibility(WebGL 2)만 된다. **단일 스레드 내보내기**를 쓴다. SharedArrayBuffer와 COOP/COEP 헤더가 필요 없고 공식 문서상 macOS·iOS에서 잘 된다. 같은 Wi-Fi의 단순 정적 서버(`python3 -m http.server`)로 열린다.
- 엔진 wasm 32.0MB(gzip 9.5MB) + js 0.28MB + 게임 pck. 시제품 pck는 5.2MB였다. 전체 이식 pck 추정: 구운 지형·풍경·인물을 인스턴스로 되살리고 Godot 정점 압축을 쓰면 약 40~80MB(추정, 굽기 후 실측해 갱신). 원본 장면을 통째로 구우면 214MB였다(인스턴스 펼침 포함). 영역별로 나눠 필요할 때 불러온다.
- 로딩: Mac Chrome 기준 처음 12~16초, 캐시 후 2~5초(시제품 실측). 아이폰 실기기는 **미확인**. 서버가 gzip이나 미리 압축한 `.wasm`을 주면 처음 받는 양이 약 1/3로 준다.
- 소리는 첫 터치 뒤에 난다(웹 공통). 실시간 낭독은 §4.6.
- 메모리: iOS Safari 탭 한도 안에 맞추려고 영역 단위로 불러오고 내린다. 실기기 한도는 **미확인**.
- 네이티브 아이폰 앱: Xcode, Apple Developer 계정(서명), 같은 버전 iOS 템플릿(4.8 tpz에 포함), 실기기가 필요하다. 설치하지 않았다.

### 4.2 지금의 단일 오프라인 HTML과 달라지는 점
- 파일 하나가 아니라 `index.html`·`.js`·`.wasm`·`.pck`·오디오 워클릿 여러 개다. `file://`로 열면 안 되고 HTTP 서버가 필요하다. Mac에서는 앱(`문길.app`)으로 서버 없이 실행된다.
- 화면 글과 버튼은 HTML이 아니라 Godot UI로 다시 그린다. 원본 CSS 수치(px, 색, 둥근 정도, 그림자)를 그대로 옮긴다.
- 웹 Godot은 기기 글꼴을 쓸 수 없다. 원본 `--serif`는 `Iowan Old Style, AppleMyungjo, Nanum Myeongjo, Batang`이고 `system-ui`도 쓴다. Mac 앱은 SystemFont로 같은 글꼴을 쓰고, 웹·아이폰은 내장 글꼴이 필요하다. AppleMyungjo·Iowan은 재배포할 수 없으므로 웹에서는 OFL인 Nanum Myeongjo(원본 대체 목록 3순위)와 Pretendard를 넣는다. 원본도 아이폰 Safari에서는 기기 글꼴이 Mac과 달라 보일 수 있다(미확인). → §8.
- 첫 실행 용량이 커진다(위 4.1). 대신 큰 지도를 영역별로 불러올 수 있다.
- 저장 위치가 브라우저 localStorage에서 Godot `user://`로 바뀐다(웹에서는 IndexedDB). 4.3의 이어받기로 옮긴다.

### 4.3 기존 웹 저장(localStorage `mungil.*`) 이어받기
- 원본이 쓰는 키는 `mungil.tea.v2` 하나다(main.js `slot`). 형식은 `{version:2, prologue, split, hour, party, outfit, stage, home, elapsed, j}`.
- Godot 저장도 **같은 JSON**을 `user://mungil.tea.v2.json`에 쓴다. 검사 규칙은 `save-guard.js`를 줄 단위로 옮긴 `SaveStore.inspect()`. 저장 직전에 디스크 내용이 마지막으로 읽거나 쓴 내용과 다르면 원본처럼 자동 저장을 멈춘다.
- 웹: Godot 웹판을 원본과 **같은 출처(같은 주소·포트)**에 두면 첫 실행에서 `JavaScriptBridge`로 `localStorage['mungil.tea.v2']`를 읽어 검사 후 가져온다. localStorage에는 절대 쓰지 않는다(원본 저장 보호). 출처가 다르면 브라우저 보안상 읽을 수 없다.
- Mac 앱: 원본 화면에서 저장 문자열을 파일로 내보내 가져오는 경로가 필요하다. 원본을 고칠 수 없으므로, 브라우저 개발자 도구 없이 하려면 원본 쪽에 "저장 내보내기"를 넣는 것은 원본 담당과 정해야 한다(**결정 필요**). Godot 쪽은 `user://import/mungil.tea.v2.json`을 두면 읽는다.

### 4.4 절차적으로 만든 지형·모델·셰이더를 그대로 옮기는 방법
원본은 지형·집·나무·인물·동물을 코드로 만든다. 두 길을 같이 쓴다.
1. **굽기(모양·색)**: 기준 HTML을 `/tmp` 사본으로 띄워(원본 파일은 그대로) `window.__mg`(scene·camera·renderer·player·view·hour) 고리를 넣고(`tools/ref/patch-ref.cjs`, 빌드마다 정규식으로 이름을 찾음), 실행 중인 장면을 three의 GLTFExporter로 GLB로 내보낸다. 결과는 원본이 실제로 그린 것과 같은 정점·색이다.
   - 검증됨: 서막을 건너뛴 솔재 상태에서 장면 전체를 내보냈다. 메시 1,452개(인스턴스 29개), 삼각형 271만 개, GLB 214MB, 6.2초.
   - Godot 4.8은 `EXT_mesh_gpu_instancing`을 읽지 못한다(가져오기 오류 확인). 인스턴스 메시는 기본 메시 1개와 변환·색 표(`*.inst.bin`)로 따로 구워 Godot에서 MultiMesh로 되살린다.
   - 움직이는 것(인물·동물·물·풀)은 쉬는 자세의 메시를 굽고 움직임 코드를 옮긴다. 문길·여우는 시제품에서 이미 이 방법으로 옮겼다(관절 기준 자세 + 원본 각도 공식).
   - 영역(섬·시스템) 단위로 나눠 굽고 `baked/<영역>/manifest.json`에 원본 sha·내보낸 시각·노드 수를 적는다.
2. **수치·함수(움직임·충돌·시간)**: 높이 함수(terrain.js `height`), 비행 `step`, 카메라, 표정 공식, 하루 시간 표처럼 실행 중에 계산하는 것은 원본 식과 상수를 그대로 옮기고 골든 검사로 맞춘다(§6).
3. **셰이더**: 원본 GLSL(15개 onBeforeCompile 손질과 15종 ShaderMaterial)을 Godot 셰이더 언어로 줄 단위로 옮긴다(§5). 재질 값은 굽기 때 함께 내보낸 표(색·발광·uniform)에서 읽는다.

### 4.5 원본과 같은 위치·시각·카메라로 찍어 나란히 비교
- 원본: `tools/ref/ref-shot.cjs`가 고리 넣은 사본을 새 Playwright 프로필로 연다(사용자 저장과 무관). 저장 문자열로 상태를 맞추고 `__mg.setHour`, `__mg.setView(yaw,pitch,zoom)`, `__mg.p` 위치로 맞춘 뒤 찍는다. 시간에 따라 흔들리는 풀·물·동물은 `performance.now`와 `requestAnimationFrame` 시각을 고정해 같은 순간을 찍는다.
- Godot: 같은 값을 `Probe` 인자(`--save=`, `--hour=`, `--view=`, `--at=`, `--time=`, `--size=`)로 받아 찍는다.
- `tools/imgdiff.gd`가 두 그림의 평균 색차(0~255), 차이가 24를 넘는 화소 비율, 차이 그림을 낸다. 결과는 `/Users/jwp/Developer-Previews/mungil-godot/compare/`에 원본·Godot·차이 세 장으로 둔다.

### 4.6 실시간 대사 낭독(a10e3dec live-voice.js와 같은 동작)
- Godot `DisplayServer.tts_speak(text, voice, volume, pitch, rate, id)`를 쓴다. Mac·아이폰 네이티브는 기기 음성(AVSpeech), 웹은 브라우저 speechSynthesis를 쓴다. 프로젝트 설정 `audio/general/text_to_speech=true`.
- 인물별 높낮이·속도·선호 목소리 표(`cast`), 읽기 전 글 정리(`spoken()`: 利休→리큐, 기호 제거, 한자 제거)를 그대로 옮긴다. 목소리는 `tts_get_voices_for_language("ko")`에서 원본 선호 이름(Yuna, Reed…) 순서로 고른다.
- 건너뛰면 `tts_stop()`, 낭독이 끝나면 `TTS_UTTERANCE_ENDED` 콜백으로 원본처럼 다음 대사로 자동 진행한다. 녹음 파일이 있는 줄은 녹음을 먼저 쓴다.
- 아이폰 웹은 사용자 동작 안에서 첫 낭독이 시작돼야 한다. Godot은 입력을 다음 프레임에 처리하므로, 시작할 때 `JavaScriptBridge`로 터치·키 이벤트에 빈 낭독을 거는 JS를 넣어 원본 `unlock()`과 같은 잠금 해제를 한다(실기기 **미확인**).

---

## 5. 화면을 똑같이 만드는 렌더 방식 (render/three)

원본은 three r187, `MeshLambertMaterial` 위주(1,147개 중 508개가 onBeforeCompile 손질), 톤매핑 없음, sRGB 출력, PCF 그림자, MSAA, 픽셀 배율 최대 1.5다. Godot 기본 조명·안개·그림자를 쓰면 같은 모습이 나오지 않는다. three의 계산을 그대로 옮긴 셰이더를 쓴다.

확인한 three r187 계산(원본 node_modules 셰이더 조각에서 읽음):
- Lambert: `출력(선형) = 바탕색/π × (태양색×세기 × max(N·L,0) × 그림자 + 반구광) + 발광`.
- 반구광: `mix(땅색, 하늘색, 0.5×N·위 + 0.5) × 세기`. 원본은 하늘 `0xfffbef`, 땅 `0xa8bfd1`, 세기 1.8, 태양 `0xfff1cf` 세기 2(main.js:72-73; 하루 시간에 따라 world.js·sky-light.js가 바꿈).
- 16진 색은 sRGB로 적힌 값을 선형으로 바꿔 계산한다(ColorManagement 켬).
- 외곽선·따뜻한 음영(contour.js `brush`, `dressHero`)은 조명 계산 **뒤** 색에 적용한다. 식은 `outgoingLight`에 대한 1차식이다.
- 안개: **sRGB 변환 뒤에** `mix(색, 안개색, smoothstep(35, 220, 시야 깊이))`. 안개색 `0xc8e8ef`는 sRGB 그대로다(선형 변환 없음). Godot 기본 안개(선형 공간, 지수식)와 다르다.

Godot 구현
- 모든 원본 재질은 `render_mode unshaded` 셰이더로 그린다. 조명·외곽선·안개를 셰이더 안에서 원본 순서대로 계산해 최종 sRGB 색을 직접 만든다. Godot의 출력 변환(선형→sRGB, 톤매핑 linear)과 맞도록 마지막에 다시 선형으로 내보낸다.
- 그림자도 원본처럼 따로 그린다: 태양 방향 정사영 카메라(원본: 문길 중심 ±12m, near 1, far 100, 1024², bias −0.0003, normalBias 0.018)를 SubViewport에 두고, 같은 셰이더가 그 카메라에서는 깊이를 RGBA로 담아 낸다(`CAMERA_VISIBLE_LAYERS`의 전용 층으로 구별). 본 화면은 전역 셰이더 값(그림자 텍스처·행렬)으로 PCF를 원본처럼 샘플링한다. Forward+와 Compatibility(웹)에서 같은 결과가 난다.
- 그래서 Godot `DirectionalLight3D`·`WorldEnvironment`의 조명·안개·글로·SSAO는 쓰지 않는다(배경색과 MSAA만).
- `MeshBasicMaterial`(조명 없음), 투명, Points, 15종 ShaderMaterial(물·하늘·바람·폭포·수중·빛줄기 등)은 원본 GLSL을 하나씩 옮긴다.
- 위험: unshaded + 자체 그림자는 Godot 기본 경로보다 셰이더가 길다. 아이폰 성능은 실측해야 한다(§8).

---

## 6. 골든 검사 (원본 함수 값 대조)

- `tools/ref/golden.mjs`: 원본 모듈을 Node에서 읽기만 해서(시제품에서 쓴 방식) 표본 입력의 출력값을 `tools/golden/<이름>.json`으로 낸다. 예: `terrain.height(x,z)` 격자 1만 점, `flight.step` 걷기·점프·활공 300프레임 궤적, 하루 시간별 하늘색·태양 방향, 표정 공식.
- Godot `tools/golden.gd`가 같은 입력으로 계산해 허용 오차(위치 1mm, 색 1/255) 안인지 본다. `sh tools/check.sh golden`.

---

## 7. 병렬 묶음 (파일 범위와 완료 기준)

모든 묶음의 완료 기준에는 **원본 대 Godot 나란히 캡처(1280x800, 390x844)와 차이 수치**, 해당 골든 검사, `sh tools/check.sh lint play`를 포함한다.

| 묶음 | 원본 범위 | Godot 범위 | 의존 | 완료 기준(요지) |
|---|---|---|---|---|
| **B0 뼈대·첫 세로 조각** (이 작업자) | main.js 진입·모드·입력·카메라·저장, prologue.js, flight.js 걷기·점프, contour.js, shell.html 시작 화면·서막 UI·터치 기본 | core/, game/, render/three/ 기본(Lambert·외곽선·안개·그림자), systems/hero, systems/camera, systems/prologue, ui/title, ui/touch, tools/ | 없음 | 시작 화면 → 서막 첫 장면 → 솔재 걷기·점프·카메라·터치를 나란히 비교 |
| **B1 하늘·빛·색** | world.js(태양·하늘·구름·시간), sky-light.js, atmosphere.js, sunlight.js, surfaces.js | systems/sky/, render/three/(하늘·빛줄기·질감 조각) | B0 렌더 기본 | 아침·낮·노을·저녁 네 시각 같은 구도 비교, 빛줄기·색 보정·질감 |
| **B2 물** | effects.js, sea-mirror.js, waterfall.js, underwater.js, cliffs.js 물가 | systems/water/ | B0, B1 시간표 | 바다·반사·폭포·수중 같은 구도 비교, 잠수 화면 |
| **B3 지형·풍경 굽기와 충돌** | terrain.js, cliffs.js, beaches.js, scenery.js, homes.js, home-details.js, environment.js, grove.js, meadow.js, meadow-models.js, field-guide.js, camp.js, room.js, trails.js | baked/world/, systems/world/, tools/ref/bake-*.cjs | B0 굽기 도구 | 여섯 섬 전체 굽기·MultiMesh·높이 충돌 골든, 집 출입·다실 단계, 바람에 흔들리는 풀·나무 |
| **B4 인물** | character.js(옷 8종·자세·표정), mungil-tail.js, expression.js, expression-score.js, companion.js, villagers.js, domestic.js, daimyo·father·merchant·oribe·potter·rikyu·snow-monk·tea-master·yeoni.js | baked/characters/, systems/characters/ | B0 | 모든 인물 정면·측면 비교, 옷 갈아입기 화면, 대사별 표정 |
| **B5 동물** | wildlife.js, fox-model.js, enemy-skins.js, forest-models.js, predator-models.js, fox-space.js, bond.js, petting.js, affection.js | baked/animals/, systems/wildlife/ (fish/ 자리 포함) | B0, B3 충돌 | 11종 교감·쓰다듬기·놀이, 산새 단서 3개, 동행 여우 |
| **B6 비행·바람·이동 전체** | flight.js(활공·잠수·수영·오르기·봉인), wind.js, wind-course.js, wind-run.js, spring-flight.js, lab.js, lily.js | systems/flight/, systems/hero(이동 확장) | B0 | flight.test.js·wind-run.test.js 골든, 상승기류 리본·이슬 비행 비교 |
| **B7 이야기·UI·입력** | shell.html 전체 UI, story.js, narrative.js, chronicle.js, quests.js, witnesses.js, action-label.js, tea-ui.js, field-guide 쪽, 키 배치 | ui/, systems/story/, core/game_input.gd(키 추가만) | B0 UI 규칙 | 모든 화면(대화·메뉴·책·옷장·끝) 나란히 비교, game-ui-hud 기준, 터치 세로·가로 |
| **B8 소리·낭독** | sound.js, music.js, live-voice.js, voices.json | systems/sound/ (voice/ 자리 포함) | B7 대사 흐름 | 효과음·음악·녹음 대사·실시간 낭독·건너뛰기·자동 진행, 아이폰 잠금 해제 |
| **B9 전투·여정** | combat-space.js, journey.js, teamwork.js, 적 공격·회피 | systems/combat/ | B5, B6 | combat.test.js 골든, 늑대 예고 0.58초·14.2cm, 세로 시야 |
| **B10 다도** | ceremony.js, teaware.js, tea-ui 동작 | systems/tea/ | B4, B7 | 말차·녹차·우롱차 전 과정 비교, 여우 위치 |
| **B11 자동 여행·협동** | autoplay.js, coop.js | systems/tour/, systems/coop/ | B6, B7, B9, B10 | P 22구간 완주, 분할 화면 |
| **B12 플랫폼·저장·성능** | save-guard.js, 저장 이어받기, 웹 내보내기 | core/save_store.gd 확장, export_presets.cfg | B0 | 아이폰 Safari 실행·용량·로딩, 저장 이어받기, 성능 측정 |

이식 순서: B0 → (B1, B3, B4, B6, B7, B12 동시) → (B2, B5, B8) → (B9, B10) → B11.
B0이 끝나기 전에도 바로 시작할 수 있는 일: B6·B4의 골든 값 뽑기, B7의 UI 수치 정리(shell.html CSS → 표), B3의 영역별 굽기 스크립트.

---

## 8. 똑같이 옮기기 어려운 것과 대안, 위험

| 항목 | 어려운 점 | 대안 |
|---|---|---|
| 글꼴 | 웹 Godot은 기기 글꼴을 못 씀. AppleMyungjo·Iowan은 재배포 불가 | Mac 앱은 SystemFont로 같은 글꼴. 웹·아이폰은 Nanum Myeongjo(OFL, 원본 대체 3순위) + Pretendard. 글자 모양 차이는 비교표에 적음 |
| 그림자·안개·조명 | Godot 기본과 계산이 다름 | §5 자체 셰이더. 아이폰 셰이더 비용은 실측 필요 |
| 인스턴스 | Godot이 EXT_mesh_gpu_instancing을 못 읽음 | 기본 메시 + 변환 표 → MultiMesh |
| 시간에 흔들리는 것 | 비교 캡처가 매번 다름 | 원본·Godot 모두 시각 고정 |
| 프레임 의존 물리 | 원본은 rAF dt로 돈다 | 60Hz 고정 틱으로 원본 60fps와 같게, 골든 궤적으로 확인 |
| HTML/CSS UI | Godot UI는 CSS가 아님(흐림, 그라데이션, clamp 크기) | 수치를 Control·StyleBox·셰이더로 옮기고 나란히 비교 |
| 웹 첫 로딩 | wasm 32MB + 데이터 | gzip 서버, 영역별 불러오기. 실기기 미확인 |
| 아이폰 낭독 잠금 | 입력이 한 프레임 늦게 처리됨 | JS 이벤트로 잠금 해제 |
| 저장 이어받기 | 출처가 다르면 localStorage를 못 읽음 | 같은 출처에 배포, Mac 앱은 파일 가져오기(결정 필요) |
| 원본이 계속 바뀜 | #44 코드 정리, #52 물고기 등 | 기준 sha 고정, 바뀌면 보관본·차이 목록 갱신 |

### 웹판 성능 측정에서 나온 이식 주의점 (#44, `/Users/jwp/Developer-Previews/mungil-perf/MEASUREMENTS.md`)
화면은 원본과 같아야 한다는 조건 아래에서 지킨다.
1. 그리기 호출이 CPU를 지배한다. 주인공만 메시 145개로 그림자 포함 약 290회, 캠프 하나가 약 140회다. 관절(뼈대)별로 정적 부품을 합치고(시제품 `bake_rig` 방식: 178조각 → 관절 9개), 그림자가 화면에 보이지 않는 작은 부품은 그림자 패스에서 뺀다.
2. 지형 `radius()`/`plan()`이 호출마다 다시 계산된다. 섬별 해안 반경과 높이는 굽기 때 표·높이맵으로 미리 만들고 골든 검사로 같은지 본다(B3).
3. 동물 길찾기가 프레임마다 장애물 검사를 수십 번 부른다. 장애물 격자를 캐시하거나 NavigationMesh를 쓴다. 움직임 결과는 원본 궤적과 대조한다(B5).
4. 누수는 없고, 프레임마다 만드는 임시 배열·클로저가 GC 부담이었다. GDScript에서도 매 프레임 Array·Dictionary·람다 생성을 피한다.
5. HUD 요소를 여러 시스템이 매 프레임 쓴다(쓰다듬기 버튼, 목표 문구). Godot에서는 요소마다 주인을 하나 두고, 다른 시스템은 신호나 상태 값으로 요청한다(B7이 주인).
6. 원본 `*-check.cjs` 43개 중 35개는 서막이 생긴 뒤 낡아서 원본에서도 실패한다. 검증 기준으로 쓰기 전에 원본에서 통과하는지 먼저 확인하고, 실패하는 검사는 기준으로 쓰지 않는다.

---

## 9. 공용 변경 기록
(묶음이 core/·render/three/·game/을 바꾸면 날짜·이유를 여기에 적는다.)
