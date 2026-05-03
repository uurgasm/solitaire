extends Card


@export var suit : int = 0
@export var power : int = 0


var suits = ["hearts","spades","diamonds","clubs"]


func _ready() -> void:
	super._ready()
	set_suit_and_power()


func set_suit_and_power():
	var face : AnimatedSprite2D = frontside_node
	face.animation = suits[suit]
	face.frame = power
