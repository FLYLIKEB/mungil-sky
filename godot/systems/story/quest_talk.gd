# quests.js questTalk()/questHint() + witnesses.js memories + story.js conversation()
class_name QuestTalk
extends RefCounted
## The island people's talks, verbatim from the original. Lines are
## [[speaker, line], ...] like main.js `lines`; soljae.gd shows them through
## StoryLive (the story room's lines.json layer) and never writes this text.
## questBrew lives in tea.gd quest_brew (journey.js keeps its copy).

const BOOK := "찻길 수첩"

# quests.js encounters: name, title, place, first[2], reward, end, memory
const ENCOUNTERS := {
	0: {
		"name": "떠돌이 차 상인", "title": "짐꾼의 이름", "place": "솔재",
		"first": ["찻짐을 나르던 사람들의 이름이 장부에서 지워졌어. 찻값만 남았지.", "첫 짐을 다시 꾸리려네. 찻잎 두 묶음을 주면 샘물 세 병과 여행길을 지킬 차를 건네지."],
		"reward": "찻잎 두 묶음 교환 · 샘물 +3 · 충격 보호 +1",
		"end": "여기 첫 줄에 자네 이름을 적었네. 다음 줄은 저 산길을 걸어올 사람 몫이야.",
		"memory": "상인은 찻값을 적던 자리에 짐꾼의 이름을 먼저 썼다. 물 한 병을 건네며 내 이름도 물었다.",
	},
	1: {
		"name": "후루타 오리베", "title": "시간이 머무는 흠", "place": "이슬터",
		"first": ["백 년 전에도 어제도 얼굴이 같은 이가 이 잔을 맡겼네. 무차우의 아버지였지.", "다완에 니시오 말차를 내 보게. 거품이 한쪽으로 몰려도 괜찮아. 자네 손이 지나간 자리니까."],
		"reward": "오리베 녹유 찻사발 · 차의 지속 효과 10% 연장",
		"end": "자네가 차선을 멈춘 곳에 초록빛이 고였군. 이 녹유 사발을 가져가게. 산의 도공에게도 한 잔 내 주면 좋겠어.",
		"memory": "오리베는 찻사발이 가장 비뚤어진 쪽을 내게 돌려 주었다. 엄지가 꼭 맞게 들어갔다.",
	},
	2: {
		"name": "산악 도공", "title": "깨지지 않은 실패작", "place": "솔바람뜰",
		"first": ["내가 버린 찌그러진 차호를 누군가 매일 썼더군. 푸른 여우불 자국이 손때로 반질반질해졌어.", "돌샘 섬에서 물을 길어 와 여기 솔바람뜰에서 무이수선을 우려 보게. 개완으로 마시는 청차야."],
		"reward": "깨지지 않은 실패작 · 잎차 우림 시간 15% 단축",
		"end": "한 손으론 기우뚱해서 두 손으로 받쳤구나. 그게 이 차호의 쓰임이었네. 자네가 써 주겠나?",
		"memory": "가마 벽에 이어 붙인 자국이 길처럼 뻗어 있었다. 도공은 실패작이라던 차호를 씻고 다시 선반에 올렸다.",
	},
	4: {
		"name": "찻물에 비친 아버지의 잔영", "title": "서호용정의 두 번째 물", "place": "약초섬",
		"first": ["무차우가 집을 나선 아침에도 나는 이 잎을 덖었지. 돌아올 때마다 아이가 짓는 표정은 달랐단다.", "약초섬에서 먼저 녹차를 한 잔 마시렴. 다음엔 다른 섬에서 같은 차를 우려 보아라. 어느 쪽 향이 더 오래 남는지 궁금하구나."],
		"reward": "아버지의 편지 · 기력 회복 · 찻잎 +3",
		"end": "두 잔이 다를 수밖에. 두 번째 잔에는 자네가 건너온 바람이 들었잖니. 이 편지를 차통에 넣어 두렴.",
		"memory": "편지에는 차를 우리는 법 대신 짧은 물음 하나가 남았다. “다음 물이 끓을 때는 누구와 마실 테냐?”",
	},
}

