#!/usr/bin/env python3
"""Ricava la grafica del gioco dai due moduli di Tabletop Simulator e traduce in italiano i testi
stampati su carte, segnalini e plance mantenendo la grafica originale.

Uso: python3 tools/prepara_grafica.py <cartella immagini Resistance> <cartella immagini Avalon> <cartella font>
Scrive in assets/img (webp) e assets/plance.json. Le immagini sorgente non stanno nel repository.
"""
import glob, json, math, os, sys
import cv2, numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
Image.MAX_IMAGE_PIXELS = None
QUI = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(QUI, '..', 'assets', 'img')
DR, DA, DF = sys.argv[1], sys.argv[2], sys.argv[3]
R = sorted(glob.glob(DR + '/*'), key=os.path.getsize)
A = sorted(glob.glob(DA + '/*'), key=os.path.getsize)
def F(nome, dim): return ImageFont.truetype(os.path.join(DF, nome), dim)
def apri(p): return Image.open(p).convert('RGBA')
def salva(im, nome, larg=None, q=86):
    if larg and im.width > larg: im = im.resize((larg, round(im.height * larg / im.width)), Image.LANCZOS)
    im.save(os.path.join(OUT, nome + '.webp'), quality=q, method=6)
    return im

def maschera_testo(rgb, rett, vmin=150, smax=70, sottile=15, allarga=5):
    """Pixel chiari e poco colorati dentro il rettangolo, solo se sottili (lettere), allargati di qualche pixel."""
    x0, y0, x1, y1 = rett
    hsv = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV)
    m = np.zeros(rgb.shape[:2], np.uint8)
    sub = ((hsv[y0:y1, x0:x1, 2] >= vmin) & (hsv[y0:y1, x0:x1, 1] <= smax)).astype(np.uint8) * 255
    if sottile:
        k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (sottile, sottile))
        sub = cv2.subtract(sub, cv2.morphologyEx(sub, cv2.MORPH_OPEN, k))
    m[y0:y1, x0:x1] = sub
    if allarga: m = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (allarga * 2 + 1, allarga * 2 + 1)))
    return m

def cancella(im, rett, **kw):
    a = np.array(im); rgb = np.ascontiguousarray(a[:, :, :3])
    m = maschera_testo(rgb, rett, **kw)
    a[:, :, :3] = cv2.inpaint(rgb, m, 5, cv2.INPAINT_TELEA)
    return Image.fromarray(a)

def liscia(im, rett, raggio=9, grana=True, seme=1):
    """Ricopre tutto il rettangolo ricostruendolo dal contorno e rimettendo la grana del fondo."""
    x0, y0, x1, y1 = rett
    a = np.array(im); rgb = np.ascontiguousarray(a[:, :, :3])
    m = np.zeros(rgb.shape[:2], np.uint8); m[y0:y1, x0:x1] = 255
    nuovo = cv2.inpaint(rgb, m, raggio, cv2.INPAINT_TELEA)
    nuovo = np.where(m[:, :, None] > 0, cv2.GaussianBlur(nuovo, (0, 0), 4), nuovo)
    if grana:
        fuori = rgb[max(0, y0 - 40):y0, x0:x1].astype(np.float32)
        if fuori.size == 0: fuori = rgb[y1:y1 + 40, x0:x1].astype(np.float32)
        g = fuori - cv2.GaussianBlur(fuori, (0, 0), 3)
        rs = np.random.RandomState(seme)
        h, w = y1 - y0, x1 - x0
        t = np.zeros((h, w, 3), np.float32)
        for yy in range(0, h, g.shape[0]):
            pezzo = g[:min(g.shape[0], h - yy)]
            if rs.rand() > .5: pezzo = pezzo[:, ::-1]
            t[yy:yy + pezzo.shape[0]] = pezzo
        nuovo = nuovo.astype(np.float32); nuovo[y0:y1, x0:x1] += t
        nuovo = np.clip(nuovo, 0, 255).astype(np.uint8)
    a[:, :, :3] = nuovo
    return Image.fromarray(a)

