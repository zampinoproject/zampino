// Zampino dal browser: le pagine. Il filo con il Mac sta in filo.js, i gesti in dita.js, la tastiera in scrivi.js.
import { BIANCO, chiedi, colpetto, css, diFile, Dire, disegno, fermo, finestraMac, foglio, h, ic, L, menu, mescola, premuto, stringi } from "./base.js";
import { Dita, Freccia, prepara, Tappeto, zampa, Zoom } from "./dita.js";
import { Specchio } from "./scrivi.js";

const qui = ["localhost", "127.0.0.1"].includes(location.hostname), PONTE = qui ? "ws://127.0.0.1:8787" : "wss://ponte.getzampino.com";
const NOI = "com.getzampino.mac", FINDER = "com.apple.finder", PROTOCOLLO = 2;
const daCasa = matchMedia("(display-mode: standalone)").matches || navigator.standalone === true;
const apple = navigator.vendor.startsWith("Apple"), iphone = apple && navigator.maxTouchPoints > 1, android = /Android/.test(navigator.userAgent);
const $ = (s, d = document) => d.querySelector(s), $$ = (s, d = document) => [...d.querySelectorAll(s)];
const nota = { leggi: (k, se) => { try { return JSON.parse(localStorage[k] ?? null) ?? se; } catch { return se; } }, scrivi: (k, v) => { try { localStorage[k] = JSON.stringify(v); } catch {} } };

/* ---------- Quello che si sa del Mac ---------- */

const vuoto = () => ({ davanti: { id: "", nome: "Mac", colore: [0.95, 0.33, 0.18] }, programmi: [], icone: {}, segni: {}, aperte: new Set(), fuoco: null, visto: 0, inviati: 0, volume: 0.5, luce: null, formato: { serve: false, acceso: false }, menu: {}, salute: null, storia: [], pulizie: null, pulendo: null, esito: null, veglia: null, vegliaFine: null, gia: false, custode: null, spegnendo: false, mani: true, occhi: true, misura: null, cartelle: {} });
const m = { ...vuoto(), stato: "inizio", mac: null, macs: [], lontano: false, riprendo: false, spento: null, giro: 0, viaggio: null, pagina: "plancia", tastiera: false, tasti: new Set(), schermo: nota.leggi("schermo", false), foto: [], presi: [], corso: {}, invii: [], strada: [], scelte: null, scattando: false };
const COLORI = [[0.95, 0.42, 0.2], [0.4, 0.42, 0.48], [0.16, 0.42, 0.95], [0.5, 0.3, 0.9], [0.9, 0.27, 0.55], [0.13, 0.6, 0.36], [0.78, 0.53, 0.08], [0.08, 0.08, 0.1]];
const azione = (a) => ({ azione: { _0: a } }), media = (n) => ({ media: { _0: n } }), scorc = (t, ...k) => ({ scorciatoia: { _0: t, _1: k } });
const CATALOGO = [
  ["Finestre", [["cerca", "Cerca sul Mac", "lente", 2, azione("spotlight")], ["finestre", "Tutte le finestre", "finestre", 2, azione("missionControl")], ["sinistra", "Scrivania a sinistra", "a-sinistra", 2, azione("spazioSinistra")], ["destra", "Scrivania a destra", "a-destra", 2, azione("spazioDestra")]]],
  ["Testo", [["copia", "Copia", "copia", 1, scorc("c", "cmd")], ["incolla", "Incolla", "incolla", 1, scorc("v", "cmd")], ["taglia", "Taglia", "forbici", 1, scorc("x", "cmd")], ["annulla", "Annulla", "annulla", 1, scorc("z", "cmd")], ["ripeti", "Ripeti", "ripeti", 1, scorc("z", "cmd", "shift")], ["tutto", "Seleziona tutto", "seleziona", 1, scorc("a", "cmd")], ["salva", "Salva", "scarica", 1, scorc("s", "cmd")]]],
  ["Schermo", [["foto", "Foto dello schermo", "scatto", 0, { foto: {} }], ["piuluce", "Più luce", "sole", 6, media(2)], ["menoluce", "Meno luce", "solino", 6, media(3)], ["schermogiu", "Spegni lo schermo", "schermo", 3, azione("spegniSchermo")], ["schermosu", "Accendi lo schermo", "scintille", 3, azione("sveglia")]]],
  ["Suono", [["muto", "Muto", "muto", 4, media(7)], ["volgiu", "Volume giù", "volume-giu", 4, media(1)], ["volsu", "Volume su", "volume-su", 4, media(0)], ["play", "Play e pausa", "play", 4, media(16)], ["prima", "Brano prima", "indietro", 4, media(18)], ["dopo", "Brano dopo", "avanti", 4, media(17)]]],
  ["Mac", [["blocca", "Blocca il Mac", "lucchetto", 3, azione("blocca")], ["stop", "Metti in stop", "luna", 3, azione("stop")], ["spegni", "Spegni il Mac", "spegni", 0, azione("spegni")]]],
].map(([g, t]) => [g, t.map(([id, nome, i, colore, cosa]) => ({ id, nome: L(nome), i, colore, cosa }))]);
const tuttiITasti = Object.fromEntries(CATALOGO.flatMap(([, t]) => t.map((x) => [x.id, x])));
let mazzo = nota.leggi("plancia", ["cerca", "finestre", "foto", "muto", "copia", "incolla", "blocca", "stop"]);
const tasto = (x) => typeof x === "string" ? tuttiITasti[x] : x, uguali = (a, b) => JSON.stringify(a) === JSON.stringify(b);
const chiaveDi = (t) => tuttiITasti[t.id] ? t.id : t;
const metti = (t, posto) => { const k = chiaveDi(t); if (posto >= 0 && posto < mazzo.length) mazzo[posto] = k; else if (mazzo.length < 12) mazzo.push(k); salvaMazzo(); }, togli = (t) => { mazzo = mazzo.filter((x) => !uguali(x, chiaveDi(t))); salvaMazzo(); };
const salvaMazzo = () => { nota.scrivi("plancia", mazzo); disegnaAzioni(); };
const messa = (t) => mazzo.some((x) => uguali(x, chiaveDi(t)));

/* ---------- Il filo ---------- */

const filo = new Worker(new URL("./filo.js", import.meta.url), { type: "module" });
function manda(c) {
  if (m.stato !== "vivo") return; const s = c.muovi ?? c.punta; if (s) freccia.mossa(s.x, s.y, !!c.punta);
  filo.postMessage({ m: c, giro: m.giro });
}
const scritto = () => { m.inviati++; manda({ scritto: { _0: m.inviati } }); };
filo.onmessage = ({ data: d }) => {
  if (d.n) { const [k, v] = Object.entries(d.n)[0]; notizie[k]?.(v); }
  else if (d.stato) stato(d);
  else if (d.quota) { for (const x of m.invii) if (x.id === d.quota.id) x.quota = d.quota.q; for (const k in m.corso) if (m.corso[k].id === d.quota.id) m.corso[k].quota = d.quota.q; anelli(); }
  else if (d.file) arrivato(d.file);
  else if (d.prima) mostraSchermo();
  else if (d.misura) { m.misura = d.misura; disponi(); mostraSchermo(); }
  else if (d.chiave) consegna(d);
  else if (d.trasloco) { m.trasloco = d.trasloco; history.replaceState(null, "", `#t.${m.mac.stanza}.${d.trasloco}`); }
  else if (d.viaggio !== undefined) m.viaggio = d.viaggio;
  else if ("motivo" in d) m.motivo = d.motivo;
  else if (d.conti) m.conti = d.conti;
  if (d.diretta !== undefined && m.mac && !d.chiave) { m.mac.diretta = d.diretta; tieni(m.mac); }
};
let orologi = [];
function stato(d) {
  if (d.stato === "vivo") { orologi.forEach(clearTimeout); m.giro = d.giro; m.lontano = d.lontano; m.stato = "vivo"; m.riprendo = false; m.spento = null; freccia.daCapo(); if (m.entro) m.stato = "entro"; else if (m.mac && !!m.mac.fuori !== d.lontano) { m.mac.fuori = d.lontano; tieni(m.mac); } }
  else if (d.stato === "giu") { if (m.entro) return; m.riprendo = m.stato === "vivo"; m.tastiera = false; m.fuoco = null; m.domanda = null; mostraDomanda(); m.formato = { serve: false, acceso: false }; mostraLeva(); interrompi(); aspetta(); }
  else if (d.stato === "solo") { m.solo = true; if (m.entro) scaduto(); else if (m.stato === "cerco") orologi.push(setTimeout(() => { if (m.stato === "cerco") { m.stato = "assente"; vedi(); } }, 1200)); }
  else if (d.stato === "pieno") { m.pieno = true; if (m.stato === "cerco") m.stato = "assente"; }
  else if (d.stato === "ancora") { if (m.stato !== "vivo") return; orologi.forEach(clearTimeout); m.riprendo = false; guarda(); ascolta(); }
  else if (d.stato === "su") m.solo = false;
  vedi();
}
/** Qualche secondo di pazienza prima di dire che il Mac non c'è. */
function aspetta() {
  orologi.forEach(clearTimeout); orologi = [];
  if (m.spento) { m.stato = "assente"; m.riprendo = false; return; }
  if (m.stato === "vivo") orologi.push(setTimeout(() => { m.riprendo = false; m.stato = "cerco"; vedi(); }, 4000)); else m.stato = "cerco";
  orologi.push(setTimeout(() => { if (m.stato === "cerco") { m.stato = "assente"; vedi(); } }, 9000));
}

/* ---------- I Mac di questo telefono ---------- */

const cassetto = new Promise((ok) => { try { const r = indexedDB.open("zampino", 1); r.onupgradeneeded = () => { r.result.createObjectStore("mac", { keyPath: "id" }); r.result.createObjectStore("icone"); }; r.onsuccess = () => ok(r.result); r.onerror = () => ok(null); } catch { ok(null); } });
const nel = async (dove, modo, f) => { const d = await cassetto; if (!d) return null; return new Promise((ok) => { try { const t = d.transaction(dove, modo), r = f(t.objectStore(dove)); t.oncomplete = () => ok(r?.result ?? null); t.onerror = t.onabort = () => ok(null); } catch { ok(null); } }); };
const tieni = (x) => nel("mac", "readwrite", (s) => s.put(x));
const te = new TextEncoder(), da64 = (t) => Uint8Array.from(atob(t.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0)), a64 = (b) => btoa(String.fromCharCode(...new Uint8Array(b))), esa = (b) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("");
/** Dalla chiave nasce tutto il resto. Quella che si conserva il browser la sa usare, ma non rileggere né copiare. */
async function nasce(k) {
  const mac = await crypto.subtle.importKey("raw", k, { name: "HMAC", hash: "SHA-256" }, false, ["sign", "verify"]), f = (t) => crypto.subtle.sign("HMAC", mac, te.encode(t));
  return { mac, sigla: new Uint8Array(await crypto.subtle.digest("SHA-256", k)).slice(0, 8), stanza: esa((await f("zampino ponte")).slice(0, 20)), sigillo: a64(await f("zampino ciao")) };
}
const chiama = (x, saluto) => filo.postMessage({ chi: { mac: x.mac, sigla: x.sigla, stanza: x.stanza, png: !apple }, ponte: PONTE, saluto, diretta: x.diretta, fuori: x.fuori });
async function scegli(id) {
  const x = m.macs.find((a) => a.id === id) ?? m.macs[0]; if (!x) return; Object.assign(m, vuoto(), { mac: x, entro: false, spento: null, pieno: false, solo: false, strada: [], scelte: null, stato: "cerco" }); nota.scrivi("mac", x.id); colora();
  // Si chiama subito: le icone messe da parte si rileggono intanto.
  m.pronte = icone(x.id).then((v) => { if (m.mac === x) for (const { id: a, segno, blob } of v) { m.icone[a] = URL.createObjectURL(blob); m.segni[a] = segno; } });
  m.domanda = null; mostraDomanda(); aspetta(); chiama(x, { ciao: { nome: iphone ? L("iPhone, dal browser") : android ? L("Android, dal browser") : L("Un browser"), chi: esa(x.sigla), sigillo: x.sigillo, protocollo: PROTOCOLLO } }); vedi(); await m.pronte; if (m.mac === x) tutto();
}
const icone = async (mac) => (await nel("icone", "readonly", (s) => s.getAll(IDBKeyRange.bound(mac + "/", mac + "/\uffff"))) ?? []);
/** Inquadrato il codice: ci si fa dare la chiave vera. Con `stanza` si arriva dall'icona sulla schermata Home. */
async function entra(codice, stanza) { m.stato = "entro"; m.entro = true; vedi(); const x = await nasce(da64(codice)); m.codice = x; chiama({ ...x, stanza: stanza ?? x.stanza }, null); orologi.push(setTimeout(() => { if (m.entro && m.stato === "entro" && !m.chiedo) scaduto(); }, 12000)); }
function scaduto() { if (m.chiedo) return; m.stato = "scaduto"; m.entro = false; filo.postMessage({ basta: true }); vedi(); }
async function consegna(d) {
  m.chiedo = true; const nome = d.mac || "Mac", arrivo = location.hash.startsWith("#t.");
  // Un link qualsiasi non deve poter collegare questo telefono al Mac di un estraneo.
  const si = arrivo || await chiedi({ titolo: L("Collegare “%@”?", nome), testo: L("Fallo solo se è il tuo Mac e il codice è sul suo schermo."), si: L("Collega") }); m.chiedo = false; m.entro = false;
  if (!si) { filo.postMessage({ basta: true }); if (m.macs.length) return scegli(nota.leggi("mac")); m.stato = "nuovo"; return vedi(); }
  const x = { id: d.id || nome, nome, diretta: d.diretta, ...(await nasce(da64(d.chiave))) }; await tieni(x); navigator.storage?.persist?.(); m.macs = [...m.macs.filter((a) => a.id !== x.id), x]; m.nuovo = !arrivo && !daCasa; scegli(x.id);
}
async function dimentica() {
  if (!(await chiedi({ titolo: L("Scollegare “%@”?", m.mac.nome), testo: L("Per ricollegarlo servirà di nuovo il codice sul Mac."), si: L("Scollega"), rosso: true }))) return;
  const id = m.mac.id; filo.postMessage({ basta: true }); await nel("mac", "readwrite", (s) => s.delete(id)); await nel("icone", "readwrite", (s) => s.delete(IDBKeyRange.bound(id + "/", id + "/\uffff"))); m.macs = m.macs.filter((x) => x.id !== id);
  if (m.macs.length) scegli(m.macs[0].id); else { m.stato = "nuovo"; m.mac = null; vedi(); }
}
const sceltaMac = () => [{ titolo: m.mac?.nome ?? "Mac" }, ...m.macs.filter((x) => x.id !== m.mac?.id).map((x) => ({ t: L("Passa a %@", x.nome), i: "schermo", fai: () => scegli(x.id) })), { t: L("Come va il collegamento"), i: "onde", fai: comeVa }, { t: L("Collega un altro Mac"), i: "piu", fai: comeSiCollega }, !daCasa && (iphone || android) && { t: L("Metti nella schermata Home"), i: "casa", fai: schermataHome }, "-", { t: L("Scollega questo Mac"), i: "ics", rosso: true, fai: dimentica }];

