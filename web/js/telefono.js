// Il telefono del giocatore: entra nella stanza, guarda in segreto la propria identità, sceglie la squadra,
// vota e gioca le carte Missione. Le carte sono i comandi: si tocca la carta e si conferma.
// Le regole girano sulla TV: qui arrivano lo stato pubblico e, velati, i segreti di questo giocatore.
import { creaRete, RADICE, vela, svela } from './rete.js';
import { sbloccaAudio, suona } from './suoni.js';

const q = new URLSearchParams(location.search);
const app = document.getElementById('app');
const SUFF = q.get('rete') ? '&rete=' + q.get('rete') : '';
let rete = null;
let codice = (q.get('s') || '').toUpperCase().replace(/[^A-Z]/g, '');
let uid = '';
let nome = localStorage.getItem('res_nome') || '';
let slot = -1;
let posti = {};
let S = null;            // stato pubblico mandato dalla TV
let mio = null;          // i miei segreti (identità, domanda, note)
let io = -1;             // il mio posto nella partita
let scelte = [];         // opzioni toccate per la domanda corrente
let domandaVista = -1;
let inviata = -1;        // id della domanda a cui ho già risposto
let velo = '';           // '', 'id' (identità) oppure il nome di una carta da ingrandire
let ultimaFase = '';

const NOMI = { r: 'The Resistance', a: 'Avalon' };
const TESTI = {
  r: { bene: 'Resistenza', male: 'Spie', missione: 'Missione', dama: 'Inquisitore', ok: 'Successo', ko: 'Sabotaggio' },
  a: { bene: 'Servitori di Artù', male: 'Sgherri di Mordred', missione: 'Impresa', dama: 'Dama del Lago', ok: 'Successo', ko: 'Fallimento' },
};
const RUOLI = ['merlino', 'parsifal', 'assassino', 'morgana', 'mordred', 'oberon'];
const IMG_RUOLO = {
  r: { merlino: 'r_ruolo_comandante', parsifal: 'r_ruolo_guardia', assassino: 'r_ruolo_assassino', morgana: 'r_ruolo_falso', mordred: 'r_ruolo_infiltrato', oberon: 'r_ruolo_cieca' },
  a: { merlino: 'a_ruolo_merlino', parsifal: 'a_ruolo_parsifal', assassino: 'a_ruolo_assassino', morgana: 'a_ruolo_morgana', mordred: 'a_ruolo_mordred', oberon: 'a_ruolo_oberon' },
};
const NOMI_TRAME = { capo: 'Leader forte', sfiducia: 'Sfiducia', origliata: 'Conversazione origliata', opinionista: 'Opinionista', responsabile: 'Assunzione di responsabilità',
  occhio: "Ti tengo d'occhio", confidenza: 'Confidenza', fiducia: 'Fiducia reciproca', riflettori: 'Sotto i riflettori' };

function esc(s) { return String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])); }
function img(n) { return `img/${n}.webp`; }
function gioco() { return S?.gioco === 'a' ? 'a' : 'r'; }
function tema() { document.body.className = 'tema-' + gioco(); }
function chiave() { return uid + ':' + codice; }
function testata() {
  return `<div class="testata"><h1>${S?.gioco ? esc(NOMI[gioco()]) : 'The Resistance e Avalon'}</h1>
    <div class="chi">${esc(nome)}${codice ? ' <span class="tenue">' + esc(codice) + '</span>' : ''}</div></div>`;
}
function atto(k, v) {
  if (slot < 0) return Promise.resolve();
  return rete.push(`${RADICE}/${codice}/acts`, { s: slot, k, v: String(v ?? '') });
}

// ------------------------------------------------------------------ ingresso
function schermataCodice(msg = '') {
  app.innerHTML = `${testata()}<div class="ingresso">
    <div class="copertine"><img src="${img('r_copertina')}" alt=""><img src="${img('a_copertina')}" alt=""></div>
    <div class="box"><h2>Entra nella partita</h2>
    <p>Scrivi il codice di 4 lettere che vedi sulla TV.</p>
    <input id="cod" maxlength="4" placeholder="CODICE" autocapitalize="characters" autocomplete="off">
    <button class="grande" id="vai">ENTRA</button>${msg ? `<p class="male">${esc(msg)}</p>` : ''}</div>
    <div class="box"><h2>Sei il tavolo?</h2><p>Apri il gioco sulla TV, sull'iPad o sul computer che tutti vedono.</p>
    <a class="bottone" href="./${q.get('rete') ? '?rete=' + esc(q.get('rete')) : ''}">APRI IL TAVOLO</a></div></div>`;
  const i = app.querySelector('#cod');
  const vai = () => {
    const c = i.value.toUpperCase().replace(/[^A-Z]/g, '');
    if (c.length === 4) location.search = '?s=' + c + SUFF;
  };
  app.querySelector('#vai').onclick = vai;
  i.onkeydown = (e) => { if (e.key === 'Enter') vai(); };
}

