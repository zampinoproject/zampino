// Le cose piccole che servono dappertutto: testi, colori, numeri, disegni.
import EN from "./testi.js";

const chiesta = new URLSearchParams(location.search).get("lingua");
export const lingua = (chiesta ?? navigator.language ?? "en").slice(0, 2) === "it" ? "it" : "en";
document.documentElement.lang = lingua;
/** Il testo italiano è anche il suo nome: in inglese si cerca nella lista. Ogni %@ è un pezzo che cambia. */
export const L = (t, ...v) => { let i = 0; return (lingua === "it" ? t : EN[t] ?? t).replace(/%(\d)\$@|%@/g, (_, n) => v[n ? n - 1 : i++]); };

export function h(nome, p = {}, ...figli) {
  const [tag, ...classi] = nome.split("."), e = document.createElement(tag || "div"); if (classi.length) e.className = classi.join(" ");
  for (const [k, v] of Object.entries(p ?? {})) {
    if (k.startsWith("on")) e.addEventListener(k.slice(2), v);
    else if (k === "stile") for (const [a, b] of Object.entries(v)) e.style.setProperty(a, b);
    else if (v !== null && v !== undefined && v !== false) e.setAttribute(k, v === true ? "" : v);
  }
  e.append(...figli.flat(3).filter((x) => x !== null && x !== undefined && x !== false)); return e;
}
export function ic(nome, classe = "") {
  const s = document.createElementNS("http://www.w3.org/2000/svg", "svg"), u = document.createElementNS("http://www.w3.org/2000/svg", "use");
  s.setAttribute("class", "ic " + classe); s.setAttribute("aria-hidden", "true"); u.setAttribute("href", "#i-" + nome); s.append(u); return s;
}
/** Il Mac chiama i disegni con i nomi di Apple, che sul web non si possono usare: qui c'è il nostro al loro posto. */
const NOSTRI = { "menubar.dock.rectangle": "scrivania", "doc.fill": "foglio", "arrow.down.circle.fill": "scarica", "photo.fill": "immagine", "film.fill": "film", "icloud.fill": "nuvola", "music.note": "nota", "house.fill": "casa", "externaldrive.fill": "disco", "internaldrive.fill": "disco", "trash.fill": "cestino", "shippingbox.fill": "scatola", "hammer.fill": "martello", "app.fill": "app", "square.grid.2x2.fill": "app" };
export const disegno = (sf, se = "file") => NOSTRI[sf] ?? se;
export const diFile = (n) => { const e = n.split(".").pop().toLowerCase(); return /^(png|jpe?g|heic|heif|gif|webp|tiff?|svg|bmp)$/.test(e) ? "immagine" : /^(mp4|mov|m4v|avi|mkv)$/.test(e) ? "film" : /^(mp3|m4a|wav|aiff?|flac)$/.test(e) ? "nota" : /^(zip|rar|7z|tar|gz|dmg|pkg)$/.test(e) ? "scatola" : "foglio"; };

/** Muovere meno, se il telefono lo chiede. */
const quieto = matchMedia("(prefers-reduced-motion: reduce)");
export const fermo = () => quieto.matches;
export const stringi = (v, a = 0, b = 1) => Math.min(Math.max(v, a), b);
export const mescola = (a, b, k) => a.map((x, i) => x + (b[i] - x) * k);
export const BIANCO = [1, 1, 1], NERO = [0, 0, 0];
export const css = (c, a = 1) => `rgba(${c.map((x) => Math.round(x * 255)).join(",")},${a})`;
/** Su Android dà un colpetto; sull'iPhone il browser non può. */
export const colpetto = (n = 8) => navigator.vibrate?.(n);

