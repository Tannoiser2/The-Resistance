class_name Motore
extends RefCounted
## Regole di The Resistance e di Avalon (stesso motore, cambiano solo nomi e grafica).
## Tutto lo stato sta nel dizionario S, che si può salvare e ricaricare.
## Le decisioni dei giocatori arrivano come risposte a domande (S.dom[posto]): il telefono mostra
## la domanda e manda la scelta, i giocatori finti rispondono con bot().

var S := {}
var rng := RandomNumberGenerator.new()

# ------------------------------------------------------------------ avvio
func nuova(gioco: String, giocatori: Array, opz: Dictionary, seme := 0) -> void:
	if seme != 0:
		rng.seed = seme
	else:
		rng.randomize()
	var n := giocatori.size()
	var ruoli := _mazzo_ruoli(n, opz.get("ruoli", []))
	_mescola(ruoli)
	var conta := {}
	var g := []
	for i in n:
		var r: String = ruoli[i]
		var info: Dictionary = Dati.GIOCHI[gioco]["ruoli"][r]
		var img: String = info["img"]
		if info.has("quante"):
			conta[r] = int(conta.get(r, 0)) + 1
			img += str(conta[r])
		g.append({"nome": giocatori[i]["nome"], "uid": giocatori[i].get("uid", ""), "slot": int(giocatori[i].get("slot", -1)),
			"bot": bool(giocatori[i].get("bot", false)), "ruolo": r, "img": img})
	var trame := gioco == "r" and bool(opz.get("trame", false))
	var mazzo := []
	if trame:
		mazzo = Dati.TRAME_BASE.duplicate()
		if n >= 7:
			mazzo.append_array(Dati.TRAME_SETTE)
		_mescola(mazzo)
	var leader := rng.randi_range(0, n - 1)
	S = {
		"gioco": gioco, "n": n, "g": g,
		"opz": {"ruoli": opz.get("ruoli", []).duplicate(), "dama": bool(opz.get("dama", false)), "trame": trame},
		"fase": "ruoli", "passo": "visto", "round": 0, "leader": leader, "rifiuti": 0, "esiti": [],
		"squadra": [], "voti": _vuoto(n, -1), "carte": _vuoto(n, ""), "scoperti": _vuoto(n, false), "scoperte": _vuoto(n, ""),
		"mostra_voti": false, "rivelate": [], "riuscita": false,
		"dama": (leader - 1 + n) % n if bool(opz.get("dama", false)) else -1, "dama_ex": [],
		"mazzo": mazzo, "mani": [], "da_dare": [], "pesca": false,
		"dom": _vuoto(n, null), "risp": _vuoto(n, ""), "qid": 0, "note": [], "log": [],
		"vince": "", "motivo": "", "bersaglio": -1, "storia": [], "voti_storia": [], "visti": [],
	}
	for i in n:
		S["mani"].append([])
		S["note"].append([])
		S["visti"].append({})
	_log("Comincia la partita: %d giocatori, %d %s." % [n, Dati.CATTIVI[n], T("male").to_lower()])
	for i in n:
		_chiedi(i, "visto", "La tua identità", "Guarda la tua carta, poi conferma.", [{"k": "ok", "t": "HO VISTO"}])

func carica(d: Dictionary) -> void:
	S = _interi(d)
	_memo.clear()
	# partite salvate con una versione precedente
	if not S.has("voti_storia"):
		S["voti_storia"] = []
	if not S.has("storia"):
		S["storia"] = []
	for m in S["storia"]:
		if not m.has("m"):
			m["m"] = _maschera(m["sq"])
			m["r"] = 1
	if not S.has("visti"):
		S["visti"] = []
		for i in S["n"]:
			S["visti"].append({})

func T(k: String) -> String:
	return Dati.GIOCHI[S["gioco"]][k]

func nome(i: int) -> String:
	return S["g"][i]["nome"]

func bene(i: int) -> bool:
	return Dati.bene(S["g"][i]["ruolo"])

func dimensione(r := -1) -> int:
	return Dati.SQUADRE[S["n"]][S["round"] if r < 0 else r]

func ko_necessari(r := -1) -> int:
	var rr: int = S["round"] if r < 0 else r
	return 2 if (S["n"] >= 7 and rr == 3) else 1

func in_attesa() -> Array:
	var l := []
	for i in S["n"]:
		if S["dom"][i] != null:
			l.append(i)
	return l

## vero quando il tavolo deve mostrare un esito e poi chiamare continua()
func da_continuare() -> bool:
	return S["fase"] in ["esito_voto", "esito_missione"]

func _mazzo_ruoli(n: int, scelti: Array) -> Array:
	var nm: int = Dati.CATTIVI[n]
	var male := []
	for r in Dati.SPECIALI_MALE:
		if r in scelti and male.size() < nm:
			male.append(r)
	# Merlino e Assassino vanno insieme
	var merlino := "merlino" in scelti
	if merlino and not ("assassino" in male):
		if male.size() >= nm:
			male.pop_back()
		male.insert(0, "assassino")
	if not merlino:
		male.erase("assassino")
	while male.size() < nm:
		male.append("sgherro")
	var l := male
	if merlino:
		l.append("merlino")
		if "parsifal" in scelti:
			l.append("parsifal")
	while l.size() < n:
		l.append("leale")
	return l

