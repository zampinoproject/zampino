// Zampino dal browser: il filo con il Mac. Gira lontano dalla pagina, così le dita non aspettano mai la rete né il video.
//
// Per trovarsi si passa dal ponte, cifrati da un capo all'altro con un segreto nuovo ogni volta. Se il telefono è sulla rete di casa,
// un attimo dopo si va diretti al Mac e internet non serve più. L'altra metà di questo file è Mac/Sportello.swift.

const CHIEDE = 7, DICE = 8, CI_SEI = 9, PROVA = 10, DENTRO = 11;
const testo = new TextEncoder(), leggi = new TextDecoder(), cripta = crypto.subtle;
const unisci = (...p) => { const r = new Uint8Array(p.reduce((n, a) => n + a.length, 0)); let i = 0; for (const a of p) { r.set(a, i); i += a.length; } return r; };
const u32 = (n) => new Uint8Array([n >>> 24, n >>> 16, n >>> 8, n]);
const lungo = (b, i = 0) => (b[i] << 24 | b[i + 1] << 16 | b[i + 2] << 8 | b[i + 3]) >>> 0;
const busta = (tipo, corpo) => { const b = new Uint8Array(corpo.length + 5); b.set(u32(corpo.length)); b[4] = tipo; b.set(corpo, 5); return b; };
const da64 = (t) => Uint8Array.from(atob(t.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));
const dormi = (ms) => new Promise((r) => setTimeout(r, ms));

