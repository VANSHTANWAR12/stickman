extends Node2D

func _ready() -> void:
	load_selected_fighters()


func load_selected_fighters() -> void:

	var sprite1 = $player1/AnimatedSprite2D
	var sprite2 = $player2/AnimatedSprite2D

	if FighterSelection.player1_frames != null:
		sprite1.sprite_frames = FighterSelection.player1_frames
		sprite1.play("idle")

	if FighterSelection.player2_frames != null:
		sprite2.sprite_frames = FighterSelection.player2_frames
		sprite2.play("idle")

	print("Player 1: ", FighterSelection.player1_character)
	print("Player 2: ", FighterSelection.player2_character)