/* ---------- Le notizie dal Mac ---------- */

let volumeToccato = 0, luceToccata = 0, primoFuoco = true, guardo = false, ascolto = false;
const notizie = {
  benvenuto(b) {
    Object.assign(m, { mani: b.mani, occhi: b.occhi, inviati: 0, visto: 0, luce: null, spegnendo: false, pulendo: null }); if (m.mac && b.nome !== m.mac.nome) { m.mac.nome = b.nome; tieni(m.mac); } primoFuoco = true;
    if (b.protocollo !== PROTOCOLLO) di(b.protocollo > PROTOCOLLO ? L("Ricarica la pagina: sul Mac c’è uno Zampino più nuovo.") : L("Sul Mac c’è uno Zampino vecchio: aggiornalo da getzampino.com."));
    (m.pronte ?? Promise.resolve()).then(() => { manda({ icone: { _0: m.segni } }); manda({ elencoApp: {} }); }); manda({ domande: {} }); guardo = ascolto = false; guarda(); ascolta(); if (m.pagina === "file") apriQui(); sveglio(); vedi(); tutto();
    if (m.nuovo) { m.nuovo = false; if (iphone || android) setTimeout(schermataHome, 1800); }
  },
  davanti({ _0: a }) { const cambia = a.id !== m.davanti.id; m.davanti = a; colora(); disegnaDavanti(); if (cambia) chiediMenu(); },
  app({ _0: a }) { m.programmi = a; disegnaApp(); disegnaAzioni(); },
  icona({ id, png, segno }) {
    const b = new Blob([da64(png)], { type: png.startsWith("iVBOR") ? "image/png" : "image/heic" }); if (m.icone[id]) URL.revokeObjectURL(m.icone[id]); m.icone[id] = URL.createObjectURL(b); for (const i of $$(`img[data-app="${CSS.escape(id)}"]`)) { i.src = m.icone[id]; i.hidden = false; }
    if (segno && m.mac) { m.segni[id] = segno; nel("icone", "readwrite", (s) => s.put({ id, segno, blob: b }, m.mac.id + "/" + id)); }
  },
  aperte({ _0: a }) { m.aperte = new Set(a); disegnaApp(); },
  fuoco({ _0: f = null, visto }) {
    const prima = m.fuoco; m.fuoco = f; m.visto = visto; specchio.allinea(f); const era = primoFuoco; primoFuoco = false;
    // Il cursore entra in un campo di testo e la tastiera sale da sola, se il browser lo permette; se no la riga per scrivere è già lì.
    if (!era && m.pagina === "mac") { if (f) { if (f.id !== prima?.id) scrivi(true); } else scrivi(false); }
    disegnaDavanti();
  },
  volume({ _0: v }) { if (Date.now() - volumeToccato > 1000) { m.volume = v; livelli(); } },
  luce({ _0: v }) { if (Date.now() - luceToccata > 1500) { const c = m.luce === null; m.luce = v; if (c) $("#regola-luce").hidden = false; livelli(); } },
  freccia(f) { if (guardo) freccia.vera(f); }, forma(f) { if (guardo) freccia.veste(f); }, occhi({ _0: o }) { m.occhi = o; mostraSchermo(); },
  menu(v) { m.menu[v.id] = v._1 ?? v._0 ?? []; m.suMenu?.(); },
  cartella({ _0: c }) { m.cartelle[c.percorso] = c; disegnaFile(); m.suCartella?.(); },
  avviso({ _0: t }) { m.spegnendo = false; di(t, true); m.suSpegni?.(); },
  salute({ _0: s }) {
    if (m.storia.length % 8 && m.salute) { const o = m.salute.pesi.map((p) => p.id), n = (p) => { const i = o.indexOf(p.id); return i < 0 ? 99 : i; }; s.pesi.sort((a, b) => n(a) - n(b)); }
    m.salute = s; if (m.custode !== null && m.custode === s.custode > 0) m.custode = null; m.storia.push([s.cpu, s.gpu ?? 0]); if (m.storia.length > 80) m.storia.splice(0, 8); disegnaStato(); m.suSalute?.(); m.suSpegni?.();
  },
  pulizie({ _0: p = null }) { m.pulizie = p ?? "vietate"; disegnaStato(); m.suSalute?.(); },
  pulito({ id, byte, problema }) { m.pulendo = null; const q = Dire.peso(byte); m.esito = [byte ? id === "download" ? L("%@ nel Cestino: svuotalo e lo spazio torna.", q) : L("Fatto: %@ in meno.", q) : null, problema].filter(Boolean).join(" "); m.suSalute?.(); },
  consegnato({ id, problema }) { const i = m.invii.find((x) => x.id === id); if (!i) return; m.invii = m.invii.filter((x) => x.id !== id); if (problema) guaio(problema); else if (!m.invii.some((x) => x.dentro === i.dentro)) fatto(L("Sul Mac c’è “%@”", i.nome)); manda({ cartella: { _0: i.dentro } }); disegnaFile(); },
  esito({ _0: t, annulla, guaio: g }) { for (const p of cambiate) manda({ cartella: { _0: p } }); if (g) guaio(t); else fatto(t, annulla); },
  arriva() {}, puntatore() {}, strade() {},
  spengo({ daSolo }) { m.spento = { quando: new Date(), daSolo }; m.spegnendo = false; $$("dialog").forEach((d) => d.chiudi?.()); },
  nonSpengo({ _0: a }) { m.spegnendo = false; m.suSpegni?.(); chiedi({ titolo: L("%@ ha qualcosa da salvare", a[0] ?? L("Un’app")), testo: L("Se lo spegni adesso, quello che non è salvato si perde."), si: L("Spegni comunque"), no: L("Lascialo acceso"), rosso: true }).then((si) => { if (si) { m.spegnendo = true; manda({ spegniComunque: {} }); m.suSpegni?.(); } }); },
  veglia({ _0: v = null, gia }) { m.veglia = v; m.vegliaFine = v?.restano ? Date.now() + v.restano * 1000 : null; m.gia = gia; disegnaStato(); m.suSpegni?.(); },
  domanda({ _0: d = null }) { if (d && d.id !== m.domanda?.id && d.id !== m.ignorata) { colpetto(); scrivi(false); } m.domanda = d; if (!d) m.ignorata = null; mostraDomanda(); },
  formato({ serve, acceso }) { m.formato = { serve, acceso }; disponi(); },
  schermoFermato() { m.schermo = false; nota.scrivi("schermo", false); guarda(); disponi(); di(L("Lo schermo è stato fermato dal Mac.")); },
};
/** Una domanda del Mac: la sua finestra, o un tasto per riprenderla se la si è messa da parte. */
let finestra = null;
const sospesa = h("button.sospesa.vetro", { hidden: true, onclick: () => { m.ignorata = null; mostraDomanda(); } }, ic("avviso"), h("span", {}, L("Il Mac aspetta una risposta")));
function mostraDomanda() {
  const d = m.stato === "vivo" ? m.domanda : null, v = d && d.id !== m.ignorata ? d : null, k = v && v.id + v.dura;
  if (finestra && finestra.k !== k) { finestra.chiudi(); finestra = null; }
  if (v && !finestra) {
    const via = () => { m.ignorata = v.id; mostraDomanda(); };
    const f = finestra = finestraMac(v, { icona: v.app && m.icone[v.app], ignora: via,
      rispondi: (i) => { manda({ rispondi: { id: v.id, tasto: i } }); setTimeout(() => { if (finestra === f) { f.chiudi(); finestra = null; mostraDomanda(); } }, 5000); },
      schermo: () => { via(); $$("dialog").forEach((x) => x.chiudi?.()); m.schermo = true; vai("mac"); guarda(); disponi(); } });
    f.k = k;
  }
  sospesa.hidden = !d || !!v; if (!sospesa.isConnected) $("#app").append(sospesa);
}
const chiediMenu = () => { if (m.davanti.id && m.pagina === "plancia") manda({ menu: { _0: m.davanti.id } }); };
/** Lo schermo viaggia solo mentre lo si guarda, e il Mac racconta come sta solo se qualcuno ascolta. */
function guarda() { const v = m.schermo && m.pagina === "mac" && !document.hidden; if (v === guardo || m.stato !== "vivo") return; guardo = v; freccia.via(); if (!v) { m.misura = null; mostraSchermo(); } manda({ schermo: { _0: v } }); }
function ascolta() { const v = (m.comeSta || m.pagina === "plancia") && !document.hidden; if (v === ascolto || m.stato !== "vivo") return; ascolto = v; if (v) m.storia = []; manda({ salute: { _0: v } }); }
const livello = (l) => l === "volume" ? m.volume : m.luce;
function regola(l, v) { if (l === "volume") { volumeToccato = Date.now(); m.volume = v; manda({ volume: { _0: v } }); } else { luceToccata = Date.now(); m.luce = v; manda({ luce: { _0: v } }); } livelli(); }
let blocco = null; async function sveglio() { try { if (!blocco || blocco.released) blocco = await navigator.wakeLock?.request("screen"); } catch {} }

/** Un'azione. Quasi tutte sono comandi e basta; qualcuna porta dove c'è da scrivere o da scegliere. */
async function premi(t) {
  colpetto(); const a = t.cosa.azione?._0;
  if (t.cosa.foto) scatta(); else if (a === "stop") { if (await chiedi({ titolo: L("Mettere in stop il Mac?"), testo: L("Dal telefono non si può risvegliarlo: serve un tasto sul Mac."), si: L("Metti in stop") })) manda(t.cosa); }
  else if (a === "spegni") spegnimento(); else { manda(t.cosa); if (a === "spotlight") { vai("mac"); scrivi(true); } else if (a === "missionControl") vai("mac"); }
}

/* ---------- Le parole che passano ---------- */

const avviso = h("button.avviso.vetro", { hidden: true, onclick: () => { avviso.hidden = true; if (avviso.guarda) { $$("dialog").forEach((d) => d.chiudi?.()); m.schermo = true; vai("mac"); guarda(); disponi(); } } }), noticina = h("div.nota.vetro", { hidden: true, role: "status" });
let tAvviso, tNota;
function di(t, guarda) { avviso.guarda = guarda; avviso.replaceChildren(ic("zampa"), h("span", {}, t)); avviso.hidden = false; ($("dialog[open]:last-of-type") ?? $("#app")).append(avviso); clearTimeout(tAvviso); tAvviso = setTimeout(() => { avviso.hidden = true; }, 5000); }
function fatto(t, annulla) { noticina.replaceChildren(ic("spunta"), h("span", {}, t), ...(annulla ? [h("button", { onclick: () => { noticina.hidden = true; manda({ rimetti: {} }); } }, L("Annulla"))] : [])); noticina.hidden = false; clearTimeout(tNota); tNota = setTimeout(() => { noticina.hidden = true; }, annulla ? 6000 : 3000); }
const guaio = (t) => chiedi({ titolo: L("Non ci sono riuscito"), testo: t, si: L("Va bene"), no: null });

/* ---------- Colore ---------- */

const luce = () => mescola(m.davanti.colore, BIANCO, 0.35);
function colora() { const c = m.davanti.colore; document.documentElement.style.setProperty("--t", css(c)); tappeto.colora(c); respira(); livelli(); }
const faccia = (id, classe = "") => h("img" + classe, { "data-app": id, src: m.icone[id], hidden: !m.icone[id], alt: "" });

