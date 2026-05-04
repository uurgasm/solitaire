extends Interactable
class_name CardContainer

@onready var card_layer = %card_layer


@export var allow_adding_cards : bool = true
@export var allow_removing_cards : bool = true
@export var allow_only_top_card_to_add_or_remove : bool = false
@export var allow_reordering : bool = true
@export var align_from_center : bool = true
@export var size_to_fit_into : float = 600.0
@export var is_vertical : bool = false
@export var is_stack : bool = false

@export_range(1,5) var row_count : int = 1
@export var cards_per_row : int = 4
var max_cards : int = 1

@export var show_label : bool = true 

@export var visual_parts_parent : Node2D

@export var leftmost_card : Card
@export var rightmost_card : Card

@export var container_name : String = "Container"

const FONT = preload("res://art/BoldPixels1.4.ttf")

@export var CARD_SCENE : PackedScene

func _ready():
	max_cards = cards_per_row * row_count
	card_layer.child_order_changed.connect(_on_child_order_changed)


# ── Container-governed card movement API ──────────────────────────────


## Can this container accept the given card?
func can_accept_card(card: Card) -> bool:
	if !is_visible_in_tree():
		return false
	if !allow_adding_cards:
		return false
	if card.my_card_container == self:
		return true
	if !(card is SolitaireCard):
		return false
	var solitaire_card := card as SolitaireCard
	var role := String(get_meta("solitaire_role", ""))
	if !solitaire_card.is_frontside_visible and role != "waste":
		return false
	if role == "stock":
		return false
	if role == "waste":
		return card.my_card_container == null or String(card.my_card_container.get_meta("solitaire_role", "")) == "stock"
	if role == "foundation":
		var required_suit := int(get_meta("foundation_suit", -1))
		if required_suit >= 0 and solitaire_card.suit != required_suit:
			return false
		var cards := get_cards()
		if cards.is_empty():
			return solitaire_card.get_rank() == 1
		var top_card := cards.back() as SolitaireCard
		if top_card == null:
			return false
		return top_card.suit == solitaire_card.suit and solitaire_card.get_rank() == top_card.get_rank() + 1
	if role == "tableau":
		var pile_cards := get_cards()
		if pile_cards.is_empty():
			return solitaire_card.get_rank() == 13
		var tableau_top := pile_cards.back() as SolitaireCard
		if tableau_top == null or !tableau_top.is_frontside_visible:
			return false
		return tableau_top.get_rank() == solitaire_card.get_rank() + 1 and tableau_top.is_red() != solitaire_card.is_red()
	if allow_only_top_card_to_add_or_remove:
		# When top-only, only allow adding on top (no restriction needed here,
		# insert_card_by_position will place it at the end)
		pass
	if card.my_card_container != self and get_card_count() >= max_cards:
		return false
	return true


## Can the given card be picked up / removed from this container?
func can_remove_card(card: Card) -> bool:
	if !allow_removing_cards:
		return false
	if !(card is SolitaireCard):
		return false
	var solitaire_card := card as SolitaireCard
	var role := String(get_meta("solitaire_role", ""))
	if role == "stock":
		return false
	if role == "waste" or role == "foundation":
		var cards := get_cards()
		if cards.is_empty() or cards.back() != card:
			return false
	if role == "tableau" and !solitaire_card.is_frontside_visible:
		return false
	if allow_only_top_card_to_add_or_remove:
		var cards = get_cards()
		if !cards.is_empty() and card != cards.back():
			return false
	return true


## Try to add a card that is being dropped onto this container.
## Returns true if the card was accepted.
func try_add_card(card: Card, target_index: int = -1) -> bool:
	if !can_accept_card(card):
		return false

	var source_container := card.my_card_container

	# Check if the source container allows removing
	if source_container and source_container != self:
		if !source_container.can_remove_card(card):
			return false

	card.reset_borders()

	if self != source_container:
		card.reparent(card_layer)

	if target_index >= 0 and !allow_only_top_card_to_add_or_remove:
		card_layer.move_child(card, target_index)
	else:
		insert_card_by_position(card)
	reorder_child()

	if source_container and source_container != self:
		source_container.reorder_child()

	if source_container != null and source_container != self:
		card.play_audio()

	return true


