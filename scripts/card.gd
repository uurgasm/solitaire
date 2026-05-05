
extends Interactable
class_name Card

var held : bool = false
var default_position : Vector2 = Vector2.ZERO
var my_card_container : CardContainer = null
@onready var card_clipper = %card_clipper


@export var audio_player : AudioStreamPlayer
@export var artwork : Node2D
@export var default_deck_position = Vector2(1920,1080)
@export var color_spr : Sprite2D
@export var frontside_node : Node2D
@export var manual_flip_enabled : bool = false

var region_is_small : bool = false
var visual_parts_old_pos : Vector2 = Vector2.ZERO
var time : float = 0


var artwork_detail_y1 : float = 0.0
var artwork_detail_y2 : float = 0.0
var artwork_detail_y3 : float = 0.0
var artwork_detail_y4 : float = 0.0

var artwork_detail_rot1 : float = 0.0
var artwork_detail_rot2 : float = 0.0
var artwork_detail_rot3 : float = 0.0

@export var card_backside_color : Color = Color.BLACK
@export var card_frontside_color : Color = Color.WHITE
@export var is_frontside_visible : bool = false
var is_flipping : bool = false


static var holded_card : Card = null
var dragged_run: Array[SolitaireCard] = []
var dragged_run_follow_offsets: Array[Vector2] = []
var dragged_run_source: CardContainer = null
static var active_dragged_run: Array[SolitaireCard] = []
static var active_dragged_run_follow_offsets: Array[Vector2] = []
const RUN_FOLLOW_SKEW_SMOOTHNESS := 0.10
const RUN_FOLLOW_SKEW_MAX := 0.95

#var can_be_selected : bool = false
#var selected : bool = false

func _ready() -> void:
	
	interactable_clicked.connect(_on_interactable_clicked)
	interactable_hovered.connect(_on_interactable_hovered)
	default_position = default_deck_position
	visual_parts.scale.y = 0.1
	check_debug_view()
	call_deferred("swap_visual_parts")
	time = randone()
	set_card_color(card_backside_color)
	
func set_card_color(_col : Color):
	card_clipper.modulate = _col
	
func flip_card():
		if is_flipping:
			return
		is_flipping = true
		var next_front_visible = !is_frontside_visible
		is_frontside_visible = next_front_visible
		await create_tween().tween_property(artwork,"scale:x",0.1,0.1).finished
		set_card_color(card_frontside_color if next_front_visible else card_backside_color)
		frontside_node.visible = next_front_visible
		if my_card_container:
			my_card_container._refresh_card_input_targets()
		create_tween().tween_property(artwork,"scale:x",1.0 ,0.1)
		is_flipping = false
		return
			
	
func randone() -> float:
	return randf_range(0,1.0)
	
func swap_visual_parts():
	visual_parts.reparent(my_card_container.visual_parts_parent)
	create_tween().tween_property(visual_parts,"scale:y",1.0,0.1)
	
	

	
func selection_window_ended():
	#can_be_selected = false
	pass
func select_this_card():
	

		
	held = false
	holded_card = null
	#selected = true

	
func unselect_this_card():
	held = false
	holded_card = null
	#selected = false

	
func play_audio() -> void:
	if audio_player == null:
		return
	audio_player.pitch_scale = randf_range(1.0, 1.3)
	audio_player.play()


func _on_interactable_clicked(x):
	if !is_visible_in_tree():
		return

	# ── Press down ──
	if !held and x:
		# Check if the source container even allows picking this card up
		if my_card_container and !my_card_container.can_remove_card(self):
			return
		if self is SolitaireCard:
			_begin_solitaire_run_drag()
			var role := ""
			if my_card_container:
				role = String(my_card_container.get_meta("solitaire_role", ""))
			if role == "tableau" and dragged_run.is_empty():
				return
		play_audio()
		var timer = get_tree().create_timer(0.1)
		timer.connect("timeout", selection_window_ended)
	
	# ── Release ──
	if held and not x:
		_on_release()
		_clear_dragged_run()
	
	held = x
	
	if held:
		holded_card = self


## Called when a held card is released — delegates to the container API.
func _on_release():
	holded_card = null
	
	if self is SolitaireCard and dragged_run.size() > 1:
		_on_release_solitaire_run()
		return
	
	# 1) Try swapping or inserting at a hovered card
	var swap_target = _find_hovered_card()
	if swap_target:
		if swap_target.my_card_container == my_card_container:
			if self is SolitaireCard:
				return
			if my_card_container.allow_reordering:
				_swap_with(swap_target)
			return
		else:
			var target_container = swap_target.my_card_container
			if target_container:
				var target_idx = swap_target.get_index()
				var axis = "y" if target_container.is_vertical else "x"
				
				# Insert after the hovered card if cursor is on its right/bottom half
				if global_position[axis] > swap_target.global_position[axis]:
					target_idx += 1
					
				target_container.try_add_card(self, target_idx)
				return

	# 2) Try dropping onto a hovered container
	var target = _find_hovered_container()
	if target:
		target.try_add_card(self)
		return