# ------------------------------------------------------------------ domande
func _chiedi(posto: int, tipo: String, titolo: String, testo: String, opz: Array, minimo := 1, massimo := 1, carta := "") -> void:
	S["qid"] += 1
	S["dom"][posto] = {"id": S["qid"], "tipo": tipo, "titolo": titolo, "testo": testo, "opz": opz, "min": minimo, "max": massimo, "carta": carta}
	S["risp"][posto] = ""

func _opz_giocatori(lista: Array) -> Array:
	var o := []
	for i in lista:
		o.append({"k": str(i), "t": nome(i), "g": i})
	return o

func _altri(posto: int) -> Array:
	var l := []
	for i in S["n"]:
		if i != posto:
			l.append(i)
	return l

func _con_carta(carta: String, escluso := -1) -> Array:
	var l := []
	for i in S["n"]:
		if i != escluso and carta in S["mani"][i]:
			l.append(i)
	return l

## risposta di un giocatore: vero se accettata
func risposta(posto: int, qid: int, scelte: Array) -> bool:
	if posto < 0 or posto >= S["n"]:
		return false
	var d = S["dom"][posto]
	if d == null or int(d["id"]) != qid:
		return false
	if scelte.size() < int(d["min"]) or scelte.size() > int(d["max"]):
		return false
	var visti := []
	for s in scelte:
		var ok := false
		for o in d["opz"]:
			if str(o["k"]) == str(s) and not bool(o.get("dis", false)):
				ok = true
		if not ok or str(s) in visti:
			return false
		visti.append(str(s))
	S["dom"][posto] = null
	var k := str(scelte[0]) if scelte.size() > 0 else ""
	S["risp"][posto] = k
	match d["tipo"]:
		"dai":
			_dato(int(k))
			return true
		"sub_origliata":
			_nota(posto, "Hai guardato la carta di %s: %s." % [nome(int(k)), _carta_di(int(k))])
			S["visti"][posto][k] = bene(int(k))
			_log("%s guarda di nascosto la carta di %s." % [nome(posto), nome(int(k))])
			_dai_prossima()
			return true
		"sub_responsabile":
			var p := k.split(":")
			var da := int(p[0])
			var c: String = p[1]
			S["mani"][da].erase(c)
			S["mani"][posto].append(c)
			_log("%s prende %s a %s." % [nome(posto), Dati.TRAME[c]["nome"], nome(da)])
			_dai_prossima()
			return true
		"sub_mostra":
			_nota(int(k), "%s ti ha mostrato la sua carta: %s." % [nome(posto), _carta_di(posto)])
			S["visti"][int(k)][str(posto)] = bene(posto)
			_log("%s mostra la sua carta a %s." % [nome(posto), nome(int(k))])
			_dai_prossima()
			return true
		"squadra":
			var sq := []
			for s in scelte:
				sq.append(int(s))
			sq.sort()
			S["squadra"] = sq
			var nomi := []
			for i in sq:
				nomi.append(nome(i))
			_log("%s propone la squadra: %s." % [nome(posto), ", ".join(nomi)])
			_inizio_voto()
			return true
		"voto":
			S["voti"][posto] = 1 if k == "si" else 0
		"missione":
			S["carte"][posto] = k
			if S["scoperti"][posto]:
				S["scoperte"][posto] = k
		"dama":
			var b := int(k)
			_nota(posto, "%s: %s è %s." % [T("dama"), nome(b), T("un_bene") if bene(b) else T("un_male")])
			S["visti"][posto][str(b)] = bene(b)
			_log("%s usa %s su %s." % [nome(posto), _art_dama(), nome(b)])
			S["dama_ex"].append(posto)
			S["dama"] = b
			_prossimo_round()
			return true
		"assassinio":
			var b := int(k)
			S["bersaglio"] = b
			var chi := -1
			for i in S["n"]:
				if S["g"][i]["ruolo"] == "merlino":
					chi = i
			var nm := Dati.nome_ruolo(S["gioco"], "merlino")
			if b == chi:
				_fine("male", "L'Assassino ha colpito %s: era proprio %s." % [nome(b), nm])
			else:
				_fine("bene", "L'Assassino ha colpito %s, ma %s era %s." % [nome(b), nm, nome(chi)])
			return true
	if in_attesa().is_empty():
		_tutti()
	return true

