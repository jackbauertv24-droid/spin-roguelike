extends Control
## Placeholder main scene (T01). Shows the build stamp so every Pages build is identifiable.

func _ready() -> void:
	var stamp := "dev"
	if FileAccess.file_exists("res://version.txt"):
		stamp = FileAccess.get_file_as_string("res://version.txt").strip_edges()
	$Version.text = "spin-roguelike\nbuild %s" % stamp
	print("BUILD ", stamp)
