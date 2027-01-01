# New (issue 5: 계절과 날씨별 찻잎). The web game has no seasons or weather.
class_name TeaSeason
extends RefCounted
## The season and the day's weather come from the garden day (j.garden.day: four flights between islands, tea_data
## time.garden_day), so nothing runs on a real clock and nothing new is saved. The leaf a pick gives follows them:
## 봄 첫물, 안개 낀 아침, 비 온 다음 날, 여름 잎, 겨울 잎. The leaf carries into 제다 (its colour), the can's quality
## and the cup's taste (one phrase after the flavour, tea_data quality.flavor_rule).
## ponytail: a fixed 12-day calendar (3 days a season) so one autoplay lap (2.5 days) meets a new season and every
## weather comes round; a seeded random calendar when the owner wants surprise.

const SEASONS: Array[String] = ["spring", "summer", "autumn", "winter"]
const DAYS := 3  # garden days per season
const CALENDAR: Array[String] = ["clear", "mist", "rain", "clear", "rain", "clear", "mist", "clear", "rain", "snow", "clear", "snow"]

## leaf kind → the teas it suits (quality +0.1, like a cultivar's best_for), handfuls +/-, taste phrase, fresh colour.
## The phrases are drafts for the owner (tea_data: "문구는 소유자 확인 후 확정").
const KINDS := {
	"first": {"best": ["green", "white"], "yield": 0, "note": "첫물의 단맛", "tint": Color(0.74, 0.86, 0.36)},
	"mist": {"best": ["green", "matcha"], "yield": 0, "note": "안개 먹은 부드러움", "tint": Color(0.52, 0.7, 0.58)},
	"rain": {"best": ["oolong", "red"], "yield": 1, "note": "비 갠 뒤의 물기", "tint": Color(0.2, 0.52, 0.3)},
	"summer": {"best": ["red", "oolong"], "yield": 0, "note": "여름 볕의 진함", "tint": Color(0.16, 0.38, 0.18)},
	"winter": {"best": ["dark"], "yield": -1, "note": "겨울잎의 깊음", "tint": Color(0.42, 0.4, 0.22)},
	"plain": {"best": [], "yield": 0, "note": "", "tint": Color(0.36, 0.56, 0.26)},
}


static func day_of(j: Dictionary) -> int:
	var g: Variant = j.get("garden")
	return int((g as Dictionary).get("day", 0)) if g is Dictionary else 0


static func season(day: int) -> String:
	return SEASONS[posmod(day, DAYS * SEASONS.size()) / DAYS]


static func weather(day: int) -> String:
	return CALENDAR[posmod(day, CALENDAR.size())]


## The first garden day of the season `day` is in.
static func season_start(day: int) -> int:
	return day - posmod(day, DAYS)


## What a pick on `day` gives from `bush` (a plot-shaped Dictionary; `picked` = the day of its last pick, if any).
## Order: the season's first pick of spring, a misty morning, the day after rain, summer, winter, else plain.
static func leaf_kind(bush: Dictionary, day: int) -> String:
	var s := season(day)
	if s == "spring" and (not bush.has("picked") or int(bush.picked) < season_start(day)):
		return "first"
	if weather(day) == "mist":
		return "mist"
	if weather(day - 1) == "rain" and weather(day) != "rain":
		return "rain"
	if s == "summer":
		return "summer"
	if s == "winter":
		return "winter"
	return "plain"


static func kind(k: String) -> Dictionary:
	return KINDS.get(k, KINDS.plain)


static func suits(k: String, tea: String) -> bool:
	return (kind(k).best as Array).has(tea)


static func note(k: String) -> String:
	return str(kind(k).note)


static func tint(k: String) -> Color:
	return kind(k).tint