func _tutti() -> void:
	match S["passo"]:
		"visto":
			_inizio_round(true)
		"capo":
			var n: int = S["n"]
			for d in range(1, n):
				var i: int = (S["leader"] + d) % n
				if S["risp"][i] == "si" and "capo" in S["mani"][i]:
					S["mani"][i].erase("capo")
					S["leader"] = i
					_log("%s gioca Leader forte e prende il comando." % nome(i))
					break
			_azzera_risposte()
			_dopo_capo()
		"voto_op":
			S["passo"] = "voto"
			var mancano := false
			for i in S["n"]:
				if S["voti"][i] < 0:
					mancano = true
					_chiedi_voto(i)
			if not mancano:
				_tutti()
		"voto":
			S["fase"] = "esito_voto"
			S["mostra_voti"] = true
		"sfiducia":
			var n: int = S["n"]
			var usata := -1
			for d in range(1, n + 1):
				var i: int = (S["leader"] + d) % n
				if S["risp"][i] == "si" and "sfiducia" in S["mani"][i]:
					usata = i
					break
			_azzera_risposte()
			if usata >= 0:
				S["mani"][usata].erase("sfiducia")
				_log("%s gioca Sfiducia: la votazione è annullata." % nome(usata))
				_respinta()
			else:
				_approvata()
		"riflettori":
			for i in S["n"]:
				var r: String = S["risp"][i]
				if r != "" and r != "no" and "riflettori" in S["mani"][i]:
					S["mani"][i].erase("riflettori")
					S["scoperti"][int(r)] = true
					_log("%s mette %s sotto i riflettori: giocherà la carta scoperta." % [nome(i), nome(int(r))])
			_azzera_risposte()
			_chiedi_missione()
		"missione":
			var chi := _con_carta("occhio")
			var chiesto := false
			_azzera_risposte()
			for i in chi:
				var o := []
				for m in S["squadra"]:
					if m != i:
						o.append({"k": str(m), "t": nome(m), "g": m})
				if o.is_empty():
					continue
				o.append({"k": "no", "t": "Non la uso"})
				S["passo"] = "occhio"
				S["fase"] = "trama"
				_chiedi(i, "occhio", "Ti tengo d'occhio", "Vuoi guardare la carta giocata da un membro della squadra?", o, 1, 1, "occhio")
				chiesto = true
			if not chiesto:
				_rivela()
		"occhio":
			for i in S["n"]:
				var r: String = S["risp"][i]
				if r != "" and r != "no" and "occhio" in S["mani"][i]:
					S["mani"][i].erase("occhio")
					_nota(i, "Carta giocata da %s nella missione %d: %s." % [nome(int(r)), S["round"] + 1, T("ok") if S["carte"][int(r)] == "ok" else T("ko")])
					_log("%s guarda la carta giocata da %s." % [nome(i), nome(int(r))])
			_azzera_risposte()
			_rivela()

func _azzera_risposte() -> void:
	for i in S["n"]:
		S["risp"][i] = ""

# ------------------------------------------------------------------ round
func _inizio_round(nuova_missione: bool) -> void:
	var n: int = S["n"]
	S["squadra"] = []
	S["voti"] = _vuoto(n, -1)
	S["carte"] = _vuoto(n, "")
	S["scoperti"] = _vuoto(n, false)
	S["scoperte"] = _vuoto(n, "")
	S["rivelate"] = []
	S["mostra_voti"] = false
	S["pesca"] = nuova_missione
	_azzera_risposte()
	var forti := _con_carta("capo", S["leader"])
	if not forti.is_empty():
		S["fase"] = "trama"
		S["passo"] = "capo"
		for i in forti:
			_chiedi(i, "capo", "Leader forte", "Vuoi giocarla e diventare tu il Leader al posto di %s?" % nome(S["leader"]),
				[{"k": "si", "t": "Sì, prendo il comando"}, {"k": "no", "t": "No, la tengo"}], 1, 1, "capo")
	else:
		_dopo_capo()

func _dopo_capo() -> void:
	if S["pesca"] and S["opz"]["trame"] and not S["mazzo"].is_empty():
		var k: int = min(Dati.TRAME_PESCATE[S["n"]], S["mazzo"].size())
		S["da_dare"] = []
		for i in k:
			S["da_dare"].append(S["mazzo"].pop_back())
		S["pesca"] = false
		_dai_prossima()
	else:
		S["pesca"] = false
		_chiedi_squadra()

func _dai_prossima() -> void:
	if S["da_dare"].is_empty():
		_chiedi_squadra()
		return
	var c: String = S["da_dare"][0]
	S["fase"] = "trama"
	S["passo"] = "dai"
	_chiedi(S["leader"], "dai", Dati.TRAME[c]["nome"], Dati.TRAME[c]["testo"] + " A chi dai questa carta?", _opz_giocatori(_altri(S["leader"])), 1, 1, c)

func _dato(a: int) -> void:
	var c: String = S["da_dare"].pop_front()
	var l: int = S["leader"]
	_log("%s dà %s a %s." % [nome(l), Dati.TRAME[c]["nome"], nome(a)])
	S["passo"] = "subito"
	match c:
		"origliata":
			var n: int = S["n"]
			_chiedi(a, "sub_origliata", "Conversazione origliata", "Devi guardare la carta Personaggio di uno dei tuoi vicini.",
				_opz_giocatori([(a - 1 + n) % n, (a + 1) % n]), 1, 1, c)
		"responsabile":
			var o := []
			for i in _altri(a):
				for t in S["mani"][i]:
					o.append({"k": "%d:%s" % [i, t], "t": "%s: %s" % [nome(i), Dati.TRAME[t]["nome"]], "img": "r_trama_" + t})
			if o.is_empty():
				_log("Nessuno ha carte Trama da prendere.")
				_dai_prossima()
			else:
				_chiedi(a, "sub_responsabile", "Assunzione di responsabilità", "Devi prendere una carta Trama a un altro giocatore.", o, 1, 1, c)
		"confidenza":
			_chiedi(a, "sub_mostra", "Confidenza", "Devi mostrare la tua carta Personaggio a un giocatore a tua scelta.", _opz_giocatori(_altri(a)), 1, 1, c)
		"fiducia":
			_chiedi(l, "sub_mostra", "Fiducia reciproca", "Devi mostrare la tua carta Personaggio a un giocatore a tua scelta.", _opz_giocatori(_altri(l)), 1, 1, c)
		_:
			S["mani"][a].append(c)
			_dai_prossima()

