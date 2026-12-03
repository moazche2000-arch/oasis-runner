extends SceneTree
const Challenges = preload("res://scripts/challenges.gd")

func _initialize() -> void:
	var task := Challenges.new()
	assert(task.target() == 8 and task.reward() == 20 and task.kind() == "coins")
	assert(task.advance("slides", 100) == 0 and task.progress == 0)
	assert(task.advance("coins", 7) == 0 and task.progress == 7)
	var restored := Challenges.new()
	restored.load_data(JSON.parse_string(JSON.stringify(task.data())))
	assert(restored.progress == 7 and restored.completed == 0)
	assert(restored.advance("coins") == 20 and restored.kind() == "distance")
	assert(restored.advance("coins", 100) == 0 and restored.progress == 0, "Reward events completed another task")
	var last_reward := 20
	var targets := {}
	for i in 24:
		var kind := restored.kind()
		if targets.has(kind): assert(restored.target() > targets[kind], "Challenge targets stopped getting harder")
		targets[kind] = restored.target()
		var reward := restored.advance(kind, restored.target())
		assert(reward > last_reward and restored.progress == 0, "Harder challenge did not increase its reward")
		last_reward = reward
	var bounded := Challenges.new()
	bounded.load_data({"completed": -1, "progress": 9000})
	assert(bounded.completed == 0 and bounded.progress < bounded.target())
	print("CHALLENGES PASS: beginner goals, increasing difficulty/rewards, exact payment, persistent progress and safe migration")
	quit()