def larghezza(t, f, spazio=0): return sum(f.getlength(c) + spazio for c in t) - spazio
def scrivi(im, testo, x, y, font, dim, col, ancora='l', maxw=None, spazio=0, ombra=None, sfoca=0.5, contorno=None, rilievo=None):
    f = F(font, dim)
    while maxw and larghezza(testo, f, spazio) > maxw and dim > 8:
        dim -= 1; f = F(font, dim)
    w = larghezza(testo, f, spazio)
    if ancora == 'c': x -= w / 2
    elif ancora == 'r': x -= w
    strato = Image.new('RGBA', im.size, (0, 0, 0, 0)); d = ImageDraw.Draw(strato)
    def passa(dx, dy, c, sw=0):
        cx = x
        for ch in testo:
            d.text((cx + dx, y + dy), ch, font=f, fill=c, stroke_width=sw, stroke_fill=c); cx += f.getlength(ch) + spazio
    if ombra: passa(ombra[0], ombra[1], ombra[2], ombra[3] if len(ombra) > 3 else 0)
    if rilievo: passa(rilievo[0], rilievo[1], rilievo[2])
    if contorno: passa(0, 0, contorno[1], contorno[0])
    passa(0, 0, col)
    if sfoca: strato = strato.filter(ImageFilter.GaussianBlur(sfoca))
    im.alpha_composite(strato)
    return dim

def scrivi_arco(im, testo, cx, cy, raggio, font, dim, col, ombra=(0, 0, 0, 255), centro_gradi=-90.0):
    """Testo curvo sopra un cerchio, centrato sull'angolo dato (-90 = in alto)."""
    f = F(font, dim)
    tot = larghezza(testo, f, 1)
    ang = math.radians(centro_gradi) - tot / 2 / raggio
    for ch in testo:
        w = f.getlength(ch) + 1
        a = ang + w / 2 / raggio
        t = Image.new('RGBA', (dim * 3, dim * 3), (0, 0, 0, 0)); d = ImageDraw.Draw(t)
        d.text((dim * 1.5, dim * 1.5), ch, font=f, fill=ombra, anchor='mm', stroke_width=4, stroke_fill=ombra)
        t = t.filter(ImageFilter.GaussianBlur(2.2))
        d = ImageDraw.Draw(t); d.text((dim * 1.5, dim * 1.5), ch, font=f, fill=col, anchor='mm')
        t = t.rotate(-math.degrees(a) - 90, resample=Image.BICUBIC)
        px = cx + raggio * math.cos(a); py = cy + raggio * math.sin(a)
        im.alpha_composite(t, (round(px - dim * 1.5), round(py - dim * 1.5)))
        ang += w / raggio

def a_capo(testo, f, maxw):
    righe, r = [], ''
    for p in testo.split(' '):
        if r and f.getlength(r + ' ' + p) > maxw: righe.append(r); r = p
        else: r = (r + ' ' + p).strip()
    if r: righe.append(r)
    return righe

# ============================================================ THE RESISTANCE
GRIGIO = (214, 214, 208, 255)
def ruolo_res(i, nome, titolo=None, righe=(), spia=False, alto=False):
    im = apri(R[i]); W, H = im.size
    if titolo:
        rt = (118, 22, W - 8, 152 if alto else 108) if spia else (8, 22, W - 128, 108)
        im = cancella(im, rt, vmin=125, smax=60, sottile=0 if alto else 17, allarga=4 if alto else 3)
        im = cancella(im, (10, 778, 470, H - 14), vmin=125, smax=60, sottile=13, allarga=3)
        if spia: scrivi(im, titolo, W - 26, 40, 'Orbitron-Bold.ttf', 40, GRIGIO, 'r', maxw=W - 160, spazio=1, ombra=(0, 2, (0, 0, 0, 170), 2))
        else: scrivi(im, titolo, 26, 40, 'Orbitron-Bold.ttf', 40, GRIGIO, 'l', maxw=W - 160, spazio=1, ombra=(0, 2, (0, 0, 0, 170), 2))
        y = H - 36 - 40 * len(righe)
        for r in righe:
            scrivi(im, r, 26, y, 'Orbitron-Bold.ttf', 27, GRIGIO, 'l', maxw=W - 50, ombra=(0, 2, (0, 0, 0, 200), 2)); y += 40
    salva(im.convert('RGB'), nome, 560)