/* ---------- La plancia ---------- */

const respiro = h("canvas.respiro", { "aria-hidden": "true" }), titolo = h("h1"), sotto = h("p"), spegniTasto = h("button.tondo.vetro.spegni", { "aria-label": L("Spegnimento"), onclick: () => spegnimento() }, ic("spegni"));
const cruscotto = h("button.vetro.cruscotto", { "aria-label": L("Come sta il Mac"), onclick: () => comeSta() }), davanti = h("button.vetro.davanti", { onclick: (e) => menu(e.currentTarget, sullApp()) });
const nota1 = (i, n, k) => h("button", { "aria-label": n, onclick: () => { colpetto(); manda(media(k)); } }, ic(i));
const musica = h("div.vetro.musica", {}, nota1("indietro", L("Brano prima"), 18), nota1("play", L("Play e pausa"), 16), nota1("avanti", L("Brano dopo"), 17)), azioni = h("div.azioni");
const manopola = (l) => {
  const t = h("canvas"), s = h("span"), e = h("div.vetro.regola", { id: "regola-" + l, role: "slider", tabindex: "0", "aria-label": l === "volume" ? L("Volume") : L("Luminosità"), "aria-valuemin": 0, "aria-valuemax": 100 }, s, t); let da = null;
  e.addEventListener("pointerdown", (x) => { da = [x.clientX, x.clientY, livello(l) ?? 0, false]; });
  e.addEventListener("pointermove", (x) => { if (!da) return; const dx = x.clientX - da[0]; if (!da[3]) { if (Math.abs(dx) < 4) return; da[3] = true; e.setPointerCapture(x.pointerId); da[0] = x.clientX; } const v = stringi(da[2] + (x.clientX - da[0]) / Math.max(t.clientWidth, 1)); if (v !== livello(l)) regola(l, v); });
  for (const n of ["pointerup", "pointercancel"]) e.addEventListener(n, () => { da = null; livelli(); });
  e.addEventListener("keydown", (x) => { const k = { ArrowRight: 0.0625, ArrowUp: 0.0625, ArrowLeft: -0.0625, ArrowDown: -0.0625 }[x.key]; if (k) { x.preventDefault(); regola(l, stringi((livello(l) ?? 0) + k)); } });
  e.disegna = () => {
    const v = stringi(livello(l) ?? 0), preso = da?.[3], [c, w, a] = prepara(t), n = Math.max(Math.floor(w / 9), 2), passo = (w - 7) / (n - 1), arrivo = v * n, col = l === "luce" ? [1, 0.84, 0.42] : luce();
    s.replaceChildren(ic(l === "luce" ? v < 0.4 ? "solino" : "sole" : v <= 0.001 ? "muto" : v < 0.5 ? "volume-giu" : "volume-su")); s.style.color = css(col); e.setAttribute("aria-valuenow", Math.round(v * 100));
    for (let i = 0; i < n; i++) for (let j = 0; j < 3; j++) { const k = stringi(arrivo - i), vic = preso ? Math.max(0, 1 - Math.abs(i + 0.5 - arrivo) / 2.5) : 0; c.fillStyle = k > 0 ? css(mescola(col, BIANCO, 0.5 * vic), 0.35 + 0.65 * k) : "rgba(255,255,255,.24)"; c.beginPath(); c.arc(3.5 + i * passo, a / 2 + (j - 1) * 9, 1.4 + 1.5 * k + 0.9 * vic, 0, 7); c.fill(); }
  }; return e;
};
const vol = manopola("volume"), lum = manopola("luce"); lum.hidden = true;
const livelli = () => { if (m.pagina === "plancia") { vol.disegna(); if (m.luce !== null) lum.disegna(); } tappeto.sveglia(); };
const plancia = h("section.pagina", { id: "plancia" }, h("div.testa", {}, respiro, h("button.titolo", { onclick: (e) => menu(e.currentTarget, sceltaMac()) }, titolo, sotto), spegniTasto), h("div.sopra", {}, cruscotto, h("div.due", {}, davanti, musica), h("div.due", {}, vol, lum)), h("div.basso", {}, h("div.riga", {}, h("h2", {}, L("Azioni")), h("button.vetro.pastiglia", { onclick: () => tutteLeAzioni() }, ic("allarga"), L("Tutte"))), azioni));

function mattonella(t, fai) {
  const e = h("button.vetro.mattonella", { onclick: fai }, t.app ? faccia(t.app) : h("i", { stile: { "--c": css(COLORI[t.colore ?? 1]) } }, t.segno ? h("b", { stile: { "font-size": [0, 15, 13.5, 10.5, 8.5][Math.min(t.segno.length, 4)] + "px" } }, t.segno) : ic(t.i)), h("span", {}, t.app ? m.programmi.find((a) => a.id === t.app)?.nome ?? t.nome : t.nome)); return e;
}
function disegnaAzioni() {
  azioni.replaceChildren(...mazzo.map(tasto).filter(Boolean).map((t, n) => { const e = mattonella(t, () => premi(t)); return premuto(e, () => menu(e, [{ t: L("Cambia"), i: "gira", fai: () => tutteLeAzioni(n) }, n > 0 && { t: L("Porta all’inizio"), i: "su", fai: () => { mazzo.unshift(...mazzo.splice(n, 1)); salvaMazzo(); } }, "-", { t: L("Togli dalla plancia"), i: "meno", rosso: true, fai: () => togli(t) }])); }),
    ...(mazzo.length < 8 ? [h("button.posto", { "aria-label": L("Aggiungi un’azione"), onclick: () => tutteLeAzioni(mazzo.length) }, ic("piu"))] : []));
}
const SCHEDE = new Set(["com.apple.Safari", "com.google.Chrome", "com.microsoft.edgemac", "org.mozilla.firefox", "company.thebrowser.Browser", "com.brave.Browser", "com.operasoftware.Opera", "com.vivaldi.Vivaldi"]);
const suApp = (a, id) => () => { colpetto(); manda({ suApp: { _0: a, id } }); };
function sullApp() {
  const a = m.davanti, noi = a.id === NOI;
  return [{ titolo: a.nome }, SCHEDE.has(a.id) && { t: L("Chiudi scheda"), i: "ics", fai: suApp("scheda", a.id) }, { t: L("Chiudi finestra"), i: "ics", fai: suApp("chiudi", a.id) }, !noi && { t: L("Nuova finestra"), i: "piu", fai: suApp("nuova", a.id) }, !noi && { t: L("A tutto schermo"), i: "allarga", fai: suApp("tuttoSchermo", a.id) }, { t: L("Nascondi"), i: "occhio", fai: suApp("nascondi", a.id) },
    ...(m.pagina === "mac" ? ["-", { t: L("Come sta il Mac"), i: "battito", fai: () => comeSta() }, { t: m.mac?.nome ?? "Mac", i: "schermo", fai: () => menu(chip, sceltaMac()) }] : []), ...(!noi && a.id !== FINDER ? ["-", { t: L("Esci da %@", a.nome), i: "spegni", rosso: true, fai: suApp("esci", a.id) }] : [])];
}
function disegnaDavanti() {
  const a = m.davanti; davanti.setAttribute("aria-label", L("Davanti c’è %@", a.nome)); davanti.replaceChildren(faccia(a.id), h("span", {}, a.nome), ic("punti"));
  chip.replaceChildren(faccia(a.id), h("span", {}, a.nome)); tastieraTasto.classList.toggle("acceso", !!m.fuoco); $("#dove").textContent = [a.nome, m.fuoco?.segreto ? "password" : m.fuoco?.suggerimento].filter(Boolean).join(" · ");
}

/** I puntini dietro la frase: ogni tanto un respiro parte dal centro e si allarga. È il Mac che sta lì. */
let respirando = false;
function respira() {
  if (respirando) return; respirando = true; let prima = 0;
  const passo = (ora) => {
    if (m.pagina !== "plancia" || m.stato !== "vivo" && !m.riprendo || document.hidden) { respirando = false; return; }
    if (ora - prima > 32) {
      prima = ora; const [c, w, a] = prepara(respiro), P = 27, cx = w / 2, cy = a / 2, fase = fermo() ? 0.34 : ora / 1000 % 5 / 3.4, onda = fase * 250, viva = Math.max(0, 1 - fase), base = mescola(tappeto.tinta, BIANCO, 0.25), acceso = mescola(tappeto.tinta, BIANCO, 0.6);
      for (let i = -Math.ceil(cx / P); i <= cx / P; i++) for (let j = -Math.ceil(cy / P); j <= cy / P; j++) { const x = (i + 0.5) * P, y = (j + 0.5) * P, d = Math.hypot(x, y * 1.45), fuori = Math.max(0, 1 - d / 230); if (fuori <= 0.02 || (Math.abs(x) <= 132 && Math.abs(y) <= 34)) continue; const k = Math.exp(-(((d - onda) / 26) ** 2)) * viva; c.fillStyle = css(mescola(base, acceso, k), (0.5 + 0.5 * k) * Math.min(1, fuori * 1.5)); c.beginPath(); c.arc(cx + x, cy + y, 1.5 + 1.9 * k, 0, 7); c.fill(); }
      if (fermo()) { respirando = false; return; }
    }
    requestAnimationFrame(passo);
  }; requestAnimationFrame(passo);
}

/* ---------- Come sta ---------- */