func _chiedi_squadra() -> void:
	S["fase"] = "squadra"
	S["passo"] = "squadra"
	var k := dimensione()
	var l: int = S["leader"]
	var o := []
	for i in S["n"]:
		o.append({"k": str(i), "t": nome(i), "g": i})
	var extra := " Servono %d carte %s per farla fallire." % [ko_necessari(), T("ko")] if ko_necessari() > 1 else ""
	_chiedi(l, "squadra", "%s %d" % [T("missione"), S["round"] + 1], "Sei il Leader: scegli %d giocatori per la squadra.%s" % [k, extra], o, k, k)

func _chiedi_voto(i: int) -> void:
	var p: String = S["gioco"]
	var nomi := []
	for m in S["squadra"]:
		nomi.append(nome(m))
	_chiedi(i, "voto", "Approvi la squadra?", "Squadra proposta da %s: %s." % [nome(S["leader"]), ", ".join(nomi)],
		[{"k": "si", "t": "Approvo", "img": p + "_voto_si"}, {"k": "no", "t": "Rifiuto", "img": p + "_voto_no"}])

func _inizio_voto() -> void:
	S["fase"] = "voto"
	var op := _con_carta("opinionista")
	if op.is_empty():
		S["passo"] = "voto"
		for i in S["n"]:
			_chiedi_voto(i)
	else:
		S["passo"] = "voto_op"
		for i in op:
			_chiedi_voto(i)

func _respinta() -> void:
	S["rifiuti"] += 1
	if S["rifiuti"] >= 5:
		_fine("male", "Cinque squadre respinte di fila.")
		return
	S["leader"] = (S["leader"] + 1) % S["n"]
	_inizio_round(false)

func _approvata() -> void:
	S["rifiuti"] = 0
	var chi := _con_carta("riflettori")
	if chi.is_empty():
		_chiedi_missione()
		return
	S["fase"] = "trama"
	S["passo"] = "riflettori"
	_azzera_risposte()
	for i in chi:
		var o := _opz_giocatori(S["squadra"])
		o.append({"k": "no", "t": "Non la uso"})
		_chiedi(i, "riflettori", "Sotto i riflettori", "Vuoi obbligare un membro della squadra a giocare la carta Missione scoperta?", o, 1, 1, "riflettori")

func _chiedi_missione() -> void:
	S["fase"] = "missione"
	S["passo"] = "missione"
	var p: String = S["gioco"]
	for i in S["squadra"]:
		var testo := "Sei in missione. Scegli la carta da giocare." if bene(i) == false else "Sei in missione. Puoi giocare solo %s." % T("ok")
		if S["scoperti"][i]:
			testo += " Sei sotto i riflettori: la tua carta sarà vista da tutti."
		_chiedi(i, "missione", "%s %d" % [T("missione"), S["round"] + 1], testo,
			[{"k": "ok", "t": T("ok"), "img": p + "_missione_ok"}, {"k": "ko", "t": T("ko"), "img": p + "_missione_ko", "dis": bene(i)}])

func _rivela() -> void:
	var l := []
	var ko := 0
	for i in S["squadra"]:
		l.append(S["carte"][i])
		if S["carte"][i] == "ko":
			ko += 1
	_mescola(l)
	l.sort()  # prima i successi: l'ordine non deve dire nulla
	l.reverse()
	S["rivelate"] = l
	S["riuscita"] = ko < ko_necessari()
	S["fase"] = "esito_missione"
	S["passo"] = ""

