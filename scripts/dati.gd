class_name Dati
extends RefCounted
## Dati comuni ai due giochi: tabelle delle squadre, ruoli, nomi e immagini per The Resistance ("r") e Avalon ("a").

## giocatori -> numero di spie / sgherri
const CATTIVI := {5: 2, 6: 2, 7: 3, 8: 3, 9: 3, 10: 4}
## giocatori -> componenti della squadra nelle 5 missioni
const SQUADRE := {
	5: [2, 3, 2, 3, 3], 6: [2, 3, 4, 3, 4], 7: [2, 3, 3, 4, 4],
	8: [3, 4, 4, 5, 5], 9: [3, 4, 4, 5, 5], 10: [3, 4, 4, 5, 5],
}
## carte Trama pescate dal Leader a inizio round
const TRAME_PESCATE := {5: 1, 6: 1, 7: 2, 8: 2, 9: 3, 10: 3}
const TRAME_BASE := ["opinionista", "opinionista", "sfiducia", "sfiducia", "occhio", "occhio", "responsabile", "capo"]
const TRAME_SETTE := ["capo", "sfiducia", "origliata", "origliata", "fiducia", "confidenza", "riflettori"]
const TRAME_SUBITO := ["origliata", "responsabile", "confidenza", "fiducia"]

const SPECIALI_BENE := ["merlino", "parsifal"]
const SPECIALI_MALE := ["assassino", "morgana", "mordred", "oberon"]

const GIOCHI := {
	"r": {
		"titolo": "The Resistance", "sotto": "fantascienza",
		"bene": "Resistenza", "male": "Spie", "un_bene": "un membro della Resistenza", "un_male": "una Spia",
		"missione": "Missione", "missioni": "missioni", "leader": "Leader",
		"ok": "Successo", "ko": "Sabotaggio", "dama": "Inquisitore",
		"ruoli": {
			"leale": {"nome": "Resistenza", "img": "r_ruolo_resistenza", "quante": 6, "testo": "Fai riuscire tre missioni."},
			"sgherro": {"nome": "Spia", "img": "r_ruolo_spia", "quante": 4, "testo": "Fai fallire tre missioni senza farti scoprire."},
			"merlino": {"nome": "Comandante", "img": "r_ruolo_comandante", "testo": "Conosci le spie. Se alla fine l'Assassino ti individua, vincono le spie."},
			"parsifal": {"nome": "Guardia del corpo", "img": "r_ruolo_guardia", "testo": "Conosci il Comandante: proteggilo senza farlo scoprire."},
			"assassino": {"nome": "Assassino", "img": "r_ruolo_assassino", "testo": "Se la Resistenza vince tre missioni, puoi ribaltare tutto colpendo il Comandante."},
			"morgana": {"nome": "Falso comandante", "img": "r_ruolo_falso", "testo": "Alla Guardia del corpo appari come il Comandante."},
			"mordred": {"nome": "Infiltrato", "img": "r_ruolo_infiltrato", "testo": "Il Comandante non sa che sei una spia."},
			"oberon": {"nome": "Spia cieca", "img": "r_ruolo_cieca", "testo": "Non conosci le altre spie e loro non conoscono te."},
		},
	},
	"a": {
		"titolo": "Avalon", "sotto": "ciclo arturiano",
		"bene": "Servitori di Artù", "male": "Sgherri di Mordred", "un_bene": "un Servitore leale di Artù", "un_male": "uno Sgherro di Mordred",
		"missione": "Impresa", "missioni": "imprese", "leader": "Leader",
		"ok": "Successo", "ko": "Fallimento", "dama": "Dama del Lago",
		"ruoli": {
			"leale": {"nome": "Servitore leale di Artù", "img": "a_ruolo_leale", "quante": 5, "testo": "Fai riuscire tre imprese."},
			"sgherro": {"nome": "Sgherro di Mordred", "img": "a_ruolo_sgherro", "quante": 3, "testo": "Fai fallire tre imprese senza farti scoprire."},
			"merlino": {"nome": "Merlino", "img": "a_ruolo_merlino", "testo": "Conosci il male. Se alla fine l'Assassino ti individua, vince il male."},
			"parsifal": {"nome": "Parsifal", "img": "a_ruolo_parsifal", "testo": "Conosci Merlino: proteggilo senza farlo scoprire."},
			"assassino": {"nome": "Assassino", "img": "a_ruolo_assassino", "testo": "Se il bene vince tre imprese, puoi ribaltare tutto colpendo Merlino."},
			"morgana": {"nome": "Morgana", "img": "a_ruolo_morgana", "testo": "A Parsifal appari come Merlino."},
			"mordred": {"nome": "Mordred", "img": "a_ruolo_mordred", "testo": "Merlino non sa che servi il male."},
			"oberon": {"nome": "Oberon", "img": "a_ruolo_oberon", "testo": "Non conosci gli altri sgherri e loro non conoscono te."},
		},
	},
}

const TRAME := {
	"capo": {"nome": "Leader forte", "testo": "Puoi diventare il Leader prima che si formi la squadra."},
	"sfiducia": {"nome": "Sfiducia", "testo": "Puoi annullare una votazione approvata: il comando passa al Leader successivo."},
	"origliata": {"nome": "Conversazione origliata", "testo": "Devi guardare la carta Personaggio di un vicino."},
	"opinionista": {"nome": "Opinionista", "testo": "Voti per primo e a voto scoperto per il resto della partita."},
	"responsabile": {"nome": "Assunzione di responsabilità", "testo": "Devi prendere una carta Trama a un altro giocatore."},
	"occhio": {"nome": "Ti tengo d'occhio", "testo": "Puoi guardare una carta Missione giocata."},
	"confidenza": {"nome": "Confidenza", "testo": "Devi mostrare la tua carta Personaggio a un giocatore."},
	"fiducia": {"nome": "Fiducia reciproca", "testo": "Il Leader deve mostrare la sua carta Personaggio a un giocatore."},
	"riflettori": {"nome": "Sotto i riflettori", "testo": "Puoi far giocare a un giocatore la carta Missione scoperta."},
}

static func nome_ruolo(gioco: String, ruolo: String) -> String:
	return GIOCHI[gioco]["ruoli"][ruolo]["nome"]

static func bene(ruolo: String) -> bool:
	return ruolo in ["leale", "merlino", "parsifal"]

## offusca un testo con una chiave (uid + codice stanza): non è crittografia, serve solo a non lasciare i segreti in chiaro
static func vela(testo: String, chiave: String) -> String:
	var b := testo.to_utf8_buffer()
	var k := chiave.to_utf8_buffer()
	if k.is_empty():
		k = "x".to_utf8_buffer()
	for i in b.size():
		b[i] = b[i] ^ k[i % k.size()] ^ ((i * 7 + 13) & 0xFF)
	return Marshalls.raw_to_base64(b)

static func svela(velato: String, chiave: String) -> String:
	var b := Marshalls.base64_to_raw(velato)
	var k := chiave.to_utf8_buffer()
	if k.is_empty():
		k = "x".to_utf8_buffer()
	for i in b.size():
		b[i] = b[i] ^ k[i % k.size()] ^ ((i * 7 + 13) & 0xFF)
	return b.get_string_from_utf8()