# witnesses.js memories: [name, chapter, lines]
const MEMORIES := {
	1: ["황무지 다이묘", "산길 신사", [
		["다이묘", "그 여우는 차가 사람보다 오래 남아서는 안 된다고 했지. 그래서 그의 지도를 빼앗았다."],
		["문길", "명물이라면 가장 높은 자리가 아니라 가장 많은 손을 기억해야 해요."]]],
	5: ["설원 승려", "설원에 남긴 자리", [
		["설원 다실의 빈자리", "설원 다실 한쪽에는 비워 둔 자리가 있다. 없애기 위한 빈자리가 아니라, 돌아올 수 있게 남겨 둔 자리처럼 보인다."],
		["문길", "빈자리는 없앤 사람의 자리가 아니라, 돌아올 사람의 자리예요."],
		["승려", "그 여우는 시간을 거슬러 향이 나는 숲으로 갔다."]]],
	4: ["요괴 다인", "향이 나는 숲", [
		["요괴 다인", "네 아버지는 숲을 구하러 온 게 아니다. 숲과 사람을 따로 셀 수 없다고 말하러 왔다."],
		["요괴 다인", "힘으로 얻은 기억도 네가 책임져야 할 기억이다."],
		["문길", "아버지는 나를 기다리는 게 아니라 시간이 무너지지 않게 버티고 있어."]]],
}


static func _flag(j: Dictionary, key: String, i: Variant) -> bool:
	return Tour._flag(j, key, i)


static func _mark(j: Dictionary, key: String, i: int) -> void:
	if not j.get(key) is Dictionary:
		j[key] = {}
	(j[key] as Dictionary)[str(i)] = true


static func _ready(i: int, j: Dictionary) -> bool:
	if i == 0:
		return int(j.get("leaves", 0)) >= 2
	return _flag(j, "questTea", i)


static func _hint_text(i: int, j: Dictionary) -> String:
	match i:
		0: return "찻잎 %d/2 · 돌샘 채집 또는 짐승 쫓기" % mini(int(j.get("leaves", 0)), 2)
		1: return "화로에서 말차 선택 · 격불 7회 후 마시기"
		2: return "솔바람뜰 화로 · 청차를 우려 마시기" if Tour._t(j.get("spring")) else "행선지 돌샘으로 비행 · 샘물 채집"
		4: return "다른 섬 화로에서 녹차 한 잔 더" if _flag(j, "questTea", "firstGreen") else "약초섬 화로에서 녹차 마시기"
	return ""


## quests.js questHint()
static func hint(i: int, j: Dictionary, ground: int) -> String:
	if not ENCOUNTERS.has(i):
		return ""
	var q: Dictionary = ENCOUNTERS[i]
	if _flag(j, "questDone", i):
		return str(q.title) + " · 완료"
	if not _flag(j, "questStarted", i):
		return str(q.name) + " · 대화"
	if not _ready(i, j):
		return _hint_text(i, j)
	return ("" if ground == i else str(q.place) + " · ") + str(q.name) + ("에게 찻잎 2개 건네기" if i == 0 else "에게 돌아가기")


## quests.js questTalk(): start, remind, or finish (give) the island's errand.
static func talk(i: int, j: Dictionary, ground: int) -> Array:
	if not ENCOUNTERS.has(i):
		return []
	var q: Dictionary = ENCOUNTERS[i]
	var who := str(q.name)
	if _flag(j, "questDone", i):
		return [[who, q.memory]]
	if not _flag(j, "questStarted", i):
		_mark(j, "questStarted", i)
		return [[who, q.first[0]], [who, q.first[1]], [BOOK, hint(i, j, ground)]]
	if not _ready(i, j):
		return [[who, q.first[1]], [BOOK, hint(i, j, ground)]]
	_mark(j, "questDone", i)
	if i == 0:  # give(j)
		j.leaves = int(j.get("leaves", 0)) - 2
		j.water = int(j.get("water", 0)) + 3
		j.armor = int(j.get("armor", 0)) + 1
	elif i == 4:
		j.hp = 6
		j.leaves = int(j.get("leaves", 0)) + 3
	return [[who, q.end], [BOOK, q.reward]]


