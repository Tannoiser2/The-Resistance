class_name Vista
extends Control
## Tutto quello che si vede sulla TV: menu, sala d'attesa, tavolo. Si ridisegna a ogni cambiamento.

const TEMI := {
	"r": {
		"titolo": "Orbitron-Black", "forte": "Orbitron-Bold", "testo": "Rajdhani-SemiBold", "grasso": "Rajdhani-Bold",
		"acc": Color("4fd6d0"), "male": Color("e0483c"), "chiaro": Color("e6f3f5"), "tenue": Color("8fb0b8"),
		"fondo": Color(0.02, 0.05, 0.08, 0.9), "fondo2": Color(0.05, 0.12, 0.16, 0.92), "raggio": 4, "sfondo": "r_sfondo", "velo": Color(0, 0.02, 0.05, 0.35),
	},
	"a": {
		"titolo": "Cinzel-Black", "forte": "Cinzel-Bold", "testo": "Almendra-Regular", "grasso": "Almendra-Bold",
		"acc": Color("e2b24a"), "male": Color("c8402e"), "chiaro": Color("f6ecd6"), "tenue": Color("c9b48a"),
		"fondo": Color(0.1, 0.065, 0.035, 0.92), "fondo2": Color(0.2, 0.13, 0.06, 0.94), "raggio": 16, "sfondo": "a_sfondo", "velo": Color(0.05, 0.02, 0, 0.45),
	},
}

var main
var _font := {}
var _img := {}
var _qr_testo := ""
var _qr_tex: Texture2D = null
var T := {}

func font(n: String) -> Font:
	if not _font.has(n):
		_font[n] = load("res://assets/font/%s.ttf" % n)
	return _font[n]

func img(n: String) -> Texture2D:
	if not _img.has(n):
		_img[n] = load("res://assets/img/%s.webp" % n)
	return _img[n]

# ------------------------------------------------------------------ mattoni
func testo(t: String, dim: int, col: Color, f: String, larg := 0.0, allinea := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font(f))
	l.add_theme_font_size_override("font_size", dim)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = allinea
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if larg > 0.0:
		# testo su più righe solo dentro una larghezza minima garantita (mai lettere in colonna)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = larg
	else:
		l.clip_text = false
	return l