const caldo = (s) => { const mac = s.calore >= 3 ? 4 : s.calore === 2 ? 3 : s.calore === 1 ? 2 : 0, g = s.gradi ?? 0; return Math.max(mac, g >= 85 ? 4 : g >= 65 ? 3 : g >= 52 ? 2 : g >= 42 ? 1 : 0); };
const CALDO = [["Fresco", "Tutto normale"], ["Tiepido", "Tutto normale"], ["Caldo", "Si dà da fare"], ["Scotta", "Fagli prendere aria"], ["Bollente", "Fallo riposare"]];
const BENE = L("Sta benone"), somma = (p) => p.reduce((n, x) => n + x.byte, 0);
/** Quello che conta di più, per primo. */
function verdetto() {
  const s = m.salute; if (m.stato !== "vivo") return [L("L’ho perso"), L("Aspetto che il Mac torni")]; if (!s) return [L("Come sta?"), L("Lo guardo un attimo…")];
  const b = s.batteria, sola = b && !b.corrente, libero = s.discoLibero / Math.max(s.disco, 1), ultimi = m.storia.slice(-6).map((x) => x[0]), sforzo = ultimi.reduce((a, x) => a + x, 0) / Math.max(ultimi.length, 1), c = caldo(s);
  if (sola && b.livello <= 0.1) return [L("Ha fame"), L("Batteria al %@: attaccalo alla corrente", Dire.percento(b.livello))];
  if (c >= 3) { const chi = s.pesi.find((p) => p.cpu > 0.2 && p.id !== NOI)?.nome; return [c === 4 ? L("Bolle") : L("Scotta"), [s.gradi ? L("Dentro è a %@°", Math.round(s.gradi)) : L("Rallenta per raffreddarsi"), chi ? L("colpa di %@", chi) : L("fagli prendere aria")].join(": ")]; }
  if (libero < 0.05) return [L("Sta scoppiando"), L("Restano %@: guarda in Pulizia", Dire.peso(s.discoLibero))]; if (s.pressione >= 4) return [L("Ha il fiato corto"), L("Memoria finita: chiudi qualche app")]; if (sforzo > 0.85 && ultimi.length >= 6) return [L("Sta sudando"), L("Il processore è a tutta da un po’")];
  if (sola && b.livello <= 0.2) return [L("Ha quasi fame"), L("Batteria al %@", Dire.percento(b.livello)) + (b.minuti ? L(", ancora %@", Dire.tempo(b.minuti)) : "")]; if (libero < 0.1) return [L("È quasi pieno"), L("Restano %@: guarda in Pulizia", Dire.peso(s.discoLibero))]; if (s.pressione >= 2) return [L("Ha il fiatone"), L("La memoria comincia a stare stretta")];
  if (Array.isArray(m.pulizie) && somma(m.pulizie) > 5e9) return [L("Vuole una pulita"), L("%@ da buttare: guarda in Pulizia", Dire.peso(somma(m.pulizie)))]; return [BENE, [s.chip, L("acceso da %@", Dire.tempo(Math.floor(s.acceso / 60)))].filter(Boolean).join(", ")];
}
const COSE = { batteria: "Batteria", spazio: "Spazio", memoria: "Memoria", calore: "Calore", cpu: "CPU", gpu: "GPU" }, DISEGNI = { batteria: "batteria", spazio: "disco", memoria: "chip", calore: "gradi", cpu: "cpu", gpu: "cubo" };
/** Quello che si vede di ogni cosa a prima vista: numero, una riga, dieci puntini, e se c'è da preoccuparsi (1 o 2). */
function occhiata(c, s) {
  if (c === "batteria") { const b = s.batteria; if (!b) return null; const l = b.livello; return { n: Dire.percento(l), sotto: b.carica ? b.minuti ? L("Piena tra %@", Dire.tempo(b.minuti)) : L("In carica") : b.corrente ? L("Attaccato") : b.minuti ? L("Ancora %@", Dire.tempo(b.minuti)) : L("Senza corrente"), q: l, male: !b.corrente && l <= 0.2 ? l <= 0.1 ? 2 : 1 : 0 }; }
  if (c === "spazio") { const q = s.discoLibero / Math.max(s.disco, 1); return { n: Dire.peso(s.discoLibero), sotto: L("Liberi su %@", Dire.peso(s.disco)), q, male: q < 0.05 ? 2 : q < 0.1 ? 1 : 0 }; }
  if (c === "memoria") { const q = s.memoria / Math.max(s.memoriaTutta, 1); return { n: Dire.percento(q), sotto: s.pressione >= 4 ? L("Agli sgoccioli") : s.pressione >= 2 ? L("Comincia a stringere") : L("Ci sta comodo"), q, male: s.pressione >= 4 ? 2 : s.pressione >= 2 ? 1 : 0 }; }
  if (c === "calore") { const k = caldo(s), g = s.gradi; return { n: g ? Math.round(g) + "°" : L(CALDO[k][0]), sotto: g ? L(CALDO[k][0]) : L(CALDO[k][1]), q: g ? (g - 30) / 70 : (k + 1) / 5, male: k === 4 ? 2 : k === 3 ? 1 : 0 }; }
  if (c === "gpu" && (s.gpu === null || s.gpu === undefined)) return null; const v = s[c]; return { n: Dire.percento(v), sotto: Dire.fatica(v), q: v, male: 0 };
}
function disegnaStato() {
  const [f, s] = verdetto(); titolo.textContent = f; sotto.textContent = m.riprendo ? L("Cambio strada…") : f === BENE ? (m.mac?.nome ?? "Mac") + (m.lontano ? L(" · da fuori casa") : "") : s; spegniTasto.classList.toggle("sveglio", !!m.veglia);
  const cose = [m.salute && !m.salute.batteria ? "cpu" : "batteria", "calore", "memoria", "spazio"]; if (cruscotto.dataset.c !== cose.join()) { cruscotto.dataset.c = cose.join(); cruscotto.replaceChildren(...cose.map((c) => h("span", {}, ic(DISEGNI[c]), h("b", {}, "–"), h("small", {}, L(COSE[c]))))); }
  if (m.salute) cose.forEach((c, i) => { const o = occhiata(c, m.salute), e = cruscotto.children[i]; if (!o) return; $("b", e).textContent = o.n; e.dataset.male = o.male; });
}
const puntini = (q, n = 10) => h("div.puntini", { "aria-hidden": "true" }, Array.from({ length: n }, (_, i) => h("i", { stile: { "--k": stringi(q * n - i).toFixed(3) } })));
/** Aggiorna quello che c'è senza rifarlo: un tasto non deve sparire da sotto il dito. */
function ritocca(a, b) {
  if (a.nodeType !== b.nodeType || a.nodeName !== b.nodeName) { a.replaceWith(b); return; }
  if (a.nodeType === 3) { if (a.data !== b.data) a.data = b.data; return; }
  for (const { name } of [...a.attributes]) if (!b.hasAttribute(name)) a.removeAttribute(name); for (const { name, value } of b.attributes) if (a.getAttribute(name) !== value) a.setAttribute(name, value);
  const x = [...a.childNodes], y = [...b.childNodes]; y.forEach((n, i) => x[i] ? ritocca(x[i], n) : a.append(n)); x.slice(y.length).forEach((n) => n.remove());
}
function comeSta(parte = "stato") {
  if (m.comeSta) return; m.comeSta = true; m.esito = null; m.pulizie = null; manda({ pulizie: {} }); ascolta(); const t = h("div", {}, h("h1"), h("p")), scelta = h("div.scelta", { role: "tablist" }), corpo = h("div.stato");
  const parti = { stato: L("Stato"), app: L("App"), pulizia: L("Pulizia") }; for (const [k, n] of Object.entries(parti)) scelta.append(h("button", { role: "tab", "data-k": k, onclick: () => { parte = k; corpo.replaceChildren(); vedi1(); } }, n));
  const fai = { apri: (c) => dettaglio(c, (p) => { parte = p; corpo.replaceChildren(); vedi1(); }), async esci(id) { const p = m.salute.pesi.find((x) => x.id === id); if (p && await chiedi({ titolo: L("Chiudere %@?", p.nome), testo: L("Se c’è qualcosa da salvare, il Mac te lo chiede."), si: L("Chiudi %@", p.nome), rosso: true })) manda({ suApp: { _0: "esci", id } }); },
    async butta(id) { const p = m.pulizie.find((x) => x.id === id); if (!p || m.pulendo) return; if (await chiedi({ titolo: id === "cestino" ? L("Svuotare il Cestino?") : p.perSempre ? L("Buttare “%@”?", p.nome) : L("Spostare i vecchi download?"), testo: p.perSempre ? L("%@. Non si torna indietro.", p.spiega) : L("Li ritrovi nel Cestino del Mac finché non lo svuoti."), si: p.perSempre ? L("Butta %@", Dire.peso(p.byte)) : L("Sposta nel Cestino"), rosso: true })) { m.pulendo = id; m.esito = null; manda({ pulisci: { _0: id } }); vedi1(); } }, custode: () => custode() };
  corpo.addEventListener("click", (e) => { const b = e.target.closest("[data-fai]"); if (b) fai[b.dataset.fai](b.dataset.v); });
  const vedi1 = () => {
    const [f, s0] = verdetto(), s = m.salute; $("h1", t).textContent = f; $("p", t).textContent = s0; for (const b of scelta.children) b.setAttribute("aria-selected", b.dataset.k === parte);
    const n = h("div.stato"); if (!s) n.append(h("div.giro")); else if (parte === "stato") {
      n.append(h("div.riquadri", {}, Object.keys(COSE).map((c) => { const o = occhiata(c, s); return o && h("button.vetro.riquadro", { "data-fai": "apri", "data-v": c, "data-male": o.male }, h("span", {}, ic(DISEGNI[c]), h("b", {}, L(COSE[c]))), h("strong", {}, o.n), h("small", {}, o.sotto), puntini(o.q)); })), h("div.carta.rete", {}, ic("onde"), h("b", {}, L("Rete")), h("span", {}, "↓ " + Dire.peso(s.giu) + "/s"), h("span", {}, "↑ " + Dire.peso(s.su) + "/s")), daChiuso() ?? "");
    } else if (parte === "app") n.append(h("p", {}, s.cpu - s.pesi.reduce((a, p) => a + p.cpu, 0) > 0.3 ? L("Adesso lavora macOS, dietro le quinte.") : L("Le app aperte, la più pesante in cima.")), ...s.pesi.map((p) => h("div.carta.peso", {}, faccia(p.id), h("div", {}, h("b", {}, p.nome), h("small", {}, L("Memoria %@, CPU %@", Dire.memoria(p.memoria), Dire.percento(p.cpu)))), p.id !== FINDER && p.id !== NOI && h("button.vetro.piccolo", { "data-fai": "esci", "data-v": p.id }, L("Chiudi")))));
    else if (!m.pulizie) n.append(h("p", {}, L("Guardo cosa si può buttare…")), h("div.giro")); else if (m.pulizie === "vietate") n.append(h("p", {}, L("Per guardare cosa si può buttare, sul Mac apri Zampino e attiva “Aprire i file dall’iPhone”. Si fa una volta sola.")));
    else n.append(h("p", {}, m.esito || (m.pulizie.length ? L("In tutto %@. Decidi tu cosa buttare.", Dire.peso(somma(m.pulizie))) : L("Niente da buttare: è già pulito."))), ...m.pulizie.map((p) => h("div.carta.pulizia", {}, h("span", {}, ic(disegno(p.simbolo, "scatola")), h("b", {}, p.nome)), h("div", {}, h("strong", {}, Dire.peso(p.byte)), h("button.vetro.piccolo", { "data-fai": "butta", "data-v": p.id, disabled: !!m.pulendo }, m.pulendo === p.id ? "…" : p.id === "cestino" ? L("Svuota") : p.perSempre ? L("Butta") : L("Sposta"))), h("small", {}, p.spiega))));
    ritocca(corpo, n);
  };
  m.suSalute = vedi1; vedi1(); foglio(L("Come sta il Mac"), t, scelta, corpo).addEventListener("close", () => { m.comeSta = false; m.suSalute = null; ascolta(); });
}
function dettaglio(c, vaiA) {
  const t = h("div", {}, h("p", {}, L(COSE[c])), h("h1")), tela = h("canvas.storia"), righe = h("div.righe"), corpo = [h("div.puntoni", {}, tela), righe]; if (c === "spazio") corpo.push(h("button.vetro.largo", { onclick: () => { d.chiudi(); vaiA("pulizia"); } }, L("Guarda cosa buttare"))); if (["memoria", "cpu", "calore"].includes(c)) corpo.push(h("button.vetro.largo", { onclick: () => { d.chiudi(); vaiA("app"); } }, L("Guarda chi pesa di più")));
  const d = foglio(L(COSE[c]), t, ...corpo), prima = m.suSalute;
  const fai = () => {
    const s = m.salute, o = s && occhiata(c, s), b = s?.batteria; if (!o) return; $("h1", t).textContent = o.n; const [k, w] = prepara(tela), col = o.male ? [1, 0.6, 0.35] : luce(), P = 13;
    const punto = (x, y, r, f) => { k.fillStyle = f; k.beginPath(); k.arc(x, y, r, 0, 7); k.fill(); };
    if (c === "cpu" || c === "gpu") { const v = m.storia.slice(-20).map((x) => x[c === "cpu" ? 0 : 1]), n = 20, p = Math.min((w - 7) / (n - 1), 26); for (let i = 0; i < n; i++) { const q = i - (n - v.length), x = q >= 0 ? stringi(v[q]) * 7 : 0; for (let j = 0; j < 7; j++) { const z = q < 0 ? 0 : Math.max(stringi(x - (6 - j)), j === 6 ? 0.35 : 0); punto(3.5 + i * p, 3.5 + j * P, 1.6 + 1.7 * z, z > 0 ? css(i === n - 1 ? mescola(col, BIANCO, 0.6) : col, 0.25 + 0.75 * z) : "rgba(255,255,255,.16)"); } } }
    else { const n = Math.floor((w + 6) / P), p = (w - 7) / (n - 1), acc = stringi(o.q) * n * 4; for (let i = 0; i < n; i++) for (let j = 0; j < 4; j++) { const z = stringi(acc - (i * 4 + 3 - j)); punto(3.5 + i * p, 3.5 + j * P, 1.6 + 1.7 * z, z > 0 ? css(col, 0.3 + 0.7 * z) : "rgba(255,255,255,.22)"); } }
    const r = { batteria: [b?.minuti && [b.carica ? L("Piena tra") : L("Dura ancora"), Dire.tempo(b.minuti)], b?.salute && [L("Salute"), Dire.percento(b.salute)], b?.cicli && [L("Cicli di carica"), b.cicli], b?.watt && [b.carica ? L("Sta prendendo") : L("Sta consumando"), Dire.num(b.watt, 0, 1) + " W"]], spazio: [[L("Liberi"), Dire.peso(s.discoLibero)], [L("Occupati"), Dire.peso(s.disco - s.discoLibero)], [L("In tutto"), Dire.peso(s.disco)]], memoria: [[L("In uso"), Dire.memoria(s.memoria)], [L("In tutto"), Dire.memoria(s.memoriaTutta)]], calore: [[L("Adesso"), L(CALDO[caldo(s)][1])], s.punta && [L("Punto più caldo"), Math.round(s.punta) + "°"], b?.gradi && [L("Batteria"), Math.round(b.gradi) + "°"], [L("Rallenta per il caldo"), s.calore >= 2 ? L("Sì") : L("No")]], cpu: [[L("Adesso"), Dire.fatica(s.cpu)], ["Chip", s.chip], [L("Nuclei"), s.nuclei.length]], gpu: [[L("Adesso"), Dire.fatica(s.gpu ?? 0)], ["Chip", s.chip]] }[c].filter(Boolean);
    righe.replaceChildren(...r.map(([a, z]) => h("p", {}, h("span", {}, a), h("b", {}, String(z)))));
  };
  tela.style.height = (c === "cpu" || c === "gpu" ? 85 : 46) + "px"; m.suSalute = () => { prima?.(); fai(); }; requestAnimationFrame(fai); d.addEventListener("close", () => { m.suSalute = prima; });
}

/* ---------- Sveglio o spento ---------- */

