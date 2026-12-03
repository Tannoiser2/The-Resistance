extends SceneTree
## Partite automatiche con soli giocatori finti: controlla che ogni partita arrivi in fondo rispettando le regole.
## godot --headless --path . --script tests/sim.gd

func _init() -> void:
	var errori := 0
	var stat := {"bene": 0, "male": 0, "assassinio": 0, "merlino_colpito": 0, "cinque": 0, "trame": 0, "dama": 0}
	var partite := 0
	var tipi := {}
	for seme in range(1, int(OS.get_environment("PARTITE")) + 1 if OS.get_environment("PARTITE") != "" else 301):
		var rng := RandomNumberGenerator.new()
		rng.seed = seme
		var n := 5 + seme % 6
		var gioco := "r" if seme % 2 == 0 else "a"
		var ruoli := []
		for r in ["merlino", "parsifal", "assassino", "morgana", "mordred", "oberon"]:
			if rng.randf() < 0.5:
				ruoli.append(r)
		var opz := {"ruoli": ruoli, "dama": rng.randf() < 0.5, "trame": rng.randf() < 0.6}
		var g := []
		for i in n:
			g.append({"nome": "G%d" % (i + 1), "bot": true, "slot": i})
		var m := Motore.new()
		m.nuova(gioco, g, opz, seme)
		# controlli sui ruoli
		var cattivi := 0
		for i in n:
			if not m.bene(i):
				cattivi += 1
		if cattivi != Dati.CATTIVI[n]:
			print("ERRORE cattivi ", seme, " ", cattivi)
			errori += 1
		var passi := 0
		while m.S["fase"] != "fine" and passi < 3000:
			passi += 1
			if m.da_continuare():
				if m.S["fase"] == "esito_missione":
					if m.S["rivelate"].size() != m.dimensione():
						print("ERRORE carte ", seme)
						errori += 1
				m.continua()
				continue
			var att := m.in_attesa()
			if att.is_empty():
				print("ERRORE blocco seme ", seme, " fase ", m.S["fase"], " passo ", m.S["passo"])
				errori += 1
				break
			var i: int = att[rng.randi_range(0, att.size() - 1)]
			var d = m.S["dom"][i]
			tipi[d["tipo"]] = int(tipi.get(d["tipo"], 0)) + 1
			if d["tipo"] == "squadra" and int(d["min"]) != Dati.SQUADRE[n][m.S["round"]]:
				print("ERRORE dimensione ", seme)
				errori += 1
			# una risposta sbagliata deve essere rifiutata
			if m.risposta(i, int(d["id"]) + 99, ["x"]) or m.risposta(i, int(d["id"]), ["zzz"]):
				print("ERRORE risposta non valida accettata ", seme)
				errori += 1
			if d["tipo"] == "missione" and m.bene(i) and m.risposta(i, int(d["id"]), ["ko"]):
				print("ERRORE un buono ha sabotato ", seme)
				errori += 1
			if not m.risposta(i, int(d["id"]), m.bot(i)):
				print("ERRORE risposta rifiutata ", seme, " ", d["tipo"])
				errori += 1
				break
			# ogni tanto salva e ricarica (come quando si riprende una partita)
			if passi % 7 == 0:
				var s := JSON.stringify(m.S)
				var m2 := Motore.new()
				m2.rng.seed = seme * 31 + passi
				m2.carica(JSON.parse_string(s))
				if JSON.stringify(m2.S) != s:
					print("ERRORE salvataggio ", seme)
					errori += 1
				m = m2
			# le carte Trama non si moltiplicano: in tutto sono al massimo 15
			var carte: int = m.S["mazzo"].size() + m.S["da_dare"].size()
			for j in n:
				carte += m.S["mani"][j].size()
			if carte > 15:
				print("ERRORE troppe carte Trama ", seme)
				errori += 1
			var pub := JSON.stringify(m.pubblico())
			if pub.length() > 9000:
				print("ERRORE stato pubblico troppo lungo ", pub.length())
				errori += 1
			for j in n:
				m.segreto(j)
		if m.S["fase"] != "fine":
			print("ERRORE non finita ", seme)
			errori += 1
			continue
		partite += 1
		stat[m.S["vince"]] += 1
		if m.S["bersaglio"] >= 0:
			stat["assassinio"] += 1
			if m.S["vince"] == "male":
				stat["merlino_colpito"] += 1
		if m.S["rifiuti"] >= 5:
			stat["cinque"] += 1
			if not m.S["opz"]["trame"]:
				stat["trame"] += 1
		var ok := 0
		for e in m.S["esiti"]:
			if e:
				ok += 1
		var ko: int = m.S["esiti"].size() - ok
		if m.S["rifiuti"] < 5 and ok < 3 and ko < 3:
			print("ERRORE fine senza tre esiti ", seme)
			errori += 1
		if m.S["vince"] == "bene" and ok < 3:
			print("ERRORE vittoria del bene senza tre successi ", seme)
			errori += 1
	print("partite finite: ", partite, " ", stat)
	print("domande: ", tipi)
	print("ERRORI: ", errori)
	quit(1 if errori > 0 else 0)
