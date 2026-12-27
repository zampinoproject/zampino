// Il ponte di Zampino: fa incontrare un iPhone e il suo Mac quando non sono sulla stessa rete.
//
// Non sa chi siete e non può leggere niente. I due arrivano nella stessa "stanza", il cui nome nasce da una chiave
// che hanno solo loro, e da lì in poi qui passano pacchetti già cifrati, dall'uno all'altro. Niente viene scritto da
// nessuna parte, tranne un contatore del giorno, che dopo due giorni si butta.
import { DurableObject } from "cloudflare:workers";

const STRADA = /^\/v1\/([0-9a-f]{40})\/(mac|iphone)$/;
/** Il pacchetto più grande che si accetta. */
const GRANDE = 70_000;
/** Quanti pacchetti può passare una coppia in un giorno: così uno solo non si mangia il posto di tutti. */
const AL_GIORNO = 600_000;
const OGNI = 5_000;

export default {
  async fetch(richiesta, env) {
    const s = STRADA.exec(new URL(richiesta.url).pathname);
    if (!s) return new Response("Il ponte di Zampino. Qui passano solo pacchetti cifrati: https://getzampino.com\n", { status: 404, headers: { "content-type": "text/plain; charset=utf-8" } });
    if (richiesta.headers.get("upgrade")?.toLowerCase() !== "websocket") return new Response(null, { status: 426, headers: { upgrade: "websocket" } });
    // L'indirizzo di chi bussa serve solo a frenare chi bussa troppo: non si scrive.
    if (env.FRENO && !(await env.FRENO.limit({ key: richiesta.headers.get("cf-connecting-ip") ?? "?" })).success) return new Response(null, { status: 429, headers: { "retry-after": "60" } });
    return env.STANZE.get(env.STANZE.idFromName(s[1])).fetch(richiesta);
  },
};

const oggi = () => new Date().toISOString().slice(0, 10);

export class Stanza extends DurableObject {
  /** Chi c'è adesso. Si ricostruisce dai fili aperti: la stanza dorme quando nessuno parla, e al risveglio non ricorda niente. */
  #coppia = null;
  #conto = null;

  #vivo(chi) { return this.ctx.getWebSockets(chi).findLast((w) => w.readyState === WebSocket.OPEN && !w.deserializeAttachment()?.via); }
  #ora() { return (this.#coppia ??= { mac: this.#vivo("mac"), iphone: this.#vivo("iphone"), n: this.#vivo("mac") ? this.#vivo("iphone")?.deserializeAttachment()?.n ?? null : null }); }
  #congeda(w, codice, perche) { w.serializeAttachment({ ...w.deserializeAttachment(), via: true }); this.#coppia = null; try { w.close(codice, perche); } catch {} }
  #di(w, cosa) { try { w?.send(cosa); } catch {} }

  async #quanti() {
    if (this.#conto?.giorno !== oggi()) { const c = await this.ctx.storage.get("conto"); this.#conto = c?.giorno === oggi() ? c : { giorno: oggi(), n: 0 }; }
    return this.#conto;
  }

  async fetch(richiesta) {
    const chi = STRADA.exec(new URL(richiesta.url).pathname)[2];
    const { 0: suo, 1: mio } = new WebSocketPair();
    const pieno = (await this.#quanti()).n >= AL_GIORNO;
    // Uno per parte: chi torna prende il posto di sé stesso.
    for (const w of this.ctx.getWebSockets(chi)) if (!w.deserializeAttachment()?.via) this.#congeda(w, 4001, "sostituito");
    this.ctx.acceptWebSocket(mio, [chi]);
    mio.serializeAttachment({ n: null });
    this.#coppia = null;
    const { mac, iphone } = this.#ora();
    if (chi === "iphone" && pieno) { this.#di(mio, "pieno"); this.#congeda(mio, 4008, "pieno"); }
    else if (mac && iphone) this.#unisci(mac, iphone);
    else if (chi === "iphone") this.#di(mio, "solo");
    return new Response(null, { status: 101, webSocket: suo });
  }

  /** Comincia una chiamata. Il numero cambia ogni volta: un pacchetto rimasto indietro da quella di prima si riconosce e si butta. */
  #unisci(mac, iphone) {
    const n = ((iphone.deserializeAttachment()?.n ?? mac.deserializeAttachment()?.n ?? Math.floor(Math.random() * 256)) + 1) % 256;
    mac.serializeAttachment({ n }); iphone.serializeAttachment({ n });
    this.#coppia = { mac, iphone, n };
    this.#di(mac, `su ${n}`); this.#di(iphone, `su ${n}`);
  }

  async webSocketMessage(w, m) {
    if (typeof m === "string") return;
    if (m.byteLength < 2 || m.byteLength > GRANDE) { this.#via(w, 1009, "troppo grande"); return; }
    const c = this.#ora();
    if (c.n === null || new Uint8Array(m, 0, 1)[0] !== c.n) return;
    const altro = w === c.mac ? c.iphone : w === c.iphone ? c.mac : null;
    if (!altro) return;
    this.#di(altro, m);
    const k = this.#conto ?? (await this.#quanti());
    if (++k.n % OGNI === 0) {
      if (k.giorno !== oggi()) { this.#conto = { giorno: oggi(), n: 0 }; return; }
      await this.ctx.storage.put("conto", k); await this.ctx.storage.setAlarm(Date.now() + 48 * 3600_000);
      if (k.n >= AL_GIORNO && c.iphone) { this.#di(c.iphone, "pieno"); this.#via(c.iphone, 4008, "pieno"); }
    }
  }

  webSocketClose(w, codice) { this.#via(w, codice === 1005 || codice === 1006 ? 1000 : codice, "ciao"); }
  webSocketError(w) { this.#via(w, 1011, "caduto"); }

  /** Uno dei due se n'è andato: lo si dice all'altro, che resta ad aspettare. */
  #via(w, codice, perche) {
    const c = this.#ora(), chi = this.ctx.getTags(w)[0], era = w === c[chi] || (!c[chi] && !w.deserializeAttachment()?.via);
    const n = w.deserializeAttachment()?.n;
    this.#congeda(w, codice, perche);
    if (!era || n === null || n === undefined) return;
    const { mac, iphone } = this.#ora();
    if (chi === "iphone" && !iphone) this.#di(mac, `giu ${n}`);
    if (chi === "mac" && !mac) { this.#di(iphone, "solo"); this.#coppia = null; }
  }

  async alarm() { await this.ctx.storage.deleteAll(); this.#conto = null; }
}