const custode = () => { const v = !(m.custode ?? m.salute?.custode > 0); m.custode = v; manda({ custode: { _0: v } }); m.suSalute?.(); m.suSpegni?.(); };
function daChiuso() {
  const s = m.salute, c = s?.custode; if (c === undefined || c === null) return null; const su = m.custode ?? c > 0;
  return h("button.carta.interruttore", { role: "switch", "aria-checked": String(su), "data-fai": "custode" }, ic("portatile"), h("span", {}, h("b", {}, L("Spegnilo se resta chiuso")), h("small", {}, c === 2 ? L("Manca un sì sul Mac: zampa in alto, “Permetti a Zampino di spegnere il Mac”.") : s.perForza ? L("Dopo 3 minuti senza corrente. Quello che non è salvato si perde.") : L("Dopo 3 minuti senza corrente, se non c’è niente da salvare."))), h("i"));
}
function spegnimento() {
  const modi = nota.leggi("veglia", { chiuso: true, batteria: true, schermo: false }); let poi = false;
  const t = h("div", {}, h("h1"), h("p")), corpo = h("div.stato"), veste = (v) => ({ pausa: false, ...v, ...modi, poiSpegni: poi }), via = (v) => { colpetto(); manda({ veglia: { _0: veste(v) } }); };
  const fai = {
    durata: (s) => via(s ? { restano: +s } : {}), basta: () => { colpetto(); manda({ veglia: {} }); }, ancora: () => via({ ...m.veglia, restano: Math.max(0, (m.vegliaFine - Date.now()) / 1000) + 1800 }), custode,
    modo: (k) => { if (k === "poi") poi = !poi; else { modi[k] = !modi[k]; nota.scrivi("veglia", modi); } if (m.veglia) via({ ...m.veglia, restano: m.vegliaFine ? Math.max(5, (m.vegliaFine - Date.now()) / 1000) : undefined }); vedi1(); },
    altro: (_, e) => menu(e, [{ t: L("8 ore"), i: "luna", fai: () => via({ restano: 28800 }) }, "-", { titolo: L("Finché è aperta…") }, ...m.programmi.filter((a) => m.aperte.has(a.id) && a.id !== FINDER && a.id !== NOI).slice(0, 8).map((a) => ({ t: a.nome, foto: m.icone[a.id], fai: () => via({ app: a.id, nomeApp: a.nome }) }))]),
    async spegni() { if (await chiedi({ titolo: L("Spegnere del tutto il Mac?"), testo: m.salute?.perForza ? L("Le app si chiudono e quello che non hai salvato si perde. Per riaccenderlo devi andare al Mac.") : L("Le app si chiudono. Per riaccenderlo devi andare al Mac."), si: L("Spegni"), rosso: true })) { m.spegnendo = true; manda(azione("spegni")); vedi1(); setTimeout(() => { m.spegnendo = false; m.suSpegni?.(); }, 60000); } },
  };
  corpo.addEventListener("click", (e) => { const b = e.target.closest("[data-fai]"); if (b) fai[b.dataset.fai](b.dataset.v, b); });
  const corona = (acc) => h("span.corona", { "aria-hidden": "true" }, Array.from({ length: 12 }, (_, i) => h("i", { "data-su": String(i < acc), stile: { "--a": i * 30 + "deg" } }))), quadrante = (n, s, acc, f, v) => h("button.quadrante", { "data-fai": f, "data-v": v }, h("span", {}, corona(acc), h("b", {}, n)), h("small", {}, s));
  const vedi1 = () => {
    const v = m.veglia, pronto = m.salute?.spegnibile ?? true; $("h1", t).textContent = m.spegnendo ? L("Buonanotte") : L("Sveglio o spento"); $("p", t).textContent = m.spegnendo ? L("Chiudo le app, poi si spegne.") : v ? v.pausa ? L("In pausa finché non torna la corrente.") : L("Lo sto tenendo sveglio io.") : m.gia ? L("Adesso non si addormenta mai.") : L("Adesso si addormenta da solo, come sempre.");
    const modo = (k, n, i) => h("button.modo", { "data-fai": "modo", "data-v": k, "aria-pressed": String(k === "poi" ? poi : modi[k]) }, ic(i), n), q = m.vegliaFine && v?.tutti ? stringi((m.vegliaFine - Date.now()) / 1000 / v.tutti) : 1, resta = m.vegliaFine ? Math.max(0, Math.round((m.vegliaFine - Date.now()) / 1000)) : 0, z = (x) => String(x).padStart(2, "0");
    ritocca(corpo, h("div.stato", {}, h("div.carta.veglia", {}, h("h2", {}, ic("tazza"), L("Tienilo sveglio")),
      v ? h("div.corre", {}, h("div", {}, m.vegliaFine ? h("strong", {}, `${Math.floor(resta / 3600)}:${z(Math.floor(resta / 60) % 60)}:${z(resta % 60)}`) : h("strong.meno", {}, v.app ? L("Finché è aperta %@", v.nomeApp ?? L("l’app")) : L("Finché vuoi tu")), m.vegliaFine ? h("small", {}, L(v.poiSpegni ? "si spegne alle %@" : "fino alle %@", Dire.ora(new Date(m.vegliaFine)))) : ""), m.vegliaFine ? quadrante("+30", L("min"), 2, "ancora") : "", h("button.quadrante", { "data-fai": "basta", "aria-label": L("Basta") }, h("span", {}, corona(0), ic("ferma")), h("small", {}, L("basta"))), puntini(q, 20))
        : h("div.quanto", {}, quadrante("30", L("min"), 2, "durata", 1800), quadrante("1", L("ora"), 4, "durata", 3600), quadrante("3", L("ore"), 8, "durata", 10800), quadrante("∞", L("sempre"), 12, "durata", ""), quadrante("···", L("altro"), 0, "altro")),
      h("div.modi", {}, modo("chiuso", L("Da chiuso"), "portatile"), modo("batteria", L("Senza corrente"), "batteria"), modo("schermo", L("Schermo acceso"), "sole"), modo("poi", L("Poi spegnilo"), "spegni")), poi ? h("small", {}, m.salute?.perForza ? L("Quello che non hai salvato si perde.") : L("Se c’è qualcosa da salvare, resta acceso.")) : ""),
      daChiuso() ?? "", h("button.largo.rosso", { "data-fai": "spegni", disabled: m.spegnendo || !pronto }, ic("spegni"), m.spegnendo ? L("Si sta spegnendo…") : L("Spegni adesso")), pronto ? "" : h("small", {}, L("Prima serve un sì sul Mac, una volta sola: zampa in alto, “Permetti a Zampino di spegnere il Mac”."))));
  };
  if (m.veglia) { for (const k of ["chiuso", "batteria", "schermo"]) modi[k] = m.veglia[k]; poi = m.veglia.poiSpegni; } m.suSpegni = vedi1; vedi1(); const o = setInterval(vedi1, 1000); foglio(L("Spegnimento"), t, corpo).addEventListener("close", () => { m.suSpegni = null; clearInterval(o); });
}

/* ---------- Tutte le azioni ---------- */

/** Un po' da ogni menu dell'app, lasciando fuori i comandi uguali dappertutto. */
function suoi(v, app, tetto = 7) {
  const ovvi = new Set("⌘Q ⌥⌘Q ⌘H ⌥⌘H ⌘M ⌥⌘M ⌥⌘W ⇧⌘W ⌘, ⌘C ⌘V ⌘X ⌘Z ⇧⌘Z ⌘A ⌃⌘F ⇧⌘P ⌘?".split(" ")), buone = v.filter((x) => x.segno && x.strada[0] !== app && !ovvi.has(x.segno)), gruppi = [];
  for (const x of buone) if (gruppi.at(-1)?.[0].strada[0] === x.strada[0]) gruppi.at(-1).push(x); else gruppi.push([x]); const presi = new Set(); for (let g = 0; g < 9; g++) for (const q of gruppi) for (const x of q.slice(g * 2, g * 2 + 2)) if (presi.size < tetto) presi.add(x); return buone.filter((x) => presi.has(x));
}
const daVoce = (v, app) => ({ nome: v.strada.at(-1).replace(/[.…]+$/, ""), segno: v.segno, i: "app", colore: 1, cosa: { premi: { id: app, strada: v.strada, segno: v.segno } } });
function tutteLeAzioni(posto) {
  const scelgo = posto !== undefined, corpo = h("div"), t = h("div", {}, h("h1.meno", {}, scelgo ? L("Cosa ci metto?") : L("Tutte le azioni")), h("p", {}, scelgo ? L("Tocca quella che vuoi nella plancia.") : L("Tieni premuta un’azione per metterla nella plancia.")));
  const usa = (x) => { if (scelgo) { metti(x, posto); d.chiudi(); } else { if (x.cosa.azione?._0 !== "stop" && !x.cosa.premi) d.chiudi(); premi(x); } };
  const una = (x) => { const e = mattonella(x, () => usa(x)); if (messa(x)) e.dataset.messa = ""; return premuto(e, () => menu(e, [messa(x) ? { t: L("Togli dalla plancia"), i: "meno", fai: () => { togli(x); vedi1(); } } : { t: mazzo.length >= 12 ? L("La plancia è piena") : L("Metti nella plancia"), i: "piu", spento: mazzo.length >= 12, fai: () => { metti(x, -1); vedi1(); } }])); };
  const gruppo = (n, l) => h("div.gruppo", {}, h("h2", {}, n), h("div.azioni", {}, l));
  const vedi1 = () => { const a = m.davanti, v = m.menu[a.id] ?? [], s = a.id !== NOI ? suoi(v, a.nome) : []; corpo.replaceChildren(...(s.length ? [gruppo(a.nome, [...s.map((x) => una(daVoce(x, a.id))), h("button.vetro.mattonella", { onclick: () => tuttiIComandi(usa) }, h("i.vuoto", {}, ic("punti")), h("span", {}, L("Tutti i comandi")))])] : []), ...CATALOGO.map(([n, l]) => gruppo(L(n), l.map(una)))); };
  m.suMenu = vedi1; vedi1(); if (m.davanti.id) manda({ menu: { _0: m.davanti.id } }); const d = foglio(L("Tutte le azioni"), t, corpo); d.addEventListener("close", () => { m.suMenu = null; });
}
function tuttiIComandi(usa) {
  const a = m.davanti, l = h("div.elenco"), c = h("input.cerca", { type: "search", placeholder: L("Cerca un comando"), "aria-label": L("Cerca un comando") }), vedi1 = () => { const q = c.value.toLowerCase(); let u = null; l.replaceChildren(...(m.menu[a.id] ?? []).filter((v) => v.strada.join(" ").toLowerCase().includes(q)).slice(0, 300).flatMap((v) => { const g = v.strada[0], r = h("button.riga", { onclick: () => { d.chiudi(); usa(daVoce(v, a.id)); } }, h("span", {}, v.strada.slice(1).join(" › ") || g), h("small", {}, v.segno)); if (g === u) return [r]; u = g; return [h("h2", {}, g), r]; })); };
  c.addEventListener("input", vedi1); vedi1(); const d = foglio(a.nome, h("div", {}, h("h1.meno", {}, a.nome)), c, l);
}

/* ---------- Il Mac in mano ---------- */