## Place a card at the correct child index based on its drop position.
func insert_card_by_position(card: Card):
	# Top-only containers always place new cards on top
	if allow_only_top_card_to_add_or_remove:
		card_layer.move_child(card, get_card_count())
		return
	
	if row_count != 1 or !leftmost_card or !rightmost_card:
		return

	var axis = "y" if is_vertical else "x"

	if card.global_position[axis] < leftmost_card.global_position[axis]:
		card_layer.move_child(card, 0)
	elif card.global_position[axis] > rightmost_card.global_position[axis]:
		card_layer.move_child(card, get_card_count())
	
	
func draw_card(_amount : int):
	for i in _amount:
		var new_card = CARD_SCENE.instantiate()
		card_layer.add_child(new_card)
		reorder_child()
		#await get_tree().create_timer(0.2).timeout
	
func _draw() -> void:
	super._draw()
	var d_reg = get_drawable_region_rect()
	#draw_rect(d_reg,Color.WHITE,false,4.0,true)
	if show_label:
		draw_string(FONT,d_reg.position + Vector2(0,-16), container_name + " " + str(get_card_count()) + "/" + str(max_cards) ,HORIZONTAL_ALIGNMENT_CENTER,-1,32,Color.WHITE)

	
func _on_child_order_changed():
	reorder_child()
	
func _process(delta: float) -> void:
	if show_label:
		queue_redraw()
	super._process(delta)
	
	if Input.is_action_just_pressed("create_card"):
		if is_visible_in_tree():
			draw_card(1)
		
	if Input.is_action_just_pressed("remove_card"):
		if is_visible_in_tree():
			var _childs = get_cards()
			if _childs.is_empty() == false:
				var card_to_remove = _childs.back()
				card_layer.remove_child(card_to_remove)
				card_to_remove.remove_card()
				reorder_child()
	
func get_cards() -> Array:
	var _childs = card_layer.get_children()
	var _cards : Array = []
	for child in _childs:
		if child.is_in_group("card"):
			_cards.append(child)
	return _cards
	
func get_card_count() -> int:
	return get_cards().size()


## Only pickable cards receive input (reduces Android input fan-out).
func _refresh_card_input_targets() -> void:
	if !is_inside_tree():
		return
	var cards := get_cards()
	var role := String(get_meta("solitaire_role", ""))
	for i in cards.size():
		var child: Card = cards[i]
		if child is SolitaireCard:
			var sol_card := child as SolitaireCard
			var enabled := false
			match role:
				"stock":
					enabled = false
				"waste", "foundation":
					enabled = (i == cards.size() - 1)
				"tableau":
					enabled = sol_card.is_frontside_visible
				_:
					enabled = true
			sol_card.set_process_input(enabled)
		else:
			child.set_process_input(true)