## il tavolo ha finito di mostrare l'esito (voti o carte missione)
func continua() -> void:
	if S["fase"] == "esito_voto":
		var si := 0
		for v in S["voti"]:
			if v == 1:
				si += 1
		var no: int = S["n"] - si
		S["voti_storia"].append({"l": S["leader"], "m": _maschera(S["squadra"]), "v": S["voti"].duplicate(), "r": S["round"], "h": S["rifiuti"] >= 4})
		if si > no:
			_log("Squadra approvata: %d a favore, %d contro." % [si, no])
			var chi := _con_carta("sfiducia", S["leader"])
			if chi.is_empty():
				_approvata()
			else:
				S["fase"] = "trama"
				S["passo"] = "sfiducia"
				_azzera_risposte()
				for i in chi:
					_chiedi(i, "sfiducia", "Sfiducia", "La squadra è stata approvata. Vuoi annullare la votazione?",
						[{"k": "si", "t": "Sì, annullo il voto"}, {"k": "no", "t": "No, la tengo"}], 1, 1, "sfiducia")
		else:
			_log("Squadra respinta: %d a favore, %d contro." % [si, no])
			_respinta()
	elif S["fase"] == "esito_missione":
		var ko := 0
		for c in S["rivelate"]:
			if c == "ko":
				ko += 1
		S["esiti"].append(S["riuscita"])
		S["storia"].append({"sq": S["squadra"].duplicate(), "ko": ko, "m": _maschera(S["squadra"]), "r": S["round"]})
		if S["riuscita"]:
			_log("%s %d riuscita%s." % [T("missione"), S["round"] + 1, "" if ko == 0 else " nonostante %d %s" % [ko, T("ko").to_lower()]])
		else:
			_log("%s %d fallita: %d %s." % [T("missione"), S["round"] + 1, ko, T("ko").to_lower()])
		var ok_tot := 0
		for e in S["esiti"]:
			if e:
				ok_tot += 1
		var ko_tot: int = S["esiti"].size() - ok_tot
		if ko_tot >= 3:
			_fine("male", "Tre %s fallite." % T("missioni"))
		elif ok_tot >= 3:
			var ass := -1
			for i in S["n"]:
				if S["g"][i]["ruolo"] == "assassino":
					ass = i
			if ass < 0:
				_fine("bene", "Tre %s riuscite." % T("missioni"))
			else:
				S["fase"] = "assassinio"
				S["passo"] = "assassinio"
				var o := []
				for i in S["n"]:
					if i != ass and not _si_conoscono(ass, i):
						o.append({"k": str(i), "t": nome(i), "g": i})
				_log("Tre %s riuscite: l'Assassino ha un'ultima possibilità." % T("missioni"))
				_chiedi(ass, "assassinio", "Il colpo dell'Assassino", "Chi è %s? Consultati con i tuoi compagni e scegli chi colpire." % Dati.nome_ruolo(S["gioco"], "merlino"), o)
		else:
			S["round"] += 1
			if S["opz"]["dama"] and S["esiti"].size() in [2, 3, 4] and S["dama"] >= 0:
				var cand := []
				for i in S["n"]:
					if i != S["dama"] and not (i in S["dama_ex"]):
						cand.append(i)
				if cand.is_empty():
					_prossimo_round()
				else:
					S["fase"] = "dama"
					S["passo"] = "dama"
					_chiedi(S["dama"], "dama", T("dama"), "Scegli un giocatore: scoprirai da che parte sta.", _opz_giocatori(cand))
			else:
				_prossimo_round()

func _prossimo_round() -> void:
	S["leader"] = (S["leader"] + 1) % S["n"]
	_inizio_round(true)

func _fine(chi: String, motivo: String) -> void:
	S["fase"] = "fine"
	S["passo"] = ""
	S["vince"] = chi
	S["motivo"] = motivo
	S["dom"] = _vuoto(S["n"], null)
	_log("%s Vincono: %s." % [motivo, T(chi)])

func _art_dama() -> String:
	return "la Dama del Lago" if S["gioco"] == "a" else "l'Inquisitore"

# ------------------------------------------------------------------ conoscenze
func _carta_di(i: int) -> String:
	return "%s (%s)" % [Dati.nome_ruolo(S["gioco"], S["g"][i]["ruolo"]), T("bene") if bene(i) else T("male")]

## i cattivi (tranne Oberon) si conoscono tra loro
func _si_conoscono(a: int, b: int) -> bool:
	var ra: String = S["g"][a]["ruolo"]
	var rb: String = S["g"][b]["ruolo"]
	return not Dati.bene(ra) and not Dati.bene(rb) and ra != "oberon" and rb != "oberon"

func sa(i: int) -> Array:
	var l := []
	var r: String = S["g"][i]["ruolo"]
	var gioco: String = S["gioco"]
	for j in S["n"]:
		if j == i:
			continue
		var rj: String = S["g"][j]["ruolo"]
		if _si_conoscono(i, j):
			l.append({"n": nome(j), "c": "è dalla tua parte", "p": j, "t": "a"})
		elif r == "merlino" and not Dati.bene(rj) and rj != "mordred":
			l.append({"n": nome(j), "c": "è %s" % T("un_male"), "p": j, "t": "m"})
		elif r == "parsifal" and rj in ["merlino", "morgana"]:
			var c := "è %s" % Dati.nome_ruolo(gioco, "merlino")
			if "morgana" in S["opz"]["ruoli"]:
				c = "è %s oppure %s" % [Dati.nome_ruolo(gioco, "merlino"), Dati.nome_ruolo(gioco, "morgana")]
			l.append({"n": nome(j), "c": c, "p": j, "t": "v"})
	return l

# ------------------------------------------------------------------ viste
func pubblico() -> Dictionary:
	var n: int = S["n"]
	var g := []
	var op := _con_carta("opinionista")
	for i in n:
		g.append({"n": nome(i), "s": S["g"][i]["slot"], "b": S["g"][i]["bot"], "t": S["mani"][i], "a": S["dom"][i] != null})
	var voti := []
	if S["mostra_voti"]:
		voti = S["voti"]
	elif S["fase"] == "voto":
		voti = _vuoto(n, -1)
		for i in op:
			voti[i] = S["voti"][i]
	var giocate := []
	for i in S["squadra"]:
		if S["carte"][i] != "":
			giocate.append(i)
	var d := {
		"gioco": S["gioco"], "fase": S["fase"], "passo": S["passo"], "round": S["round"], "leader": S["leader"], "rifiuti": S["rifiuti"],
		"esiti": S["esiti"], "dim": Dati.SQUADRE[n], "doppio": 3 if n >= 7 else -1, "squadra": S["squadra"], "g": g,
		"voti": voti, "giocate": giocate, "scoperte": S["scoperte"], "dama": S["dama"], "dama_ex": S["dama_ex"],
		"log": S["log"].slice(max(0, S["log"].size() - 5)), "opz": S["opz"], "mazzo": S["mazzo"].size(),
	}
	if S["fase"] == "esito_missione":
		d["rivelate"] = S["rivelate"]
		d["riuscita"] = S["riuscita"]
	if S["fase"] == "fine":
		d["vince"] = S["vince"]
		d["motivo"] = S["motivo"]
		d["bersaglio"] = S["bersaglio"]
		var ruoli := []
		for i in n:
			ruoli.append({"r": Dati.nome_ruolo(S["gioco"], S["g"][i]["ruolo"]), "i": S["g"][i]["img"], "b": bene(i)})
		d["ruoli"] = ruoli
	return d

