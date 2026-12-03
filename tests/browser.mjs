// Prova completa nel browser: tavolo (Godot web) + telefoni, collegati con la rete "locale" (BroadcastChannel).
// node tests/browser.mjs [cartella build] [cartella foto] [gioco r|a] [telefoni] [finti] [secondi]
import { createRequire } from 'module';
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PW || 'playwright');
import http from 'http';
import fs from 'fs';
import path from 'path';

const dir = path.resolve(process.argv[2] || 'build/web');
const out = path.resolve(process.argv[3] || '/tmp/prova_web');
const GIOCO = process.argv[4] || 'a';
const NT = Number(process.argv[5] || 5);
const FINTI = Number(process.argv[6] || 0);
const DURATA = Number(process.argv[7] || 240) * 1000;
const LARG = Number(process.env.LARG || 1920), ALT = Number(process.env.ALT || 1080);
fs.mkdirSync(out, { recursive: true });
const tipi = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.pck': 'application/octet-stream',
  '.css': 'text/css', '.ttf': 'font/ttf', '.woff2': 'font/woff2', '.webp': 'image/webp', '.png': 'image/png' };
const srv = http.createServer((req, res) => {
  let p = decodeURIComponent(req.url.split('?')[0]);
  if (p.endsWith('/')) p += 'index.html';
  const f = path.join(dir, p);
  if (!fs.existsSync(f)) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { 'Content-Type': tipi[path.extname(f)] || 'application/octet-stream' });
  fs.createReadStream(f).pipe(res);
}).listen(8765);

