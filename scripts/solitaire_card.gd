extends Card
class_name SolitaireCard


@export_range(0, 3) var suit : int = 0
@export_range(0, 12) var power : int = 0


var suits = ["hearts","spades","diamonds","clubs"]


func _ready() -> void:
	super._ready()
	frontside_node.visible = is_frontside_visible
	set_card_color(card_frontside_color if is_frontside_visible else card_backside_color)
	set_suit_and_power()


func set_suit_and_power():
	var face : AnimatedSprite2D = frontside_node
	face.animation = suits[suit]
	face.frame = power


func get_rank() -> int:
	return power + 1


func is_red() -> bool:
	return suit == 0 or suit == 2


func is_black() -> bool:
	return !is_red()


func _on_interactable_clicked(x):
	if !is_frontside_visible and x:
		return
	if x and _try_auto_move_to_foundation():
		return
	super._on_interactable_clicked(x)


func _try_auto_move_to_foundation() -> bool:
	var source_container := my_card_container
	if source_container == null:
		return false
	if String(source_container.get_meta("solitaire_role", "")) == "stock":
		return false
	var source_cards := source_container.get_cards()
	if source_cards.is_empty() or source_cards.back() != self:
		return false
	for container in get_tree().get_nodes_in_group("card_container"):
		var target := container as CardContainer
		if target == null:
			continue
		if String(target.get_meta("solitaire_role", "")) != "foundation":
			continue
		if int(target.get_meta("foundation_suit", -1)) != suit:
			continue
		if target.try_add_card(self):
			target.reorder_child()
			if source_container and source_container != target:
				source_container.reorder_child()
			return true
		return false
	return false
