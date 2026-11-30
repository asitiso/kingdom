extends RefCounted

const Game = preload("res://scripts/game.gd")

static func after_preparation(game: Game) -> void:
	var deadline := Time.get_ticks_msec() + 5000
	while (is_instance_valid(game.modal) and game.modal.name == Game.BATTLE_PREPARATION_MODAL
			and Time.get_ticks_msec() < deadline):
		await game.get_tree().process_frame