func segreto(i: int) -> Dictionary:
	var r: String = S["g"][i]["ruolo"]
	var info: Dictionary = Dati.GIOCHI[S["gioco"]]["ruoli"][r]
	return {"r": info["nome"], "k": r, "i": S["g"][i]["img"], "b": bene(i), "x": info["testo"], "sa": sa(i), "d": S["dom"][i],
		"note": S["note"][i].slice(max(0, S["note"][i].size() - 4))}

# ------------------------------------------------------------------ giocatori finti
## I giocatori finti ragionano come consigliano le guide dei giocatori esperti e gli studi sui bot di Avalon:
## - deduzione: tengono il conto di tutte le combinazioni di cattivi ancora compatibili con le missioni
##   e con i voti visti, e ne ricavano quanto sospettare di ognuno;
## - un buono qualunque all'inizio rifiuta le squadre di cui non fa parte e approva con parsimonia,
##   ma la quinta proposta («il martello») passa sempre;
## - Merlino usa quello che sa senza farsi notare: vota quasi come un buono qualunque;
## - i cattivi si comportano da buoni, non sabotano sempre la prima missione, non sabotano in due,
##   e l'Assassino cerca chi ha votato e scelto «sapendo troppo».
var _memo := {}
static var _comb := {}

## tutte le maschere di n giocatori con esattamente k cattivi (calcolate una volta sola)
static func _combinazioni(n: int, k: int) -> Array:
	var chiave := n * 100 + k
	if not _comb.has(chiave):
		var l := []
		for c in range(1 << n):
			var b := 0
			var x := c
			while x != 0:
				b += x & 1
				x >>= 1
			if b == k:
				l.append(c)
		_comb[chiave] = l
	return _comb[chiave]

func _maschera(lista: Array) -> int:
	var m := 0
	for x in lista:
		m |= 1 << int(x)
	return m

func _bit(m: int) -> int:
	var c := 0
	while m != 0:
		c += m & 1
		m >>= 1
	return c

## i cattivi che il giocatore conosce di sicuro (per ruolo o perché li ha visti)
func _cattivi_noti(io: int) -> int:
	var m := 0
	var r: String = S["g"][io]["ruolo"]
	for j in S["n"]:
		if j == io:
			continue
		var rj: String = S["g"][j]["ruolo"]
		if _si_conoscono(io, j) or (r == "merlino" and not Dati.bene(rj) and rj != "mordred"):
			m |= 1 << j
	var v: Dictionary = S["visti"][io]
	for k in v:
		if not v[k]:
			m |= 1 << int(k)
	return m

func _buoni_noti(io: int) -> int:
	var m := 0
	if bene(io):
		m |= 1 << io
	var v: Dictionary = S["visti"][io]
	for k in v:
		if v[k]:
			m |= 1 << int(k)
	return m

## probabilità che ciascuno sia cattivo, dal punto di vista di «io», usando solo ciò che io può sapere
func _credenze(io: int, da_qualunque := false) -> Dictionary:
	var n: int = S["n"]
	var chiave := "%d:%d:%d:%d:%s" % [io, S["storia"].size(), S["voti_storia"].size(), S["visti"][io].size(), da_qualunque]
	if _memo.has(chiave):
		return _memo[chiave]
	var nm: int = Dati.CATTIVI[n]
	var noti := 0 if da_qualunque else _cattivi_noti(io)
	var buoni := (1 << io) if da_qualunque else _buoni_noti(io)
	if not bene(io) and not da_qualunque:
		noti |= 1 << io
	var voti: Array = S["voti_storia"].slice(max(0, S["voti_storia"].size() - 6))
	var tot := 0.0
	var p := []
	p.resize(n)
	p.fill(0.0)
	var combinazioni := []
	for c in _combinazioni(n, nm):
		if (c & buoni) != 0 or (c & noti) != noti:
			continue
		var w := 1.0
		for m in S["storia"]:
			var e := _bit(c & int(m["m"]))
			var ko: int = m["ko"]
			if ko > e:
				w = 0.0
				break
			var pf := 0.5 if int(m["r"]) == 0 else 0.85
			# e cattivi in squadra, ko sabotaggi: di solito ne sabota uno solo
			if e > 0:
				w *= (pf if ko >= 1 else 1.0 - pf) * (0.35 if ko > 1 else 1.0)
		if w <= 0.0:
			continue
		for v in voti:
			var sporca: bool = (c & int(v["m"])) != 0
			for j in n:
				if j == io:
					continue
				var dentro: bool = (int(v["m"]) >> j) & 1 == 1
				var pa: float
				if (c >> j) & 1 == 1:
					pa = 0.8 if sporca else 0.3
				else:
					pa = 0.8 if dentro else 0.4
				w *= pa if int(v["v"][j]) == 1 else 1.0 - pa
		tot += w
		combinazioni.append([c, w])
		for j in n:
			if (c >> j) & 1 == 1:
				p[j] += w
	if tot <= 0.0:
		for j in n:
			p[j] = 0.0 if j == io else float(nm) / (n - 1)
		combinazioni = []
	else:
		for j in n:
			p[j] /= tot
	var d := {"p": p, "c": combinazioni, "tot": tot}
	if _memo.size() > 200:
		_memo.clear()
	_memo[chiave] = d
	return d