func _on_release_solitaire_run() -> void:
	var target_container: CardContainer = null
	var hovered_card = _find_hovered_card()
	if hovered_card and hovered_card.my_card_container:
		target_container = hovered_card.my_card_container
	else:
		target_container = _find_hovered_container()
	
	if _can_drop_run_on_container(target_container):
		_move_dragged_run_to_container(target_container)
	else:
		_cancel_dragged_run()


func _can_drop_run_on_container(target_container: CardContainer) -> bool:
	if target_container == null:
		return false
	if target_container == dragged_run_source:
		return false
	if String(target_container.get_meta("solitaire_role", "")) != "tableau":
		return false
	if dragged_run.is_empty():
		return false
	return target_container.can_accept_card(dragged_run[0])


func _move_dragged_run_to_container(target_container: CardContainer) -> void:
	for run_card in dragged_run:
		if run_card == null:
			continue
		run_card.reset_borders()
		if run_card.my_card_container != target_container:
			run_card.reparent(target_container.card_layer)
			run_card.play_audio()
	target_container.reorder_child()
	if dragged_run_source and dragged_run_source != target_container:
		dragged_run_source.reorder_child()


func _cancel_dragged_run() -> void:
	if dragged_run_source:
		dragged_run_source.reorder_child()


func _clear_dragged_run() -> void:
	dragged_run.clear()
	dragged_run_follow_offsets.clear()
	dragged_run_source = null
	active_dragged_run.clear()
	active_dragged_run_follow_offsets.clear()


func _begin_solitaire_run_drag() -> void:
	_clear_dragged_run()
	if !(self is SolitaireCard):
		return
	if my_card_container == null:
		return
	if String(my_card_container.get_meta("solitaire_role", "")) != "tableau":
		return
	var tableau_cards = my_card_container.get_cards()
	var start_idx = tableau_cards.find(self)
	if start_idx < 0:
		return
	for i in range(start_idx, tableau_cards.size()):
		var run_card = tableau_cards[i] as SolitaireCard
		if run_card == null or !run_card.is_frontside_visible:
			_clear_dragged_run()
			return
		if !dragged_run.is_empty():
			var previous = dragged_run.back()
			if previous.get_rank() != run_card.get_rank() + 1 or previous.is_red() == run_card.is_red():
				_clear_dragged_run()
				return
		dragged_run.append(run_card)
		if dragged_run.size() == 1:
			dragged_run_follow_offsets.append(Vector2.ZERO)
		else:
			var prev_card = dragged_run[dragged_run.size() - 2]
			dragged_run_follow_offsets.append(run_card.global_position - prev_card.global_position)
	dragged_run_source = my_card_container
	active_dragged_run = dragged_run.duplicate()
	active_dragged_run_follow_offsets = dragged_run_follow_offsets.duplicate()


func _update_dragged_run_positions() -> void:
	if dragged_run.size() <= 1:
		return
	for i in range(1, dragged_run.size()):
		var run_card = dragged_run[i]
		if run_card == null:
			continue
		run_card.visual_parts.z_index = 128 + i
		var previous_card = dragged_run[i - 1]
		if previous_card == null:
			continue
		var target_position = previous_card.visual_parts.global_position + dragged_run_follow_offsets[i]
		var x_offset_to_previous = previous_card.visual_parts.global_position.x - run_card.visual_parts.global_position.x
		var target_skew = clamp(x_offset_to_previous / 500.0, -RUN_FOLLOW_SKEW_MAX, RUN_FOLLOW_SKEW_MAX)
		run_card.visual_parts.skew = lerpf(run_card.visual_parts.skew, target_skew, 0.4)
		run_card.visual_parts.global_position = run_card.visual_parts.global_position.lerp(target_position, 0.35)


func _is_active_run_follower() -> bool:
	if !(self is SolitaireCard):
		return false
	if held:
		return false
	return active_dragged_run.find(self) > 0


func _update_as_active_run_follower() -> void:
	var idx = active_dragged_run.find(self)
	if idx <= 0:
		return
	var previous_card = active_dragged_run[idx - 1]
	if previous_card == null:
		return
	var follow_offset = active_dragged_run_follow_offsets[idx]
	var target_position = previous_card.visual_parts.global_position + follow_offset
	var x_offset_to_previous = previous_card.visual_parts.global_position.x - visual_parts.global_position.x
	visual_parts.z_index = 128 + idx
	var target_skew = clamp(x_offset_to_previous / 10.0, -RUN_FOLLOW_SKEW_MAX, RUN_FOLLOW_SKEW_MAX)
	visual_parts.skew = lerpf(visual_parts.skew, target_skew, RUN_FOLLOW_SKEW_SMOOTHNESS)
	visual_parts.global_position = visual_parts.global_position.lerp(target_position, 0.2)


## Find the first visible container the cursor is hovering over.
func _find_hovered_container() -> CardContainer:
	for _cont : CardContainer in get_tree().get_nodes_in_group("card_container"):
		if _cont.has_cursor and _cont.is_visible_in_tree():
			return _cont
	return null