function schermataNome(msg = '') {
  app.innerHTML = `${testata()}<div class="ingresso"><div class="box"><h2>Come ti chiami?</h2>
    <p>Il nome comparirà sulla TV.</p>
    <input id="nome" maxlength="12" placeholder="Il tuo nome" value="${esc(nome)}" autocomplete="off">
    <button class="grande" id="entra">ENTRA</button>${msg ? `<p class="male">${esc(msg)}</p>` : ''}</div></div>`;
  const i = app.querySelector('#nome');
  const entra = async () => {
    const n = i.value.trim().slice(0, 12);
    if (!n) return;
    nome = n;
    localStorage.setItem('res_nome', nome);
    sbloccaAudio();
    await siediti();
  };
  app.querySelector('#entra').onclick = entra;
  i.onkeydown = (e) => { if (e.key === 'Enter') entra(); };
}

async function siediti() {
  const attuali = (await rete.get(`${RADICE}/${codice}/seats`)) || {};
  for (let i = 0; i < 10; i++) {
    if (attuali[i]?.uid === uid) { slot = i; await rete.set(`${RADICE}/${codice}/seats/${i}`, { uid, name: nome }); disegna(); return; }
  }
  for (let i = 0; i < 10; i++) {
    if (attuali[i]) continue;
    try {
      await rete.set(`${RADICE}/${codice}/seats/${i}`, { uid, name: nome });
      slot = i;
      rete.set(`${RADICE}/${codice}/members/${uid}`, true).catch(() => {});
      disegna();
      return;
    } catch (e) { /* posto appena preso da un altro: provo il successivo */ }
  }
  schermataNome('Il tavolo è al completo (10 giocatori).');
}

// ------------------------------------------------------------------ sala d'attesa
function sala() {
  const g = gioco();
  const capo = S.capo === slot;
  const o = S.opz || { ruoli: [] };
  const n = (S.g || []).length;
  let h = `${testata()}<div class="sala">
    <div class="box"><h2>Giocatori: ${n}${n < 5 ? ' <span class="tenue">(minimo 5)</span>' : ''}</h2>
    <div class="elenco">${(S.g || []).map((p) => `<div class="${p.s === slot ? 'acc' : ''}">${esc(p.n)}${p.b ? ' <span class="tenue">finto</span>' : ''}</div>`).join('')}</div></div>`;
  if (capo) {
    h += `<div class="box"><h3>Ruoli speciali: tocca le carte</h3>
      <div class="ruoli">${RUOLI.map((r) => `<button data-o="${r}" class="${o.ruoli.includes(r) ? 'si' : ''}"><img src="${img(IMG_RUOLO[g][r])}" alt=""></button>`).join('')}</div>
      <div class="extra"><button data-o="dama" class="${o.dama ? 'si' : ''}"><img src="${img(g === 'a' ? 'a_dama' : 'r_inquisitore')}" alt=""></button>
      ${g === 'r' ? `<button data-o="trame" class="${o.trame ? 'si' : ''}"><img src="${img('r_trama_capo')}" alt=""></button>` : ''}
      <div class="txt tenue">${esc(TESTI[g].dama)}${o.dama ? ': in gioco' : ': no'}${g === 'r' ? '<br>Carte Trama' + (o.trame ? ': in gioco' : ': no') : ''}</div></div></div>
      <div class="riga"><button class="piccolo" data-k="finti" data-v="+">AGGIUNGI FINTO</button><button class="piccolo" data-k="finti" data-v="-">TOGLI FINTO</button>
      <button class="piccolo" data-k="gioco" data-v="${g === 'r' ? 'a' : 'r'}">PASSA A ${g === 'r' ? 'AVALON' : 'RESISTANCE'}</button></div>
      <button class="grande" data-k="via" ${S.ok ? '' : 'disabled'}>INIZIA LA PARTITA</button>`;
  } else {
    const c = (S.g || []).find((p) => p.s === S.capo);
    h += `<div class="box stato"><p class="grosso">Sei dentro</p><p>Quando ci siete tutti, ${c ? esc(c.n) : 'il tavolo'} fa partire la partita.</p></div>`;
  }
  h += '</div>';
  app.innerHTML = h;
  app.querySelectorAll('[data-o]').forEach((b) => { b.onclick = () => { suona('tocca'); atto('opz', b.dataset.o); }; });
  app.querySelectorAll('[data-k]').forEach((b) => { b.onclick = () => { suona('tocca'); atto(b.dataset.k, b.dataset.v || ''); }; });
}

