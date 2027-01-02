# design/autoplay.md §3 새 여정표, §2.1 종 표, §4 장 끝 전, §5 시간 초과 (no original: new data).
class_name TourTable
extends RefCounted
## One lap after the chapter (p.stage >= 3), in the design's order. Each row:
##   [차례, 섬, circuit route index, labels, 시간 초과(초), 실패 규칙, 조건]
## labels = [] marks an original row: the original plan() errands (and the
## original departure) run there unchanged. New labels go after the original
## errands and before '출발'.
## 실패 규칙 (§5):
##   skip     : time out → skip
##   again    : startled → wait 2 s, try again; the second miss skips
##   resident : no resident yet → wait up to the timeout, then skip
##   edge     : 3 s on the edge without falling → next edge; two misses drop the sea for the lap
##   carry    : per item 20 s, whole errand 90 s; what is left waits for the next lap
##   cliff    : 15 s without a summit → next nearest wall; a rescue ends the errand
##   stage    : each stage 20 s → settle it and go on; the UI not up in 5 s → skip
##   none     : nothing to do → done at once
## 조건: "" always, "sea:<quest>" only while that sea quest is open. Sea and
## cliff rows are left out while co-op runs (§1 #8).

const ITEM := 20.0  # 바다 물건 하나
const UI := 5.0  # 미니게임 UI가 뜨기까지
const STARTLE_WAIT := 2.0
const EDGE_WAIT := 3.0
const RETRIES := 2  # 한 방문에 두 번까지
const BOND_GAP := 1.0
const BOND_LINGER := 4.0
const BOND_HELLO := 1.5  # a trusted animal: one stroke, then leave
const CAN_BOND := 0.65  # bond.js canBond speed

## 종: [섬 기준 멈출 거리, 5 m 안 벡터 크기 상한]
const SPECIES := {
	"붉은여우": [3.6, 0.3], "산토끼": [1.8, 0.3], "산새": [2.5, 0.3], "고양이": [1.6, 1.0], "강아지": [1.6, 1.0],
	"늑대": [2.4, 1.0], "호랑이": [2.6, 1.0], "반달가슴곰": [2.8, 1.0], "멧돼지": [2.4, 1.0], "표범": [2.6, 1.0],
	"물고기(개울)": [1.2, 0.5], "물고기(바다)": [0.0, 1.0],
}
const RESIDENTS := ["늑대", "호랑이", "반달가슴곰", "멧돼지", "표범"]
## §4: the small animals one can meet on each island before the chapter ends.
const SMALL := {
	0: ["고양이", "강아지", "산토끼", "산새", "물고기(개울)"], 1: ["산토끼", "산새", "물고기(개울)"],
	2: ["붉은여우", "산새", "물고기(개울)"], 3: ["산토끼", "산새", "물고기(개울)"],
	4: ["붉은여우", "산새", "물고기(개울)"], 5: ["산토끼", "산새", "물고기(개울)"],
}
const SEA := ["바다로", "바다 헤엄", "바다 의뢰", "물고기 떼", "벼랑 오르기"]
const FIGHTS_AFTER := [0, 1, 2, 4, 5]  # §1 #5, j.finished