## witnesses.js witnessSpot(i).lines / .chapter
static func memory(i: int) -> Array:
	return MEMORIES[i][2] if MEMORIES.has(i) else []


static func chapter(i: int) -> String:
	return str(MEMORIES[i][1]) if MEMORIES.has(i) else ""


static var _sheathed := false  # stage20: conversation() asked from the peace branch, just after the sword is put up


## story.js conversation(j): the guest at the rebuilt hall (truce, promise, the name).
static func conversation(j: Dictionary) -> Array:
	var host := "센리큐" if Tour._t(j.get("introduced")) else "평상의 노인"
	var truce := str(j.get("truce", ""))
	if truce == "drawn":
		return [[host, "잠깐. 저 칼끝에 내 얼굴이 비치는군. 자네 얼굴도 보이나?"],
			[host, "그 손으로 칼을 거둘 수도, 차를 따를 수도 있겠지. 물이 식기 전에 다시 앉게."]]
	if truce == "waiting":
		return [[host, "칼 소리가 아직 귓가에 남았어. 물 끓는 소리를 한 번 더 들려주겠나?"]]
	if truce == "peace":
		j.truce = ""
		var out: Array = [[host, "이젠 물소리가 들리는군. 자네가 다시 내어 준 이 한 잔, 잊지 않겠네."]]
		_sheathed = true
		out.append_array(conversation(j))
		_sheathed = false
		return out
	if str(j.get("style", "")) != "open":
		return [["연이", "네가 다리를 잘랐을 때 가장 무서웠던 건, 네가 평생 그 칼을 내려놓지 못할까 봐서였어."],
			["연이", "내일은 돌샘에 같이 가자. 그날 노를 저었던 아이들이 차를 배우러 온대."]]
	if Tour._t(j.get("introduced")) and not _sheathed:
		return []  # stage20: after his name, an ordinary word to him says nothing (npc.rikyu.18 below is the sheathed sword's line, once; 총괄 결정)
	if Tour._t(j.get("introduced")):
		return [["센리큐", "오늘은 누구와 마실 텐가. 그 사람 앉을 자리에 먼저 앉아 보게. 여기서 보이는 게 거기서는 안 보이기도 하니."]]
	if not j.has("promise"):
		j.promise = j.get("cups", 0)
		return [["평상의 노인", "이 자리에 앉으면 옛 나루가 보이는군. 그날 자네 누이는 마지막 배에 오르지 않겠다고 버텼지."],
			["평상의 노인", "나는 저쪽 군복을 입고 있었네. 아이가 내 손을 잡더니 그러더군. “같이 타실 거죠?”"],
			["평상의 노인", "내 이름이 궁금한가? 그럼 한 잔만 더 내어 주게. 다 마시고 나면 보일 걸세."]]
	if not Tour._t(j.get("sharedTea")):
		return [["평상의 노인", "화로에 물을 올려 주겠나. 어떤 차든 좋네. 다 마신 사발을 이리 가져오게."]]
	j.introduced = true
	return [["평상의 노인", "빈 사발을 뒤집어 보게."],
		["사발의 굽", "흙에 눌러 쓴 두 글자, 利休. 연이가 보낸 금 간 사발에도 같은 글씨가 있었다."],
		["센리큐", "센리큐라고 하네. 다리를 잃은 날, 나는 사발 하나에 두 편의 물을 섞어 마셨지. 오늘은 자네가 그 자리를 지었군."]]
