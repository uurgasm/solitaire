extends Control

@onready var solitaire_root: Node = $SubViewportContainer/SubViewport/solitaire
@onready var stock: CardContainer = solitaire_root.get_node("deck")
@onready var waste: CardContainer = solitaire_root.get_node("pile")
@onready var foundation_hearts: CardContainer = solitaire_root.get_node("hearts")
@onready var foundation_spades: CardContainer = solitaire_root.get_node("spades")
@onready var foundation_diamonds: CardContainer = solitaire_root.get_node("diamonds")
@onready var foundation_clubs: CardContainer = solitaire_root.get_node("clubs")

@onready var tableaux: Array[CardContainer] = [
	solitaire_root.get_node("container1"),
	solitaire_root.get_node("container2"),
	solitaire_root.get_node("container3"),
	solitaire_root.get_node("container4"),
	solitaire_root.get_node("container5"),
	solitaire_root.get_node("container6"),
	solitaire_root.get_node("container7")
]

var _is_dealing: bool = false
var _is_restarting: bool = false
const DEAL_STEP_SECONDS := 0.06



func _ready() -> void:
	randomize()
	_setup_container_roles()
	_connect_signals()
	_start_new_game.call_deferred()


func _setup_container_roles() -> void:
	stock.set_meta("solitaire_role", "stock")
	waste.set_meta("solitaire_role", "waste")
	foundation_hearts.set_meta("solitaire_role", "foundation")
	foundation_hearts.set_meta("foundation_suit", 0)
	foundation_spades.set_meta("solitaire_role", "foundation")
	foundation_spades.set_meta("foundation_suit", 1)
	foundation_diamonds.set_meta("solitaire_role", "foundation")
	foundation_diamonds.set_meta("foundation_suit", 2)
	foundation_clubs.set_meta("solitaire_role", "foundation")
	foundation_clubs.set_meta("foundation_suit", 3)
	for tableau in tableaux:
		tableau.set_meta("solitaire_role", "tableau")


func _connect_signals() -> void:
	stock.interactable_clicked.connect(_on_stock_clicked)
	for container in _all_containers():
		container.card_layer.child_order_changed.connect(_on_any_pile_changed)


func _unhandled_input(event: InputEvent) -> void:
	if !(event is InputEventMouseButton):
		return
	var mouse_event := event as InputEventMouseButton
	if !mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return
	if stock.is_point_in_region(get_global_mouse_position()):
		_on_stock_clicked(true)


func _all_containers() -> Array[CardContainer]:
	return [
		stock,
		waste,
		foundation_hearts,
		foundation_spades,
		foundation_diamonds,
		foundation_clubs
	] + tableaux


func _start_new_game() -> void:
	_is_dealing = true
	_clear_all_cards()
	var deck_data := _create_shuffled_deck_data()
	await _deal_tableau(deck_data)
	_fill_stock(deck_data)
	_is_dealing = false


func _clear_all_cards() -> void:
	for container in _all_containers():
		for card in container.get_cards():
			card.remove_card()
		container.reorder_child()


func _create_shuffled_deck_data() -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	for suit in range(4):
		for power in range(13):
			cards.append({"suit": suit, "power": power})
	cards.shuffle()
	return cards


func _create_card(data: Dictionary, face_up: bool) -> SolitaireCard:
	var card := stock.CARD_SCENE.instantiate() as SolitaireCard
	card.suit = int(data.get("suit", 0))
	card.power = int(data.get("power", 0))
	card.is_frontside_visible = face_up
	return card


func _deal_tableau(deck_data: Array[Dictionary]) -> void:
	for col in range(tableaux.size()):
		for row in range(col + 1):
			var card_data = deck_data.pop_back()
			var face_up := row == col
			await _deal_card_to_container(tableaux[col], card_data, face_up)
		tableaux[col].reorder_child()


func _fill_stock(deck_data: Array[Dictionary]) -> void:
	while !deck_data.is_empty():
		var card_data = deck_data.pop_back()
		var card := _create_card(card_data, false)
		stock.card_layer.add_child(card)
	stock.reorder_child()


func _deal_card_to_container(target_container: CardContainer, card_data: Dictionary, face_up: bool) -> void:
	var card := _create_card(card_data, face_up)
	target_container.card_layer.add_child(card)
	card.default_position = stock.global_position
	card.global_position = stock.global_position
	if card.visual_parts:
		card.visual_parts.global_position = stock.global_position
	target_container.reorder_child()
	await get_tree().create_timer(DEAL_STEP_SECONDS).timeout


func _on_stock_clicked(pressed: bool) -> void:
	if !pressed:
		return
	if stock.get_card_count() > 0:
		_draw_from_stock()
		return
	_recycle_waste_to_stock()


func _draw_from_stock() -> void:
	var cards := stock.get_cards()
	if cards.is_empty():
		return
	var top_card := cards.back() as SolitaireCard
	if top_card == null:
		return
	top_card.is_frontside_visible = true
	top_card.frontside_node.visible = true
	top_card.set_card_color(top_card.card_frontside_color)
	# Stock->waste is a scripted draw action, not a drag/drop move.
	top_card.reparent(waste.card_layer)
	waste.reorder_child()
	stock.reorder_child()


func _recycle_waste_to_stock() -> void:
	var waste_cards := waste.get_cards()
	while !waste_cards.is_empty():
		var top_card := waste_cards.pop_back() as SolitaireCard
		if top_card == null:
			continue
		top_card.is_frontside_visible = false
		top_card.frontside_node.visible = false
		top_card.set_card_color(top_card.card_backside_color)
		top_card.reparent(stock.card_layer)
	stock.reorder_child()
	waste.reorder_child()


func _on_any_pile_changed() -> void:
	if _is_dealing or _is_restarting:
		return
	_reveal_tableau_tops()
	_check_win_condition()


func _reveal_tableau_tops() -> void:
	for tableau in tableaux:
		if !is_instance_valid(tableau):
			continue
		var cards := tableau.get_cards()
		if cards.is_empty():
			continue
		var top_card := cards.back() as SolitaireCard
		if top_card != null and is_instance_valid(top_card) and !top_card.is_frontside_visible:
			top_card.flip_card()


func _check_win_condition() -> void:
	var total := foundation_hearts.get_card_count()
	total += foundation_spades.get_card_count()
	total += foundation_diamonds.get_card_count()
	total += foundation_clubs.get_card_count()
	if total == 52:
		print("You win!")


func _on_button_restart_pressed() -> void:
	if _is_restarting:
		return
	_is_restarting = true
	_halt_runtime_nodes_for_restart()
	await get_tree().process_frame
	get_tree().reload_current_scene()


func _halt_runtime_nodes_for_restart() -> void:
	for container in _all_containers():
		if container == null:
			continue
		container.set_block_signals(true)
		container.set_process(false)
		container.set_process_input(false)
		container.set_process_unhandled_input(false)
		container.set_physics_process(false)
		for card in container.get_cards():
			if card == null:
				continue
			card.set_block_signals(true)
			card.set_process(false)
			card.set_process_input(false)
			card.set_process_unhandled_input(false)
			card.set_physics_process(false)