const tela = h("canvas.tappeto", { role: "img", "aria-label": L("Trackpad") }), telo = h("canvas"), frecciaImg = h("img.freccia", { hidden: true, alt: "" }), dentro = h("div.dentro", {}, telo, frecciaImg), velo = h("div.velo"), schermo = h("div.schermo", { hidden: true }, dentro, velo);
const chip = h("button.vetro.chip", { onclick: () => menu(chip, sullApp()) }), schermoTasto = h("button.tondo.vetro", { "aria-label": L("Schermo del Mac"), onclick: () => { m.schermo = !m.schermo; nota.scrivi("schermo", m.schermo); zoom.daCapo(); guarda(); disponi(); mostraSchermo(); } }, ic("schermo")), tastieraTasto = h("button.tondo.vetro", { "aria-label": L("Tastiera"), onclick: () => scrivi(!m.tastiera) }, ic("tastiera"));
const area = h("textarea", { rows: 1, placeholder: L("Scrivi qui, appare sul Mac"), "aria-label": L("Testo sul Mac"), autocomplete: "off", enterkeyhint: "go" }), segreta = h("input", { type: "password", autocomplete: "off", placeholder: L("Scrivi qui, appare sul Mac"), "aria-label": "Password", hidden: true, enterkeyhint: "go" });
const modi = [["cmd", "⌘"], ["opt", "⌥"], ["ctrl", "⌃"], ["shift", "⇧"]].map(([k, s]) => h("button.vetro.mod", { "aria-pressed": "false", "aria-label": s, onclick: () => { m.tasti.has(k) ? m.tasti.delete(k) : m.tasti.add(k); accendi(); } }, s)), accendi = () => modi.forEach((b, i) => b.setAttribute("aria-pressed", String(m.tasti.has(["cmd", "opt", "ctrl", "shift"][i]))));
const usati = () => { if (m.tasti.size) { m.tasti.clear(); accendi(); } }, batti = (k) => manda({ tasto: { _0: k, _1: [...m.tasti] } }), freccina = (i, k, n) => { let o; const b = h("button.vetro", { "aria-label": n }, ic(i)), via = () => clearTimeout(o), giro = (t) => { batti(k); o = setTimeout(() => giro(70), t); }; b.addEventListener("pointerdown", () => giro(380)); for (const e of ["pointerup", "pointercancel", "pointerleave"]) b.addEventListener(e, via); return b; };
const striscia = h("div.striscia", { hidden: true }, h("div.vetro.campo", {}, h("div", {}, h("small", { id: "dove" }), h("small.tocca", {}, L("Tocca qui per scrivere")), area, segreta), h("button", { "aria-label": L("Chiudi la tastiera"), onclick: () => scrivi(false) }, ic("giu"))), h("div.tasti", {}, h("button.vetro", { onclick: () => { batti(53); usati(); } }, "esc"), h("button.vetro", { onclick: () => { batti(48); usati(); } }, "tab"), modi, freccina("sinistra", 123, L("Sinistra")), freccina("giu", 125, L("Giù")), freccina("su-freccia", 126, L("Su")), freccina("destra", 124, L("Destra"))));
// Toccare i tasti speciali non deve far scendere la tastiera.
$(".tasti", striscia).addEventListener("mousedown", (e) => e.preventDefault());
/** Con un monitor larghissimo, sotto al suo schermo compare questa levetta: lo adatta al telefono. Dopo un po' si raccoglie, per non stare in mezzo. */
const leva = h("button.leva.vetro", { hidden: true, role: "switch", "aria-checked": "false", "aria-label": L("Adatta al telefono"), onclick: () => {
  const si = !m.formato.acceso; colpetto(); m.formato.acceso = si; manda({ formato: { _0: si } }); mostraLeva(); distendi(); if (si && !nota.leggi("buio", false)) { nota.scrivi("buio", true); di(L("Il monitor del Mac resta nero. Appena qualcuno tocca il mouse, torna com’era.")); }
} }, h("span", {}, L("Adatta al telefono")), h("i"));
let tLeva = 0; function distendi() { clearTimeout(tLeva); leva.classList.remove("corta"); tLeva = setTimeout(() => leva.classList.add("corta"), 5000); }
function mostraLeva() {
  const si = m.schermo && m.formato.serve && !m.tastiera && !!m.misura; leva.setAttribute("aria-checked", String(m.formato.acceso));
  if (si && leva.hidden) distendi(); leva.hidden = !si;
}
const lezione = h("div.vetro.lezione", { hidden: true }, [["dito", "Un dito muove, un tocco è un clic"], ["due-dita", "Due dita scorrono, un tocco con due è il clic destro"], ["trascina", "Tocca e poi trascina per spostare le cose"], ["finestre", "Tre dita cambiano scrivania"], ["su-giu", "Su e giù sui bordi: a destra il volume, a sinistra la luminosità"], ["schermo", "In alto a destra fai comparire lo schermo del Mac"]].map(([i, t]) => h("p", {}, ic(i), h("span", {}, L(t)))), h("button.pieno", { onclick: () => { nota.scrivi("istruzioni", false); disponi(); } }, L("Ho capito")));
/** Di lato, sulla pagina del Mac, le pagine stanno raccolte in questo tasto: il resto è trackpad. */
const pagineTasto = h("button.tondo.vetro.pagine", { "aria-label": L("Pagine"), "aria-expanded": "false", onclick: () => { colpetto(); raccogli($("#app").classList.contains("aperta")); } }, ic("righe"));
let richiudi = 0; function raccogli(si = true) { clearTimeout(richiudi); $("#app").classList.toggle("aperta", !si); pagineTasto.setAttribute("aria-expanded", String(!si)); if (!si) richiudi = setTimeout(raccogli, 5000); }
document.addEventListener("pointerdown", (e) => { if ($("#app").classList.contains("aperta") && !e.target.closest("nav, .pagine")) raccogli(); }, true);
const mac = h("section.pagina", { id: "mac", hidden: true }, tela, h("div.cima", {}, chip, h("i"), schermoTasto, tastieraTasto, pagineTasto), schermo, leva, lezione, striscia);

const tappeto = new Tappeto(tela, livello), specchio = new Specchio(area, segreta, { manda, scritto, inPari: () => m.visto >= m.inviati, tasti: () => [...m.tasti], usati });
const dita = new Dita(tela, tappeto, { manda, livello, regola });
const zoom = new Zoom(schermo, dentro, { tocco: (x, y, n) => { manda({ punta: { x, y } }); manda({ clic: { destro: false, volte: n } }); }, lungo: (x, y) => { manda({ punta: { x, y } }); manda({ clic: { destro: true, volte: 1 } }); } });
const mollaTutto = () => { dita.molla(); zoom.molla(); }; addEventListener("blur", mollaTutto); addEventListener("pagehide", mollaTutto);
const freccia = new Freccia(frecciaImg, telo, (x, y) => zoom.segui(x, y));
try { const t = telo.transferControlToOffscreen(); filo.postMessage({ tela: t }, [t]); } catch { m.senzaTela = true; }
function mostraSchermo() { schermoTasto.classList.toggle("acceso", m.schermo); velo.hidden = m.occhi && !!m.misura && !m.senzaTela; velo.replaceChildren(...(m.senzaTela ? [h("p", {}, L("Questo browser non sa far vedere lo schermo: aggiornalo."))] : !m.occhi ? [ic("occhio"), h("p", {}, L("Sul Mac apri Zampino e attiva “Vedere lo schermo dall’iPhone”."))] : [h("div.giro"), h("p", {}, L("Aspetto lo schermo del Mac"))])); }
/** Quanto spazio si tiene da parte l'iPhone sul lato, dove di traverso c'è la fotocamera. */
const isola = () => parseFloat(getComputedStyle(mac).scrollPaddingLeft) || 0;
const sdraiato = () => innerWidth > innerHeight && innerHeight < 520;
/** Lo schermo del Mac sopra il trackpad; accanto, se il telefono è sdraiato. */
function disponi() {
  $("#app").classList.toggle("dalvivo", m.schermo && m.pagina === "mac"); $("#app").classList.toggle("raccolta", m.pagina === "mac");
  if (m.pagina !== "mac") return; const W = mac.clientWidth, H = mac.clientHeight, cima = $(".cima", mac).getBoundingClientRect(), su = mac.getBoundingClientRect(), f = m.misura ? m.misura[0] / m.misura[1] : 1.54, barra = $("nav").getBoundingClientRect(), largo = sdraiato();
  schermo.hidden = !m.schermo; lezione.hidden = m.schermo || m.tastiera || largo || !nota.leggi("istruzioni", true);
  const y0 = cima.bottom - su.top + 8, fine = m.tastiera ? striscia.getBoundingClientRect().top - su.top : largo ? H : barra.top - su.top;
  if (m.schermo) { let w, a, x, y; if (largo) { x = Math.max(12, isola() - 8); a = Math.min(Math.max(0, fine - 16), ((cima.width ? cima.left - su.left : W) - x - 12) / f); w = a * f; y = (fine - a) / 2; } else { w = Math.min(W - 20, Math.max(80, fine - y0 - (m.tastiera ? 8 : 90)) * f); a = w / f; x = (W - w) / 2; y = y0 + 2; }
    // Di lato un monitor larghissimo lascia una striscia vuota sopra: la levetta sta lì. Adattato la riempie, e la levetta scende sotto ai tasti.
    const sopra = largo && m.formato.serve && !m.tastiera && fine - a >= 76; leva.classList.toggle("sopra", sopra); if (sopra) y = Math.max(y, 64);
    Object.assign(schermo.style, { width: w + "px", height: a + "px", left: x + "px", top: y + "px" }); schermo.style.opacity = w < 60 ? 0 : 1; zoom.posa(); freccia.posa(); mac.style.setProperty("--dopo", x + w + 12 + "px"); mac.style.setProperty("--sotto", y + a + 12 + "px"); }
  mostraLeva();
  tappeto.zona = largo || m.tastiera ? [0, 0] : [(m.schermo ? schermo.offsetTop + schermo.offsetHeight : y0) + 12, fine - 14]; tappeto.sveglia();
}
/** Apre o chiude la riga per scrivere. Se è il Mac ad aprirla, Safari non fa salire la tastiera finché non si tocca la riga. */
function scrivi(si) {
  if (si === m.tastiera && si === (document.activeElement === specchio.campo)) return; m.tastiera = si; striscia.hidden = !si; $("#app").classList.toggle("scrive", si);
  if (si) specchio.campo.focus({ preventScroll: true }); else { area.blur(); segreta.blur(); usati(); } disponi();
}
for (const c of [area, segreta]) { c.addEventListener("blur", () => setTimeout(() => { if (m.tastiera && ![area, segreta].includes(document.activeElement) && !document.hidden) scrivi(false); }, 120)); c.addEventListener("focus", () => { if (!m.tastiera) scrivi(true); }); }
/** A riposo, ogni tanto, i bordi fanno vedere a cosa servono. */
let ultimaMossa = Date.now(); tela.addEventListener("pointerdown", () => { ultimaMossa = Date.now(); if (tappeto.prova) tappeto.smetti(); });
setInterval(async () => {
  const libero = () => m.pagina === "mac" && m.stato === "vivo" && !m.tastiera && lezione.hidden && !document.hidden && Date.now() - ultimaMossa > 4000 && tappeto.zona[1] - tappeto.zona[0] > 150 && !$("dialog"); if (!libero() || Date.now() - (m.mostrato ?? 0) < 25000) return; m.mostrato = Date.now();
  for (const l of ["volume", "luce"]) { const v = livello(l); if (v === null || !libero()) continue; const p = (ms) => new Promise((r) => setTimeout(r, ms)); tappeto.prendi(l, v, true); await p(500); for (const x of fermo() ? [] : v > 0.75 ? [Math.max(v - 0.35, 0.1), v] : [Math.min(v + 0.3, 1), Math.max(v - 0.35, 0.1), v]) { if (tappeto.prova !== l) return; tappeto.fili[l].meta = x; await p(1150); } tappeto.smetti(); await p(500); }
}, 1500);

/* ---------- Le app ---------- */

const cercaApp = h("input.cerca", { type: "search", placeholder: L("Cerca un’app"), "aria-label": L("Cerca un’app"), oninput: () => disegnaApp() }), elencoApp = h("div"), app = h("section.pagina.scorre", { id: "apps", hidden: true }, h("h1", {}, L("Apri sul Mac")), cercaApp, elencoApp);
function disegnaApp() {
  if (m.pagina !== "app") return; const q = cercaApp.value.toLowerCase(), una = (a) => {
    const e = h("button", { "aria-label": L("Apri %@", a.nome), onclick: () => { colpetto(); manda({ apri: { _0: a.id } }); vai("mac"); } }, h("span", {}, faccia(a.id)), h("small", {}, a.nome));
    return premuto(e, () => { const su = m.aperte.has(a.id), t = { app: a.id, nome: a.nome, cosa: { apri: { _0: a.id } } }; menu(e, [{ titolo: a.nome }, ...(su && a.id !== NOI ? [{ t: L("Nuova finestra"), i: "piu", fai: () => { suApp("nuova", a.id)(); vai("mac"); } }, { t: L("Nascondi le altre"), i: "finestre", fai: suApp("solo", a.id) }, { t: L("Nascondi"), i: "occhio", fai: suApp("nascondi", a.id) }, { t: L("Chiudi finestra"), i: "ics", fai: suApp("chiudi", a.id) }] : [{ t: L("Apri e resta qui"), i: "allarga", fai: () => manda(t.cosa) }]), "-", messa(t) ? { t: L("Togli dalla plancia"), i: "meno", fai: () => togli(t) } : { t: mazzo.length >= 12 ? L("La plancia è piena") : L("Metti nella plancia"), i: "piu", spento: mazzo.length >= 12, fai: () => metti(t, -1) }, ...(su && ![NOI, FINDER].includes(a.id) ? ["-", { t: L("Esci da %@", a.nome), i: "spegni", rosso: true, fai: suApp("esci", a.id) }] : [])]); });
  };
  const griglia = (l) => h("div.griglia", {}, l.map(una)), su = m.programmi.filter((a) => m.aperte.has(a.id)); elencoApp.replaceChildren(...(!q && su.length ? [h("h2", {}, L("Aperte adesso")), griglia(su), h("h2", {}, L("Tutte"))] : []), m.programmi.length ? griglia(m.programmi.filter((a) => a.nome.toLowerCase().includes(q))) : h("div.giro"));
}

/* ---------- I file ---------- */

