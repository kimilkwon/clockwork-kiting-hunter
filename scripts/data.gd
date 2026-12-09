class_name Data
## Tables shared by the hunt (game.gd) and the menu screens (menu.gd / meta.gd).
## Ported from web/index.html; keep the two in step when a value changes.

## The three classes. m = multipliers / additions applied to the hunter at the start of a hunt.
const CLASSES := [
	{ "k": "watch", "n": "시계공", "sub": "태엽 석궁 · 균형 잡힌 사수",
		"sk": ["wave", "pillar", "part", "trumpet", "sling", "wings"], "m": {} },
	{ "k": "shep", "n": "대장장이", "sub": "쇠구슬 물매 · 느리지만 묵직한 돌, 맞은 자리 주변까지 피해",
		"sk": ["rod", "pasture", "flock", "five", "anoint", "waters"], "m": { "rate": 1.5, "dmg": 1.7, "range": 0.9, "hp": 3, "splash": 14 } },
	{ "k": "torch", "n": "점등원", "sub": "불화살 · 사거리는 짧지만 두 발씩 빠르게",
		"sk": ["jar", "hail", "bush", "chariot", "coal", "whirl"], "m": { "rate": 0.85, "dmg": 0.8, "range": 0.85, "shots": 1, "spd": 1.08 } },
]

## Strategy skills: never used automatically. Icon = assets/icons/<key>.png
const STRAT := {
	"wave": { "n": "충격파", "cd": 18.0, "d": "물결 3연발 · 적을 뚫지 않고 벽까지 밀어내며 계속 피해" },
	"pillar": { "n": "불기둥", "cd": 22.0, "d": "앞에 불기둥을 세운다 · 6초간 적이 지나가지 못하고 닿으면 불탄다" },
	"part": { "n": "바람 가르기", "cd": 20.0, "d": "앞쪽 적을 양옆으로 갈라 밀어내고 3초간 길을 연다" },
	"trumpet": { "n": "증기 경적", "cd": 26.0, "d": "주변의 모든 적이 멈추고 적의 탄환이 사라진다" },
	"sling": { "n": "강철 탄환", "cd": 16.0, "d": "가장 강한 적 하나에게 돌 하나 · 아주 큰 피해와 기절" },
	"wings": { "n": "바람 장막", "cd": 28.0, "d": "4초간 피해를 받지 않고 다가오는 적을 밀어낸다" },
	"rod": { "n": "휘둘러 치기", "cd": 14.0, "d": "주변의 적을 멀리 쳐내고 피해를 준다" },
	"pasture": { "n": "수리 구역", "cd": 26.0, "d": "6초간 수리 구역을 편다 · 그 안에서 체력이 차오르고 적은 느려진다" },
	"flock": { "n": "미끼 인형", "cd": 22.0, "d": "5초간 태엽 인형이 적을 대신 끌어들인다 · 인형을 치던 적은 다친다" },
	"five": { "n": "연속 투석", "cd": 18.0, "d": "가장 강한 적 다섯에게 돌 하나씩 · 큰 피해와 기절" },
	"anoint": { "n": "전투 함성", "cd": 30.0, "d": "6초간 공격력 2배, 공격 속도 +60%" },
	"waters": { "n": "증기 안개", "cd": 24.0, "d": "5초간 모든 적이 느려지고 적의 탄환이 사라진다" },
	"jar": { "n": "화염병", "cd": 14.0, "d": "화염병을 던져 주변을 불로 덮는다 · 큰 피해" },
	"hail": { "n": "화염 비", "cd": 20.0, "d": "하늘에서 불이 열 번 떨어진다" },
	"bush": { "n": "화염 포탑", "cd": 24.0, "d": "8초간 스스로 불을 쏘는 포탑을 세운다" },
	"chariot": { "n": "화염 돌진", "cd": 18.0, "d": "무적으로 돌진하며 지나간 길을 3초간 불태운다" },
	"coal": { "n": "폭발 화살", "cd": 22.0, "d": "다음 12번의 사격이 맞은 자리에서 터진다" },
	"whirl": { "n": "불 회오리", "cd": 24.0, "d": "4초간 적을 끌어당겨 태우는 회오리를 세운다" },
}

## Gear. An item is { "s": slot, "g": grade 0-4, "lv": 0-EMAX }. Value in % = b[g] * (1 + k * lv), rounded.
const SLOTS := {
	"weapon": { "n": "무기", "ic": "dmg", "st": "공격력", "b": [10, 16, 24, 35, 50], "k": 0.2 },
	"armor": { "n": "갑옷", "ic": "armor", "st": "피해 막기", "b": [6, 9, 13, 18, 24], "k": 0.15 },
	"helm": { "n": "투구", "ic": "helm", "st": "경험치", "b": [8, 12, 18, 26, 36], "k": 0.2 },
	"boots": { "n": "신발", "ic": "spd", "st": "이동 속도", "b": [3, 5, 7, 10, 14], "k": 0.15 },
}
const GRADES := [["브론즈", "#c98a4e"], ["실버", "#c0cbdc"], ["골드", "#ffcd75"], ["플래티넘", "#73eff7"], ["다이아", "#e6a8ff"]]
const EMAX := 21
const BAG := 20

## Opened one at a time, each time a chapter >= 5 is cleared. "s:n" = n-th strategy skill of every class, "m:key" = a machine.
const UNLOCK := ["s:1", "m:snip", "s:2", "m:claw", "s:3", "m:hammer", "s:4", "m:screw", "s:5", "m:knight", "m:mine"]

## Palette used across the UI.
const C_INK := Color("#1a1c2c")
const C_PAPER := Color("#f4f4f4")
const C_GOLD := Color("#ffcd75")
const C_RED := Color("#b13e53")
const C_GREEN := Color("#38b764")
const C_PANEL := Color("#29366f")
const C_DIM := Color("#b9c4d8")

static func item_val(it: Dictionary) -> int:
	var sl: Dictionary = SLOTS[it.s]
	return int(round(sl.b[it.g] * (1.0 + sl.k * it.lv)))

static func item_name(it: Dictionary) -> String:
	return GRADES[it.g][0] + " " + SLOTS[it.s].n + ((" +" + str(it.lv)) if it.lv > 0 else "")

static func item_sell(it: Dictionary) -> int:
	return 5 * (it.g + 1) * (1 + it.lv)
