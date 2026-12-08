class_name Format
## Text formatting helpers for UI. Must NOT contain game logic.


## 1234567 -> "$1,234,567"
static func money(amount: int) -> String:
	var digits: String = str(absi(amount))
	var out: String = ""
	for i: int in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return ("-$" if amount < 0 else "$") + out


## Dollars with cents when under $100 ("$0.50", "$17.50"), else money().
static func money_cents(amount: float) -> String:
	if absf(amount) >= 100.0:
		return money(roundi(amount))
	return "$%.2f" % amount
