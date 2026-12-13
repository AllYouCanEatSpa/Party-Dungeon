extends SceneTree
## Usage: godot --headless --path . --script res://tools/analyze_logs.gd [-- --dir=PATH]
## Defaults to user://match_logs. Prints win rates per hero count and tuning hints.


func _init() -> void:
	var dir := MatchStats.LOG_DIR
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="):
			dir = a.substr(6)
	var logs := LogAnalyzer.load_dir(dir)
	if logs.is_empty():
		print("No match logs in %s yet. Play some matches first." % dir)
	else:
		print(LogAnalyzer.report(LogAnalyzer.analyze(logs)))
	quit()