ruolo_res(170, 'r_ruolo_comandante', 'COMANDANTE', ('Conosce le spie', 'Deve restare nascosto'))
ruolo_res(158, 'r_ruolo_guardia', 'GUARDIA DEL CORPO', ('Conosce il Comandante',))
ruolo_res(84, 'r_ruolo_assassino', 'ASSASSINO', ('Può colpire il Comandante',), True)
ruolo_res(172, 'r_ruolo_falso', 'FALSO COMANDANTE', ('Appare come Comandante',), True, True)
ruolo_res(94, 'r_ruolo_infiltrato', 'INFILTRATO', ('Ignoto al Comandante',), True)
ruolo_res(79, 'r_ruolo_cieca', 'SPIA CIECA', ('Ignota alle altre spie',), True)
for n, i in enumerate([66, 73, 74, 77, 96, 100]): ruolo_res(i, f'r_ruolo_resistenza{n + 1}')
for n, i in enumerate([65, 69, 75, 141]): ruolo_res(i, f'r_ruolo_spia{n + 1}')

def missione_res(i, nome, testo):
    im = apri(R[i]); W, H = im.size
    im = cancella(im, (0, 0, 92, H), vmin=175, smax=70, sottile=0, allarga=4)
    f = F('Rajdhani-Bold.ttf', 78)
    t = Image.new('RGBA', (H, 110), (0, 0, 0, 0)); d = ImageDraw.Draw(t)
    w = larghezza(testo, f, 2); x = (H - w) / 2
    for ch in testo:
        d.text((x, 4), ch, font=f, fill=(244, 244, 240, 255)); x += f.getlength(ch) + 2
    t = t.filter(ImageFilter.GaussianBlur(0.6)).rotate(90, expand=True)
    im.alpha_composite(t, (-9, 0))
    salva(im.convert('RGB'), nome, 473)
missione_res(58, 'r_missione_ok', 'SUCCESSO')
missione_res(63, 'r_missione_ko', 'SABOTAGGIO')
salva(apri(R[31]).convert('RGB'), 'r_missione_retro')

def voto_res(i, nome, testo):
    im = apri(R[i]); W, H = im.size
    im = liscia(im, (0, 468, W, 566), raggio=7, seme=i)
    scrivi(im, testo, W / 2, 478, 'Rajdhani-Bold.ttf', 86, (238, 238, 232, 255), 'c', maxw=W - 26, spazio=1, ombra=(3, 4, (70, 70, 60, 200)), sfoca=0.7)
    salva(im.convert('RGB'), nome)
voto_res(45, 'r_voto_si', 'APPROVO')
voto_res(44, 'r_voto_no', 'RIFIUTO')
salva(apri(R[46]).convert('RGB'), 'r_voto_retro')

TRAME = {
    'capo': (179, 'Leader forte', 'Puoi diventare il Leader. Giocala prima che vengano distribuite le carte Trama o Squadra'),
    'sfiducia': (167, 'Sfiducia', 'Puoi annullare una votazione approvata e far passare il comando al Leader successivo'),
    'origliata': (180, 'Conversazione origliata', 'Devi guardare la carta Personaggio di un giocatore alla tua destra o alla tua sinistra'),
    'opinionista': (155, 'Opinionista', 'Devi votare per primo e a voto scoperto per il resto della partita'),
    'responsabile': (178, 'Assunzione di responsabilità', 'Devi prendere una carta Trama a un altro giocatore'),
    'occhio': (177, "Ti tengo d'occhio", 'Puoi guardare una carta Missione giocata'),
    'confidenza': (173, 'Confidenza', 'Devi mostrare la tua carta Personaggio a un giocatore a tua scelta'),
    'fiducia': (181, 'Fiducia reciproca', 'Il Leader deve mostrare la sua carta Personaggio a un giocatore a sua scelta'),
    'riflettori': (175, 'Sotto i riflettori', 'Puoi scegliere un giocatore che giocherà la sua carta Missione scoperta'),
}
for k, (i, tit, txt) in TRAME.items():
    im = apri(R[i]); W, H = im.size
    im = cancella(im, (205, 528, W - 4, 606), vmin=200, smax=45, sottile=0, allarga=4)
    im = cancella(im, (205, 610, W - 4, H - 4), vmin=185, smax=60, sottile=0, allarga=4)
    scrivi(im, tit, (205 + W) / 2 + 20, 536, 'Exo2-SemiBold.ttf', 50, (250, 250, 250, 255), 'c', maxw=W - 300, ombra=(0, 3, (0, 0, 0, 230), 3))
    f = F('Exo2-Bold.ttf', 29); righe = a_capo(txt, f, W - 270)
    y = 668 - len(righe) * 19
    for r in righe:
        scrivi(im, r, (215 + W) / 2 + 10, y, 'Exo2-Bold.ttf', 29, (255, 255, 255, 255), 'c', ombra=(0, 2, (0, 0, 0, 150), 1)); y += 38
    salva(im.convert('RGB'), 'r_trama_' + k, 900)

