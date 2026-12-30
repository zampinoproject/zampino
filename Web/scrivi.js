// Lo specchio del campo di testo sul Mac: stesso testo, stesso cursore, chiunque dei due scriva.
import { L } from "./base.js";

const lettere = new Intl.Segmenter(undefined, { granularity: "grapheme" }), quante = (t) => { let n = 0; for (const _ of lettere.segment(t)) n++; return n; };
/** Dove comincia la lettera che contiene la posizione `i`: mai tagliare a metà un'emoji. */
const intera = (t, i) => i > 0 && i < t.length ? lettere.segment(t).containing(i).index : i;
/** Cosa è cambiato tra due versioni di un testo, sapendo dov'è finito il cursore. Come Comune/Modifica.swift. */
export function modifica(v, t, cursore) {
  let coda = t.length - Math.min(Math.max(cursore, 0), t.length);
  if (coda > v.length || v.slice(v.length - coda) !== t.slice(t.length - coda)) { coda = 0; while (coda < Math.min(v.length, t.length) && v[v.length - 1 - coda] === t[t.length - 1 - coda]) coda++; }
  const massimo = Math.min(v.length, t.length) - coda; let testa = 0; while (testa < massimo && v[testa] === t[testa]) testa++;
  for (const s of [v, t]) testa = Math.min(testa, intera(s, testa));
  return { da: testa, via: v.slice(testa, v.length - coda), nuovo: t.slice(testa, t.length - coda) };
}

export class Specchio {
  #prima = ""; #sel = [0, 0]; #compone = false; #id = null; fuoco = null;
  /** `inPari`: vero se il Mac ha già visto tutto quello che ho scritto; `scritto`: segna un'altra modifica. */
  constructor(area, chiave, { manda, scritto, inPari, tasti, usati }) {
    Object.assign(this, { area, chiave, manda, scritto, inPari, tasti, usati });
    for (const c of [area, chiave]) {
      c.addEventListener("beforeinput", (e) => {
        if (/^insert(LineBreak|Paragraph)$/.test(e.inputType)) { e.preventDefault(); this.#invio(); }
        else if (this.tasti().length && e.inputType === "insertText" && e.data && quante(e.data) === 1) { e.preventDefault(); this.manda({ scorciatoia: { _0: e.data, _1: this.tasti() } }); this.scritto(); this.usati(); }
      });
      c.addEventListener("keydown", (e) => {
        if (e.key === "Backspace" && !c.value) { this.manda({ cancella: { _0: 1 } }); this.scritto(); }
        else if (e.key === "Enter" && c === chiave) { e.preventDefault(); this.#invio(); }
        else if (e.key === "Tab" || e.key === "Escape") { e.preventDefault(); this.manda({ tasto: { _0: e.key === "Tab" ? 48 : 53, _1: this.tasti() } }); this.usati(); }
      });
    }
    area.addEventListener("compositionstart", () => { this.#compone = true; }); area.addEventListener("compositionend", () => { this.#compone = false; this.#cambiato(); });
    area.addEventListener("input", (e) => { this.misura(); if (!this.#compone && !e.isComposing) this.#cambiato(); });
    document.addEventListener("selectionchange", () => { if (document.activeElement === area) this.#mosso(); });
    // Le password non si specchiano: il Mac non le racconta. Partono lettera per lettera.
    chiave.addEventListener("input", () => { const ora = chiave.value, m = modifica(this.#segreta, ora, ora.length); if (m.via) this.manda({ cancella: { _0: quante(m.via) } }); if (m.nuovo) this.manda({ testo: { _0: m.nuovo } }); this.#segreta = ora; });
  }
  #segreta = "";
  get campo() { return this.fuoco?.segreto ? this.chiave : this.area; }
  get #specchia() { return this.fuoco?.testo !== null && this.fuoco?.testo !== undefined; }
  #invio() { this.manda({ tasto: { _0: 36, _1: this.tasti() } }); this.scritto(); this.usati(); if (!this.#specchia) this.#metti("", 0, 0); this.chiave.value = this.#segreta = ""; }
  misura() { const a = this.area, su = a.scrollTop; a.style.height = "0"; a.style.height = Math.min(Math.max(a.scrollHeight, 28), 96) + "px"; a.scrollTop = a.selectionEnd === a.value.length ? a.scrollHeight : su; } // chi scrive in fondo deve vedere quello che scrive

  /** Dal Mac al telefono. */
  allinea(f) {
    const nuovo = (f?.id ?? null) !== this.#id; this.#id = f?.id ?? null; this.fuoco = f; this.area.hidden = !!f?.segreto; this.chiave.hidden = !f?.segreto;
    if (nuovo) this.chiave.value = this.#segreta = "";
    if (!this.#specchia) { if (nuovo) this.#metti("", 0, 0); return; }
    if (nuovo || (this.inPari() && !this.#compone)) this.#metti(f.testo, f.sel[0], f.sel[1]);
  }
  #metti(t, da, l) {
    const a = this.area; if (a.value === t && a.selectionStart === da && a.selectionEnd === da + l) { this.#prima = t; this.#sel = [da, l]; return; }
    if (a.value !== t) a.value = t; this.#prima = t; this.#sel = [da, l]; if (document.activeElement === a) a.setSelectionRange(da, da + l); this.misura();
  }
  /** Dal telefono al Mac. */
  #cambiato() {
    const a = this.area, t = a.value; if (t === this.#prima) return; const m = modifica(this.#prima, t, a.selectionStart), [s, l] = this.#sel, n = m.via.length;
    if (n && m.da === s && n === l) { if (!m.nuovo) this.manda({ cancella: { _0: 1 } }); } // era selezionato: basta scriverci sopra
    else if (!l && m.da + n === s) { if (n) this.manda({ cancella: { _0: quante(m.via) } }); }
    else if (this.#specchia) { this.manda({ cursore: { _0: (this.fuoco.da ?? 0) + m.da, _1: n } }); if (!m.nuovo && n) this.manda({ cancella: { _0: 1 } }); }
    else if (n) this.manda({ cancella: { _0: quante(m.via) } });
    if (m.nuovo) this.manda({ testo: { _0: m.nuovo } });
    this.#prima = t; this.#sel = [a.selectionStart, a.selectionEnd - a.selectionStart]; this.scritto();
  }
  #mosso() {
    const a = this.area, da = a.selectionStart, l = a.selectionEnd - da; if (this.#compone || a.value !== this.#prima || (da === this.#sel[0] && l === this.#sel[1])) return;
    this.#sel = [da, l]; if (this.#specchia) { this.manda({ cursore: { _0: (this.fuoco.da ?? 0) + da, _1: l } }); this.scritto(); }
  }
}