/** Rimette insieme quello che arriva a pezzi, copiando il meno possibile. */
class Raccolta {
  pezzi = []; quanti = 0;
  dai(b) { if (b.length) { this.pezzi.push(b); this.quanti += b.length; } }
  /** Guarda i primi `n` byte senza prenderli. */
  guarda(n) { if (this.quanti < n) return null; if (this.pezzi[0].length < n) this.#salda(n); return this.pezzi[0]; }
  prendi(n) {
    if (this.quanti < n) return null; if (!n) return new Uint8Array(0);
    if (this.pezzi[0].length < n) this.#salda(n);
    const p = this.pezzi[0], r = p.subarray(0, n); this.quanti -= n;
    if (p.length === n) this.pezzi.shift(); else this.pezzi[0] = p.subarray(n);
    return r;
  }
  #salda(n) { let k = 0, q = 0; while (q < n) q += this.pezzi[k++].length; this.pezzi.splice(0, k, unisci(...this.pezzi.slice(0, k))); }
  /** Una busta intera, se c'è: [tipo, corpo]. */
  busta() { const t = this.guarda(5); if (!t) return null; const n = lungo(t), k = t[4]; if (n > 8e6) throw Error("busta troppo grande"); if (this.quanti < 5 + n) return null; this.prendi(5); return [k, this.prendi(n)]; }
}

/* ---------- Le due strade. Tutte e due: `manda(busta)`, `libera()` quando c'è posto, `chiudi()`; e chiamano `su(tipo, corpo)` e `giu()` ---------- */

class DalPonte {
  lontana = true; #ws; #n = null; #dentro = new Raccolta(); #chiari = new Raccolta(); #presi = 0; #volo = 0; #fila = []; #ferme = [];
  #apre; #chiude; #letti = 0; #scritti = 0; #inArrivo = Promise.resolve(); #inUscita = Promise.resolve(); #finita = false; #mia; #saluto = null;
  constructor(dove, chi, su, giu, pronta, avviso) {
    Object.assign(this, { chi, su, giu, pronta, avviso });
    const w = this.#ws = new WebSocket(`${dove}/v1/${chi.stanza}/iphone`); w.binaryType = "arraybuffer";
    w.onmessage = (e) => { if (this.#finita) return; try { typeof e.data === "string" ? this.#ordine(e.data) : this.#arriva(new Uint8Array(e.data)); } catch { this.chiudi(); } };
    w.onclose = w.onerror = () => this.chiudi();
    this.scade = setTimeout(() => { if (w.readyState !== 1) this.chiudi(); }, 9000);
  }
  chiudi() { if (this.#finita) return; this.#finita = true; clearTimeout(this.scade); try { this.#ws.close(); } catch {} this.#ferme.forEach((f) => f()); this.giu(this); }
  #ordine(t) {
    const [cosa, n] = t.split(" ");
    if (cosa === "su") { if (this.#n !== null) return this.chiudi(); this.#n = +n; this.avviso("su"); this.#saluta(); }
    else if (cosa === "solo") { if (this.#n !== null) this.chiudi(); else this.avviso("solo"); }
    else if (cosa === "pieno") { this.avviso("pieno"); this.chiudi(); }
  }
  #pacco(tipo, d = new Uint8Array(0)) { const b = new Uint8Array(d.length + 2); b[0] = this.#n; b[1] = tipo; b.set(d, 2); if (this.#ws.readyState === 1) this.#ws.send(b); }
  #arriva(b) {
    if (b[0] !== this.#n) return;
    const r = b.subarray(2);
    if (b[1] === 0) { this.#presi += r.length; if (this.#presi >= 1 << 18) { this.#pacco(1, u32(this.#presi)); this.#presi = 0; } this.#dentro.dai(r); this.#saluto ? this.#risposta() : this.#sbusta(); }
    else if (b[1] === 1) { this.#volo = Math.max(0, this.#volo - lungo(r)); this.#spingi(); }
    else if (b[1] === 2) this.#pacco(3);
    else if (b[1] === 4) this.chiudi();
  }
  // Quanto si manda prima che dall'altra parte dicano "preso": un file grosso non si accumula sul ponte.
  #spingi() {
    while (this.#fila.length && this.#volo < 1 << 20) { const d = this.#fila.shift(); this.#volo += d.length; this.#pacco(0, d); }
    if (!this.#fila.length) this.#ferme.splice(0).forEach((f) => f());
  }
  #butta(d) { for (let i = 0; i < d.length; i += 65000) this.#fila.push(d.subarray(i, i + 65000)); this.#spingi(); }
  libera() { return this.#fila.length || this.#volo > 1 << 19 ? new Promise((r) => this.#ferme.push(r)) : Promise.resolve(); }

  async #saluta() {
    this.#saluto = true; clearTimeout(this.scade); this.scade = setTimeout(() => this.chiudi(), 7000); // il Mac c'è ma non risponde: si riprova da capo
    const { mac, sigla } = this.chi;
    this.#mia = await cripta.generateKey({ name: "ECDH", namedCurve: "P-256" }, false, ["deriveBits"]);
    const mia = this.miaPub = new Uint8Array(await cripta.exportKey("raw", this.#mia.publicKey));
    this.#butta(unisci(testo.encode("ZW1"), sigla, mia, await timbro(mac, "zampino web telefono", sigla, mia)));
  }
  async #risposta() {
    const d = this.#dentro.prendi(97); if (!d) return;
    this.#saluto = null; const { mac } = this.chi, sua = d.slice(0, 65), prova = d.slice(65), tutto = unisci(this.miaPub, sua), nome = testo.encode("zampino web mac");
    // Quello che arriva nel frattempo aspetta il suo turno in fila.
    this.#inArrivo = (async () => {
      if (!(await cripta.verify("HMAC", mac, prova, unisci(nome, tutto)))) throw Error("non è il mio Mac");
      const z = await cripta.deriveBits({ name: "ECDH", public: await cripta.importKey("raw", sua, { name: "ECDH", namedCurve: "P-256" }, false, []) }, this.#mia.privateKey, 256);
      const salt = await timbro(mac, "zampino web sale", tutto), base = await cripta.importKey("raw", z, "HKDF", false, ["deriveKey"]);
      const una = (info, uso) => cripta.deriveKey({ name: "HKDF", hash: "SHA-256", salt, info: testo.encode(info) }, base, { name: "AES-GCM", length: 256 }, false, [uso]);
      [this.#chiude, this.#apre] = await Promise.all([una("telefono", "encrypt"), una("mac", "decrypt")]);
      clearTimeout(this.scade); this.manda(busta(CI_SEI, new Uint8Array(0))); this.pronta(this); this.#sbusta();
    })();
    this.#inArrivo.catch(() => this.chiudi());
  }
  static #conto(n) { const b = new Uint8Array(12); new DataView(b.buffer).setBigUint64(4, BigInt(n)); return b; }
  #sbusta() {
    if (!this.#apre) return;
    for (;;) {
      const t = this.#dentro.guarda(4); if (!t) return; const n = lungo(t); if (n < 16 || n > 1 << 20) return this.chiudi();
      if (this.#dentro.quanti < 4 + n) return; this.#dentro.prendi(4);
      // Si aprono anche insieme, ma si leggono in ordine.
      const c = cripta.decrypt({ name: "AES-GCM", iv: DalPonte.#conto(this.#letti++) }, this.#apre, this.#dentro.prendi(n).slice()); c.catch(() => {});
      this.#inArrivo = this.#inArrivo.then(() => c).then((p) => { this.#chiari.dai(new Uint8Array(p)); for (let b; !this.#finita && (b = this.#chiari.busta());) this.su(b[0], b[1], this); });
      this.#inArrivo.catch(() => this.chiudi());
    }
  }
  manda(b) {
    if (this.#finita) return;
    for (let i = 0; i < b.length; i += 60000) {
      const c = cripta.encrypt({ name: "AES-GCM", iv: DalPonte.#conto(this.#scritti++) }, this.#chiude, b.subarray(i, i + 60000));
      this.#inUscita = this.#inUscita.then(() => c).then((x) => this.#butta(unisci(u32(x.byteLength), new Uint8Array(x))));
    }
    this.#inUscita.catch(() => this.chiudi());
  }
}

class Diretta {
  lontana = false; #wt; #w; #finita = false; #aperta = false;
  /** Prova tutti gli indirizzi di casa insieme: vince il primo che risponde ed è davvero lui. */
  static async cerca(d, chi, su, giu) {
    if (typeof WebTransport === "undefined") throw Error("assente"); if (!d?.dove?.length) throw Error("non offerta");
    const gara = d.dove.map((ip) => new Diretta(ip, d, chi, su, giu)); let vince = null;
    try { return vince = await Promise.any(gara.map((g) => g.pronta)); } finally { gara.forEach((g) => { if (g !== vince) g.chiudi(); }); }
  }
  constructor(ip, d, chi, su, giu) { Object.assign(this, { su, giu }); this.pronta = Promise.race([this.#apri(ip, d, chi), dormi(4000).then(() => { if (!this.#aperta) throw Error("tempo scaduto"); })]).then(() => this); this.pronta.catch(() => this.chiudi()); }
  async #apri(ip, d, chi) {
    const sigla = da64(d.impronta), wt = this.#wt = new WebTransport(`https://${ip}:${d.porta}/`, { serverCertificateHashes: [{ algorithm: "sha-256", value: sigla }], congestionControl: "low-latency" });
    wt.closed.then(() => this.chiudi(), () => this.chiudi());
    await wt.ready;
    const f = await wt.createBidirectionalStream(), r = f.readable.getReader(), dentro = new Raccolta(); this.#w = f.writable.getWriter();
    const una = async () => { for (;;) { const b = dentro.busta(); if (b) return b; const { value, done } = await r.read(); if (done) throw Error("chiusa"); dentro.dai(value); } };
    // "Sono io" → un numero a caso → la prova di avere la chiave, che vale solo con questo certificato.
    this.#w.write(busta(PROVA, chi.sigla)); const [t, sfida] = await una(); if (t !== PROVA) throw Error("?");
    this.#w.write(busta(PROVA, await timbro(chi.mac, "zampino diretta", sfida, sigla))); if ((await una())[0] !== DENTRO) throw Error("?");
    this.#aperta = true;
    (async () => { for (;;) { const b = await una(); if (this.#finita) return; this.su(b[0], b[1], this); } })().catch(() => this.chiudi());
    this.#video(wt).catch(() => this.chiudi());
  }
  async #video(wt) {
    const { value: f } = await wt.incomingUnidirectionalStreams.getReader().read(), r = f.getReader(), dentro = new Raccolta();
    for (;;) { const { value, done } = await r.read(); if (done) return; dentro.dai(value); for (let b; !this.#finita && (b = dentro.busta());) this.su(b[0], b[1], this); }
  }
  manda(b) { if (!this.#finita) this.#w.write(b).catch(() => this.chiudi()); }
  libera() { return this.#w.ready.catch(() => {}); }
  chiudi() { if (this.#finita) return; this.#finita = true; try { this.#wt?.close(); } catch {} if (this.#aperta) this.giu(this); }
}
const timbro = async (k, cosa, ...resto) => new Uint8Array(await cripta.sign("HMAC", k, unisci(testo.encode(cosa), ...resto)));

/* ---------- Quale strada si usa adesso ---------- */

let chi = null, ponte = "", saluto = null, diretta = null, viva = null, sulPonte = null, gara = null, prove = 0, sveglio = false, riprovo = 0, aspetto = 0, tic = 0, fuori = false, giri = 0, volta = 0, toccato = 0, daCasa = false;
const alla = (m, t) => postMessage(m, t);

function parti() {
  clearTimeout(riprovo); if (!sveglio || !chi) return;
  // A casa non serve internet: se l'indirizzo dell'ultima volta vale ancora, si entra da lì senza passare dal ponte.
  // Se l'ultima volta si passava da fuori, non la si aspetta: si provano insieme, e quella di casa vince appena risponde.
  if (diretta) provaDiretta(); riprovo = setTimeout(salSulPonte, diretta && !fuori ? 350 : 0);
}
function salSulPonte() {
  if (viva || sulPonte || !sveglio) return;
  sulPonte = new DalPonte(ponte, chi, riceve, caduta, (l) => { if (viva) l.chiudi(); else adotta(l); }, (cosa) => { if (!viva && l0 === sulPonte) alla({ stato: cosa }); }); const l0 = sulPonte;
}
function provaDiretta() {
  if (gara || (viva && !viva.lontana) || !sveglio) return;
  const mia = gara = Diretta.cerca(diretta, chi, riceve, caduta);
  mia.then((l) => { if (gara === mia) gara = null; if (!sveglio || (viva && !viva.lontana) || inViaggio()) l.chiudi(); else adotta(l); alla({ motivo: null }); }, (e) => { if (gara === mia) gara = null; alla({ motivo: [...new Set((e.errors ?? [e]).map((x) => x.name === "Error" ? x.message : `${x.name}: ${x.message}`))].join(" | ") }); });
}
function adotta(l) {
  const vecchia = viva; viva = l; prove = 0; giri = 0; volta++; aspetto = 0; fuori = l.lontana; clearTimeout(riprovo); video.daCapo();
  if (!l.lontana && sulPonte && sulPonte !== l) { const p = sulPonte; sulPonte = null; p.chiudi(); } else if (vecchia && vecchia !== l) vecchia.chiudi();
  if (saluto) { comando(saluto); comando({ browser: { avc: !video.hevc, png: chi.png } }); if (l.lontana) comando({ lontano: {} }); comando({ frecciaMia: {} }); }
  alla({ stato: "vivo", lontano: l.lontana, giro: volta });
}
function caduta(l) {
  if (l === sulPonte) sulPonte = null;
  if (l === viva) { viva = null; clearTimeout(sente); sente = 0; video.daCapo(); invii.clear(); arrivi.clear(); alla({ stato: "giu" }); prove = 0; }
  if (!viva && !sulPonte && sveglio) { clearTimeout(riprovo); riprovo = setTimeout(parti, [150, 500, 1200, 2500, 4000][Math.min(prove++, 4)]); }
}
const comando = (m) => viva?.manda(busta(0, testo.encode(JSON.stringify(m))));
const inViaggio = () => invii.size > 0 || arrivi.size > 0;

function riceve(tipo, corpo, l) {
  if (tipo === DICE) return dice(JSON.parse(leggi.decode(corpo)));
  if (l === viva && (tipo === CI_SEI || l.lontana)) { aspetto = 0; if (sente) { clearTimeout(sente); sente = 0; alla({ stato: "ancora" }); } }
  if (tipo === CI_SEI) { if (corpo.length === 8 && l === viva) alla({ viaggio: performance.now() - new DataView(corpo.buffer, corpo.byteOffset).getFloat64(0) }); return; }
  if (l !== viva) return;
  if (tipo === 1) video.arriva(corpo);
  else if (tipo === 0) { const n = JSON.parse(leggi.decode(corpo)); if (!file(n)) alla({ n }); }
  else if (tipo === 2) pezzo(lungo(corpo), corpo.subarray(4));
}
function dice(d) {
  if (d.chiave) { alla({ chiave: d.chiave, mac: d.mac, diretta: d.diretta }); return; }
  if (d.trasloco) alla({ trasloco: d.trasloco });
  if ("diretta" in d) { diretta = d.diretta; alla({ diretta }); if (viva?.lontana || !viva) provaDiretta(); }
}
const batte = () => { const b = new Uint8Array(8); new DataView(b.buffer).setFloat64(0, performance.now()); viva.manda(busta(CI_SEI, b)); };
/** Si torna sulla pagina e il collegamento di prima sembra ancora lì: risponde subito, o se ne fa uno nuovo. */
let sente = 0; function risponde() { const l = viva; clearTimeout(sente); sente = setTimeout(() => { sente = 0; l.chiudi(); }, 1500); batte(); }
self.addEventListener("online", () => { if (!sveglio) return; prove = 0; if (viva) risponde(); else if (!sulPonte) parti(); });
/** Il Mac c'è ancora? Con il dito che si muove lo si chiede ogni secondo, e dopo tre di silenzio si cambia strada invece di restare bloccati. */
setInterval(() => {
  if (!viva) return;
  const ora = performance.now(), usa = ora - toccato < 3000; if (aspetto && ora - aspetto > (usa && !inViaggio() ? 3000 : 9000)) return viva.chiudi();
  const terzo = ++tic % 3 === 0; if (!terzo && !usa) return; aspetto ||= ora;
  batte(); if (!terzo) return;
  // Tornati a casa mentre si passava dal ponte: si ricontrolla ogni tanto.
  // Sempre più di rado, e mai mentre il dito si muove: cercare casa non deve rubare niente a chi sta usando il Mac.
  if (viva.lontana && ([1, 6, 20].includes(++giri) || giri % 60 === 0)) daCasa = true;
  if (viva.lontana && daCasa && ora - toccato > 2500) { daCasa = false; viva.manda(busta(CHIEDE, testo.encode("diretta"))); }
}, 1000);

/* ---------- Lo schermo ---------- */

const video = {
  hevc: true, tela: null, c: null, d: null, codice: "", aspetta: true, detto: false, conti: { n: 0, ms: 0, quando: 0 }, partiti: new Map(),
  async prova() { try { this.hevc = typeof VideoDecoder !== "undefined" && (await VideoDecoder.isConfigSupported({ codec: "hvc1.1.6.L153.B0", codedWidth: 1920, codedHeight: 1200, optimizeForLatency: true })).supported; } catch { this.hevc = false; } },
  daCapo() { this.aspetta = true; this.partiti.clear(); if (this.d?.state === "configured") try { this.d.close(); } catch {} this.d = null; this.codice = ""; },
  presa() { viva?.manda(busta(3, new Uint8Array([1]))); },
  arriva(b) {
    let i = 9; const intera = b[0] === 1, quando = Number(new DataView(b.buffer, b.byteOffset).getBigUint64(1)); let testa = null;
    if (intera) {
      const p = []; for (let n = b[i++]; n > 0; n--) { const l = b[i] << 8 | b[i + 1]; i += 2; p.push(new Uint8Array([0, 0, 0, 1]), b.slice(i, i + l)); i += l; }
      testa = unisci(...p); this.prepara(p[1], p[3]);
    }
    if (!this.d || (this.aspetta && !intera)) return this.presa();
    this.aspetta = false;
    // Al posto della lunghezza di ogni pezzo ci va il segno di inizio: sono quattro byte tutti e due.
    const corpo = testa ? unisci(testa, b.subarray(i)) : b.slice(i); for (let k = testa?.length ?? 0; k + 4 <= corpo.length;) { const l = lungo(corpo, k); corpo[k] = corpo[k + 1] = corpo[k + 2] = 0; corpo[k + 3] = 1; k += 4 + l; }
    // Il Mac ne manda un'altra solo quando questa è arrivata. Se il telefono fa fatica ad aprirle, si aspetta che ne abbia finita una.
    const poi = this.d.decodeQueueSize > 1; this.partiti.set(quando, [performance.now(), poi]); if (!poi) this.presa();
    try { this.d.decode(new EncodedVideoChunk({ type: intera ? "key" : "delta", timestamp: quando, data: corpo })); } catch { this.rotto(); }
  },
  prepara(uno, due) {
    const h265 = (uno[0] >> 1 & 63) === 32, x = (n) => n.toString(16).padStart(2, "0").toUpperCase();
    // Profilo e livello stanno scritti nelle istruzioni: si leggono, non si indovinano.
    let cod; if (h265) { const v = sfila(due), p = v[3] & 31, tier = v[3] >> 5 & 1 ? "H" : "L", comp = lungo(v, 4), giro = [...Array(32)].reduce((r, _, k) => (r | (comp >>> k & 1) << 31 - k) >>> 0, 0); cod = `hvc1.${p}.${giro.toString(16).toUpperCase()}.${tier}${v[14]}.${x(v[8])}`; } else cod = `avc1.${x(uno[1])}${x(uno[2])}${x(uno[3])}`;
    if (this.d?.state === "configured" && cod === this.codice) return;
    if (this.d) try { this.d.close(); } catch {}
    const d = this.d = new VideoDecoder({ output: (f) => { if (d === this.d) this.mostra(f); else f.close(); }, error: () => { if (d === this.d) this.rotto(); } });
    d.configure({ codec: cod, optimizeForLatency: true, hardwareAcceleration: "prefer-hardware" }); this.codice = cod; this.partiti.clear();
  },
  mostra(f) {
    const p = this.partiti.get(f.timestamp), t = this.tela;
    if (p) { this.partiti.delete(f.timestamp); this.conti.ms += performance.now() - p[0]; if (p[1]) this.presa(); }
    if (t) { const w = f.displayWidth, a = f.displayHeight; if (t.width !== w || t.height !== a) { t.width = w; t.height = a; this.detto = false; } this.c.drawImage(f, 0, 0); if (!this.detto) { this.detto = true; alla({ misura: [w, a] }); } }
    f.close(); const c = this.conti; if (++c.n === 1) alla({ prima: true });
    const ora = performance.now(); if (ora - c.quando > 1000) { alla({ conti: { al: c.quando ? c.n * 1000 / (ora - c.quando) : 0, apre: c.ms / c.n } }); this.conti = { n: 1, ms: 0, quando: ora }; }
  },
  // Qualcosa non si apre: si riparte da un'immagine intera.
  rotto() { this.partiti.clear(); if (this.d?.state !== "closed") try { this.d?.close(); } catch {} this.d = null; this.aspetta = true; for (let k = 0; k < 4; k++) this.presa(); comando({ schermo: { _0: true } }); },
};
/** Toglie i byte messi in mezzo per non confondere i segni di inizio. */
const sfila = (b) => { const r = []; for (let i = 0, z = 0; i < b.length && r.length < 24; i++) { if (z >= 2 && b[i] === 3) { z = 0; continue; } z = b[i] === 0 ? z + 1 : 0; r.push(b[i]); } return new Uint8Array(r); };

/* ---------- I file ---------- */

const invii = new Map(), arrivi = new Map(); let fila = Promise.resolve();
function file(n) {
  if (n.arriva) { const a = arrivi.get(n.arriva.id); if (a) Object.assign(a, { nome: n.arriva.nome, byte: n.arriva.byte }); return false; }
  if (n.arrivato) {
    const { id, problema } = n.arrivato, a = arrivi.get(id); arrivi.delete(id); if (!a) return true;
    const giusto = !problema && a.presi === a.byte; alla({ file: { id, nome: a.nome, dati: giusto ? new Blob(a.pezzi, { type: tipo(a.nome) }) : null, problema } }); return true;
  }
  return false;
}
function pezzo(id, d) { const a = arrivi.get(id); if (!a) return; a.pezzi.push(d.slice()); a.presi += d.length; const q = a.presi / Math.max(a.byte, 1); if (q - a.detto > 0.02) { a.detto = q; alla({ quota: { id, q } }); } }
const tipo = (n) => ({ png: "image/png", jpg: "image/jpeg", jpeg: "image/jpeg", heic: "image/heic", gif: "image/gif", webp: "image/webp", pdf: "application/pdf", mp4: "video/mp4", mov: "video/quicktime", mp3: "audio/mpeg", m4a: "audio/mp4", txt: "text/plain", zip: "application/zip" })[n.split(".").pop().toLowerCase()] ?? "application/octet-stream";
async function spedisci(id, f, dentro) {
  if (!invii.has(id)) return;
  comando({ manda: { id, nome: f.name, byte: f.size, dentro } });
  for (let i = 0, detto = 0; i < f.size; i += 262144) {
    const d = new Uint8Array(await f.slice(i, i + 262144).arrayBuffer()); await viva?.libera(); if (!invii.has(id)) return;
    viva.manda(busta(2, unisci(u32(id), d))); const q = Math.min(0.99, (i + d.length) / f.size); if (q - detto > 0.02) { detto = q; alla({ quota: { id, q } }); }
  }
  invii.delete(id); comando({ mandato: { id } });
}

/* ---------- Dalla pagina ---------- */

let pronto = video.prova();
onmessage = async ({ data: m }) => {
  if (m.m) { // un comando per il Mac
    if (m.m.schermo?._0) video.detto = false; // chi riaccende lo schermo vuole sapere quando la prima immagine c'è
    // Le mosse della freccia si contano da tutte e due le parti: una partita prima di un nuovo saluto confonderebbe il conto.
    if (m.m.muovi || m.m.punta || m.m.scorri) toccato = performance.now();
    if (m.giro !== volta && (m.m.muovi || m.m.punta)) return;
    if (m.m.foto) arrivi.set(m.m.foto.id, { pezzi: [], presi: 0, detto: 0 }); else if (m.m.prendi) arrivi.set(m.m.prendi.id, { pezzi: [], presi: 0, detto: 0 }); else if (m.m.lascia) { arrivi.delete(m.m.lascia._0); invii.delete(m.m.lascia._0); }
    return comando(m.m);
  }
  if (m.manda) { const { id, file: f, dentro } = m.manda; invii.set(id, true); fila = fila.then(() => spedisci(id, f, dentro)).catch(() => {}); return; }
  if (m.tela) { video.tela = m.tela; video.c = m.tela.getContext("2d", { alpha: false, desynchronized: true }); return; }
  if (m.chiedi) return viva?.manda(busta(CHIEDE, testo.encode(m.chiedi)));
  if (m.chi) { await pronto; chi = m.chi; ponte = m.ponte; saluto = m.saluto; diretta = m.diretta ?? null; fuori = !!m.fuori; sveglio = true; [viva, sulPonte].forEach((l) => l?.chiudi()); prove = 0; return parti(); }
  if (m.sveglia !== undefined) {
    sveglio = m.sveglia; if (!sveglio) { [viva, sulPonte].forEach((l) => l?.chiudi()); clearTimeout(riprovo); return; }
    prove = 0; if (viva) risponde(); else parti();
  }
  if (m.basta) { sveglio = false; chi = null; [viva, sulPonte].forEach((l) => l?.chiudi()); clearTimeout(riprovo); }
};