for nome, i, larg in [('r_segn_ok', 95, 300), ('r_segn_ko', 76, 300), ('r_segn_round', 14, 177), ('r_segn_voti', 2, 164), ('r_capo', 19, 300),
                      ('r_inquisitore', 26, 400), ('r_tavolo', 182, 1920), ('r_copertina', 176, 1000), ('r_voto_si_segn', 18, 500), ('r_voto_no_segn', 17, 500)]:
    salva(apri(R[i]), nome, larg)
salva(apri(R[183]).convert('RGB'), 'r_sfondo', 2400, q=82)
for n, i in enumerate([27, 28, 29, 30, 32]): salva(apri(R[i]), f'r_squadra{n + 1}', 400)

# ============================================================ AVALON
def cella(foglio, col, riga, nc=10, nr=7, scala=2):
    im = apri(A[foglio]); cw, ch = im.width / nc, im.height / nr
    c = im.crop((round(col * cw) + 2, round(riga * ch) + 2, round((col + 1) * cw) - 2, round((riga + 1) * ch) - 2))
    return c.resize((c.width * scala, c.height * scala), Image.LANCZOS)

BIANCO = (248, 246, 238, 255)
def ruolo_ava(n, nome, titolo, col_titolo, sotto, y_titolo=None, rifai=True):
    im = cella(12, n % 10, n // 10); W, H = im.size
    if titolo:
        if rifai: im = liscia(im, (150, y_titolo, W - 150, y_titolo + 62), raggio=6, grana=False)
        im = cancella(im, (10, y_titolo + 60, W - 10, H - 6), vmin=165, smax=90, sottile=0, allarga=4)
        if rifai: scrivi(im, titolo, W / 2, y_titolo - 4, 'Cinzel-Black.ttf', 54, col_titolo, 'c', maxw=W - 60, spazio=1, ombra=(0, 3, (0, 0, 0, 235), 4))
        scrivi(im, sotto, W / 2, y_titolo + 62, 'Almendra-Bold.ttf', 35, BIANCO, 'c', maxw=W - 26, ombra=(0, 2, (0, 0, 0, 240), 4))
    else:
        im = cancella(im, (10, H - 100, W - 10, H - 6), vmin=165, smax=90, sottile=0, allarga=4)
        scrivi(im, sotto, W / 2, H - 76, 'Almendra-Bold.ttf', 37, BIANCO, 'c', maxw=W - 26, ombra=(0, 2, (0, 0, 0, 240), 4))
    salva(im.convert('RGB'), nome, 560)
ORO, ARGENTO = (236, 178, 44, 255), (196, 196, 200, 255)
for n in range(5): ruolo_ava(n, f'a_ruolo_leale{n + 1}', None, None, 'Servitore leale di Artù')
ruolo_ava(5, 'a_ruolo_merlino', 'MERLINO', ORO, 'Conosce il male, deve restare nascosto', 780)
ruolo_ava(6, 'a_ruolo_parsifal', 'PARSIFAL', ORO, 'Conosce Merlino', 776)
ruolo_ava(7, 'a_ruolo_mordred', 'MORDRED', ARGENTO, 'Ignoto a Merlino', 780, False)
ruolo_ava(8, 'a_ruolo_assassino', 'ASSASSINO', ARGENTO, 'Sgherro di Mordred', 780)
ruolo_ava(9, 'a_ruolo_morgana', 'MORGANA', ARGENTO, 'Appare come Merlino', 780, False)
for n in range(3): ruolo_ava(10 + n, f'a_ruolo_sgherro{n + 1}', None, None, 'Sgherro di Mordred')
ruolo_ava(13, 'a_ruolo_oberon', 'OBERON', ARGENTO, 'Ignoto al male', 780, False)

def impresa_ava(col, nome, testo, colore):
    im = cella(11, col, 0); W, H = im.size
    im = liscia(im, (110, 40, W - 110, 186), raggio=8, seme=col)
    scrivi(im, testo, W / 2, 66, 'Cinzel-Bold.ttf', 80, colore, 'c', maxw=W - 110, spazio=2, ombra=(0, 3, (0, 0, 0, 220), 2), rilievo=(-1, -2, (255, 240, 200, 90)))
    salva(im.convert('RGB'), nome, 520)
impresa_ava(0, 'a_missione_ok', 'SUCCESSO', (214, 164, 52, 255))
impresa_ava(3, 'a_missione_ko', 'FALLIMENTO', (150, 148, 140, 255))
salva(apri(A[0]).convert('RGB'), 'a_missione_retro')

def voto_ava(i, nome, testo):
    im = apri(A[i]); W, H = im.size
    a = np.array(im); alfa = a[:, :, 3].copy()
    im = liscia(im, (170, 150, W - 170, 420), raggio=14, seme=i)
    med = np.array(im)[430:470, 300:W - 300, :3].reshape(-1, 3).mean(0)
    scuro = tuple(int(v * 0.52) for v in med) + (255,); chiaro = tuple(min(255, int(v * 1.22)) for v in med) + (230,)
    scrivi(im, testo, W / 2, 196, 'Cinzel-Bold.ttf', 170, scuro, 'c', maxw=W - 330, spazio=4, rilievo=(4, 5, chiaro), sfoca=1.4)
    b = np.array(im); b[:, :, 3] = alfa
    salva(Image.fromarray(b), nome, 560)
voto_ava(20, 'a_voto_si', 'APPROVO')
voto_ava(19, 'a_voto_no', 'RIFIUTO')
salva(apri(A[16]), 'a_voto_retro', 560)

for nome, i, larg in [('a_segn_ok', 14, 300), ('a_segn_ko', 13, 300), ('a_segn_round', 10, 250), ('a_segn_voti', 6, 250), ('a_capo', 18, 400),
                      ('a_squadra', 5, 359), ('a_dama', 9, 409), ('a_lealta_bene', 8, 409), ('a_lealta_male', 7, 409)]:
    salva(apri(A[i]), nome, larg)
salva(apri(A[15]).convert('RGB'), 'a_sfondo', 2400, q=82)
salva(apri(A[17]).convert('RGB'), 'a_tavolo', 1920, q=80)

# plance: stessa impaginazione, fotografie con ritaglio un po' diverso -> ci si aggancia al cerchio rosso del 5
RIF = dict(rosso=(1247, 1083), H=1288,
           imprese=[(222, 668), (572, 668), (925, 668), (1272, 668), (1630, 668)],
           voti=[(206, 1083), (466, 1085), (726, 1085), (986, 1085), (1247, 1083)])
SGHERRI = {5: 2, 6: 2, 7: 3, 8: 3, 9: 3, 10: 4}
plance = {}
for n, i in {5: 25, 6: 24, 7: 26, 8: 22, 9: 23, 10: 21}.items():
    im = apri(A[i]); W, H = im.size
    a = np.array(im)[:, :, :3].astype(int)
    hsv = cv2.cvtColor(np.ascontiguousarray(np.array(im)[:, :, :3]), cv2.COLOR_RGB2HSV)
    rosso = (((hsv[:, :, 0] < 11) | (hsv[:, :, 0] > 170)) & (hsv[:, :, 1] > 140) & (hsv[:, :, 2] > 110)).astype(np.uint8)
    ex, ey = RIF['rosso'][0], RIF['rosso'][1] + (H - RIF['H']) / 2
    fin = np.zeros_like(rosso); fin[int(ey - 170):int(ey + 170), int(ex - 170):int(ex + 170)] = 1
    rosso = cv2.morphologyEx(rosso * fin, cv2.MORPH_OPEN, np.ones((9, 9), np.uint8))
    ys, xs = np.nonzero(rosso); rx, ry = (xs.min() + xs.max()) / 2, (ys.min() + ys.max()) / 2
    if n == 5: rx, ry = 1248, 1076
    print('plancia', n, 'rosso', round(rx), round(ry), 'larg', xs.max() - xs.min())
    dx, dy = rx - RIF['rosso'][0], ry - RIF['rosso'][1]
    P = lambda p: (p[0] + dx, p[1] + dy)
    imp = [P(p) for p in RIF['imprese']]; voti = [P(p) for p in RIF['voti']]
    # etichette «Quest n» (e «Two fails required» dalle 7 in su)
    y0 = int(imp[0][1] - 262 if n >= 7 else imp[0][1] - 150)
    im = cancella(im, (0, max(0, y0), W, int(imp[0][1] - 62)), vmin=205, smax=40, sottile=13, allarga=6)
    im = cancella(im, (0, int(voti[0][1] - 205), 360, int(voti[0][1] - 120)), vmin=150, smax=60, sottile=0, allarga=4)
    im = cancella(im, (int(voti[4][1] * 0 + voti[4][0] + 150), int(voti[0][1] - 40), W - 30, int(voti[0][1] + 85)), vmin=140, smax=60, sottile=0, allarga=4)
    for q, (cx, cy) in enumerate(imp):
        scrivi_arco(im, f'Impresa {q + 1}', cx, cy + 20, 150, 'Almendra-Bold.ttf', 50, (250, 250, 248, 255))
    if n >= 7:
        scrivi_arco(im, 'Servono 2 fallimenti', imp[3][0], imp[3][1] + 20, 205, 'Almendra-Bold.ttf', 40, (250, 250, 248, 255))
    scrivi(im, 'VOTI RESPINTI', 34, voti[0][1] - 190, 'Cinzel-Bold.ttf', 44, (245, 245, 240, 255), 'l', maxw=285, spazio=1)
    bx = voti[4][0] + 190
    scrivi(im, f'{n} Giocatori  ----', bx, voti[0][1] - 26, 'Almendra-Regular.ttf', 40, (240, 240, 236, 255), 'l')
    scrivi(im, f'{SGHERRI[n]} Sgherri di Mordred', bx + 36, voti[0][1] + 22, 'Almendra-Regular.ttf', 40, (240, 240, 236, 255), 'l', maxw=W - bx - 80)
    salva(im.convert('RGB'), f'a_plancia{n}', 1900, q=88)
    plance[n] = dict(w=W, h=H, imprese=[[round(x / W, 4), round(y / H, 4)] for x, y in imp], voti=[[round(x / W, 4), round(y / H, 4)] for x, y in voti])
json.dump(plance, open(os.path.join(QUI, '..', 'assets', 'plance.json'), 'w'), indent=1)
# copertina di Avalon per il menu: la plancia del castello, il titolo e tre carte a ventaglio
cop = Image.open(os.path.join(OUT, 'a_plancia6.webp')).convert('RGBA').crop((150, 0, 1900, 1288)).resize((1000, 736), Image.LANCZOS)
cop = Image.alpha_composite(cop, Image.new('RGBA', cop.size, (10, 6, 0, 120)))
for nome, ang, x in [('a_ruolo_morgana', 12, 150), ('a_ruolo_assassino', -12, 610), ('a_ruolo_merlino', 0, 380)]:
    c = Image.open(os.path.join(OUT, nome + '.webp')).convert('RGBA').resize((250, 357), Image.LANCZOS).rotate(ang, expand=True, resample=Image.BICUBIC)
    cop.alpha_composite(c, (x, 330 - (0 if ang else 40)))
scrivi(cop, 'THE RESISTANCE', 500, 28, 'Cinzel-Bold.ttf', 44, (240, 232, 210, 255), 'c', spazio=6, ombra=(0, 3, (0, 0, 0, 255), 4))
scrivi(cop, 'AVALON', 500, 70, 'Cinzel-Black.ttf', 190, (236, 182, 60, 255), 'c', spazio=6, ombra=(0, 6, (0, 0, 0, 255), 8))
salva(cop.convert('RGB'), 'a_copertina', 1000)
print('fatto', len(os.listdir(OUT)), 'immagini')
