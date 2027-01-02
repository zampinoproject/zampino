// Il tappeto di puntini, le dita che diventano mouse, la freccia e lo schermo da ingrandire.
// Gli stessi gesti e le stesse misure dell'app per iPhone (iPhone/Tappeto.swift, Bordi.swift, Freccia.swift).
import { BIANCO, NERO, colpetto, css, fermo, ic, L, mescola, stringi } from "./base.js";

const PASSO = 27, LATI = ["luce", "volume"], ORO = [1, 0.84, 0.42];
const adesso = () => performance.now() / 1000;
export function zampa(c, x, y, l, gira, colore) {
  c.save(); c.translate(x, y); c.rotate(gira); c.fillStyle = colore; c.beginPath(); c.ellipse(0, 0.18 * l, 0.27 * l, 0.22 * l, 0, 0, 7); c.fill();
  for (const [a, b, r] of [[-0.38, -0.12, -0.42], [-0.14, -0.35, -0.13], [0.14, -0.35, 0.13], [0.38, -0.12, 0.42]]) { c.beginPath(); c.ellipse(a * l, b * l, 0.1 * l, 0.14 * l, r, 0, 7); c.fill(); }
  c.restore();
}
/** Ogni tanto il telefono non dice che un dito si è alzato, e quello dopo sembrerebbe il secondo: la freccia non si muoverebbe più.
 * Quante dita ci sono davvero lo sanno i tocchi: quelle in più, le più vecchie, si buttano. */
function soloVere(el, dita, tolte) {
  let vere = 0; const guarda = (e) => { if (dita.size <= vere) return; for (const k of dita.keys()) { if (dita.size <= vere) break; dita.delete(k); } tolte(e.timeStamp); };
  for (const n of ["touchstart", "touchmove"]) el.addEventListener(n, (e) => { vere = e.targetTouches.length; guarda(e); }, { passive: true });
  for (const n of ["touchend", "touchcancel"]) el.addEventListener(n, (e) => { vere = e.targetTouches.length; setTimeout(() => guarda(e), 80); }, { passive: true });
}
export function prepara(t, pezzo, fine = 3) {
  const d = Math.min(devicePixelRatio || 1, fine), w = t.clientWidth, a = t.clientHeight;
  if (t.width !== Math.round(w * d) || t.height !== Math.round(a * d)) { t.width = Math.round(w * d); t.height = Math.round(a * d); }
  const c = t.getContext("2d"); c.setTransform(d, 0, 0, d, 0, 0); if (pezzo === undefined) { c.clearRect(0, 0, w, a); return [c, w, a]; }
  c.save(); const [x, y, x2, y2] = pezzo ?? [0, 0, w, a]; c.beginPath(); c.rect(x, y, x2 - x, y2 - y); c.clip(); c.clearRect(x, y, x2 - x, y2 - y); return c;
}

