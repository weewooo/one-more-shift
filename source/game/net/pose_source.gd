class_name PoseSource
extends InputSource
## Input of a figure that another PC steers: it never moves by commands, its place comes from the network.

func _init() -> void:
	drives_look = true
