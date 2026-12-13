extends RefCounted
const IDS = ["PWR", "SPD", "END", "FOC", "MND", "KNO", "DEX", "INS"]
const BASE = 10
const CAP = 100
const MAX_LEVEL = 100
static func budget(level: int) -> int:
	var total := 0
	for n in range(2, clampi(level, 1, MAX_LEVEL) + 1):
		total += 5 + mini(4, floori(float(n - 1) / 20.0))
	return total
static func cost(value: int) -> int:
	var total := 0
	for n in range(BASE + 1, clampi(value, BASE, CAP) + 1):
		total += 1 if n <= 30 else (2 if n <= 50 else (3 if n <= 70 else (4 if n <= 90 else 5)))
	return total
