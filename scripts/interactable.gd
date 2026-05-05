
extends Node2D
class_name Interactable

@export_category('interaction region')
@export var int_border_left : float = 1.0
@export var int_border_right : float = 1.0
@export var int_border_up : float = 1.0
@export var int_border_down : float = 1.0
@export var visual_parts : Node2D
@export var hover_color : Color
@export var idle_color : Color
var has_cursor : bool = false
var has_hover : bool = false

var mouse_button_pressed_state : int = 0

@export var draw_debug_border : bool = false

signal interactable_clicked(x : bool)
signal interactable_hovered(x : bool)


func _input(event):
	
	
	if event is InputEventMouseButton:
		if event.is_pressed():
			mouse_button_pressed_state = 1
		else:
			mouse_button_pressed_state = 0
				
		#print(str(mouse_button_pressed_state))
				
	has_cursor = is_point_in_region(get_global_mouse_position())
	if has_cursor:
		if event is InputEventMouseButton:
			if event.is_pressed():
				clicked(true)
				return
				
			if event.is_released():
				clicked(false)
				return
				
		if event is InputEventMouseMotion:
			hovered(true)
			return
	else:
		hovered(false)
		
	if event is InputEventMouseButton:
		if event.is_released():
			clicked(false)
			return
			
func clicked(_pressed : bool = false):
	emit_signal('interactable_clicked',_pressed)
		
func hovered(_state : bool = false):
	if _state != has_hover:
		emit_signal('interactable_hovered',_state)
		
func _process(_delta: float) -> void:
	if draw_debug_border:
		queue_redraw()


func check_debug_view() -> void:
	draw_debug_border = Global.debug_view
	queue_redraw()
		
func get_region_rect() -> Rect2:
	var _regionl = global_position.x - int_border_left
	var _regionr = global_position.x + int_border_right
	var _regionu = global_position.y - int_border_up
	var _regiond = global_position.y + int_border_down
	var region_rect = Rect2(_regionl,_regionu,int_border_left + int_border_right, int_border_up + int_border_down)
	return region_rect
	
	
func get_drawable_region_rect():
	var _rect = get_region_rect()
	return Rect2(_rect.position - global_position,_rect.size)
	
func is_point_in_region(_point : Vector2) -> bool:
	var region_rect = get_region_rect()
	if region_rect.has_point(_point):
		#print(name)
		return true
	return false
	
	
func _draw():
	
	if draw_debug_border:
		var region_rect = get_region_rect()
		region_rect.position -= global_position
		var region_color = hover_color if has_cursor else idle_color
		draw_rect(region_rect,region_color,true,-1.0,false)
	
