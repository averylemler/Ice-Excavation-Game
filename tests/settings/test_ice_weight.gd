extends TestCase
## Ice is shown in pounds by default, kilograms if picked in Settings, always
## as whole numbers (Avery). Messages from the host show in the reader's unit.

var _old_unit: int = 0


func before_each() -> void:
	_old_unit = GameSettings.current().weight_unit


func after_each() -> void:
	GameSettings.current().weight_unit = _old_unit


func test_pounds_by_default() -> void:
	check_eq(GameSettings.CONFIG.default_weight_unit, IceWeight.LBS, "a new player sees pounds")
	GameSettings.current().weight_unit = IceWeight.LBS
	check_eq(IceWeight.text(240.0), "485 lbs", "a 240 L pack weighs 485 lbs")
	check_eq(IceWeight.of(12.3, 240.0), "25 / 485 lbs", "pack line rounds to whole pounds")


func test_kilograms_when_picked() -> void:
	GameSettings.current().weight_unit = IceWeight.KG
	check_eq(IceWeight.text(240.0), "220 kg", "a 240 L pack weighs 220 kg")
	check_eq(IceWeight.per_unit_name(), "kg", "prices per kg")
	check_near(IceWeight.price_per_unit(0.5), 0.5 / 0.917, 0.001, "price per kg from price per litre")


func test_pounds_round_trip() -> void:
	check_near(IceWeight.lbs(IceWeight.litres_from_lbs(1000.0)), 1000.0, 0.001, "1000 lbs back and forth")


func test_messages_use_the_readers_unit() -> void:
	var message: String = "The polar bear bought %s of ice for $%d" % [IceWeight.tag(240.0), 120]
	GameSettings.current().weight_unit = IceWeight.LBS
	check_eq(IceWeight.expand(message), "The polar bear bought 485 lbs of ice for $120", "pounds here")
	GameSettings.current().weight_unit = IceWeight.KG
	check_eq(IceWeight.expand(message), "The polar bear bought 220 kg of ice for $120", "kilograms on a friend's PC")
	check_eq(IceWeight.expand("no ice here"), "no ice here", "other messages untouched")