// ------------------------------------------------------------------ partita
function pista() {
  const g = gioco();
  let h = '<div class="pista">';
  for (let i = 0; i < 5; i++) {
    const fatto = i < S.esiti.length;
    const ora = !fatto && i === S.round && S.fase !== 'fine';
    h += `<div class="mis${ora ? ' ora' : ''}${S.doppio === i && !fatto ? ' due' : ''}">${fatto ? `<img src="${img(g + (S.esiti[i] ? '_segn_ok' : '_segn_ko'))}" alt="">` : S.dim[i]}</div>`;
  }
  h += `<div class="resp tenue">squadre respinte<br><b class="${S.rifiuti >= 3 ? 'male' : ''}">${S.rifiuti} / 5</b></div></div>`;
  return h;
}

function giocatori() {
  const g = gioco();
  return '<div class="giocatori">' + S.g.map((p, i) => {
    const c = ['g'];
    if (i === S.leader && S.fase !== 'fine') c.push('leader');
    if (S.squadra.includes(i)) c.push('squadra');
    if (i === io) c.push('io');
    if (p.a) c.push('attesa');
    let s = '';
    if (i === S.leader && S.fase !== 'fine') s += `<img src="${img(g === 'a' ? 'a_capo' : 'r_capo')}" alt="">`;
    if (S.squadra.includes(i)) s += `<img src="${img(g === 'a' ? 'a_squadra' : 'r_squadra1')}" alt="">`;
    if (S.dama === i) s += `<img src="${img(g === 'a' ? 'a_dama' : 'r_inquisitore')}" alt="">`;
    if (S.voti && S.voti[i] >= 0) s += `<img src="${img(g + (S.voti[i] === 1 ? '_voto_si' : '_voto_no'))}" alt="">`;
    if (p.t && p.t.length) s += `<span class="tenue">${p.t.length}T</span>`;
    return `<div class="${c.join(' ')}"><div class="n">${esc(p.n)}</div><div class="s">${s}</div></div>`;
  }).join('') + '</div>';
}

function domanda(d) {
  const g = gioco();
  const carte = d.opz.some((o) => o.img);
  const multi = d.max > 1;
  let classe = 'una';
  if (carte) classe = 'carte' + (d.opz.length >= 3 ? ' tre' : '');
  else if (d.opz.length > 2) classe = 'nomi' + (d.opz.length > 6 ? ' tre' : '');
  let h = `<div class="box domanda"><h2>${esc(d.titolo)}</h2>`;
  if (d.carta) h += `<img class="cartatrama" src="${img('r_trama_' + d.carta)}" alt="">`;
  h += `<p class="t">${esc(d.testo)}</p><div class="scelte ${classe}">`;
  for (const o of d.opz) {
    const sc = scelte.includes(String(o.k)) ? ' scelta' : '';
    if (o.img) h += `<button class="opz carta${sc}${o.dis ? ' no' : ''}" data-s="${esc(o.k)}" ${o.dis ? 'disabled' : ''}><img src="${img(o.img)}" alt="${esc(o.t)}">${d.tipo === 'sub_responsabile' ? `<span>${esc(o.t.split(':')[0])}</span>` : ''}</button>`;
    else h += `<button class="opz nome${sc}" data-s="${esc(o.k)}">${esc(o.t)}</button>`;
  }
  h += '</div>';
  const pronto = scelte.length >= d.min && scelte.length <= d.max;
  const quante = multi ? ` (${scelte.length} / ${d.max})` : '';
  h += `<button class="grande" id="conferma" ${pronto ? '' : 'disabled'}>CONFERMA${quante}</button></div>`;
  return h;
}

