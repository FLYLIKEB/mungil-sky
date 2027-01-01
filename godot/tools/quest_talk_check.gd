extends SceneTree
## quests.js questTalk / story.js conversation port (systems/story/quest_talk.gd).
##   timeout 60 godot --headless --path . --script res://tools/quest_talk_check.gd


func _init() -> void:
	var j := {"leaves": 0, "water": 0, "armor": 0, "cups": 3, "style": "open", "truce": ""}
	var a := QuestTalk.talk(0, j, 0)
	assert(a.size() == 3 and Tour._flag(j, "questStarted", 0) and a[2][1] == "찻잎 0/2 · 돌샘 채집 또는 짐승 쫓기", str(a))
	assert(QuestTalk.talk(0, j, 0).size() == 2)  # reminder
	j.leaves = 2
	var b := QuestTalk.talk(0, j, 0)
	assert(Tour._flag(j, "questDone", 0) and j.leaves == 0 and j.water == 3 and j.armor == 1, str(j))
	assert(b[1][1] == QuestTalk.ENCOUNTERS[0].reward)
	assert(QuestTalk.talk(0, j, 0)[0][1] == QuestTalk.ENCOUNTERS[0].memory)
	var c := QuestTalk.conversation(j)  # first meeting: the promise
	assert(c.size() == 3 and j.promise == 3)
	assert(QuestTalk.conversation(j)[0][1].begins_with("화로에 물을"))
	j.sharedTea = true
	assert(QuestTalk.conversation(j).size() == 3 and j.introduced == true)
	assert(QuestTalk.conversation(j)[0][0] == "센리큐")
	assert(QuestTalk.memory(5).size() == 3 and QuestTalk.chapter(1) == "산길 신사")
	print("quest_talk_check ok")
	quit(0)