## probabilità che una squadra sia pulita secondo le credenze
func _pulita(cred: Dictionary, maschera: int) -> float:
	if cred["c"].is_empty():
		var q := 1.0
		for j in S["n"]:
			if (maschera >> j) & 1 == 1:
				q *= 1.0 - cred["p"][j]
		return q
	var ok := 0.0
	for cw in cred["c"]:
		if (int(cw[0]) & maschera) == 0:
			ok += cw[1]
	return ok / cred["tot"]

func _ko_fatti() -> int:
	var k := 0
	for e in S["esiti"]:
		if not e:
			k += 1
	return k

func _migliore_squadra(io: int, cred: Dictionary, k: int) -> Array:
	var altri := _altri(io)
	_mescola(altri)
	var p: Array = cred["p"]
	altri.sort_custom(func(x, y): return p[x] < p[y])
	var sq := [io]
	for a in altri:
		if sq.size() < k:
			sq.append(a)
	return sq

func _bot_squadra(i: int, k: int) -> Array:
	var r: String = S["g"][i]["ruolo"]
	if bene(i):
		var cred := _credenze(i)
		if r == "merlino" and S["esiti"].is_empty() and rng.randf() < 0.5:
			# alla prima missione Merlino sceglie come uno che non sa nulla
			cred = _credenze(i, true)
		return _migliore_squadra(i, cred, k)
	# un cattivo: sé stesso più i buoni di cui gli altri sospettano meno (un complice se servono due sabotaggi)
	var noti := _cattivi_noti(i)
	var qualunque := _credenze(i, true)
	var altri := _altri(i)
	_mescola(altri)
	var p: Array = qualunque["p"]
	altri.sort_custom(func(x, y): return p[x] < p[y])
	var sq := [i]
	if ko_necessari() > 1:
		for a in altri:
			if (noti >> a) & 1 == 1 and sq.size() < 2:
				sq.append(a)
	for a in altri:
		if sq.size() < k and (noti >> a) & 1 == 0:
			sq.append(a)
	for a in altri:
		if sq.size() < k and not (a in sq):
			sq.append(a)
	return sq

func _bot_voto(i: int) -> String:
	var n: int = S["n"]
	var r: String = S["g"][i]["ruolo"]
	var m := _maschera(S["squadra"])
	var dentro: bool = i in S["squadra"]
	var martello: bool = S["rifiuti"] >= 4
	if not bene(i):
		var noti := _cattivi_noti(i) | (1 << i)
		var sporca := (m & noti) != 0
		if _ko_fatti() >= 2 and sporca:
			return "si"
		if martello:
			return "si" if (sporca or rng.randf() < 0.75) else "no"
		if sporca:
			return "si" if (dentro or rng.randf() < 0.75) else "no"
		# squadra pulita: da cattivo la si boccia, ma non sempre, per non farsi notare
		return "no" if rng.randf() < (0.8 if not S["esiti"].is_empty() else 0.65) else "si"
	if martello:
		return "si"
	var cred := _credenze(i)
	var pulita: float = _pulita(cred, m)
	if r == "merlino":
		var cattivi := (m & _cattivi_noti(i)) != 0
		if cattivi:
			# mai lasciar passare la missione decisiva; altrimenti qualche sì per non scoprirsi
			if _ko_fatti() >= 2 or S["esiti"].size() >= 2:
				return "no"
			return "no" if rng.randf() < 0.8 else "si"
		pulita = max(pulita, 0.75)
	# confronto con la migliore squadra che io proporrei
	var mia: float = _pulita(cred, _maschera(_migliore_squadra(i, cred, S["squadra"].size())))
	if S["esiti"].is_empty() and S["storia"].is_empty():
		# nessuna informazione: si rifiutano le squadre di cui non si fa parte, approvando con parsimonia
		if dentro:
			return "si"
		return "si" if rng.randf() < (0.2 + 0.2 * S["rifiuti"]) else "no"
	var soglia: float = mia * (0.72 - 0.08 * S["rifiuti"])
	if not dentro:
		soglia = mia * (0.88 - 0.08 * S["rifiuti"])
	return "si" if pulita >= soglia and pulita > 0.0 else "no"

