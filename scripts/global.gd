extends Node

var debug_view : bool = false

func _input(event):
	if Input.is_action_just_pressed("toggle_debug_view"):
		if debug_view:
			debug_view = false
			get_tree().call_group("interactable","check_debug_view")
			return
		debug_view = true
		get_tree().call_group("interactable","check_debug_view")
