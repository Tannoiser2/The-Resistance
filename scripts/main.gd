extends Control
## Il tavolo (TV): menu dei due giochi, sala d'attesa con QR code, partita. I giocatori usano il telefono;
## qui girano le regole (Motore) e da qui parte lo stato per i telefoni.

const SALVATAGGIO := "resistance_partita"
const NOMI_FINTI := ["Ada", "Bruno", "Clara", "Dario", "Elsa", "Furio", "Gina", "Ivo", "Lea", "Nino"]

var rete: Rete
var vista: Vista
var motore: Motore = null
var gioco := "r"
var schermo := "menu"
var posti := {}          # slot -> {uid, nome}
var finti := 0
var opz := {
	"r": {"ruoli": [], "dama": false, "trame": false},
	"a": {"ruoli": ["merlino", "assassino"], "dama": false, "trame": false},
}
var salvato := {}        # partita salvata trovata all'avvio
var errore := ""
var veloce := false
var parti_con := 0
var versione := 0
var tempo_bot := 0.0
var tempo_esito := 0.0
var in_ripresa := false
var par := {}

func _ready() -> void:
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento)
	vista = Vista.new()
	vista.main = self
	add_child(vista)
	vista.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	par = rete.parametri()
	veloce = par.has("veloce")
	parti_con = int(par.get("parti", 0))
	finti = int(par.get("finti", 0))
	if par.get("opz", "") == "tutto":
		for g in ["r", "a"]:
			opz[g] = {"ruoli": ["merlino", "parsifal", "assassino", "morgana", "mordred", "oberon"], "dama": true, "trame": g == "r"}
	rete.inizia()
	if par.has("gioco"):
		scegli_gioco(str(par["gioco"]))
	else:
		vista.ridisegna()

func _process(d: float) -> void:
	if motore == null or schermo != "tavolo":
		return
	if motore.da_continuare():
		tempo_esito += d
		var attesa := 5.0 if motore.S["fase"] == "esito_voto" else 7.0
		if veloce:
			attesa = 1.2
		if tempo_esito >= attesa:
			tempo_esito = 0.0
			motore.continua()
			_cambiato()
		return
	tempo_esito = 0.0
	tempo_bot += d
	if tempo_bot >= (0.15 if veloce else 1.1):
		tempo_bot = 0.0
		for i in motore.in_attesa():
			if motore.S["g"][i]["bot"]:
				motore.risposta(i, int(motore.S["dom"][i]["id"]), motore.bot(i))
				_cambiato()
				break

# ------------------------------------------------------------------ menu e sala
func scegli_gioco(g: String) -> void:
	gioco = g if g in ["r", "a"] else "r"
	schermo = "sala"
	motore = null
	if rete.web and rete.codice == "":
		rete.avvia("")
	_pubblica_sala()
	vista.ridisegna()

func torna_al_menu() -> void:
	schermo = "menu"
	motore = null
	salvato = {}
	rete.salva_remoto("")
	rete.stato({"fase": "menu"})
	vista.ridisegna()

func riprendi() -> void:
	if salvato.is_empty():
		return
	in_ripresa = true
	rete.avvia(str(salvato.get("codice", "")))

func capotavola() -> int:
	var m := -1
	for s in posti:
		if m < 0 or int(s) < m:
			m = int(s)
	return m

func giocatori_sala() -> Array:
	var l := []
	var slots := posti.keys()
	slots.sort()
	for s in slots:
		l.append({"nome": posti[s]["nome"], "uid": posti[s]["uid"], "slot": int(s), "bot": false})
	for i in finti:
		if l.size() < 10:
			l.append({"nome": NOMI_FINTI[i % NOMI_FINTI.size()], "uid": "", "slot": -1, "bot": true})
	return l

func cambia_finti(d: int) -> void:
	finti = clamp(finti + d, 0, max(0, 10 - posti.size()))
	_pubblica_sala()
	vista.ridisegna()

func cambia_opzione(k: String) -> void:
	var o: Dictionary = opz[gioco]
	if k in ["dama", "trame"]:
		o[k] = not bool(o[k])
	else:
		var r: Array = o["ruoli"]
		if k in r:
			r.erase(k)
			if k == "merlino":
				r.erase("assassino")
				r.erase("parsifal")
				r.erase("morgana")
			if k == "assassino":
				r.erase("merlino")
				r.erase("parsifal")
				r.erase("morgana")
			if k == "parsifal":
				r.erase("morgana")
		else:
			r.append(k)
			if k in ["merlino", "assassino", "parsifal", "morgana"]:
				for x in ["merlino", "assassino"]:
					if not (x in r):
						r.append(x)
			if k == "morgana" and not ("parsifal" in r):
				r.append("parsifal")
	_pubblica_sala()
	vista.ridisegna()

func togli_giocatore(slot: int) -> void:
	rete.togli(slot)
	posti.erase(slot)
	_pubblica_sala()
	vista.ridisegna()

func puo_iniziare() -> bool:
	var n := giocatori_sala().size()
	return n >= 5 and n <= 10