const num = (v, min = 0, max = min) => v.toLocaleString(lingua, { minimumFractionDigits: min, maximumFractionDigits: max });
export const Dire = {
  num, percento: (v) => Math.round(v * 100) + "%",
  peso(b) { return b < 1000 ? "0 kB" : b < 999_500 ? num(b / 1e3) + " kB" : b < 999_950_000 ? num(b / 1e6, 0, 1) + " MB" : b < 1e10 ? num(b / 1e9, 0, 2) + " GB" : b < 999_500_000_000 ? num(b / 1e9) + " GB" : num(b / 1e12, 0, 2) + " TB"; },
  memoria(b) { const g = b / 1073741824; return g < 1 ? Math.floor(b / 1048576) + " MB" : num(g, 0, 1) + " GB"; },
  tempo(min) { const o = Math.floor(min / 60), g = Math.floor(o / 24); if (g > 0) return g === 1 ? L("un giorno") : L("%@ giorni", g); if (o > 0) return min % 60 === 0 || o > 9 ? (o === 1 ? L("un’ora") : L("%@ ore", o)) : L("%@ h e %@ min", o, min % 60); return L("%@ min", Math.max(min, 1)); },
  fatica: (v) => v < 0.12 ? L("Si riposa") : v < 0.45 ? L("Lavora tranquillo") : v < 0.8 ? L("Lavora sodo") : L("A tutta"),
  ora: (d) => d.toLocaleTimeString(lingua, { hour: "2-digit", minute: "2-digit" }),
  giorno: (d) => d.toLocaleDateString(lingua, { day: "numeric", month: "short", year: "numeric" }),
};

/** Tenere premuto. Se scatta, il tocco normale non parte. */
export function premuto(e, fai) {
  let t = null, da = null;
  const via = () => { clearTimeout(t); t = null; };
  e.addEventListener("pointerdown", (x) => { if (!x.isPrimary) return via(); da = [x.clientX, x.clientY]; t = setTimeout(() => { t = null; e.dataset.tenuto = "1"; colpetto(14); fai(); }, 420); });
  e.addEventListener("pointermove", (x) => { if (t && Math.hypot(x.clientX - da[0], x.clientY - da[1]) > 9) via(); });
  for (const n of ["pointerup", "pointercancel", "pointerleave"]) e.addEventListener(n, via);
  e.addEventListener("click", (x) => { if (e.dataset.tenuto) { delete e.dataset.tenuto; x.stopImmediatePropagation(); x.preventDefault(); } }, true);
  e.addEventListener("contextmenu", (x) => { x.preventDefault(); if (x.pointerType === "mouse") fai(); });
  return e;
}

/* ---------- Finestre: menu, domande, fogli ---------- */

