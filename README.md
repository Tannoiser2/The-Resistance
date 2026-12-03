# The Resistance e Avalon

Versione digitale dei due party game a identità nascoste, con le stesse regole e due ambientazioni:
**The Resistance** (fantascienza) e **Avalon** (ciclo arturiano). Da 5 a 10 giocatori.

Si gioca qui: https://tannoiser2.github.io/The-Resistance/

- **La TV fa da tavolo** (Godot 4.7, versione web): menu per scegliere il gioco, sala d'attesa con QR code, plancia,
  squadre, voti e carte missione rivelate.
- **Ogni giocatore usa il telefono** (pagina leggera HTML/JS, `telefono.html`): identità segreta, scelta della squadra,
  voto, carte missione, poteri. Le carte sono i comandi.
- **Online** con Firebase (radice `resistance`, regola comune della ludoteca): chi è lontano segue plancia e diario dal
  telefono. La partita si salva da sola e il tavolo può riprenderla.
- **Giocatori finti** per riempire i posti o provare da soli: deducono i sospetti dalle missioni e dai voti e
  seguono i consigli delle guide dei giocatori esperti (vedi i commenti in `scripts/motore.gd`).

## Cosa c'è

- Regole base complete: squadre per numero di giocatori, cinque rifiuti di fila, doppio fallimento nella quarta
  missione da 7 giocatori in su.
- Ruoli: Merlino / Comandante, Parsifal / Guardia del corpo, Assassino, Morgana / Falso comandante,
  Mordred / Infiltrato, Oberon / Spia cieca.
- Dama del Lago (Avalon) e Inquisitore (The Resistance).
- Carte Trama di The Resistance (15 carte, 9 tipi).
- Carte, segnalini e plance originali tradotti in italiano (`tools/prepara_grafica.py`, dai moduli di Tabletop Simulator).

Nota: con la regola comune di Firebase identità e voti viaggiano velati, non cifrati.

## Sviluppo

- `scripts/motore.gd` regole, `scripts/main.gd` tavolo, `scripts/vista.gd` e `scripts/plancia.gd` schermate,
  `web/` telefoni e ponte con Firebase.
- `godot --headless --path . --script tests/sim.gd` gioca 300 partite automatiche (`PARTITE=1200` per farne di più).
- `tools/costruisci_web.sh` costruisce `build/web`; `node tests/browser.mjs build/web /tmp/prova a 5 0` prova tavolo e
  telefoni nel browser; `python3 tools/controlla_glifi.py` controlla i caratteri nei font.
- Si pubblica a mano (Actions, Pubblica) o con un commit che contiene `[pubblica]`.