func _bot_missione(i: int) -> String:
	if bene(i):
		return "ok"
	var ok_fatti: int = S["esiti"].size() - _ko_fatti()
	var noti := _cattivi_noti(i)
	var complici := []
	for m in S["squadra"]:
		if m != i and (noti >> m) & 1 == 1:
			complici.append(m)
	if ko_necessari() > 1:
		# servono due sabotaggi: si sabota solo se c'è un complice in squadra (o se è l'ultima occasione)
		return "ko" if (not complici.is_empty() or ok_fatti >= 2) else "ok"
	if _ko_fatti() >= 2 or ok_fatti >= 2:
		# missione decisiva: sabota chi ha il posto più basso, gli altri coprono
		for c in complici:
			if c < i and _ko_fatti() >= 2:
				return "ok"
		return "ko"
	if not complici.is_empty():
		# mai due sabotaggi insieme: tocca a chi siede prima
		for c in complici:
			if c < i:
				return "ok"
		return "ko" if rng.randf() < 0.85 else "ok"
	if S["esiti"].is_empty():
		# da soli alla prima missione spesso conviene farla riuscire per guadagnare fiducia
		return "ko" if rng.randf() < (0.25 if S["squadra"].size() <= 2 else 0.45) else "ok"
	return "ko" if rng.randf() < 0.9 else "ok"

## l'Assassino cerca chi ha votato e scelto le squadre come se conoscesse i cattivi
func _bot_assassinio(i: int, valide: Array) -> String:
	var veri := 0
	for j in S["n"]:
		if not bene(j):
			veri |= 1 << j
	var punti := {}
	for k in valide:
		punti[k] = rng.randf() * 0.5
	for v in S["voti_storia"]:
		var sporca: bool = (int(v["m"]) & veri) != 0
		for k in valide:
			var j := int(k)
			var dentro: bool = (int(v["m"]) >> j) & 1 == 1
			var si: bool = int(v["v"][j]) == 1
			if sporca and not si and not bool(v["h"]):
				punti[k] += 1.0 if dentro else 0.6
			elif sporca and si and not bool(v["h"]):
				punti[k] -= 1.0
			elif not sporca and si and not dentro:
				punti[k] += 1.4
			elif not sporca and not si:
				punti[k] -= 0.5
			if int(v["l"]) == j and int(v["r"]) > 0:
				punti[k] += 1.5 if not sporca else -1.5
	var meglio: String = valide[0]
	for k in valide:
		if punti[k] > punti[meglio]:
			meglio = k
	return meglio

func bot(i: int) -> Array:
	var d = S["dom"][i]
	if d == null:
		return []
	var valide := []
	for o in d["opz"]:
		if not bool(o.get("dis", false)):
			valide.append(str(o["k"]))
	var io_bene := bene(i)
	match d["tipo"]:
		"visto":
			return ["ok"]
		"capo":
			# Leader forte: lo usa chi sospetta molto del Leader di turno (o un cattivo quando il Leader è un buono)
			if io_bene:
				return ["si" if _credenze(i)["p"][S["leader"]] > 0.6 else "no"]
			return ["si" if (bene(S["leader"]) and rng.randf() < 0.5) else "no"]
		"sfiducia":
			var m := _maschera(S["squadra"])
			if not io_bene:
				return ["no" if (m & (_cattivi_noti(i) | (1 << i))) != 0 else "si"]
			var cred := _credenze(i)
			return ["si" if _pulita(cred, m) < 0.2 else "no"]
		"riflettori", "occhio":
			valide.erase("no")
			if valide.is_empty():
				return ["no"]
			if io_bene:
				# si controlla il compagno di squadra di cui si sospetta di più
				var p: Array = _credenze(i)["p"]
				var peggio: String = valide[0]
				for k in valide:
					if p[int(k)] > p[int(peggio)]:
						peggio = k
				return [peggio] if p[int(peggio)] > 0.25 else ["no"]
			return ["no"] if rng.randf() < 0.6 else [valide[rng.randi_range(0, valide.size() - 1)]]
		"squadra":
			return _bot_squadra(i, int(d["min"])).map(func(x): return str(x))
		"voto":
			return [_bot_voto(i)]
		"missione":
			return [_bot_missione(i)]
		"assassinio":
			return [_bot_assassinio(i, valide)]
		"dama":
			if io_bene:
				# la Dama del Lago va usata su chi lascia più in dubbio
				var p: Array = _credenze(i)["p"]
				var scelto: String = valide[0]
				for k in valide:
					if abs(p[int(k)] - 0.5) < abs(p[int(scelto)] - 0.5):
						scelto = k
				return [scelto]
		"dai", "sub_mostra":
			if io_bene:
				# le carte e le confidenze vanno a chi sembra più affidabile
				var p: Array = _credenze(i)["p"]
				var scelto: String = valide[0]
				for k in valide:
					if p[int(k)] < p[int(scelto)]:
						scelto = k
				return [scelto]
	var scelte := []
	_mescola(valide)
	for j in int(d["min"]):
		scelte.append(valide[j])
	return scelte

# ------------------------------------------------------------------ utilità
func _log(t: String) -> void:
	S["log"].append(t)
	if S["log"].size() > 40:
		S["log"].pop_front()

func _nota(i: int, t: String) -> void:
	S["note"][i].append(t)

func _vuoto(n: int, v) -> Array:
	var a := []
	a.resize(n)
	a.fill(v)
	return a

func _mescola(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

func _interi(v):
	if v is float and v == floor(v):
		return int(v)
	if v is Array:
		var a := []
		for x in v:
			a.append(_interi(x))
		return a
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _interi(v[k])
		return d
	return v
