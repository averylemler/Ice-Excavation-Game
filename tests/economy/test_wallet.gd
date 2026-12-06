extends TestCase
## Sell math and wallet history (features/economy/wallet_state.gd).


func test_sell_value_whole_litres() -> void:
	var sale: Vector2 = WalletState.sell_value(40.0, 1.0)
	check_eq(int(sale.x), 40, "40 L at $1 = $40")
	check_near(sale.y, 40.0, 0.0001, "uses all 40 L")


func test_sell_value_keeps_fraction_in_pack() -> void:
	var sale: Vector2 = WalletState.sell_value(10.7, 1.0)
	check_eq(int(sale.x), 10, "rounds money down")
	check_near(sale.y, 10.0, 0.0001, "leaves 0.7 L in the pack")


func test_sell_value_with_price() -> void:
	var sale: Vector2 = WalletState.sell_value(10.0, 2.5)
	check_eq(int(sale.x), 25, "10 L at $2.50 = $25")
	check_near(sale.y, 10.0, 0.0001, "uses all litres")


func test_sell_value_empty_pack() -> void:
	check_eq(WalletState.sell_value(0.0, 1.0), Vector2.ZERO, "nothing to sell")
	check_eq(WalletState.sell_value(0.5, 1.0).x, 0.0, "half a litre is worth $0")


func test_history_is_capped() -> void:
	var wallet: WalletState = WalletState.new()
	for i: int in WalletState.HISTORY_SIZE + 10:
		wallet.change(1, &"test")
	check_eq(wallet.money, WalletState.HISTORY_SIZE + 10, "money adds up")
	check_eq(wallet.history.size(), WalletState.HISTORY_SIZE, "history capped")