function attesa() {
  const g = gioco();
  const t = TESTI[g];
  const chi = S.g.filter((p) => p.a).map((p) => p.n);
  let h = '<div class="box stato">';
  if (S.fase === 'esito_voto') {
    const si = S.voti.filter((v) => v === 1).length;
    const ok = si > S.voti.length - si;
    h += `<p class="grosso ${ok ? '' : 'male'}">Squadra ${ok ? 'approvata' : 'respinta'}</p><p>${si} a favore, ${S.voti.length - si} contro</p>`;
  } else if (S.fase === 'esito_missione') {
    h += `<div class="rivelate">${(S.rivelate || []).map((c) => `<img src="${img(g + '_missione_' + c)}" alt="">`).join('')}</div>
      <p class="grosso ${S.riuscita ? '' : 'male'}">${esc(t.missione)} ${S.riuscita ? 'riuscita' : 'fallita'}</p>`;
  } else if (S.fase === 'fine') {
    const bene = S.vince === 'bene';
    h += `<p class="grosso ${bene ? '' : 'male'}">Vincono: ${esc(bene ? t.bene : t.male)}</p><p>${esc(S.motivo)}</p>
      <div class="fine">${S.g.map((p, i) => `<div><b>${esc(p.n)}</b> <span class="${S.ruoli[i].b ? 'acc' : 'male'}">${esc(S.ruoli[i].r)}</span></div>`).join('')}</div>`;
    if (S.capo === slot) h += '<button class="grande" id="ancora">NUOVA PARTITA</button>';
  } else if (inviata >= 0 && mio?.d && mio.d.id === inviata) {
    h += '<p class="grosso">Scelta inviata</p>';
  } else {
    const frasi = { ruoli: 'Tutti guardano la propria identità', squadra: `${esc(S.g[S.leader].n)} sceglie la squadra`, voto: 'Si vota la squadra',
      missione: 'La squadra è in azione', trama: 'Carte Trama', dama: esc(t.dama), assassinio: "L'Assassino sceglie chi colpire" };
    h += `<p class="grosso">${frasi[S.fase] || ''}</p>`;
    if (chi.length) h += `<p class="tenue">In attesa di: ${esc(chi.join(', '))}</p>`;
  }
  h += '</div>';
  return h;
}

function veloHtml() {
  if (!velo) return '';
  if (velo !== 'id') {
    return `<div class="velo"><img class="ingrandita" src="${img(velo)}" alt=""><button class="grande" id="chiudi">CHIUDI</button></div>`;
  }
  const visto = mio.d && mio.d.tipo === 'visto' && inviata !== mio.d.id;
  const g = gioco();
  let h = `<div class="velo"><img class="ruolo" src="${img(mio.i)}" alt=""><div class="info box">
    <h2 class="${mio.b ? '' : 'male'}">${esc(mio.r)} <span class="tenue">(${esc(mio.b ? TESTI[g].bene : TESTI[g].male)})</span></h2><p>${esc(mio.x)}</p>`;
  if (mio.sa.length) h += `<ul>${mio.sa.map((s) => `<li><b>${esc(s.n)}</b> ${esc(s.c)}</li>`).join('')}</ul>`;
  if (mio.note.length) h += `<h3>Quello che hai scoperto</h3><ul>${mio.note.map((s) => `<li>${esc(s)}</li>`).join('')}</ul>`;
  h += `</div><button class="grande" id="chiudi">${visto ? 'HO VISTO' : 'NASCONDI'}</button></div>`;
  return h;
}