func reorder_child():
	var child_count = get_card_count()
	var max_fan_angle = 60.0
	
	var angle_per_card = max_fan_angle / (float(max(1,child_count)))
	if row_count != 1:
		angle_per_card = max_fan_angle / (float(max(1,cards_per_row)))
	
	var reg_rect = get_region_rect()
	var reg_size = reg_rect.size
	var cards = get_cards()
	#printerr("child order changed")
	
	if cards.is_empty():
		_refresh_card_input_targets()
		return

	for i in child_count:
		var _child : Card = cards[i]
		var normal_size_y = 96.0
		var normal_size_x = 64.0
		var first_in_row = (i == 0)
		var last_in_row = (i + 1 == child_count)
		
			
		if first_in_row:
			leftmost_card = _child
		
		if last_in_row:
			rightmost_card = _child
		
		if is_vertical:
			if is_stack:
				_child.int_border_up = 0
				_child.int_border_down = 0
				normal_size_y = (size_to_fit_into / child_count) * 2.0
				
				if last_in_row:
					_child.int_border_up = max(96.0,_child.int_border_up)
					_child.int_border_down = max(96.0,_child.int_border_down)
				
				
			else:
				_child.int_border_up = size_to_fit_into / child_count
				_child.int_border_down = size_to_fit_into / child_count
				normal_size_y = (size_to_fit_into / child_count) * 2.0
				
				if last_in_row:
					_child.int_border_up = max(96.0,_child.int_border_up)
					_child.int_border_down = max(96.0,_child.int_border_down)
				
				
				
		else:
			if row_count == 1:
				_child.int_border_right = size_to_fit_into / child_count
				_child.int_border_left = size_to_fit_into / child_count
				normal_size_x = (size_to_fit_into / child_count) * 2.0
			else:
				_child.int_border_right = size_to_fit_into / cards_per_row
				_child.int_border_left = size_to_fit_into / cards_per_row
				normal_size_x = (size_to_fit_into / cards_per_row) * 2.0
				
		
			if last_in_row:
				_child.int_border_right = max(64.0,_child.int_border_right)
				_child.int_border_left = max(64.0,_child.int_border_left)
		
		
		var size_x = (_child.int_border_left + _child.int_border_right)
		var size_y = (_child.int_border_up + _child.int_border_down)
		
		if _child.visual_parts:
			_child.my_card_container = self
			_child.visual_parts.z_index = i
		
		if is_vertical:
			if is_stack:
				_child.default_position = global_position
				if !last_in_row:
					_child.default_position.y -= 96.0
				_child.visual_parts.rotation_degrees = 0
				
			else:
				_child.default_position.y = (i * (2.0 + normal_size_y)) + global_position.y - (((normal_size_y + 2.0) / 2.0) * (child_count - 1) * (int(align_from_center))) - (reg_size.y / 4.0)
				_child.default_position.y -= max(0.0, (192.0 - normal_size_y) / 2.0)
				_child.visual_parts.rotation_degrees = 0
				
				if last_in_row:
					_child.default_position.y += ((size_y + normal_size_y) / 2) - normal_size_y
			
			_child.default_position.x = global_position.x
		else:
			
			var distance_to_mid = (i - (float(child_count - 1)/2.0))
			
			if row_count != 1:
				distance_to_mid = ((float( (i % cards_per_row)))  - ((float(cards_per_row -1)/2.0) * (int(align_from_center))))
			

			_child.visual_parts.rotation_degrees =  distance_to_mid * angle_per_card * int(align_from_center)

			
			
			var child_sqr = child_count * child_count
			
			if row_count == 1:
				child_sqr = cards_per_row * cards_per_row
			
			var y_offset = ((child_sqr / 10.0) - (abs(distance_to_mid) * abs(distance_to_mid)))
			
			if row_count == 1:
				_child.default_position.x = ( (i)  * ( (8.0 + normal_size_x))) + global_position.x - (((normal_size_x + 8.0) / 2.0) * ( child_count - 1) * (int(align_from_center)) )
				_child.default_position.x -= max(0.0, (128.0 - normal_size_x) / 2.0)
				_child.default_position.y = global_position.y - ( (y_offset/10.0) * int(align_from_center))
			else:
				_child.default_position.x = ( (i % cards_per_row)  * ( (8.0 + normal_size_x))) + global_position.x - ( ((normal_size_x + 8.0) / 2.0) * ( cards_per_row - 1) * (int(align_from_center)) )
				_child.default_position.x -= max(0.0, (128.0 - normal_size_x) / 2.0)
				@warning_ignore("integer_division")
				_child.default_position.y = reg_rect.position.y + (96.0) + (200.0 * floori(i / cards_per_row))
				
			if last_in_row:
				_child.default_position.x += ((size_x + normal_size_x) / 2) - normal_size_x

	_refresh_card_input_targets()
