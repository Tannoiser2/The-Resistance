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
		"vince": "", "motivo": "", "bersaglio": -1, "storia": [],
	}
	for i in n:
		S["mani"].append([])
		S["note"].append([])
	_log("Comincia la partita: %d giocatori, %d %s." % [n, Dati.CATTIVI[n], T("male").to_lower()])
	for i in n:
		_chiedi(i, "visto", "La tua identità", "Guarda la tua carta, poi conferma.", [{"k": "ok", "t": "HO VISTO"}])

func carica(d: Dictionary) -> void:
	S = _interi(d)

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
		S["storia"].append({"sq": S["squadra"].duplicate(), "ko": ko})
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
			l.append({"n": nome(j), "c": "è dalla tua parte"})
		elif r == "merlino" and not Dati.bene(rj) and rj != "mordred":
			l.append({"n": nome(j), "c": "è %s" % T("un_male")})
		elif r == "parsifal" and rj in ["merlino", "morgana"]:
			var c := "è %s" % Dati.nome_ruolo(gioco, "merlino")
			if "morgana" in S["opz"]["ruoli"]:
				c = "è %s oppure %s" % [Dati.nome_ruolo(gioco, "merlino"), Dati.nome_ruolo(gioco, "morgana")]
			l.append({"n": nome(j), "c": c})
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
	return {"r": info["nome"], "i": S["g"][i]["img"], "b": bene(i), "x": info["testo"], "sa": sa(i), "d": S["dom"][i],
		"note": S["note"][i].slice(max(0, S["note"][i].size() - 4))}

# ------------------------------------------------------------------ giocatori finti
## quanto un giocatore finto (buono) sospetta di ciascuno, guardando solo le missioni già giocate
func _sospetti(io: int) -> Array:
	var s := _vuoto(S["n"], 0.0)
	for m in S["storia"]:
		var altri: int = m["sq"].size() - (1 if io in m["sq"] else 0)
		for x in m["sq"]:
			if x != io and altri > 0:
				s[x] += float(m["ko"]) / altri if m["ko"] > 0 else -0.25
	return s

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
			return ["si" if rng.randf() < 0.25 else "no"]
		"sfiducia":
			var cattivi := false
			for m in S["squadra"]:
				if not bene(m):
					cattivi = true
			if not io_bene and S["g"][i]["ruolo"] != "oberon":
				return ["no" if cattivi else "si"]
			return ["si" if rng.randf() < 0.1 else "no"]
		"riflettori", "occhio":
			if rng.randf() < 0.4:
				return ["no"]
			valide.erase("no")
			return [valide[rng.randi_range(0, valide.size() - 1)]]
		"squadra":
			var k: int = d["min"]
			var altri := _altri(i)
			_mescola(altri)
			var sq := [i]
			if not io_bene:
				# una spia porta con sé i buoni (e un complice se servono due sabotaggi)
				var buoni := altri.filter(func(x): return bene(x))
				var complici := altri.filter(func(x): return not bene(x))
				if ko_necessari() > 1 and not complici.is_empty():
					sq.append(complici[0])
				for b in buoni:
					if sq.size() < k:
						sq.append(b)
			if io_bene:
				var sos := _sospetti(i)
				altri.sort_custom(func(x, y): return sos[x] < sos[y])
			for a in altri:
				if sq.size() < k and not (a in sq):
					sq.append(a)
			return sq.map(func(x): return str(x))
		"voto":
			if S["rifiuti"] >= 4:
				return ["si"] if io_bene else ["no" if rng.randf() < 0.5 else "si"]
			if io_bene:
				if S["rifiuti"] >= 3:
					return ["si"]
				var sos := _sospetti(i)
				var peggio := 0.0
				for m in S["squadra"]:
					peggio = max(peggio, sos[m])
				if peggio > 0.0:
					return ["si" if rng.randf() < 0.12 else "no"]
				return ["si" if (i in S["squadra"] or rng.randf() < 0.65) else "no"]
			var c := false
			for m in S["squadra"]:
				if not bene(m):
					c = true
			return ["si" if (c or rng.randf() < 0.3) else "no"]
		"missione":
			if io_bene:
				return ["ok"]
			var complici := 0
			for m in S["squadra"]:
				if m != i and not bene(m):
					complici += 1
			if ko_necessari() > 1:
				return ["ko" if complici > 0 else "ok"]
			if S["round"] == 0 and S["squadra"].size() == 2:
				return ["ko" if rng.randf() < 0.3 else "ok"]
			return ["ko" if rng.randf() < (0.85 if complici == 0 else 0.55) else "ok"]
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