const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--autoplay-policy=no-user-gesture-required'] });
const ctx = await browser.newContext();
const errori = [];
const tv = await ctx.newPage();
await tv.setViewportSize({ width: LARG, height: ALT });
tv.setDefaultTimeout(180000);
const P = `${GIOCO}_${LARG}`;
async function foto_tv(n) { try { await tv.screenshot({ path: `${out}/${P}_tv_${n}.png`, timeout: 180000 }); } catch (e) { console.log('foto TV non riuscita', n); } }
tv.on('console', (m) => { if (m.type() === 'error') errori.push('TV: ' + m.text()); });
tv.on('pageerror', (e) => errori.push('TV pageerror: ' + e.message));
if (process.env.MENU) {
  await tv.goto('http://localhost:8765/index.html?rete=locale&noschermo');
  await tv.waitForTimeout(1500);
  await foto_tv('avvio');
  await tv.click('#apri');
  await tv.waitForTimeout(12000);
  await foto_tv('menu');
}
await tv.goto(`http://localhost:8765/index.html?rete=locale&auto=1&veloce&noschermo&gioco=${GIOCO}&finti=${FINTI}&opz=${process.env.OPZ || 'tutto'}`);
let codice = '';
for (let i = 0; i < 240 && !codice; i++) {
  await tv.waitForTimeout(1000);
  codice = await tv.evaluate(() => window.FR?.codice?.() || '');
}
console.log('codice stanza', codice);
await tv.waitForTimeout(2500);
const nomi = ['Stefano', 'Lina', 'Gigi', 'Chiara', 'Marco', 'Anna', 'Piero', 'Sara', 'Tommaso', 'Elena'];
const tel = [];
for (let i = 0; i < NT; i++) {
  const p = await ctx.newPage();
  await p.setViewportSize(i === 1 ? { width: 360, height: 640 } : { width: 390, height: 844 });
  p.on('pageerror', (e) => errori.push(`tel${i} pageerror: ` + e.message));
  p.on('console', (m) => { if (m.type() === 'error') errori.push(`tel${i}: ` + m.text()); });
  await p.goto(`http://localhost:8765/telefono.html?s=${codice}&rete=locale`);
  try { await p.waitForSelector('#nome', { timeout: 60000 }); } catch (e) { await p.screenshot({ path: `${out}/${P}_tel${i}_errore.png` }); throw e; }
  if (i === 0) await p.screenshot({ path: `${out}/${P}_tel_nome.png` });
  await p.fill('#nome', nomi[i]);
  await p.click('#entra');
  tel.push(p);
  await tv.waitForTimeout(700);
}
await tv.waitForTimeout(2000);
await foto_tv('sala');
await tel[0].screenshot({ path: `${out}/${P}_tel0_sala.png` });
await tel[1].screenshot({ path: `${out}/${P}_tel1_sala.png` });
// il capotavola fa partire la partita dal telefono
await tel[0].click('[data-k="via"]');
const t0 = Date.now();
const visti = {};
let fine = false;
let orizz = 0;
while (Date.now() - t0 < DURATA && !fine) {
  for (let i = 0; i < tel.length; i++) {
    const p = tel[i];
    const stato = await p.evaluate(() => {
      const d = document.querySelector('.domanda');
      // lo scorrimento non deve servire mai
      const scorre = document.documentElement.scrollHeight > window.innerHeight + 2 || document.documentElement.scrollWidth > window.innerWidth + 2;
      return { velo: !!document.querySelector('.velo'), titolo: d ? d.querySelector('h2').textContent : '', fine: !!document.querySelector('.fine'), scorre,
        max: d ? document.querySelectorAll('.domanda [data-s]:not([disabled])').length : 0 };
    });
    if (stato.scorre) orizz++;
    if (stato.fine) { fine = true; continue; }
    if (stato.velo) {
      if (!visti.identita) { visti.identita = 1; await p.screenshot({ path: `${out}/${P}_tel${i}_identita.png` }); await foto_tv('ruoli'); }
      if (i === 1 && !visti.identita1) { visti.identita1 = 1; await p.screenshot({ path: `${out}/${P}_tel1_identita.png` }); }
      try { await p.click('#chiudi', { timeout: 2000 }); } catch (e) { /* cambiata */ }
      continue;
    }
    if (stato.titolo) {
      const chiave = stato.titolo.replace(/[^A-Za-zàèéìòù]/g, '').slice(0, 14);
      const quanti = await p.evaluate(() => { const m = document.querySelector('#conferma').textContent.match(/\/ (\d+)/); return m ? Number(m[1]) : 1; });
      const chiavi = await p.evaluate(() => [...document.querySelectorAll('.domanda [data-s]:not([disabled])')].map((b) => b.dataset.s));
      const gia = await p.evaluate(() => [...document.querySelectorAll('.domanda .scelta')].map((b) => b.dataset.s));
      const scelte = chiavi.filter((k) => !gia.includes(k)).sort(() => Math.random() - 0.5).slice(0, Math.max(0, quanti - gia.length));
      try {
        for (const k of scelte) await p.click(`.domanda [data-s="${k}"]`, { timeout: 2000 });
        if (!visti[chiave + i % 2]) {
          visti[chiave + i % 2] = 1;
          await p.screenshot({ path: `${out}/${P}_tel${i}_${chiave}.png` });
          await foto_tv('dom_' + chiave);
        }
        await p.click('#conferma:not([disabled])', { timeout: 2000 });
      } catch (e) { /* cambiata */ }
    }
  }
  const s = await tel[0].evaluate(() => document.querySelector('.stato .grosso')?.textContent || '');
  for (const [k, n] of [['Squadra app', 'voto_si'], ['Squadra resp', 'voto_no'], ['riuscita', 'missione_ok'], ['fallita', 'missione_ko']]) {
    if (s.includes(k) && !visti[n]) { visti[n] = 1; await foto_tv(n); await tel[0].screenshot({ path: `${out}/${P}_tel0_${n}.png` }); }
  }
  await new Promise((r) => setTimeout(r, 150));
}
await tv.waitForTimeout(1500);
await foto_tv('fine');
await tel[0].screenshot({ path: `${out}/${P}_tel0_fine.png` });
await tel[1].screenshot({ path: `${out}/${P}_tel1_fine.png` });
console.log('schermate viste:', Object.keys(visti).join(', '));
console.log('partita finita:', fine, '- volte con pagina che scorre:', orizz);
console.log('errori:', errori.length ? errori.slice(0, 15).join('\n') : 'nessuno');
await browser.close();
srv.close();
process.exit(fine && !errori.length && !orizz ? 0 : 1);
