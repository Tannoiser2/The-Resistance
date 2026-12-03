class_name Plancia
extends Control
## La plancia al centro del tavolo: quella originale di Avalon (una per numero di giocatori, con i segnalini
## appoggiati sopra) oppure, per The Resistance, il tabellone delle missioni disegnato con i segnalini originali.

static var _posizioni := {}

var vista: Vista
var S := {}

func _ready() -> void:
	resized.connect(queue_redraw)
	if _posizioni.is_empty():
		var f := FileAccess.open("res://assets/plance.json", FileAccess.READ)
		if f:
			_posizioni = JSON.parse_string(f.get_as_text())

func _draw() -> void:
	if S.is_empty():
		return
	if S["gioco"] == "a":
		_avalon()
	else:
		_resistance()

func _gettone(n: String, centro: Vector2, diametro: float, col := Color.WHITE) -> void:
	var t := vista.img(n)
	var w := diametro
	var h := diametro * t.get_height() / float(t.get_width())
	draw_texture_rect(t, Rect2(centro - Vector2(w, h) / 2.0, Vector2(w, h)), false, col)

func _scritta(t: String, centro: Vector2, dim: int, col: Color, f: String) -> void:
	var fo := vista.font(f)
	var s := fo.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, dim)
	draw_string(fo, centro + Vector2(-s.x / 2.0, s.y * 0.32), t, HORIZONTAL_ALIGNMENT_LEFT, -1, dim, col)

func _avalon() -> void:
	var n: int = S["n"]
	var tex := vista.img("a_plancia%d" % n)
	var sc: float = min(size.x / tex.get_width(), size.y / tex.get_height())
	var dim := Vector2(tex.get_width(), tex.get_height()) * sc
	var o := (size - dim) / 2.0
	draw_texture_rect(tex, Rect2(o, dim), false)
	var P: Dictionary = _posizioni.get(str(n), {})
	if P.is_empty():
		return
	for i in S["esiti"].size():
		var c := o + Vector2(P["imprese"][i][0], P["imprese"][i][1]) * dim
		_gettone("a_segn_ok" if S["esiti"][i] else "a_segn_ko", c, dim.x * 0.158)
	if S["fase"] != "fine" and S["round"] < 5 and S["esiti"].size() <= S["round"]:
		var c := o + Vector2(P["imprese"][S["round"]][0] + 0.066, P["imprese"][S["round"]][1] + 0.098 * dim.x / dim.y) * dim
		_gettone("a_segn_round", c, dim.x * 0.075)
	var r: int = clamp(S["rifiuti"], 0, 4)
	_gettone("a_segn_voti", o + Vector2(P["voti"][r][0], P["voti"][r][1]) * dim, dim.x * 0.085)

func _resistance() -> void:
	var T: Dictionary = vista.T
	var n: int = S["n"]
	var prop := 1.62
	var w: float = min(size.x, size.y * prop)
	var dim := Vector2(w, w / prop)
	var o := (size - dim) / 2.0
	var tex := vista.img("r_tavolo")
	draw_texture_rect_region(tex, Rect2(o, dim), Rect2(tex.get_width() * 0.08, tex.get_height() * 0.06, tex.get_width() * 0.84, tex.get_height() * 0.88))
	draw_rect(Rect2(o, dim), Color(0, 0.03, 0.06, 0.35))
	draw_rect(Rect2(o, dim), T["acc"].darkened(0.3), false, 3.0)
	_scritta("MISSIONI", o + Vector2(dim.x / 2.0, dim.y * 0.085), int(dim.x * 0.036), T["acc"], "Orbitron-Black")
	var squadre: Array = Dati.SQUADRE[n]
	var raggio := dim.x * 0.073
	for i in 5:
		var c := o + Vector2(dim.x * (0.118 + 0.191 * i), dim.y * 0.4)
		var attuale: bool = i == S["round"] and S["fase"] != "fine" and S["esiti"].size() <= i
		draw_circle(c, raggio, Color(0.02, 0.07, 0.1, 0.9))
		draw_arc(c, raggio, 0, TAU, 64, T["acc"] if attuale else T["tenue"].darkened(0.3), 6.0 if attuale else 3.0, true)
		if i < S["esiti"].size():
			_gettone("r_segn_ok" if S["esiti"][i] else "r_segn_ko", c, raggio * 2.05)
		else:
			_scritta(str(squadre[i]), c, int(raggio * 1.1), T["chiaro"] if attuale else T["tenue"], "Orbitron-Black")
		_scritta("MISSIONE %d" % (i + 1), c + Vector2(0, -raggio * 1.32), int(dim.x * 0.019), T["chiaro"] if attuale else T["tenue"], "Orbitron-Bold")
		if i == 3 and n >= 7:
			_scritta("servono 2 sabotaggi", c + Vector2(0, raggio * 1.3), int(dim.x * 0.019), T["male"], "Rajdhani-Bold")
		if attuale:
			_gettone("r_segn_round", c + Vector2(raggio * 0.9, raggio * 0.9), raggio * 0.8)
	var y := o.y + dim.y * 0.8
	_scritta("SQUADRE RESPINTE", Vector2(o.x + dim.x * 0.15, y), int(dim.x * 0.021), T["tenue"], "Orbitron-Bold")
	var rr := dim.x * 0.036
	for i in 5:
		var c := Vector2(o.x + dim.x * (0.34 + 0.092 * i), y)
		draw_circle(c, rr, Color(0.35, 0.05, 0.04, 0.9) if i == 4 else Color(0.02, 0.07, 0.1, 0.9))
		draw_arc(c, rr, 0, TAU, 48, T["male"] if i == 4 else T["tenue"].darkened(0.3), 3.0, true)
		_scritta(str(i + 1), c, int(rr * 1.0), T["chiaro"], "Orbitron-Bold")
		if i == clamp(S["rifiuti"], 0, 4):
			_gettone("r_segn_voti", c, rr * 2.1)
	_scritta("%d giocatori - %d spie" % [n, Dati.CATTIVI[n]], Vector2(o.x + dim.x * 0.87, y), int(dim.x * 0.022), T["chiaro"], "Rajdhani-Bold")