func inizia() -> void:
	if not puo_iniziare():
		return
	motore = Motore.new()
	motore.nuova(gioco, giocatori_sala(), opz[gioco], int(par.get("seme", 0)))
	schermo = "tavolo"
	rete.suono("turno")
	_cambiato()

func nuova_partita() -> void:
	motore = null
	schermo = "sala"
	rete.salva_remoto("")
	_pubblica_sala()
	vista.ridisegna()

func _pubblica_sala() -> void:
	versione += 1
	var l := []
	for g in giocatori_sala():
		l.append({"n": g["nome"], "s": g["slot"], "b": g["bot"]})
	rete.stato({"v": versione, "fase": "sala", "gioco": gioco, "opz": opz[gioco], "g": l, "capo": capotavola(), "ok": puo_iniziare()})

# ------------------------------------------------------------------ partita
func _cambiato() -> void:
	if motore == null:
		return
	versione += 1
	var d := motore.pubblico()
	d["v"] = versione
	d["capo"] = capotavola()
	var seg := {}
	for i in motore.S["n"]:
		var g: Dictionary = motore.S["g"][i]
		if not g["bot"]:
			seg[str(i)] = Dati.vela(JSON.stringify(motore.segreto(i)), str(g["uid"]) + ":" + rete.codice)
	d["seg"] = seg
	rete.stato(d)
	rete.salva_remoto(JSON.stringify({"codice": rete.codice, "gioco": gioco, "opz": opz, "finti": finti, "S": motore.S}))
	vista.ridisegna()

func _posto_di(slot: int) -> int:
	if motore == null:
		return -1
	for i in motore.S["n"]:
		if int(motore.S["g"][i]["slot"]) == slot and not motore.S["g"][i]["bot"]:
			return i
	return -1

func _evento(e: Dictionary) -> void:
	match e.get("e", ""):
		"pronto":
			var s := str(e.get("salvato", ""))
			if s != "":
				var d = JSON.parse_string(s)
				if d is Dictionary and d.has("S") and d.has("codice"):
					salvato = d
			if schermo == "menu":
				vista.ridisegna()
		"errore":
			errore = str(e.get("msg", ""))
			vista.ridisegna()
		"stanza":
			if in_ripresa:
				in_ripresa = false
				if bool(e.get("ripresa", false)) and not salvato.is_empty():
					gioco = str(salvato.get("gioco", "r"))
					finti = int(salvato.get("finti", 0))
					var o = salvato.get("opz", {})
					if o is Dictionary and o.has("r") and o.has("a"):
						opz = o
						for g in ["r", "a"]:
							opz[g]["ruoli"] = Array(opz[g]["ruoli"])
					motore = Motore.new()
					motore.carica(salvato["S"])
					schermo = "tavolo"
					salvato = {}
					_cambiato()
					return
				salvato = {}
				schermo = "sala"
			if schermo == "sala":
				_pubblica_sala()
			vista.ridisegna()
		"posto":
			var s := int(e.get("s", -1))
			if s < 0 or s > 9 or str(e.get("uid", "")) == "":
				return
			posti[s] = {"uid": str(e["uid"]), "nome": str(e.get("nome", "?")).substr(0, 14)}
			if schermo == "sala":
				finti = min(finti, 10 - posti.size())
				_pubblica_sala()
				rete.suono("tocca")
				vista.ridisegna()
				if parti_con > 0 and posti.size() >= parti_con:
					parti_con = 0
					inizia()
			elif motore != null:
				# un telefono rientrato: gli rimando subito lo stato
				_cambiato()
		"via":
			var s := int(e.get("s", -1))
			posti.erase(s)
			if schermo == "sala":
				_pubblica_sala()
				vista.ridisegna()
		"atto":
			_atto(int(e.get("s", -1)), str(e.get("k", "")), str(e.get("v", "")))

func _atto(slot: int, k: String, v: String) -> void:
	if not posti.has(slot):
		return
	if k == "r":
		var i := _posto_di(slot)
		if i < 0 or schermo != "tavolo":
			return
		var testo := Dati.svela(v, str(posti[slot]["uid"]) + ":" + rete.codice)
		var d = JSON.parse_string(testo)
		if not (d is Dictionary) or not d.has("q") or not (d.get("c") is Array):
			return
		var scelte := []
		for c in d["c"]:
			scelte.append(str(c))
		if motore.risposta(i, int(d["q"]), scelte):
			rete.suono("carta")
			_cambiato()
		return
	if slot != capotavola():
		return
	match k:
		"opz":
			if schermo == "sala" and v in ["merlino", "parsifal", "assassino", "morgana", "mordred", "oberon", "dama", "trame"]:
				if v == "trame" and gioco != "r":
					return
				cambia_opzione(v)
		"gioco":
			if schermo in ["sala", "menu"] and v in ["r", "a"]:
				scegli_gioco(v)
		"finti":
			if schermo == "sala":
				cambia_finti(1 if v == "+" else -1)
		"via":
			if schermo == "sala":
				inizia()
		"ancora":
			if schermo == "tavolo" and motore != null and motore.S["fase"] == "fine":
				nuova_partita()