let numero = 0, cambiate = new Set(); const file = h("section.pagina.scorre", { id: "file", hidden: true });
const daFoto = h("input", { type: "file", multiple: true, accept: "image/*,video/*", hidden: true, onchange: (e) => spedisci(e.target) }), daFile = h("input", { type: "file", multiple: true, hidden: true, onchange: (e) => spedisci(e.target) });
const apriQui = () => { manda({ cartella: { _0: "" } }); const v = m.strada.at(-1); if (v) manda({ cartella: { _0: v.percorso } }); };
function scatta() { if (m.scattando || m.stato !== "vivo") return; m.scattando = ++numero; manda({ foto: { id: numero } }); disegnaFile(); }
function spedisci(c) { for (const f of c.files) { const id = ++numero; m.invii.push({ id, nome: f.name, dentro: m.versoDove, quota: null }); filo.postMessage({ manda: { id, file: f, dentro: m.versoDove } }); } c.value = ""; disegnaFile(); }
function interrompi() { const n = m.invii.length + Object.keys(m.corso).length + (m.scattando ? 1 : 0); m.invii = []; m.corso = {}; m.scattando = false; if (n) guaio(L("Il collegamento è caduto a metà. Riprova.")); disegnaFile(); }
function arrivato({ id, nome, dati, problema }) {
  const foto = m.scattando === id, k = Object.keys(m.corso).find((x) => m.corso[x].id === id); if (foto) m.scattando = false; if (k) delete m.corso[k]; if (!foto && !k) return;
  if (!dati) guaio(problema ?? L("“%@” non è arrivato intero. Riprova.", nome)); else { const x = { nome, url: URL.createObjectURL(dati), blob: dati, percorso: k }; if (foto) { m.foto.unshift(x); cartolina(x); } else m.presi.unshift(x); colpetto(20); } disegnaFile();
}
function tocca(v) { const g = m.presi.find((x) => x.percorso === v.percorso); if (g) return consegnaAlTelefono(g); if (m.corso[v.percorso]) { manda({ lascia: { _0: m.corso[v.percorso].id } }); delete m.corso[v.percorso]; } else { m.corso[v.percorso] = { id: ++numero, quota: 0 }; manda({ prendi: { _0: v.percorso, id: numero } }); } disegnaFile(); }
/** Sull'iPhone si apre il foglio per salvare o condividere; dove non c'è, si scarica e basta. */
async function consegnaAlTelefono(x) { const f = new File([x.blob], x.nome, { type: x.blob.type }); if ((iphone || android) && navigator.canShare?.({ files: [f] })) { try { await navigator.share({ files: [f] }); } catch {} } else { const a = h("a", { href: x.url, download: x.nome }); a.click(); } }
function vediFoto(x) {
  const i = h("img", { src: x.url, alt: x.nome }), box = h("div.lente", {}, h("div", {}, i)), d = h("dialog.foto", { "aria-label": x.nome }, box, h("div.cima", {}, h("button.tondo.vetro", { "aria-label": L("Chiudi"), onclick: () => { d.close(); d.remove(); } }, ic("ics")), h("i"), h("button.tondo.vetro", { "aria-label": L("Salva o condividi"), onclick: () => consegnaAlTelefono(x) }, ic("condividi"))));
  document.body.append(d); d.showModal(); const z = new Zoom(box, box.firstChild, { tocco: (a, b, n) => { if (n === 2) { if (z.k > 1.01) z.daCapo(); else { z.k = 2.5; z.x = -a * box.clientWidth * 1.5; z.y = -b * box.clientHeight * 1.5; z.posa(); } } } });
}
function cartolina(x) { const b = h("button.cartolina", { "aria-label": L("Foto dello schermo appena scattata"), onclick: () => { b.remove(); vediFoto(x); } }, h("img", { src: x.url, alt: "" }), h("i", {}, ic("zampa"))); $$(".cartolina").forEach((e) => e.remove()); $("#app").append(b); setTimeout(() => { b.classList.add("via"); setTimeout(() => b.remove(), 400); }, 6000); }
const anello = (q) => h("span.anello", { stile: { "--q": Math.max(q ?? 0, 0.03) } }), anelli = () => { for (const e of $$("[data-corso]", file)) { const i = e.dataset.corso, q = m.invii.find((x) => String(x.id) === i)?.quota ?? Object.values(m.corso).find((x) => String(x.id) === i)?.quota ?? 0; $(".anello", e)?.style.setProperty("--q", Math.max(q, 0.03)); } };
const riga = (i, nome, sotto1, fine, fai, p = {}) => h("button.riga", { onclick: fai, ...p }, ic(i), h("span", {}, h("b", {}, nome), sotto1 && h("small", {}, sotto1)), fine);
const inviiQui = (dentro1) => m.invii.filter((x) => dentro1 === undefined || x.dentro === dentro1).map((x) => riga(diFile(x.nome), x.nome, x.quota === null ? L("In fila") : L("Va sul Mac"), anello(x.quota), () => { manda({ lascia: { _0: x.id } }); m.invii = m.invii.filter((y) => y !== x); disegnaFile(); }, { "data-corso": x.id }));
const unaVolta = () => h("div.vetro.unavolta", {}, h("h2", {}, ic("lucchetto"), L("Serve un tuo sì, una volta sola")), h("p", {}, L("Sul Mac, in “Accesso completo al disco”, accendi Zampino e fallo riaprire. Da lì in poi apri tutto senza che il Mac chieda niente.")), h("button.pieno", { onclick: (e) => { manda({ mostraPermesso: {} }); e.currentTarget.textContent = L("Aperta sul Mac"); } }, L("Apri quella pagina sul Mac")));
const pesoData = (f) => [f.byte > 0 && Dire.peso(f.byte), f.data && Dire.giorno(new Date((f.data + 978307200) * 1000))].filter(Boolean).join(" · "), titoloDi = (v) => v.nome.trim() ? v.nome : L("Senza nome"), padre = (p) => p.slice(0, p.lastIndexOf("/"));
const entraIn = (v) => { m.strada.push(v); m.scelte = null; m.cercaFile = ""; manda({ cartella: { _0: v.percorso } }); disegnaFile(); file.scrollTop = 0; };
function disegnaFile() {
  if (m.pagina !== "file") return; const v = m.strada.at(-1), radice = m.cartelle[""], bloccata = radice?.bloccata;
  if (!v) {
    const down = radice?.voci.find((x) => x.percorso.endsWith("/Downloads"))?.percorso, piu = h("button.tondo.vetro", { "aria-label": L("Manda al Mac"), disabled: !down || bloccata, onclick: () => { m.versoDove = down; menu(piu, [{ titolo: L("Manda in Download") }, { t: L("Foto e video"), i: "immagine", fai: () => daFoto.click() }, { t: L("File"), i: "foglio", fai: () => daFile.click() }]); } }, ic("piu"));
    file.replaceChildren(h("div.sopratesta", {}, h("i"), piu), h("h1", {}, L("File")), h("h2", {}, L("Foto dello schermo")), h("div.scatti", {}, h("button.vetro", { onclick: scatta }, m.scattando ? h("div.giro") : ic("scatto"), h("b", {}, L("Scatta"))), m.foto.map((x) => h("button", { "aria-label": x.nome, onclick: () => vediFoto(x) }, h("img", { src: x.url, alt: "" })))),
      h("h2", {}, L("Dentro il Mac")), bloccata ? unaVolta() : "", radice ? h("div.posti", {}, radice.voci.map((x) => h("button.vetro", { onclick: () => entraIn(x) }, ic(disegno(x.simbolo)), h("b", {}, x.nome)))) : h("div.giro"), ...(m.invii.length ? [h("h2", {}, L("In viaggio verso il Mac")), h("div.elenco", {}, inviiQui())] : []),
      ...(m.presi.length ? [h("h2", {}, L("Presi dal Mac")), h("p.piccolo", {}, L("Restano qui finché tieni aperta la pagina: tocca per salvarli.")), h("div.elenco", {}, m.presi.map((x) => riga(diFile(x.nome), x.nome, Dire.peso(x.blob.size), ic("condividi"), () => consegnaAlTelefono(x))))] : [])); return;
  }
  const c = m.cartelle[v.percorso], q = (m.cercaFile ?? "").toLowerCase(), l = (c?.voci ?? []).filter((f) => f.nome.toLowerCase().includes(q)), s = m.scelte;
  const piu = s ? h("button.vetro.pastiglia", { onclick: () => { m.scelte = null; disegnaFile(); } }, L("Fine")) : h("button.tondo.vetro", { "aria-label": L("Aggiungi"), disabled: !c || c.bloccata || !!c.problema, onclick: () => { m.versoDove = v.percorso; menu(piu, [{ titolo: L("Manda qui dal telefono") }, { t: L("Foto e video"), i: "immagine", fai: () => daFoto.click() }, { t: L("File"), i: "foglio", fai: () => daFile.click() }, "-", { t: L("Nuova cartella"), i: "file", fai: () => nuovaCartella(v.percorso) }, c?.voci.length && { t: L("Seleziona"), i: "spunta", fai: () => { m.scelte = new Set(); disegnaFile(); } }]); } }, ic("piu"));
  const una = (f) => {
    if (s) return riga(f.cartella ? "file" : diFile(f.nome), titoloDi(f), !f.cartella && pesoData(f), h("span.cerchio", { "data-su": String(s.has(f.percorso)) }, s.has(f.percorso) && ic("spunta")), () => { s.has(f.percorso) ? s.delete(f.percorso) : s.add(f.percorso); disegnaFile(); });
    const k = m.corso[f.percorso], g = m.presi.some((x) => x.percorso === f.percorso), e = f.cartella ? riga("file", titoloDi(f), null, ic("destra", "poco"), () => entraIn(f)) : riga(diFile(f.nome), f.nome, pesoData(f), k ? anello(k.quota) : g ? h("em", {}, L("Salva")) : ic("scarica", "chiaro"), () => tocca(f), k ? { "data-corso": k.id } : {});
    return premuto(e, () => menu(e, [{ titolo: titoloDi(f) }, !f.cartella && { t: g ? L("Salva") : L("Prendi dal Mac"), i: "scarica", fai: () => tocca(f) }, { t: L("Sposta…"), i: "file", fai: () => scegliPosto([f]) }]));
  };
  const cerca = $("input.cerca", file)?.dataset.di === v.percorso ? $("input.cerca", file) : h("input.cerca", { type: "search", "data-di": v.percorso, placeholder: L("Cerca in %@", titoloDi(v)), "aria-label": L("Cerca in %@", titoloDi(v)), oninput: (e) => { m.cercaFile = e.target.value; disegnaFile(); } }), attivo = document.activeElement === cerca;
  const corpo = [...inviiQui(v.percorso), ...l.map(una)], vuota = c?.bloccata ? unaVolta() : c?.problema ? h("div.vuota", {}, ic("lucchetto"), h("b", {}, L("Porta chiusa")), h("p", {}, c.problema)) : !c ? h("div.giro") : !corpo.length ? h("div.vuota", {}, ic(q ? "lente" : "file"), h("b", {}, q ? L("Nessun file con questo nome") : L("Qui non c’è niente"))) : "";
  file.replaceChildren(h("div.sopratesta", {}, h("button.tondo.vetro", { "aria-label": L("Indietro"), onclick: () => { m.strada.pop(); m.scelte = null; m.cercaFile = ""; apriQui(); disegnaFile(); } }, ic("sinistra")), h("b", {}, titoloDi(v)), piu), cerca, h("div.elenco", {}, corpo), vuota, s?.size ? h("button.pieno.sposta", { onclick: () => scegliPosto(c.voci.filter((f) => s.has(f.percorso))) }, s.size === 1 ? L("Sposta una cosa…") : L("Sposta %@ cose…", s.size)) : ""); if (attivo) cerca.focus();
}
async function nuovaCartella(p) { const n = await chiedi({ titolo: L("Nuova cartella"), si: L("Crea"), scrivi: L("Nome") }); if (n) { cambiate = new Set([p]); manda({ creaCartella: { _0: n, dentro: p } }); } }
/** "Dove le metto?": si gira tra le cartelle del Mac e si posa qui. */
function scegliPosto(voci) {
  const strada = [], t = h("div", {}, h("h1.meno"), h("p")), l = h("div.elenco"), qui1 = h("button.pieno"), torna = h("button.vetro.pastiglia", { onclick: () => { strada.pop(); vedi1(); } }, ic("sinistra"), L("Indietro")), nuova = h("button.vetro.pastiglia", { onclick: () => nuovaCartella(strada.at(-1).percorso) }, ic("piu"), L("Nuova cartella"));
  const vedi1 = () => {
    const v = strada.at(-1), c = m.cartelle[v?.percorso ?? ""], posti = (c?.voci ?? []).filter((f) => (!v || f.cartella) && !voci.some((x) => x.percorso === f.percorso)), gia = v && voci.every((x) => padre(x.percorso) === v.percorso); $("h1", t).textContent = voci.length === 1 ? L("Sposta “%@”", titoloDi(voci[0])) : L("Sposta %@ cose", voci.length); $("p", t).textContent = v ? titoloDi(v) : L("Scegli dove"); torna.hidden = nuova.hidden = qui1.hidden = !v; qui1.textContent = gia ? L("È già qui") : L("Sposta qui"); qui1.disabled = gia || !c || !!c?.problema;
    l.replaceChildren(...(c ? posti.length ? posti.map((f) => riga(v ? "file" : disegno(f.simbolo), titoloDi(f), null, ic("destra", "poco"), () => { strada.push(f); manda({ cartella: { _0: f.percorso } }); vedi1(); })) : [h("p.piccolo", {}, c.problema ?? L("Nessun’altra cartella qui dentro"))] : [h("div.giro")]));
  };
  qui1.addEventListener("click", () => { const p = strada.at(-1).percorso; cambiate = new Set([p, ...voci.map((x) => padre(x.percorso))]); manda({ sposta: { _0: voci.map((x) => x.percorso), dentro: p } }); m.scelte = null; d.chiudi(); disegnaFile(); });
  m.suCartella = vedi1; vedi1(); const d = foglio(L("Sposta…"), t, h("div.due", {}, torna, nuova), l, qui1); d.addEventListener("close", () => { m.suCartella = null; });
}

/* ---------- Quando il Mac non c'è ---------- */

