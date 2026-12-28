// Vermittlung für BuildIt: kennt zu jedem Einladungscode den Host und reicht beim Beitreten die
// Verbindungsdaten weiter. Danach reden die Spieler direkt miteinander. Außerdem macht sie aus Fehlermeldungen Tickets auf GitHub (report.js).
import { DurableObject } from "cloudflare:workers";
import { countReport, report } from "./report.js";

const MOST_SOCKETS = 600;
const MOST_PER_ADDRESS = 12;
const MOST_MESSAGE = 16 * 1024;
const MOST_GUESTS = 12; // gleichzeitige Anfragen an einen Host
const WRONG_CODES = 8; // Fehlversuche je Verbindung, dann ist Schluss
const SILENT = 100_000; // Millisekunden ohne Lebenszeichen, danach gilt ein Host als weg
const LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"; // ohne I, O, 0 und 1

export default {
	async fetch(request, env) {
		const lobby = env.LOBBY.get(env.LOBBY.idFromName("main"));
		if (new URL(request.url).pathname === "/report") return report(request, env, (address) => lobby.mayReport(address));
		if (new URL(request.url).pathname !== "/ws") return new Response("BuildIt lobby is running.\n", { headers: { "content-type": "text/plain; charset=utf-8" } });
		if (request.headers.get("Upgrade") !== "websocket") return new Response("WebSocket expected", { status: 426 });
		return lobby.fetch(request);
	},
};

/** Einladungscode aus der geheimen Kennung der Baustelle */
export async function codeOf(key) {
	const hash = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode("buildit " + key)));
	return [...hash.slice(0, 6)].map((b) => LETTERS[b % 32]).join("");
}

export class Lobby extends DurableObject {
	constructor(ctx, env) {
		super(ctx, env);
		this.budget = new Map(); // Nachrichten je Verbindung, gegen Überflutung
		ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair("ping", "pong"));
	}

	async fetch(request) {
		const all = this.ctx.getWebSockets();
		const address = request.headers.get("CF-Connecting-IP") ?? "";
		if (all.length >= MOST_SOCKETS || this.ctx.getWebSockets("ip:" + address).length >= MOST_PER_ADDRESS)
			return new Response("Too many connections", { status: 429 });
		const [client, server] = Object.values(new WebSocketPair());
		this.ctx.acceptWebSocket(server, ["ip:" + address]);
		server.serializeAttachment({ role: "", since: Date.now() });
		return new Response(null, { status: 101, webSocket: client });
	}

	mayReport(address) {
		return countReport(this.ctx.storage, address);
	}

	async webSocketMessage(ws, raw) {
		if (typeof raw !== "string" || raw.length > MOST_MESSAGE || !this.allowed(ws)) return ws.close(1008, "too much");
		let m;
		try {
			m = JSON.parse(raw);
		} catch {
			return;
		}
		if (!m || typeof m !== "object") return;
		const me = ws.deserializeAttachment();
		if (m.t === "host" && !me.role) {
			if (typeof m.key !== "string" || !/^[0-9a-f]{32}$/.test(m.key)) return;
			const code = await codeOf(m.key);
			const ice = await this.ice();
			// Ab hier ohne Warten, sonst könnten zwei gleichzeitig denselben Code bekommen.
			if (this.host(code)) return this.send(ws, { t: "busy" });
			ws.serializeAttachment({ ...me, role: "host", code });
			this.send(ws, { t: "hosting", code, ice });
		} else if (m.t === "join" && !me.role) {
			const code = String(m.code ?? "").slice(0, 6);
			const host = this.host(code);
			if (!host || this.guests(code) >= MOST_GUESTS) {
				const wrong = (me.wrong ?? 0) + 1;
				ws.serializeAttachment({ ...me, wrong });
				this.send(ws, { t: "gone" });
				return wrong >= WRONG_CODES ? ws.close(1008, "too many codes") : undefined;
			}
			const peer = 2 + (crypto.getRandomValues(new Uint32Array(1))[0] % 2147483645);
			ws.serializeAttachment({ ...me, role: "guest", code, peer });
			const ice = await this.ice();
			this.send(ws, { t: "joined", peer, ice });
			this.send(host, { t: "peer", peer, ice });
		} else if (m.t === "signal" && m.data && typeof m.data === "object") {
			if (me.role === "guest") {
				const host = this.host(me.code);
				if (host) this.send(host, { t: "signal", peer: me.peer, data: m.data });
			} else if (me.role === "host") {
				const guest = this.find((a) => a.role === "guest" && a.code === me.code && a.peer === m.peer);
				if (guest) this.send(guest, { t: "signal", peer: 1, data: m.data });
			}
		}
	}

	webSocketClose(ws, code) {
		this.budget.delete(ws);
		try {
			ws.close(code === 1005 || code === 1006 ? 1000 : code);
		} catch {}
	}

	webSocketError(ws) {
		this.budget.delete(ws);
	}

	/** Der lebende Host zu einem Code. Wer sich lange nicht gemeldet hat, wird getrennt. */
	host(code) {
		for (const ws of this.ctx.getWebSockets()) {
			const a = ws.deserializeAttachment();
			if (a?.role !== "host" || a.code !== code || ws.readyState > 1) continue;
			const seen = this.ctx.getWebSocketAutoResponseTimestamp(ws)?.getTime() ?? a.since;
			if (Date.now() - seen <= SILENT) return ws;
			ws.close(1001, "still");
		}
	}

	guests(code) {
		return this.ctx.getWebSockets().filter((ws) => { const a = ws.deserializeAttachment(); return a?.role === "guest" && a.code === code && ws.readyState <= 1; }).length;
	}

	find(match) {
		return this.ctx.getWebSockets().find((ws) => match(ws.deserializeAttachment() ?? {}));
	}

	send(ws, data) {
		try {
			ws.send(JSON.stringify(data));
		} catch {}
	}

	/** 60 Nachrichten auf Vorrat, 5 pro Sekunde kommen nach */
	allowed(ws) {
		const now = Date.now();
		const b = this.budget.get(ws) ?? { left: 60, at: now };
		b.left = Math.min(60, b.left + ((now - b.at) / 1000) * 5) - 1;
		b.at = now;
		this.budget.set(ws, b);
		return b.left >= 0;
	}

	/** STUN findet die eigene Adresse heraus. TURN hilft bei strengen Routern und ist freiwillig. */
	async ice() {
		const list = [{ urls: ["stun:stun.cloudflare.com:3478", "stun:stun.l.google.com:19302"] }];
		if (!this.env.TURN_KEY_ID || !this.env.TURN_KEY_TOKEN) return list;
		try {
			const r = await fetch(`https://rtc.live.cloudflare.com/v1/turn/keys/${this.env.TURN_KEY_ID}/credentials/generate-ice-servers`, {
				method: "POST",
				headers: { Authorization: `Bearer ${this.env.TURN_KEY_TOKEN}`, "Content-Type": "application/json" },
				body: JSON.stringify({ ttl: 21600 }),
			});
			const turn = (await r.json()).iceServers;
			if (r.ok && turn) return [...list, ...[turn].flat()];
		} catch {}
		return list;
	}
}