const ROWS := [
	[1, 0, 0, [], 0.0, "", ""],
	[2, 0, 0, ["만남 · 안개산", "찻자리 · 안개산 다원", "교감 · 고양이"], 15.0, "skip", ""],  # 만남: autoplay-story, the story before the chores (up to six 안개산 talks a visit, TourCast); was row 10
	[3, 0, 0, ["교감 · 강아지"], 15.0, "skip", ""],
	[4, 0, 0, ["교감 · 산토끼"], 15.0, "again", ""],
	[5, 0, 0, ["교감 · 산새"], 15.0, "skip", ""],
	[6, 0, 0, ["교감 · 늑대"], 20.0, "resident", ""],
	[7, 0, 0, ["교감 · 물고기(개울)"], 15.0, "skip", ""],
	[8, 0, 0, ["다원 · 가꾸기"], 20.0, "none", ""],
	[9, 0, 0, ["다원 · 따기", "물 긷기 · 안개산", "찻자리 · 솔재 벼랑", "숯 · 나무", "숯 · 굽기", "돌탑 · 솔재", "쉼 · 솔재 평상", "묵념 · 솔재 나루터", "밤 · 등롱", "달맞이 · 솔재 벼랑"], 20.0, "none", ""],  # 물 긷기: issue 2 (systems/water); 찻자리: issue 3 (systems/vista); 숯: issue 4 (systems/charcoal); 밤 · 달맞이: issue 8 (systems/night); 돌탑: issue 10 (systems/path_props); 쉼: issue 11 (systems/rest); 묵념: issue 12 (systems/war)
	[10, 0, 0, ["제다 · 이어 하기"], 20.0, "stage", ""],
	[11, 0, 0, [], 0.0, "", ""],
	[12, 4, 1, [], 0.0, "", ""],
	[13, 4, 1, ["만남 · 숲의 다실", "교감 · 붉은여우"], 15.0, "again", ""],  # 만남: autoplay-story, 요괴 다인's bout at the forest 다실 gate before the chores (duels.json yokai)
	[14, 4, 1, ["교감 · 멧돼지"], 20.0, "resident", ""],
	[15, 4, 1, ["다원 · 따기 · 재래종", "찻자리 · 약초섬 끝"], 20.0, "none", ""],
	[16, 4, 1, ["제다 · 녹차"], 20.0, "stage", ""],
	[17, 4, 1, [], 0.0, "", ""],
	[18, 0, 2, ["바다로"], 15.0, "edge", "sea:찻짐"],
	[19, 0, 2, ["바다 의뢰 · 찻짐"], 90.0, "carry", "sea:찻짐"],
	[20, 0, 2, ["물고기 떼"], 20.0, "skip", "sea:찻짐"],
	[21, 0, 2, ["벼랑 오르기"], 15.0, "cliff", "sea:찻짐"],
	[22, 0, 2, ["바다 의뢰 · 답례"], 9.0, "skip", "sea:찻짐"],
	[23, 0, 2, [], 0.0, "", ""],
	[24, 1, 3, [], 0.0, "", ""],
	[25, 1, 3, ["교감 · 호랑이"], 20.0, "resident", ""],
	[26, 1, 3, ["바다로", "바다 의뢰 · 오리베", "벼랑 오르기", "바다 의뢰 · 답례"], 90.0, "carry", "sea:오리베"],
	[27, 1, 3, [], 0.0, "", ""],
	[28, 2, 4, [], 0.0, "", ""],
	[29, 2, 4, ["교감 · 붉은여우"], 15.0, "again", ""],
	[30, 2, 4, ["흙 · 캐기", "흙 · 반죽", "물레 · 빚기", "물레 · 굽깎기", "흙 · 말리기"], 20.0, "stage", ""],
	[31, 2, 4, [], 0.0, "", ""],
	[32, 3, 5, [], 0.0, "", ""],
	[33, 3, 5, ["만남 · 솔재 다실", "꾸미기 · 다실", "교감 · 산토끼", "교감 · 산새"], 15.0, "again", ""],  # 만남: autoplay-story, 센리큐's spar after his name (one sword press at the guest spot), then his last line after the peace; 꾸미기: issue 7 (systems/decor)
	[34, 3, 5, ["바다로", "벼랑 오르기 · 높은 벽"], 15.0, "cliff", ""],
	[35, 3, 5, [], 0.0, "", ""],
	[36, 2, 6, ["길 열기", "교감 · 반달가슴곰"], 90.0, "resident", ""],
	[37, 2, 6, ["가마 · 문 열기"], 20.0, "none", ""],
	[38, 2, 6, [], 0.0, "", ""],
	[39, 5, 7, [], 0.0, "", ""],
	[40, 5, 7, ["길 열기", "교감 · 표범"], 90.0, "resident", ""],
	[41, 5, 7, ["교감 · 산토끼", "교감 · 산새"], 15.0, "again", ""],
	[42, 5, 7, ["바다로", "바다 의뢰 · 조개", "벼랑 오르기"], 90.0, "carry", "sea:도공"],
	[43, 5, 7, ["다원 · 차광", "흙 · 흰 흙", "물 긷기 · 돌샘", "찻자리 · 돌샘 벼랑", "만남 · 돌샘"], 20.0, "none", ""],  # 만남: autoplay-story (2), the rower between 소월's talks
	[44, 5, 7, [], 0.0, "", ""],
	[45, 2, 8, ["가마 · 유약", "가마 · 넣기", "가마 · 불 때기"], 20.0, "stage", ""],
	[46, 2, 8, ["다원 · 큰잎", "제다 · 홍차"], 20.0, "stage", ""],
	[47, 2, 8, [], 0.0, "", ""],
	[48, 1, 9, [], 0.0, "", ""],
]


## The row that owns a label on this route (labels are unique per route).
static func row(route: int, label: String) -> Array:
	for r: Array in ROWS:
		if r[2] == route and (r[3] as Array).has(label):
			return r
	return []


## Per-label timeout: the sea legs keep their own limits inside a multi-label row.
static func timeout(r: Array, label: String) -> float:
	if label == "바다로":
		return 15.0
	if label.begins_with("벼랑 오르기"):
		return 15.0
	if label == "바다 의뢰 · 답례":
		return 9.0
	if label == "바다 헤엄":
		return 20.0
	if label.begins_with("꾸미기"):
		return 30.0  # issue 7: a walk to the deck and three taps
	if label.begins_with("묵념"):
		return 30.0  # issue 12: the walk to the old bridgehead and a few breaths
	if label.begins_with("쉼"):
		return 30.0  # issue 11: the walk to the 평상 and a few breaths there
	if label.begins_with("돌탑"):
		return 25.0  # issue 10: a walk to the cairn and one stone
	if label.begins_with("밤") or label.begins_with("달맞이"):
		return 40.0  # issue 8: a walk to the post (or the rim) and the lantern's beat or the 13.5 s cup
	if label.begins_with("숯"):
		return 30.0  # issue 4: a pine on the way, the 15 s burn
	if label == "찻자리 · 안개산 다원":
		return 75.0  # systems/taste: the road up the spur and the cup (맑음's, only once 산하's water runs)
	if label.begins_with("찻자리"):
		return 30.0  # issue 3: a walk to the rim and the 14 s scene
	if label.begins_with("물 긷기"):
		return 45.0  # issue 2: the 안개산 sources are a climb from the spring  # autoplay-story: on land (a rescue) it only waits this long
	return float(r[4])


static func rule(r: Array, label: String) -> String:
	if label == "바다로":
		return "edge"
	if label.begins_with("벼랑 오르기"):
		return "cliff"
	if label == "바다 의뢰 · 답례" or label == "길 열기":
		return "skip"
	return str(r[5])


static func sea(label: String) -> bool:
	for s: String in SEA:
		if label.begins_with(s):
			return true
	return false


static func species(label: String) -> String:
	return label.substr(5) if label.begins_with("교감 · ") else ""