const attesa = h("section", { id: "attesa", hidden: true }), zampona = () => { const c = h("canvas", { "aria-hidden": "true" }); requestAnimationFrame(() => { const [x, w, a] = prepara(c); x.fillStyle = "#FFF6EC"; x.beginPath(); x.roundRect(w / 2 - 90, 0, 180, a + 90, 90); x.fill(); zampa(x, w / 2, 112, 150, 0, "#2B1713"); }); return h("div.zampona", {}, c); };
const passi = (l) => h("ol", {}, l.map((t) => h("li", {}, t)));
/** Le istruzioni per chi arriva qui senza aver inquadrato niente. */
const COLLEGARE = () => [L("Sul Mac clicca la zampa in alto e scegli “Collega un iPhone”."), L("Se c’è la scelta “Senza app, dal browser”, clicca quella."), L("Inquadralo con la Fotocamera del telefono e tocca il link.")];
function comeSiCollega() { foglio(L("Collega un altro Mac"), h("div", {}, h("h1.meno", {}, L("Collega un altro Mac"))), passi(COLLEGARE())); }
function vedi() {
  const vivo = m.stato === "vivo", s = m.spento; attesa.hidden = vivo; for (const e of ["nav", ".riprendo"]) $(e).hidden = !vivo; $(".riprendo").hidden = !(m.riprendo && m.pagina !== "plancia"); $("#mani").hidden = !vivo || m.mani;
  for (const p of [plancia, mac, app, file]) p.hidden = !vivo || p !== PAGINE[m.pagina]; if (vivo) { disegnaStato(); respira(); return; }
  const nome = m.mac?.nome ?? "Mac", altri = m.mac && h("button.testo", { onclick: (e) => menu(e.currentTarget, sceltaMac()) }, L("Cambia Mac"));
  const [t, p, ...resto] = {
    inizio: ["", ""], entro: [L("Un attimo…"), L("Faccio conoscenza con il tuo Mac."), h("div.giro")], cerco: [L("Cerco\n%@", nome), "", h("div.giro")],
    nuovo: [L("Metti lo zampino\nsul tuo Mac"), "", passi([L("Sul Mac installa Zampino da getzampino.com."), L("Aprilo: compare un codice."), L("Inquadralo con la Fotocamera del telefono e tocca il link.")])],
    scaduto: [L("Il codice\nnon vale più"), L("Ogni codice vale una volta sola, finché lo vedi sul Mac. Fallo ricomparire e inquadralo di nuovo."), passi(COLLEGARE()), m.macs.length ? h("button.nero", { onclick: () => scegli(nota.leggi("mac")) }, L("Torna al tuo Mac")) : ""],
    assente: s ? [L("Il Mac\nè spento"), (s.daSolo ? L("Si è spento da solo alle %@: era chiuso e senza corrente.", Dire.ora(s.quando)) : L("L’hai spento tu alle %@.", Dire.ora(s.quando))) + L(" Riaccendilo dal Mac e mi ricollego da solo."), altri]
      : [navigator.onLine === false ? L("Sei senza\ninternet") : L("Il Mac non\nrisponde"), m.pieno ? L("Per oggi hai fatto passare tantissima roba da fuori casa. Sul Wi-Fi di casa funziona sempre.") : L("È spento, dorme o non ha internet. Appena torna mi ricollego da solo."), h("div.fila", {}, h("button.nero", { onclick: () => { m.stato = "cerco"; m.pieno = false; aspetta(); filo.postMessage({ sveglia: true }); vedi(); } }, L("Riprova")), altri)],
  }[m.stato]; attesa.replaceChildren(h("div.parole", {}, h("h1", {}, t), p && h("p", {}, p), ...resto.filter(Boolean)), zampona()); attesa.classList.toggle("dorme", m.stato === "assente");
}
/** Sull'iPhone l'icona è un'altra casa, con i suoi cassetti: per un'ora l'indirizzo porta con sé come farsi ridare la chiave. */
let installa = null; addEventListener("beforeinstallprompt", (e) => { e.preventDefault(); installa = e; });
function schermataHome() {
  if ($("dialog:not(.menu)")) return; if (iphone) filo.postMessage({ chiedi: "trasloco" });
  const passo = (i, t) => h("li", {}, h("span.vetro", {}, ic(i)), h("p", {}, t)), corpo = iphone ? h("ol.passi", {}, passo("condividi", L("Tocca Condividi. Se non lo vedi, è nel menu accanto all’indirizzo.")), passo("casa", L("Scegli “Aggiungi alla schermata Home”. A volte è dentro “Visualizza altro”.")), passo("zampa", L("Da adesso aprila da lì."))) : installa ? h("button.pieno", { onclick: () => { installa.prompt(); installa = null; d.chiudi(); } }, L("Aggiungi")) : h("ol.passi", {}, passo("punti", L("Apri il menu del browser.")), passo("casa", L("Scegli “Aggiungi alla schermata Home”.")));
  const d = foglio(L("Schermata Home"), h("div", {}, h("h1.meno", {}, L("Tienila a portata")), h("p", {}, L("Si apre a tutto schermo, come un’app."))), corpo, iphone && h("p.piccolo", {}, L("Se la lasci in Safari e non la apri per una settimana, l’iPhone si dimentica del Mac.")), h("button.vetro.largo", { onclick: () => d.chiudi() }, L("Più tardi")));
  d.addEventListener("close", () => { if (location.hash.startsWith("#t.")) history.replaceState(null, "", location.pathname + location.search); });
}

const PERCHE = { "assente": "Questo browser sa passare solo da internet: aggiornalo.", "non offerta": "Il Mac non è su una rete di casa.", "tempo scaduto": "Il Mac in casa non risponde: guarda che il Wi-Fi del telefono sia acceso." };
const alSecondo = (t) => Math.round(1000 * t.length / t.reduce((a, b) => a + b, 0));
/** Da che strada si passa e quanto ci si mette: quando va a scatti si capisce dove guardare. */
function comeVa() {
  const righe = h("div.elenco"), sotto = h("div"), d = foglio(L("Collegamento"), h("div", {}, h("h1.meno", {}, L("Collegamento"))), righe, sotto); let giri = 0, tempi = [], prima = 0;
  const conta = (t) => { if (!d.isConnected) return; if (prima) tempi.push(t - prima); prima = t; if (tempi.length > 90) tempi.shift(); requestAnimationFrame(conta); }; requestAnimationFrame(conta);
  const uno = (i, t, v) => h("div.riga", {}, ic(i), h("span", {}, h("b", {}, t)), h("em", {}, v)), disegna = () => {
    const passo = [...tempi].sort((a, b) => a - b)[tempi.length >> 1];
    righe.replaceChildren(uno("portatile", L("Strada"), m.stato !== "vivo" ? L("Nessuna") : m.lontano ? L("Da internet") : L("Diretta, in casa")), uno("battito", L("Andata e ritorno"), m.viaggio === null ? "…" : Math.max(1, Math.round(m.viaggio)) + " ms"),
      uno("schermo", L("Immagini al secondo"), m.schermo && m.conti?.al ? String(Math.round(m.conti.al)) : L("Schermo spento")), uno("scintille", L("Fluidità del telefono"), passo ? Math.round(1000 / passo) + L(" al secondo") : "…"), uno("dito", L("Mentre muovi il dito"), tappeto.ritmo.ora.length > 60 ? L("%@, all’inizio %@", alSecondo(tappeto.ritmo.ora), alSecondo(tappeto.ritmo.prima)) : "…"));
    sotto.replaceChildren(...(m.stato === "vivo" && m.lontano ? [h("p.piccolo", {}, L("In casa vado più veloce. Se telefono e Mac sono sullo stesso Wi-Fi, riprova.")), m.motivo && h("p.piccolo.perche", {}, L(PERCHE[m.motivo] ?? m.motivo)), h("button.vetro.largo", { onclick: () => { m.motivo = L("Provo…"); filo.postMessage({ chiedi: "diretta" }); disegna(); } }, L("Riprova la strada di casa"))].filter(Boolean) : []));
  };
  disegna(); const o = setInterval(() => { if (!d.isConnected) return clearInterval(o); disegna(); }, 1000);
}

/* ---------- Le pagine ---------- */

const PAGINE = { plancia, mac, app, file }, NOMI = { plancia: ["Plancia", "quadrante"], mac: ["Mac", "zampa"], app: ["App", "app"], file: ["File", "file"] };
const barra = h("nav.vetro", { "aria-label": L("Pagine") }, h("i"), Object.entries(NOMI).map(([k, [n, i]]) => h("button", { "data-p": k, onclick: () => { if (m.pagina === k && k === "file" && m.strada.length) { m.strada = []; disegnaFile(); } else vai(k); } }, ic(i), h("span", {}, L(n)))));
function vai(p) {
  if (p !== m.pagina) { mollaTutto(); if (p !== "mac" && m.tastiera) scrivi(false); m.pagina = p; } raccogli(); $("#app").classList.toggle("raccolta", p === "mac"); nota.scrivi("pagina", p); const n = Object.keys(PAGINE).indexOf(p); barra.style.setProperty("--n", n); for (const b of $$("button", barra)) b.setAttribute("aria-current", b.dataset.p === p ? "page" : "false");
  vedi(); guarda(); ascolta(); if (p === "plancia") { chiediMenu(); livelli(); } if (p === "app") disegnaApp(); if (p === "file") { disegnaFile(); if (m.stato === "vivo") apriQui(); } if (p === "mac") { disponi(); mostraSchermo(); }
}
function tutto() { disegnaStato(); disegnaDavanti(); disegnaAzioni(); disegnaApp(); disegnaFile(); lum.hidden = m.luce === null; livelli(); disponi(); mostraSchermo(); }
$("#app").append(plancia, mac, app, file, barra, h("div.riprendo.vetro", { hidden: true, role: "status" }, h("div.giro"), L("Cambio strada…")), h("div.vetro", { id: "mani", hidden: true }, ic("dito"), h("p", {}, L("Sul Mac apri Zampino e attiva “Muovere mouse e tasti”."))), avviso, noticina, attesa, daFoto, daFile);

/* La tastiera del telefono copre la pagina senza dirlo: ci si stringe nello spazio che resta. */
const vv = visualViewport, adatta = () => { const a = $("#app"), copre = vv && innerHeight - vv.height > 120 && vv.scale < 1.02; a.style.height = copre ? vv.height + "px" : ""; a.style.bottom = copre ? "auto" : ""; a.style.transform = copre && vv.offsetTop ? `translateY(${vv.offsetTop}px)` : ""; a.classList.toggle("stretta", !!copre); copre ? a.style.setProperty("--vista", vv.height + "px") : a.style.removeProperty("--vista"); if (!copre && scrollY) scrollTo(0, 0); disponi(); livelli(); };
let altezza = 0; setInterval(() => { if (vv && m.tastiera && !document.hidden && vv.height !== altezza) { altezza = vv.height; adatta(); } }, 200); // a volte la tastiera sale senza avvisare
vv?.addEventListener("resize", adatta); vv?.addEventListener("scroll", adatta); addEventListener("resize", () => { adatta(); respira(); assesta(); });
// Girando il telefono Safari avvisa quando ha già l'altezza nuova ma ancora la larghezza vecchia: si rifà ogni volta che la pagina cambia davvero misura.
let largo0 = 0; new ResizeObserver(() => { const w = mac.clientWidth; if (!w) return; if (w !== largo0) { largo0 = w; if (m.tastiera) specchio.misura(); } disponi(); }).observe(mac);
let girato = []; const assesta = () => { girato.forEach(clearTimeout); girato = [120, 400, 900].map((t) => setTimeout(adatta, t)); };
addEventListener("orientationchange", assesta); matchMedia("(orientation: landscape)").addEventListener("change", assesta);
document.addEventListener("visibilitychange", () => { if (document.hidden) { mollaTutto(); if (m.formato.acceso) { m.formato.acceso = false; manda({ formato: { _0: false } }); mostraLeva(); } const lavora = () => m.invii.length || m.scattando || Object.keys(m.corso).length; const via = () => { if (!document.hidden) return; if (lavora()) setTimeout(via, 500); else { filo.postMessage({ sveglia: false }); } }; via(); } else if (m.mac && !m.entro) { if (m.stato !== "vivo") { m.stato = "cerco"; aspetta(); } else aspetta(); filo.postMessage({ sveglia: true }); respira(); vedi(); } });
document.addEventListener("touchstart", () => {}, { passive: true }); document.addEventListener("gesturestart", (e) => e.preventDefault());

async function comincia() {
  $("#app").classList.toggle("barrata", iphone && !daCasa); document.documentElement.classList.toggle("casa", iphone && daCasa);
  if (qui) window.zampino = { m, manda, vai, tappeto, freccia, specchio, zoom, filo };
  disegnaStato(); colora(); vai(nota.leggi("pagina", "plancia"));
  if (qui && new URLSearchParams(location.search).has("finto")) { (await import("./finto.js")).recita(m, { tutto, vedi, vai, colora, notizie, manda, comeSta, spegnimento, tutteLeAzioni, schermataHome, scrivi, disponi, mostraSchermo, telo, dentro }); return; }
  m.macs = (await nel("mac", "readonly", (s) => s.getAll())) ?? []; const f = location.hash.slice(1), t = /^t\.([0-9a-f]{40})\.([\w-]{43})$/.exec(f);
  if (/^[\w-]{43}$/.test(f)) { history.replaceState(null, "", location.pathname + location.search); entra(f); } else if (m.macs.length) scegli(nota.leggi("mac")); else if (t) entra(t[2], t[1]); else { m.stato = "nuovo"; vedi(); }
  if (!iphone) document.head.append(h("link", { rel: "manifest", href: "app.webmanifest" }));
  if (!qui && navigator.serviceWorker) navigator.serviceWorker.register("sw.js").catch(() => {});
}
addEventListener("hashchange", () => { if (/^#[\w-]{43}$/.test(location.hash)) location.reload(); });
comincia();