function partita() {
  const d = mio?.d && mio.d.id !== inviata ? mio.d : null;
  if (d && d.id !== domandaVista) {
    domandaVista = d.id;
    scelte = [];
    suona('turno');
    if (navigator.vibrate) { try { navigator.vibrate(120); } catch (e) { /* ok */ } }
    if (d.tipo === 'visto') velo = 'id';
  }
  const mostraDomanda = d && d.tipo !== 'visto';
  const trame = io >= 0 ? (S.g[io].t || []) : [];
  let h = `${testata()}${pista()}${giocatori()}<div class="principale">${mostraDomanda ? domanda(d) : attesa()}
    <div class="diario">${esc((S.log || []).slice(-2).join(' '))}</div></div>
    <div class="piede">${mio ? '<button id="id">IDENTITÀ</button>' : ''}
    <div class="trame">${trame.map((t) => `<img src="${img('r_trama_' + t)}" data-carta="r_trama_${t}" alt="${esc(NOMI_TRAME[t] || '')}">`).join('')}</div></div>${mio ? veloHtml() : ''}`;
  if (io < 0) h = `${testata()}${pista()}${giocatori()}<div class="principale">${attesa()}<div class="box centro">Partita in corso: segui dal tavolo, entrerai nella prossima.</div></div>`;
  app.innerHTML = h;
  app.querySelectorAll('[data-s]').forEach((b) => {
    b.onclick = () => {
      const k = b.dataset.s;
      suona('tocca');
      if (d.max > 1) {
        if (scelte.includes(k)) scelte = scelte.filter((x) => x !== k);
        else if (scelte.length < d.max) scelte.push(k);
      } else scelte = [k];
      partita();
    };
  });
  const conf = app.querySelector('#conferma');
  if (conf) conf.onclick = () => rispondi(d, scelte);
  const bid = app.querySelector('#id');
  if (bid) bid.onclick = () => { velo = 'id'; partita(); };
  app.querySelectorAll('[data-carta]').forEach((c) => { c.onclick = () => { velo = c.dataset.carta; partita(); }; });
  const ch = app.querySelector('#chiudi');
  if (ch) ch.onclick = () => {
    const visto = velo === 'id' && mio?.d && mio.d.tipo === 'visto' && inviata !== mio.d.id;
    velo = '';
    if (visto) rispondi(mio.d, ['ok']); else partita();
  };
  const an = app.querySelector('#ancora');
  if (an) an.onclick = () => atto('ancora', '');
}

function rispondi(d, c) {
  inviata = d.id;
  suona('carta');
  atto('r', vela(JSON.stringify({ q: d.id, c }), chiave())).catch(() => { inviata = -1; partita(); });
  partita();
}

function disegna() {
  if (!S) { app.innerHTML = `${testata()}<div class="ingresso"><div class="box centro">Collegamento al tavolo...</div></div>`; return; }
  tema();
  if (slot < 0) { if (!app.querySelector('#nome')) schermataNome(); return; }
  if (S.fase === 'sala') { velo = ''; sala(); return; }
  if (S.fase === 'menu' || !S.g) { app.innerHTML = `${testata()}<div class="ingresso"><div class="box centro">Il tavolo sta scegliendo il gioco...</div></div>`; return; }
  io = S.g.findIndex((p) => p.s === slot && !p.b);
  mio = null;
  if (io >= 0 && S.seg && S.seg[io]) {
    try { mio = JSON.parse(svela(S.seg[io], chiave())); } catch (e) { mio = null; }
  }
  if (S.fase !== ultimaFase) {
    if (S.fase === 'esito_missione') suona(S.riuscita ? 'si' : 'no');
    if (S.fase === 'fine') suona('fine');
    ultimaFase = S.fase;
  }
  partita();
}

// ------------------------------------------------------------------ avvio
async function avvia() {
  if (codice.length !== 4) { schermataCodice(); return; }
  disegna();
  try {
    rete = creaRete();
    uid = await rete.init();
  } catch (e) {
    schermataCodice('Non riesco a collegarmi: controlla la connessione e riprova.');
    return;
  }
  const host = await rete.get(`${RADICE}/${codice}/host`).catch(() => null);
  if (!host) { codice = ''; schermataCodice('Stanza non trovata: controlla il codice sulla TV.'); return; }
  rete.on(`${RADICE}/${codice}/seats`, (v) => {
    posti = v || {};
    let trovato = -1;
    for (const k of Object.keys(posti)) if (posti[k]?.uid === uid) trovato = Number(k);
    if (trovato >= 0 && nome === '') nome = posti[trovato].name || '';
    if (trovato !== slot) { slot = trovato; disegna(); }
  });
  rete.on(`${RADICE}/${codice}/game`, (v) => {
    try { S = typeof v === 'string' ? JSON.parse(v) : null; } catch (e) { S = null; }
    if (!S) S = { fase: 'menu' };
    disegna();
  });
  document.addEventListener('pointerdown', sbloccaAudio, { once: true });
}
avvia();