func stile(col: Color, bordo: Color, spess := 2, raggio := -1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.border_color = bordo
	s.set_border_width_all(spess)
	s.set_corner_radius_all(int(T["raggio"]) if raggio < 0 else raggio)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s

func pannello(col = null, bordo = null, spess := 2) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", stile(T["fondo"] if col == null else col, T["acc"].darkened(0.35) if bordo == null else bordo, spess))
	return p

func bottone(t: String, dim: int, azione: Callable, acceso := true) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_override("font", font(T["forte"]))
	b.add_theme_font_size_override("font_size", dim)
	b.add_theme_color_override("font_color", T["chiaro"])
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", T["tenue"].darkened(0.4))
	b.add_theme_stylebox_override("normal", stile(T["acc"].darkened(0.62), T["acc"], 3))
	b.add_theme_stylebox_override("hover", stile(T["acc"].darkened(0.45), T["acc"].lightened(0.3), 3))
	b.add_theme_stylebox_override("pressed", stile(T["acc"].darkened(0.3), Color.WHITE, 3))
	b.add_theme_stylebox_override("disabled", stile(T["fondo"], T["tenue"].darkened(0.5), 2))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.disabled = not acceso
	b.custom_minimum_size = Vector2(dim * 6, dim * 2.1)
	b.pressed.connect(azione)
	return b

func figura(n: String, alt: float, larg := 0.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = img(n)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tex := t.texture
	var w := alt * tex.get_width() / float(tex.get_height()) if larg <= 0.0 else larg
	t.custom_minimum_size = Vector2(w, alt)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func scatola(verticale: bool, spazio := 12) -> BoxContainer:
	var b: BoxContainer = VBoxContainer.new() if verticale else HBoxContainer.new()
	b.add_theme_constant_override("separation", spazio)
	return b

func margine(c: Control, m: int) -> MarginContainer:
	var mc := MarginContainer.new()
	for lato in ["left", "right", "top", "bottom"]:
		mc.add_theme_constant_override("margin_" + lato, m)
	mc.add_child(c)
	return mc

func _sfondo(n: String, velo: Color) -> void:
	var s := TextureRect.new()
	s.texture = img(n)
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(s)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := ColorRect.new()
	v.color = velo
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func ridisegna() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	T = TEMI[main.gioco]
	match main.schermo:
		"menu":
			_menu()
		"sala":
			_sala()
		"tavolo":
			_tavolo()

# ------------------------------------------------------------------ menu
func _menu() -> void:
	T = TEMI["r"]
	var s := ColorRect.new()
	s.color = Color(0.02, 0.025, 0.035)
	add_child(s)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := scatola(true, 26)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var m := margine(v, 40)
	add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_child(testo("A QUALE GIOCO GIOCHIAMO?", 62, Color("f2f2f2"), "Orbitron-Black", 0, HORIZONTAL_ALIGNMENT_CENTER))
	var h := scatola(false, 50)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	for g in ["r", "a"]:
		T = TEMI[g]
		var info: Dictionary = Dati.GIOCHI[g]
		var b := Button.new()
		b.custom_minimum_size = Vector2(820, 700)
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", stile(T["fondo"], T["acc"].darkened(0.2), 4))
		b.add_theme_stylebox_override("hover", stile(T["fondo2"], T["acc"].lightened(0.2), 6))
		b.add_theme_stylebox_override("pressed", stile(T["fondo2"], Color.WHITE, 6))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.pressed.connect(main.scegli_gioco.bind(g))
		var c := scatola(true, 10)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cop := TextureRect.new()
		cop.texture = img(g + "_copertina")
		cop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cop.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cop.custom_minimum_size = Vector2(700, 400)
		cop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(cop)
		c.add_child(testo(info["titolo"].to_upper(), 58, T["acc"], T["titolo"], 0, HORIZONTAL_ALIGNMENT_CENTER))
		var sotto := "Fantascienza: la Resistenza contro le Spie del governo" if g == "r" else "Ciclo arturiano: i cavalieri di Artù contro gli sgherri di Mordred"
		c.add_child(testo(sotto, 30, T["chiaro"], T["testo"], 700, HORIZONTAL_ALIGNMENT_CENTER))
		c.add_child(testo("da 5 a 10 giocatori", 26, T["tenue"], T["testo"], 0, HORIZONTAL_ALIGNMENT_CENTER))
		var mm := margine(c, 22)
		mm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(mm)
		mm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.add_child(b)
	T = TEMI["r"]
	var giu := scatola(false, 30)
	giu.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(giu)
	if not main.salvato.is_empty():
		var nome_g: String = Dati.GIOCHI[str(main.salvato.get("gioco", "r"))]["titolo"]
		giu.add_child(bottone("RIPRENDI LA PARTITA DI %s" % nome_g.to_upper(), 30, main.riprendi))
	giu.add_child(testo("La TV fa da tavolo, ognuno gioca dal proprio telefono: identità e voti restano segreti.", 28, Color("9fb0b8"), "Rajdhani-SemiBold"))
	if main.errore != "":
		v.add_child(testo("Rete non disponibile: " + main.errore, 24, Color("e0483c"), "Rajdhani-SemiBold", 1400, HORIZONTAL_ALIGNMENT_CENTER))

# ------------------------------------------------------------------ sala d'attesa
func _qr() -> Texture2D:
	var url: String = main.rete.url
	if url == _qr_testo and _qr_tex != null:
		return _qr_tex
	var s: String = main.rete.qr(url)
	var n := int(round(sqrt(float(s.length()))))
	if n < 10:
		return null
	var q := 4
	var im := Image.create(n + q * 2, n + q * 2, false, Image.FORMAT_RGB8)
	im.fill(Color.WHITE)
	for y in n:
		for x in n:
			if s[y * n + x] == "1":
				im.set_pixel(x + q, y + q, Color.BLACK)
	im.resize((n + q * 2) * 8, (n + q * 2) * 8, Image.INTERPOLATE_NEAREST)
	_qr_testo = url
	_qr_tex = ImageTexture.create_from_image(im)
	return _qr_tex

func _sala() -> void:
	_sfondo(T["sfondo"], T["velo"])
	var info: Dictionary = Dati.GIOCHI[main.gioco]
	var h := scatola(false, 26)
	var m := margine(h, 30)
	add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# --- sinistra: come si entra
	var ps := pannello()
	ps.custom_minimum_size.x = 470
	var vs := scatola(true, 14)
	vs.alignment = BoxContainer.ALIGNMENT_CENTER
	ps.add_child(vs)
	vs.add_child(testo("ENTRA DAL TELEFONO", 38, T["acc"], T["forte"], 0, HORIZONTAL_ALIGNMENT_CENTER))
	var qt := _qr()
	if qt != null:
		var tr := TextureRect.new()
		tr.texture = qt
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(410, 410)
		vs.add_child(tr)
		vs.add_child(testo("Inquadra il codice con la fotocamera", 28, T["chiaro"], T["testo"], 420, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		vs.add_child(testo("Collegamento in corso..." if main.rete.web else "La stanza online si apre nella versione web: qui puoi provare con i giocatori finti.", 28, T["chiaro"], T["testo"], 420, HORIZONTAL_ALIGNMENT_CENTER))
	if main.rete.codice != "":
		vs.add_child(testo("oppure apri la pagina del gioco e scrivi", 24, T["tenue"], T["testo"], 420, HORIZONTAL_ALIGNMENT_CENTER))
		vs.add_child(testo(main.rete.codice, 110, T["chiaro"], T["titolo"], 0, HORIZONTAL_ALIGNMENT_CENTER))
	if main.errore != "":
		vs.add_child(testo("Rete non disponibile: " + main.errore, 22, T["male"], T["testo"], 420, HORIZONTAL_ALIGNMENT_CENTER))
	h.add_child(ps)

	# --- centro: giocatori
	var pc := pannello()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vc := scatola(true, 14)
	pc.add_child(vc)
	vc.add_child(testo(info["titolo"].to_upper(), 66, T["acc"], T["titolo"], 0, HORIZONTAL_ALIGNMENT_CENTER))
	var gg: Array = main.giocatori_sala()
	var n := gg.size()
	var riga := "GIOCATORI: %d" % n
	if n < 5:
		riga += "  (ne servono almeno 5)"
	elif n <= 10:
		riga += "  -  %d %s" % [Dati.CATTIVI[n], info["male"].to_lower()]
	vc.add_child(testo(riga, 32, T["chiaro"], T["grasso"], 0, HORIZONTAL_ALIGNMENT_CENTER))
	var griglia := GridContainer.new()
	griglia.columns = 2
	griglia.add_theme_constant_override("h_separation", 14)
	griglia.add_theme_constant_override("v_separation", 10)
	griglia.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vc.add_child(griglia)
	for i in 10:
		var cella := pannello(T["fondo2"] if i < n else Color(0, 0, 0, 0.25), T["acc"].darkened(0.3) if i < n else T["tenue"].darkened(0.6), 2)
		cella.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cella.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cella.custom_minimum_size = Vector2(300, 64)
		var hc := scatola(false, 10)
		cella.add_child(hc)
		if i < n:
			var nm := testo(gg[i]["nome"], 36, T["chiaro"], T["grasso"])
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm.clip_text = true
			nm.custom_minimum_size.x = 150
			hc.add_child(nm)
			if gg[i]["bot"]:
				hc.add_child(testo("finto", 24, T["tenue"], T["testo"]))
			else:
				var x := bottone("TOGLI", 18, main.togli_giocatore.bind(int(gg[i]["slot"])))
				x.custom_minimum_size = Vector2(96, 44)
				hc.add_child(x)
		else:
			var vuoto := testo("posto libero", 26, T["tenue"].darkened(0.3), T["testo"])
			vuoto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hc.add_child(vuoto)
		griglia.add_child(cella)
	var hb := scatola(false, 14)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vc.add_child(hb)
	for dati in [["AGGIUNGI FINTO", main.cambia_finti.bind(1), n < 10], ["TOGLI FINTO", main.cambia_finti.bind(-1), main.finti > 0], ["CAMBIA GIOCO", main.torna_al_menu, true]]:
		var bb := bottone(dati[0], 17, dati[1], dati[2])
		bb.custom_minimum_size = Vector2(200, 52)
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bb.clip_text = true
		hb.add_child(bb)
	var via := bottone("INIZIA LA PARTITA", 44, main.inizia, main.puo_iniziare())
	via.custom_minimum_size = Vector2(640, 110)
	via.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vc.add_child(via)
	h.add_child(pc)

	# --- destra: ruoli e opzioni (le carte sono i comandi)
	var pd := pannello()
	pd.custom_minimum_size.x = 560
	var vd := scatola(true, 10)
	pd.add_child(vd)
	vd.add_child(testo("RUOLI SPECIALI", 36, T["acc"], T["forte"], 0, HORIZONTAL_ALIGNMENT_CENTER))
	vd.add_child(testo("Tocca una carta per aggiungerla o toglierla", 24, T["tenue"], T["testo"], 500, HORIZONTAL_ALIGNMENT_CENTER))
	var gr := GridContainer.new()
	gr.columns = 3
	gr.add_theme_constant_override("h_separation", 10)
	gr.add_theme_constant_override("v_separation", 10)
	gr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vd.add_child(gr)
	var o: Dictionary = main.opz[main.gioco]
	for r in ["merlino", "parsifal", "assassino", "morgana", "mordred", "oberon"]:
		gr.add_child(_carta_scelta(info["ruoli"][r]["img"], r in o["ruoli"], main.cambia_opzione.bind(r), 212))
	var ho := scatola(false, 12)
	ho.alignment = BoxContainer.ALIGNMENT_CENTER
	vd.add_child(ho)
	var vo := scatola(true, 2)
	vo.add_child(_carta_scelta("a_dama" if main.gioco == "a" else "r_inquisitore", o["dama"], main.cambia_opzione.bind("dama"), 150))
	vo.add_child(testo(info["dama"].to_upper(), 22, T["acc"] if o["dama"] else T["tenue"], T["forte"], 0, HORIZONTAL_ALIGNMENT_CENTER))
	ho.add_child(vo)
	if main.gioco == "r":
		var vt := scatola(true, 2)
		vt.add_child(_carta_scelta("r_trama_capo", o["trame"], main.cambia_opzione.bind("trame"), 150))
		vt.add_child(testo("CARTE TRAMA", 22, T["acc"] if o["trame"] else T["tenue"], T["forte"], 0, HORIZONTAL_ALIGNMENT_CENTER))
		ho.add_child(vt)
	h.add_child(pd)

func _carta_scelta(n: String, attiva: bool, azione: Callable, alt: float) -> Button:
	var b := Button.new()
	var tex := img(n)
	b.custom_minimum_size = Vector2(alt * tex.get_width() / float(tex.get_height()) + 12, alt + 12)
	b.add_theme_stylebox_override("normal", stile(Color(0, 0, 0, 0.3), T["acc"] if attiva else Color(0, 0, 0, 0), 5, 8))
	b.add_theme_stylebox_override("hover", stile(Color(1, 1, 1, 0.08), T["acc"].lightened(0.3), 5, 8))
	b.add_theme_stylebox_override("pressed", stile(Color(1, 1, 1, 0.15), Color.WHITE, 5, 8))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(azione)
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.modulate = Color.WHITE if attiva else Color(0.38, 0.38, 0.42)
	b.add_child(t)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	return b

# ------------------------------------------------------------------ tavolo
func _stato_testo(S: Dictionary) -> String:
	var m: Motore = main.motore
	var att := []
	for i in m.in_attesa():
		att.append(m.nome(i))
	var chi := ", ".join(att)
	match S["fase"]:
		"ruoli":
			return "Guardate in segreto la vostra identità sul telefono"
		"trama":
			match S["passo"]:
				"dai", "subito":
					return "Carte Trama: tocca a %s" % chi
				_:
					return "Carta Trama: decide %s" % chi
		"squadra":
			return "%s sceglie %d giocatori per la squadra" % [m.nome(S["leader"]), m.dimensione()]
		"voto":
			return "Votate la squadra dal telefono"
		"esito_voto":
			return "Ecco i voti"
		"missione":
			return "La squadra è in missione" if S["gioco"] == "r" else "La squadra affronta l'impresa"
		"esito_missione":
			return "Le carte giocate"
		"dama":
			return "%s usa %s" % [m.nome(S["dama"]), "la Dama del Lago" if S["gioco"] == "a" else "l'Inquisitore"]
		"assassinio":
			return "L'Assassino sceglie chi colpire"
		"fine":
			return "Partita finita"
	return ""

func _targa(i: int, S: Dictionary) -> PanelContainer:
	var m: Motore = main.motore
	var leader: bool = S["leader"] == i and S["fase"] != "fine"
	var in_sq: bool = i in S["squadra"]
	var p := pannello(T["fondo2"] if in_sq else T["fondo"], T["acc"] if leader else T["acc"].darkened(0.55), 5 if leader else 2)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(390, 96)
	var h := scatola(false, 8)
	p.add_child(h)
	var v := scatola(true, 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	var nm := testo(m.nome(i), 40, T["chiaro"], T["grasso"])
	nm.clip_text = true
	nm.custom_minimum_size.x = 130
	v.add_child(nm)
	var sotto := ""
	var col: Color = T["tenue"]
	if S["fase"] == "fine":
		sotto = Dati.nome_ruolo(S["gioco"], S["g"][i]["ruolo"])
		col = T["acc"] if m.bene(i) else T["male"]
	elif S["dom"][i] != null:
		sotto = "sta decidendo"
		col = T["acc"]
	elif leader:
		sotto = "Leader"
	elif S["fase"] == "voto" and S["voti"][i] >= 0:
		sotto = "ha votato"
	elif S["fase"] == "missione" and S["carte"][i] != "":
		sotto = "carta giocata"
	var sl := testo(sotto, 24, col, T["testo"])
	sl.custom_minimum_size.x = 130
	sl.clip_text = true
	v.add_child(sl)
	var p_img: String = S["gioco"]
	if S["fase"] == "fine":
		return p
	for t in S["mani"][i]:
		h.add_child(figura("r_trama_" + t, 40))
	if S["dama"] == i:
		h.add_child(figura("a_dama" if p_img == "a" else "r_inquisitore", 70 if p_img == "a" else 44))
	if in_sq:
		h.add_child(figura("a_squadra" if p_img == "a" else "r_squadra%d" % (1 + S["squadra"].find(i) % 5), 70 if p_img == "a" else 50))
	if leader:
		h.add_child(figura("a_capo" if p_img == "a" else "r_capo", 70))
	var mostra := -1
	if S["mostra_voti"]:
		mostra = S["voti"][i]
	elif S["fase"] == "voto" and "opinionista" in S["mani"][i]:
		mostra = S["voti"][i]
	if mostra >= 0:
		h.add_child(figura(p_img + ("_voto_si" if mostra == 1 else "_voto_no"), 80))
	return p

func _tavolo() -> void:
	var m: Motore = main.motore
	if m == null:
		return
	var S: Dictionary = m.S
	var n: int = S["n"]
	_sfondo(T["sfondo"], T["velo"])
	var info: Dictionary = Dati.GIOCHI[S["gioco"]]
	var v := scatola(true, 12)
	var mg := margine(v, 22)
	add_child(mg)
	mg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# barra in alto: gioco, cosa sta succedendo, stanza
	var alto := pannello()
	var ha := scatola(false, 20)
	alto.add_child(ha)
	ha.add_child(testo(info["titolo"].to_upper(), 38, T["acc"], T["titolo"]))
	var st := testo(_stato_testo(S), 44, T["chiaro"], T["grasso"], 0, HORIZONTAL_ALIGNMENT_CENTER)
	st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st.clip_text = true
	st.custom_minimum_size.x = 600
	ha.add_child(st)
	if main.rete.codice != "":
		ha.add_child(testo("stanza " + main.rete.codice, 32, T["tenue"], T["forte"]))
	v.add_child(alto)

	# centro: giocatori ai lati, plancia in mezzo
	var h := scatola(false, 16)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	var sx := scatola(true, 10)
	var dx := scatola(true, 10)
	var meta := int(ceil(n / 2.0))
	for i in n:
		(sx if i < meta else dx).add_child(_targa(i, S))
	h.add_child(sx)
	var centro := scatola(true, 10)
	centro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(centro)
	h.add_child(dx)
	var pl := Plancia.new()
	pl.vista = self
	pl.S = S
	pl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pl.custom_minimum_size = Vector2(600, 220 if S["fase"] == "fine" else 380)
	centro.add_child(pl)
	var sotto := _riquadro(S)
	if sotto != null:
		centro.add_child(sotto)

	# barra in basso: diario
	var basso := pannello()
	var vb := scatola(true, 0)
	basso.add_child(vb)
	var righe: Array = S["log"].slice(max(0, S["log"].size() - 2))
	for r in righe:
		var l := testo(r, 28, T["chiaro"] if r == righe[-1] else T["tenue"], T["testo"])
		l.clip_text = true
		l.custom_minimum_size.x = 600
		vb.add_child(l)
	v.add_child(basso)

## riquadro sotto la plancia: voto, carte missione, fine partita
func _riquadro(S: Dictionary) -> Control:
	var m: Motore = main.motore
	var info: Dictionary = Dati.GIOCHI[S["gioco"]]
	var g: String = S["gioco"]
	var p := pannello(T["fondo2"], T["acc"], 3)
	var v := scatola(true, 8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	match S["fase"]:
		"esito_voto":
			var si := 0
			for x in S["voti"]:
				if x == 1:
					si += 1
			var no: int = S["n"] - si
			var ok := si > no
			v.add_child(testo("SQUADRA APPROVATA" if ok else "SQUADRA RESPINTA", 56, T["acc"] if ok else T["male"], T["titolo"], 0, HORIZONTAL_ALIGNMENT_CENTER))
			v.add_child(testo("%d a favore, %d contro" % [si, no], 34, T["chiaro"], T["grasso"], 0, HORIZONTAL_ALIGNMENT_CENTER))
			return p
		"missione", "trama":
			if S["squadra"].is_empty() or (S["fase"] == "trama" and not (S["passo"] in ["occhio", "riflettori"])):
				return null
			var h := scatola(false, 14)
			h.alignment = BoxContainer.ALIGNMENT_CENTER
			for i in S["squadra"]:
				var c := scatola(true, 2)
				var carta := g + "_missione_retro"
				if S["scoperte"][i] != "":
					carta = g + "_missione_" + S["scoperte"][i]
				var f := figura(carta, 190)
				if S["carte"][i] == "":
					f.modulate = Color(1, 1, 1, 0.22)
				c.add_child(f)
				c.add_child(testo(m.nome(i), 26, T["chiaro"], T["grasso"], 0, HORIZONTAL_ALIGNMENT_CENTER))
				h.add_child(c)
			v.add_child(h)
			return p
		"esito_missione":
			var h := scatola(false, 14)
			h.alignment = BoxContainer.ALIGNMENT_CENTER
			for c in S["rivelate"]:
				h.add_child(figura(g + "_missione_" + c, 230))
			v.add_child(h)
			var nome_m: String = info["missione"].to_upper()
			v.add_child(testo("%s %s" % [nome_m, "RIUSCITA" if S["riuscita"] else "FALLITA"], 52, T["acc"] if S["riuscita"] else T["male"], T["titolo"], 0, HORIZONTAL_ALIGNMENT_CENTER))
			return p
		"fine":
			var bene: bool = S["vince"] == "bene"
			var chi: String = info["bene"] if bene else info["male"]
			v.add_child(testo("VINCONO: %s" % chi.to_upper(), 56, T["acc"] if bene else T["male"], T["titolo"], 0, HORIZONTAL_ALIGNMENT_CENTER))
			v.add_child(testo(S["motivo"], 30, T["chiaro"], T["grasso"], 900, HORIZONTAL_ALIGNMENT_CENTER))
			var h := scatola(false, 6)
			h.alignment = BoxContainer.ALIGNMENT_CENTER
			var alt := 215.0 if S["n"] <= 5 else (165.0 if S["n"] <= 7 else 122.0)
			for i in S["n"]:
				var c := scatola(true, 0)
				c.add_child(figura(S["g"][i]["img"], alt))
				var l := testo(m.nome(i), 22, T["chiaro"], T["grasso"], 0, HORIZONTAL_ALIGNMENT_CENTER)
				l.clip_text = true
				l.custom_minimum_size.x = alt * 0.66
				c.add_child(l)
				h.add_child(c)
			v.add_child(h)
			var hb := scatola(false, 20)
			hb.alignment = BoxContainer.ALIGNMENT_CENTER
			hb.add_child(bottone("NUOVA PARTITA", 30, main.nuova_partita))
			hb.add_child(bottone("CAMBIA GIOCO", 30, main.torna_al_menu))
			v.add_child(hb)
			return p
	return null