/** Si ridisegna solo quando succede qualcosa: da fermo non consuma niente. */
export class Tappeto {
  dita = []; ultimo = null; alzato = -9; impronte = []; zona = [0, 0]; tinta = [0.95, 0.33, 0.18];
  fili = Object.fromEntries(LATI.map((l) => [l, { forza: 0, valore: 0.5, spinta: 0, meta: 0.5, oltre: 0, metaOltre: 0, prova: false }])); lato = null; prova = null;
  #gira = false; #dito = false; #prima = 0; #fino = 0; #verso = null; #comera = ""; #sporco = [];
  constructor(tela, livello) { this.tela = tela; this.livello = livello; new ResizeObserver(() => this.sveglia()).observe(tela); }
  colora(c) { this.#verso = { da: this.tinta, a: c, quando: adesso() }; this.sveglia(0.8); }
  sveglia(s = 0.1) { this.#fino = Math.max(this.#fino, adesso() + s); if (!this.#gira && this.tela.clientWidth) { this.#gira = true; this.#prima = adesso(); requestAnimationFrame(() => this.#passo()); } }
  tocca(d) { if (!d.length && this.dita.length) { this.ultimo = this.dita[0]; this.alzato = adesso(); } this.dita = d; this.sveglia(0.6); }
  impronta(x, y, destro) { this.impronte.push({ x, y, destro, gira: Math.random() * 0.9 - 0.45, quando: adesso() }); if (this.impronte.length > 6) this.impronte.shift(); this.sveglia(1); }
  prendi(l, v, prova = false) { const f = this.fili[l]; f.prova = prova; if (f.forza < 0.05) { f.valore = v; f.spinta = 0; } f.meta = v; f.metaOltre = 0; if (prova) { this.prova = l; } else { this.lato = l; this.prova = null; } clearTimeout(this.#via); this.sveglia(2); }
  vai(v, oltre) { const f = this.fili[this.lato]; if (f) { f.meta = v; f.metaOltre = oltre; this.sveglia(2); } }
  #via; lascia() { if (this.lato) this.fili[this.lato].metaOltre = 0; this.#via = setTimeout(() => { this.lato = null; this.sveglia(1.5); }, 700); this.sveglia(2.4); }
  smetti() { this.prova = null; this.sveglia(1.5); }
  /** Quanti disegni al secondo mentre un dito si muove: appena aperta, e adesso. Se il secondo scende, qualcosa si affatica. */
  ritmo = { prima: [], ora: [] };
  #conta(ms) { const { prima, ora } = this.ritmo; if (prima.length < 300) prima.push(ms); ora.push(ms); if (ora.length > 300) ora.shift(); }
  coloreDi(l) { return l === "luce" ? ORO : mescola(this.tinta, BIANCO, 0.45); }

  #passo() {
    const ora = adesso(), dt = stringi(ora - this.#prima, 0, 0.05); if (this.dita.length && this.#dito) this.#conta((ora - this.#prima) * 1000); this.#dito = this.dita.length > 0; this.#prima = ora;
    if (this.#verso) { const k = stringi((ora - this.#verso.quando) / 0.6); this.tinta = mescola(this.#verso.da, this.#verso.a, k * (2 - k)); if (k === 1) this.#verso = null; }
    for (const l of LATI) {
      const f = this.fili[l], su = this.lato === l || this.prova === l;
      f.forza += ((su ? 1 : 0) - f.forza) * (1 - Math.exp(-dt * (su ? 11 : 5))); if (!su && f.forza < 0.01) f.forza = 0; f.oltre += (f.metaOltre - f.oltre) * (1 - Math.exp(-dt * 16));
      if (fermo()) f.valore = f.meta; else { const k = this.prova === l ? 24 : 420, c = this.prova === l ? 9.5 : 28, p = dt / 5; for (let i = 0; i < 5; i++) { f.spinta += ((f.meta - f.valore) * k - f.spinta * c) * p; f.valore += f.spinta * p; } }
    }
    this.impronte = this.impronte.filter((m) => ora - m.quando < 0.9);
    this.#disegna(ora);
    if (this.tela.clientWidth && (this.dita.length || this.lato || this.prova || ora < this.#fino)) requestAnimationFrame(() => this.#passo()); else this.#gira = false;
  }
  #disegna(ora) {
    const t = this.tinta, quieto = fermo(), w = this.tela.clientWidth, a = this.tela.clientHeight;
    const resto = Math.max(0, 1 - (ora - this.alzato) / 0.45), punti = this.dita.length ? this.dita.map((p) => [...p, 1]) : this.ultimo && resto > 0 ? [[...this.ultimo, resto * resto]] : [];
    const nx = Math.floor(w / PASSO) + 1, ny = Math.floor(a / PASSO) + 1, ox = (w - (nx - 1) * PASSO) / 2, oy = (a - (ny - 1) * PASSO) / 2;
    const fili = LATI.filter((l) => this.fili[l].forza > 0.01).map((l) => [l, this.fili[l], this.coloreDi(l)]);
    // Se si muove solo il dito, si rifà solo il pezzo che gli sta attorno: il resto è già giusto, e il telefono respira.
    const calmo = !fili.length && !this.impronte.length && !this.#verso, come = calmo ? JSON.stringify([w, a, devicePixelRatio, t, this.zona, LATI.map((l) => this.livello(l))]) : "", qui = punti.map(([x, y]) => [x, y]);
    const pezzo = calmo && come === this.#comera && qui.length + this.#sporco.length ? [...qui, ...this.#sporco].reduce((r, [x, y]) => [Math.min(r[0], x - 142), Math.min(r[1], y - 142), Math.max(r[2], x + 142), Math.max(r[3], y + 142)], [1e9, 1e9, -1e9, -1e9]).map((v, i) => i < 2 ? Math.floor(v) : Math.ceil(v)) : null;
    this.#comera = come; this.#sporco = qui; const c = prepara(this.tela, pezzo, 2); // i puntini non hanno bisogno di più, e il telefono copia meno della metà
    c.fillStyle = css(mescola(t, BIANCO, 0.25), 0.42); c.beginPath(); const vivi = [];
    for (let i = 0; i < nx; i++) for (let j = 0; j < ny; j++) {
      let x = ox + i * PASSO, y = oy + j * PASSO, f = 0, balla = 0, colori = null; if (pezzo && (x < pezzo[0] - 4 || y < pezzo[1] - 4 || x > pezzo[2] + 4 || y > pezzo[3] + 4)) continue;
      for (const [px, py, forza] of punti) { const dx = x - px, dy = y - py, d = Math.max(Math.hypot(dx, dy), 1); if (d > 130) continue; const k = (1 - d / 130) ** 2 * forza; if (!quieto) { x += dx / d * k * 20; y += dy / d * k * 20; } f = Math.max(f, k); }
      for (const [l, filo, suo] of fili) { const [k, s] = this.#balla(l, filo, l === "volume" ? w - ox - i * PASSO : ox + i * PASSO, oy + j * PASSO, j, quieto ? 0 : ora); if (k <= 0.01) continue; if (!quieto) x += (l === "volume" ? -1 : 1) * s; (colori ??= []).push([suo, Math.min(k * 1.6, 1)]); balla = Math.max(balla, k); }
      if (f < 0.004 && !balla) { c.moveTo(x + 1.5, y); c.arc(x, y, 1.5, 0, 7); } else vivi.push([x, y, f, balla, colori]);
    }
    c.fill();
    for (const [x, y, f, balla, colori] of vivi) { let q = mescola(t, BIANCO, 0.25 + 0.5 * f); for (const [s, k] of colori ?? []) q = mescola(q, s, k); c.fillStyle = css(q, 0.42 + 0.58 * Math.max(f, balla)); c.beginPath(); c.arc(x, y, 1.5 + Math.max(3.4 * f, 3.1 * balla), 0, 7); c.fill(); }
    for (const m of this.impronte) { const e = ora - m.quando, g = quieto ? 1 : 0.8 + 0.2 * Math.min(1, e / 0.12); zampa(c, m.x, m.y, (m.destro ? 74 : 58) * g, m.gira, `rgba(255,255,255,${Math.max(0, 1 - e / 0.9) * 0.92})`); }
    if (this.zona[1] - this.zona[0] > 60) for (const l of LATI) { const v = this.livello(l); if (v !== null && v !== undefined) this.#filo(c, w, l, v, ora); }
    c.restore();
  }
  #balla(l, f, da, y, riga, ora) {
    const [su, giu] = this.zona; if (da >= 150 || y < su || y > giu) return [0, 0];
    const v = stringi(f.valore), testa = giu - (giu - su) * v, sotto = stringi((y - testa + 6) / 18), q = (y - testa) / 36, goccia = Math.exp(-q * q - da / 50); let acceso;
    if (l === "volume") { const salto = 0.5 + 0.5 * Math.sin(riga * 2.1 + ora * 6.3) * Math.cos(riga * 0.8 - ora * 3.7); acceso = stringi((24 + 105 * salto * (0.3 + 0.7 * v) - da) / 30) * (1 - da / 210); }
    else acceso = Math.exp(-da / (30 + 50 * v)) * (0.72 + 0.28 * Math.sin(da * 0.06 - ora * 4.2 + y * 0.012));
    return [f.forza * Math.max(sotto * acceso, goccia), f.forza * goccia * (13 + 10 * Math.abs(f.oltre))];
  }
  /** Il filo al limite dello schermo: si gonfia dove arriva il livello. */
  #filo(c, w, l, livello, ora) {
    const f = this.fili[l], [su, giu] = this.zona, forza = f.forza, v = stringi(forza > 0.02 ? f.valore : livello), testa = giu - (giu - su) * v, colore = this.coloreDi(l), destra = l === "volume", bordo = destra ? w : 0, dentro = destra ? -1 : 1;
    const spessa = (y) => { const punta = Math.min(1, (y - su) / 22, (giu - y) / 22), q = (y - testa - 7) / (20 + 8 * Math.abs(f.oltre)), onda = fermo() ? 0 : 1.3 * Math.sin(y * 0.055 + ora * 7) * stringi((y - testa) / 40); return Math.max((1.6 + 2.2 * forza + (6 + 5 * Math.abs(f.oltre)) * forza * Math.exp(-q * q) + onda * forza) * Math.sqrt(Math.max(punta, 0)), 0); };
    c.beginPath(); c.moveTo(bordo, su); for (let y = su; y <= giu; y += 2.5) c.lineTo(bordo + dentro * spessa(y), y); c.lineTo(bordo, giu); c.closePath();
    c.fillStyle = `rgba(255,255,255,${0.1 + 0.08 * forza})`; c.fill();
    const g = c.createLinearGradient(0, testa - 12, 0, giu); g.addColorStop(0, css(colore, 0)); g.addColorStop(Math.min(0.999, 14 / Math.max(giu - testa + 12, 15)), css(mescola(colore, BIANCO, 0.45 * forza))); g.addColorStop(1, css(colore, 0.55));
    c.save(); c.globalAlpha = 0.4 + 0.6 * forza; if (forza > 0.02) { c.shadowColor = css(colore, 0.85 * forza); c.shadowBlur = 18; } c.fillStyle = g; c.fill(); c.restore();
    if (forza <= 0.03) return;
    const t = f.prova ? `↕\uFE0E  ${destra ? L("Volume") : L("Luminosità")}` : Math.round(v * 100) + "%", lontano = (f.prova ? 34 : 60) - 14 * (1 - forza);
    c.save(); c.globalAlpha = Math.min(1, forza * 1.2); c.shadowColor = "rgba(0,0,0,.6)"; c.shadowBlur = 10; c.fillStyle = "#fff"; c.font = "700 17px ui-rounded, system-ui"; c.textBaseline = "middle"; c.textAlign = destra ? "right" : "left"; c.fillText(t, destra ? w - lontano : lontano, stringi(testa, su + 14, giu - 14)); c.restore();
  }
}

/** Un dito muove, un tocco è un clic, due scorrono, tre cambiano scrivania. In piedi, sui bordi, volume e luminosità. */
export class Dita {
  #d = new Map(); #massimo = 0; #inizio = 0; #strada = 0; #tot = [0, 0]; #ultimo = -9; #difila = 0; #trascina = false; #fatto = false; #spinta = [0, 0]; #scivolo = 0; #bordo = null;
  constructor(el, tappeto, { manda, livello, regola, inizia }) {
    Object.assign(this, { el, tappeto, manda, livello, regola, inizia });
    el.addEventListener("touchstart", (e) => e.preventDefault(), { passive: false });
    el.addEventListener("pointerdown", (e) => this.#giu(e)); el.addEventListener("pointermove", (e) => this.#muove(e));
    el.addEventListener("pointerup", (e) => this.#su(e, false)); el.addEventListener("pointercancel", (e) => this.#su(e, true));
    soloVere(el, this.#d, (t) => this.#daCapo(t / 1000));
    el.addEventListener("wheel", (e) => { e.preventDefault(); manda({ scorri: { x: -e.deltaX, y: -e.deltaY } }); }, { passive: false }); el.addEventListener("contextmenu", (e) => e.preventDefault());
  }
  #dove = null; #punto(e) { const r = this.#dove ??= this.el.getBoundingClientRect(); return [e.clientX - r.left, e.clientY - r.top]; }
  #mostra() { this.tappeto.tocca([...this.#d.values()].map((x) => x.ora)); }
  #lato([x, y]) { const [su, giu] = this.tappeto.zona, w = this.el.clientWidth; return this.el.clientHeight <= w || giu - su < 60 || y < su || y > giu ? null : x < 34 ? "luce" : x > w - 34 ? "volume" : null; }
  #giu(e) {
    if (!this.#d.size) this.#dove = null; this.#ferma(); this.inizia?.(); this.el.setPointerCapture?.(e.pointerId); const p = this.#punto(e), t = e.timeStamp / 1000;
    if (!this.#d.size) {
      this.#massimo = 0; this.#strada = 0; this.#tot = [0, 0]; this.#inizio = t; this.#fatto = false; this.#bordo = null;
      const l = this.#difila > 0 && t - this.#ultimo < 0.28 ? null : this.#lato(p), v = l && this.livello(l); if (l && v !== null && v !== undefined) this.#bordo = { l, id: e.pointerId, da: p, valore: v, preso: false };
    } else if (this.#bordo && !this.#bordo.preso) this.#bordo = null;
    this.#d.set(e.pointerId, { ora: p }); this.#massimo = Math.max(this.#massimo, this.#d.size); this.#mostra();
  }
  #tiraBordo() {
    const b = this.#bordo; if (!b) return false; const p = this.#d.get(b.id)?.ora; if (!p) return true;
    if (!b.preso) { const dx = p[0] - b.da[0], dy = p[1] - b.da[1]; if (Math.hypot(dx, dy) <= 7) return true; if (Math.abs(dy) <= Math.abs(dx) * 1.3) { this.#bordo = null; return false; } b.preso = true; b.da = p; this.#difila = 0; this.tappeto.prendi(b.l, b.valore); colpetto(); }
    const [su, giu] = this.tappeto.zona, corsa = stringi((giu - su) * 0.7, 170, 380), cerca = b.valore + (b.da[1] - p[1]) / corsa, v = stringi(cerca), prima = this.livello(b.l) ?? v;
    this.tappeto.vai(v, stringi((cerca - v) * 5, -1, 1)); if (Math.abs(cerca - v) > 0.2) { b.valore = v + (cerca > v ? 0.2 : -0.2); b.da = p; }
    if (v !== prima) { if (Math.floor(v * 16) !== Math.floor(prima * 16)) colpetto(4); this.regola(b.l, v); } return true;
  }
  #muove(e) {
    const q = this.#d.get(e.pointerId); if (!q) return; const p = this.#punto(e), n = this.#d.size, dx = (p[0] - q.ora[0]) / n, dy = (p[1] - q.ora[1]) / n; q.ora = p;
    if (!dx && !dy) return; if (this.#tiraBordo()) return this.#mostra();
    this.#strada += Math.hypot(dx, dy); this.#tot[0] += dx; this.#tot[1] += dy; this.#mostra();
    if (this.#massimo === 1) {
      if (this.#strada <= 3) return;
      if (!this.#trascina && this.#difila > 0 && this.#inizio - this.#ultimo < 0.28) { this.#trascina = true; this.#difila = 0; colpetto(12); this.manda({ tieni: { _0: true } }); }
      const g = 1.25 + Math.min(Math.hypot(dx, dy) / 9, 2.6); this.manda({ muovi: { x: dx * g, y: dy * g } });
    } else if (this.#massimo === 2) { if (this.#strada <= 5) return; this.#spinta = [dx * 2, dy * 2]; this.manda({ scorri: { x: dx * 2.1, y: dy * 2.1 } }); }
    else if (!this.#fatto && Math.hypot(...this.#tot) > 45) { this.#fatto = true; colpetto(12); const [x, y] = this.#tot; this.manda({ azione: { _0: Math.abs(x) > Math.abs(y) ? (x < 0 ? "spazioDestra" : "spazioSinistra") : "missionControl" } }); }
  }
  #su(e, annullato) {
    if (!this.#d.delete(e.pointerId)) return; const p = this.#punto(e), t = e.timeStamp / 1000; this.#mostra();
    const b = this.#bordo; if (b && (b.id === e.pointerId || !this.#d.size)) { this.#bordo = null; if (b.preso) { this.tappeto.lascia(); this.#massimo = 9; this.#fatto = true; } }
    if (this.#d.size) return;
    if (this.#trascina) { this.#trascina = false; this.manda({ tieni: { _0: false } }); return; }
    if (annullato) return;
    if (t - this.#inizio < 0.26 && this.#strada < 9) {
      if (this.#massimo === 1) { this.#difila = this.#inizio - this.#ultimo < 0.32 ? Math.min(this.#difila + 1, 3) : 1; this.#ultimo = t; colpetto(); this.tappeto.impronta(...p, false); this.manda({ clic: { destro: false, volte: this.#difila } }); }
      else if (this.#massimo === 2) { colpetto(); this.tappeto.impronta(...p, true); this.manda({ clic: { destro: true, volte: 1 } }); }
    } else if (this.#massimo === 2 && Math.hypot(...this.#spinta) > 3) {
      let prima = performance.now(); const via = (ora) => { const k = Math.min((ora - prima) / 16.67, 3), q = 0.94 ** k; prima = ora; this.#spinta = this.#spinta.map((v) => v * q); if (Math.hypot(...this.#spinta) < 0.4) return this.#ferma(); this.manda({ scorri: { x: this.#spinta[0] * 2.1 * k, y: this.#spinta[1] * 2.1 * k } }); this.#scivolo = requestAnimationFrame(via); };
      this.#scivolo = requestAnimationFrame(via);
    }
  }
  /** Via le dita che non c'erano: il gesto ricomincia da quelle rimaste. */
  #daCapo(t) { if (this.#trascina) { this.#trascina = false; this.manda({ tieni: { _0: false } }); } if (this.#bordo?.preso) this.tappeto.lascia(); this.#bordo = null; this.#massimo = this.#d.size; this.#strada = 0; this.#tot = [0, 0]; this.#inizio = t; this.#fatto = false; this.#mostra(); }
  #ferma() { cancelAnimationFrame(this.#scivolo); this.#spinta = [0, 0]; }
  /** Si è cambiata pagina con le dita ancora giù. */
  molla() { this.#ferma(); if (this.#trascina) { this.#trascina = false; this.manda({ tieni: { _0: false } }); } if (this.#bordo?.preso) this.tappeto.lascia(); this.#bordo = null; this.#d.clear(); this.tappeto.tocca([]); }
}

/** Una cosa da ingrandire con due dita, che si tocca: lo schermo del Mac, o una foto. */
export class Zoom {
  k = 1; x = 0; y = 0; #d = new Map(); #strada = 0; #inizio = 0; #lungo = 0; #ultimo = null; #fatto = false;
  constructor(box, dentro, { tocco, lungo } = {}) {
    Object.assign(this, { box, dentro, tocco, lungo }); dentro.style.transformOrigin = "0 0";
    box.addEventListener("touchstart", (e) => e.preventDefault(), { passive: false });
    soloVere(box, this.#d, (t) => { clearTimeout(this.#lungo); this.#strada = 0; this.#inizio = t; this.#fatto = false; });
    box.addEventListener("pointerdown", (e) => {
      box.setPointerCapture?.(e.pointerId); this.#d.set(e.pointerId, [e.clientX, e.clientY]); clearTimeout(this.#lungo);
      if (this.#d.size === 1) { this.#strada = 0; this.#fatto = false; this.#inizio = e.timeStamp; if (this.lungo) this.#lungo = setTimeout(() => { if (this.#strada < 9) { this.#fatto = true; colpetto(14); this.lungo(...this.#dove(e.clientX, e.clientY)); } }, 480); } else this.#fatto = true;
    });
    box.addEventListener("pointermove", (e) => {
      const p = this.#d.get(e.pointerId); if (!p) return; const q = [e.clientX, e.clientY], prima = [...this.#d.values()].map((v) => [...v]); this.#d.set(e.pointerId, q); const ora = [...this.#d.values()];
      this.#strada += Math.hypot(q[0] - p[0], q[1] - p[1]); if (this.#strada > 9) clearTimeout(this.#lungo);
      if (ora.length === 2) { const m = (a) => [(a[0][0] + a[1][0]) / 2, (a[0][1] + a[1][1]) / 2], l = (a) => Math.hypot(a[0][0] - a[1][0], a[0][1] - a[1][1]) || 1, a = m(prima), b = m(ora), r = box.getBoundingClientRect(), k = stringi(this.k * l(ora) / l(prima), 1, 5), s = k / this.k; this.x = b[0] - r.left - (a[0] - r.left - this.x) * s; this.y = b[1] - r.top - (a[1] - r.top - this.y) * s; this.k = k; this.posa(); }
      else if (ora.length === 1 && this.k > 1.01 && this.#strada > 5) { this.x += q[0] - p[0]; this.y += q[1] - p[1]; this.posa(); }
    });
    const su = (e, via) => {
      if (!this.#d.delete(e.pointerId)) return; clearTimeout(this.#lungo); if (via || this.#d.size || this.#fatto || this.#strada > 9 || e.timeStamp - this.#inizio > 450 || !this.tocco) return;
      const p = this.#dove(e.clientX, e.clientY), u = this.#ultimo, di = u && this.#inizio - u.t < 320 && Math.hypot(e.clientX - u.x, e.clientY - u.y) < 26 ? Math.min(u.n + 1, 3) : 1;
      // Il clic parte subito; se ne arriva un altro nello stesso punto è un doppio clic.
      const [x, y] = di > 1 ? u.p : p; this.#ultimo = { t: e.timeStamp, x: e.clientX, y: e.clientY, n: di, p: [x, y] }; colpetto(); this.tocco(x, y, di);
    };
    box.addEventListener("pointerup", (e) => su(e, false)); box.addEventListener("pointercancel", (e) => su(e, true)); box.addEventListener("contextmenu", (e) => e.preventDefault());
  }
  #dove(x, y) { const r = this.box.getBoundingClientRect(); return [stringi((x - r.left - this.x) / this.k / r.width), stringi((y - r.top - this.y) / this.k / r.height)]; }
  posa() { const w = this.box.clientWidth, a = this.box.clientHeight; this.x = stringi(this.x, w * (1 - this.k), 0); this.y = stringi(this.y, a * (1 - this.k), 0); this.dentro.style.transform = this.k === 1 ? "" : `translate(${this.x}px,${this.y}px) scale(${this.k})`; this.cambiato?.(); }
  daCapo() { this.k = 1; this.x = this.y = 0; this.posa(); }
  molla() { clearTimeout(this.#lungo); this.#d.clear(); }
  /** Con l'immagine ingrandita, si sposta per non perdere di vista la freccia. */
  segui(x, y) {
    if (this.k < 1.01 || this.#d.size) return; const w = this.box.clientWidth, a = this.box.clientHeight, b = Math.min(w, a) * 0.22, px = x * w * this.k + this.x, py = y * a * this.k + this.y;
    const dx = px < b ? b - px : px > w - b ? w - b - px : 0, dy = py < b ? b - py : py > a - b ? a - b - py : 0; if (dx || dy) { this.x += dx; this.y += dy; this.posa(); }
  }
}

/** La freccia del Mac, disegnata qui sopra: parte insieme al dito, senza aspettare che il video vada e torni. */
export class Freccia {
  #base = null; #area = [0, 0]; #largo = 0; #mosse = 0; #strada = []; #lato = [0, 0]; #punta = [0, 0]; #c = false; #chiesta = false;
  constructor(img, box, dove) { Object.assign(this, { img, box, dove }); new ResizeObserver(() => { this.#largo = box.clientWidth; this.#dopo(); }).observe(box); }
  daCapo() { this.#mosse = 0; this.via(); }
  via() { this.#base = null; this.#strada = []; this.#c = false; this.img.hidden = true; }
  mossa(x, y, salto) { this.#mosse++; if (this.#base) { this.#strada.push([this.#mosse, x, y, salto]); this.#dopo(); } }
  vera({ x, y, largo, alto, mosse }) { this.#base = [x, y]; this.#area = [largo, alto]; this.#strada = this.#strada.filter((m) => m[0] > mosse); this.#dopo(); }
  veste({ png, largo, alto, x, y }) { this.#c = !!png; if (png) this.img.src = "data:image/png;base64," + png; this.#lato = [largo, alto]; this.#punta = [x, y]; this.#dopo(); }
  #dopo() { if (this.#chiesta) return; this.#chiesta = true; requestAnimationFrame(() => { this.#chiesta = false; this.posa(); }); }
  posa() {
    const [w, a] = this.#area; if (!this.#base || !w || !this.#c || !this.#largo) { this.img.hidden = true; return; }
    let [x, y] = this.#base; for (const [, mx, my, salto] of this.#strada) { [x, y] = salto ? [mx * w, my * a] : [x + mx, y + my]; x = stringi(x, 0, w - 1); y = stringi(y, 0, a - 1); }
    if (x < -1 || y < -1 || x > w + 1 || y > a + 1) { this.img.hidden = true; return; }
    const k = this.#largo / w, s = Math.max(k, 0.8), veste = this.#lato[0] * s + "px " + this.#lato[1] * s; if (veste !== this.vestita) { this.vestita = veste; this.img.style.width = this.#lato[0] * s + "px"; this.img.style.height = this.#lato[1] * s + "px"; }
    this.img.hidden = false; this.img.style.transform = `translate(${x * k - this.#punta[0] * s}px,${y * k - this.#punta[1] * s}px)`; this.dove(x / w, y / a);
  }
}