function apri(d) {
  d.tabIndex = -1; d.autofocus = true; document.body.append(d); d.showModal(); d.focus();
  d.chiudi = () => { if (d.classList.contains("via")) return; d.classList.add("via"); setTimeout(() => { d.close(); d.remove(); }, fermo() ? 0 : 200); };
  d.addEventListener("cancel", (e) => { e.preventDefault(); d.chiudi(); }); d.addEventListener("click", (e) => { if (e.target === d) d.chiudi(); }); return d;
}
/** Voci: { t, i, fai, rosso, spento, foto } oppure "-" per una riga, o { titolo }. */
export function menu(vicino, voci) {
  const r = vicino.getBoundingClientRect(), d = h("dialog.menu", { "aria-label": L("Menu") });
  d.append(...voci.filter(Boolean).map((v) => v === "-" ? h("hr") : v.titolo ? h("p", {}, v.titolo) : h("button" + (v.rosso ? ".rosso" : ""), { disabled: v.spento, onclick: () => { d.chiudi(); v.fai?.(); } }, h("span", {}, v.t), v.foto ? h("img", { src: v.foto, alt: "" }) : v.i && ic(v.i))));
  apri(d);
  const W = innerWidth, H = visualViewport?.height ?? innerHeight, w = d.offsetWidth, a = d.offsetHeight, sotto = r.bottom + 8 + a < H - 12;
  const x = stringi(r.left + r.width / 2 > W / 2 ? r.right - w : r.left, 12, Math.max(12, W - w - 12)), y = sotto ? r.bottom + 8 : Math.max(12, Math.min(r.top - 8 - a, H - a - 12));
  d.style.left = x + "px"; d.style.top = y + "px"; d.style.transformOrigin = `${r.left + r.width / 2 - x}px ${sotto ? "0" : "100%"}`; return d;
}
/** Una domanda. Torna vero, o quello che si è scritto, solo se si è detto di sì. */
export function chiedi({ titolo, testo, si, no = L("Annulla"), rosso, scrivi }) {
  return new Promise((fatto) => {
    const c = scrivi !== undefined && h("input", { type: "text", placeholder: scrivi, "aria-label": scrivi, autocomplete: "off" });
    const ok = () => { const v = c ? c.value.trim() : true; d.chiudi(); fatto(v); };
    const d = h("dialog.domanda", { role: "alertdialog", "aria-label": titolo }, h("h2", {}, titolo), testo && h("p", {}, testo), c, h("div", {}, no && h("button", { onclick: () => { d.chiudi(); fatto(false); } }, no), h("button.si" + (rosso ? ".rosso" : ""), { onclick: ok }, si)));
    c && c.addEventListener("keydown", (e) => { if (e.key === "Enter") ok(); });
    apri(d); d.addEventListener("close", () => fatto(false)); c && c.focus();
  });
}
/** La finestra con cui il Mac chiede un permesso, com'è là. Toccare fuori non la chiude: si risponde, o la X la mette da parte. */
export function finestraMac(d, { icona, rispondi, ignora, schermo }) {
  let pronta = false; const mano = d.campi || d.dura, n = d.tasti.map((_, i) => i);
  const tasto = (i) => h("button" + (i === d.primo ? ".si" : ""), { onclick: (e) => { if (!pronta) return; for (const b of f.querySelectorAll(".risposte button")) b.disabled = true; e.currentTarget.classList.add("gira"); rispondi(i); } }, d.tasti[i]);
  const tasti = mano ? [h("button.si", { onclick: () => pronta && schermo() }, L("Vai allo schermo"))] : n.map(tasto);
  const f = h("dialog.delmac", { role: "alertdialog", "aria-label": d.titolo }, h("header", {}, icona ? h("img", { src: icona, alt: "", onerror: (e) => e.target.replaceWith(ic("avviso")) }) : ic("avviso"), h("button.tondo", { "aria-label": L("Ignora per ora"), onclick: ignora }, ic("ics"))),
    h("div.detto", {}, h("h2", {}, d.titolo), d.testo && h("p", {}, d.testo), mano && h("p.mano", {}, d.campi ? L("Qui c’è da scrivere: fallo sullo schermo del Mac.") : L("Da qui non si lascia premere: fallo sullo schermo del Mac."))),
    h("div.risposte" + (!mano && (d.colonna || n.length > 2) ? ".colonna" : ""), {}, ...tasti));
  f.addEventListener("click", (e) => { if (e.target === f) e.stopImmediatePropagation(); }); f.addEventListener("cancel", (e) => { e.preventDefault(); e.stopImmediatePropagation(); ignora(); });
  apri(f); const g = f.querySelector(".risposte"); if (!g.classList.contains("colonna") && [...g.children].some((b) => b.scrollWidth > b.clientWidth)) g.classList.add("colonna", "gira-ordine");
  setTimeout(() => { pronta = true; }, 600); return f;
}
/** Un foglio che sale dal basso. Si chiude con la X, toccando fuori o tirandolo giù dalla testa. */
export function foglio(nome, testa, ...corpo) {
  const x = h("button.tondo.vetro", { "aria-label": L("Chiudi"), onclick: () => d.chiudi() }, ic("ics")), su = h("header", {}, testa, x);
  const d = h("dialog.foglio", { "aria-label": nome }, su, h("div.corpo", {}, ...corpo)); let da = null, ora = 0;
  su.addEventListener("pointerdown", (e) => { if (e.target.closest("button")) return; da = e.clientY; ora = 0; su.setPointerCapture(e.pointerId); d.style.transition = "none"; });
  su.addEventListener("pointermove", (e) => { if (da === null) return; ora = Math.max(0, e.clientY - da); d.style.translate = `0 ${ora}px`; });
  for (const n of ["pointerup", "pointercancel"]) su.addEventListener(n, () => { if (da === null) return; da = null; d.style.transition = ""; if (ora > 90) d.chiudi(); else d.style.translate = ""; });
  return apri(d);
}