## Find a sibling card that the cursor is hovering over.
func _find_hovered_card() -> Card:
	if !has_cursor:
		return null
	for _card : Card in get_tree().get_nodes_in_group("card"):
		if _card != self and _card.has_hover and _card.is_visible_in_tree():
			return _card
	return null


## Swap this card's position with another card in the same container.
func _swap_with(other: Card):
	var my_idx = get_index()
	var other_idx = other.get_index()
	my_card_container.card_layer.move_child(self, other_idx)
	my_card_container.card_layer.move_child(other, my_idx)
	my_card_container.reorder_child()


## While dragging, reorder this card among its siblings based on position.
func _live_reorder_while_dragging():
	if !is_instance_valid(my_card_container):
		return
	if self is SolitaireCard:
		return
	if !my_card_container.allow_reordering:
		return
	if my_card_container.row_count != 1:
		return
	for sibling : Card in my_card_container.get_cards():
		if sibling == self:
			continue
		if _should_swap_indices(sibling):
			my_card_container.card_layer.move_child(self, sibling.get_index())
			return


## Check if this card and a sibling have crossed positions and need swapping.
func _should_swap_indices(other: Card) -> bool:
	var axis = "y" if my_card_container.is_vertical else "x"
	var my_pos = global_position[axis]
	var other_pos = other.global_position[axis]
	var my_idx = get_index()
	var other_idx = other.get_index()
	return (my_pos > other_pos and my_idx < other_idx) or \
		   (my_pos < other_pos and my_idx > other_idx)


func reset_borders():
	int_border_up = 96.0
	int_border_down = 96.0
	int_border_right = 64.0
	int_border_left = 64.0


func _on_interactable_hovered(x):
	has_hover = x
	
	create_tween().tween_property(self,"artwork_detail_y1",-32.0 if (!held && has_hover) else 0.0,0.1)
	#create_tween().tween_property(self,"artwork_detail_rot1", 5.0 if (!held && has_hover) else randi_range(-3,3) ,0.1)
	if mouse_button_pressed_state == 1 && x && holded_card == null:
		if manual_flip_enabled:
			flip_card()

func _process(delta):
	super._process(delta)
	var default_reg = Rect2(0,0,128,192)
	var reg = get_region_rect()
	var follow_speed : float = 0.4 if held else 0.2
	var offset = ( default_reg.size - reg.size ) / 2.0 
	region_is_small = reg.size < default_reg.size
	var velocity = 0
	var velodir = 0
	var time_limit = 5.0
	
	#label.text = str(get_index())
	
	visual_parts.visible = is_visible_in_tree()
	if _is_active_run_follower():
		_update_as_active_run_follower()
		return
	
	if !(held or has_hover):
		if is_frontside_visible:
			time = fmod((time + delta), time_limit)
			artwork_detail_y2 = sin(abs((time_limit / 2.0) - time)) * 16.0
		else:
			artwork_detail_y2 = lerpf(artwork_detail_y2, 0.0, 0.25)
		artwork_detail_rot1 = lerpf(artwork_detail_rot1, 0.0, 0.2)
	elif has_hover:
		time = fmod( (time + delta) , 1.0 ) 
		artwork_detail_rot1 = sin( abs(0.5 - time)) * 32.0 
	else:
		artwork_detail_rot1 = lerpf(artwork_detail_rot1,0,0.2)
	
	if held:
		velocity = (get_global_mouse_position() - visual_parts.global_position).length() 
		velodir  = sign(global_position.x - visual_parts.global_position.x)
	
	else:
		if region_is_small:
			velocity = (default_position + offset - visual_parts.global_position).length() 
			
		else:
			velocity = (default_position - visual_parts.global_position).length()
			
		velodir  = sign(default_position.x - visual_parts.global_position.x)
	
	
	visual_parts.skew = (velocity * velodir) / 500.0
	
	if region_is_small && !held:
			visual_parts.global_position = visual_parts.global_position.lerp(global_position + (offset), follow_speed)
			
	else:
		visual_parts.global_position = visual_parts.global_position.lerp(global_position , follow_speed) 
	
	if held:
		
		visual_parts.z_index = 128
		
		global_position = get_global_mouse_position()
		_live_reorder_while_dragging()
		_update_dragged_run_positions()
		
	else:
		global_position = default_position
		visual_parts.z_index = get_index() + 1
		
	#artwork_detail_y3 = -64.0 if selected else 0
		
	artwork.position.y = lerp(artwork.position.y, artwork_detail_y1 + artwork_detail_y2 + artwork_detail_y3 + artwork_detail_y4, 0.3)
	artwork.rotation_degrees = artwork_detail_rot1 + artwork_detail_rot2 + artwork_detail_rot3

	#artwork_detail_rot1 = 0
	#artwork_detail_rot2 = 0
	#artwork_detail_rot3 = 0
	#
	#artwork_detail_y1 = 0
	#artwork_detail_y2 = 0
	#artwork_detail_y3 = 0



func remove_card(_time : float = 0):
	
	if _time != 0:
		await get_tree().create_timer(_time).timeout
	visual_parts.queue_free()

	queue_free()


func _on_tree_exiting():
	pass # Replace with function body.
