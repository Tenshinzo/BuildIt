// Macht aus Fehlermeldungen des Spiels Tickets auf GitHub, nach dem Vorbild von Speed Game.
// GITHUB_TOKEN ist ein Geheimnis des Workers und liegt weder im Spiel noch im Repository.
const REPO = "Tenshinzo/BuildIt";
const REPORTS_PER_ADDRESS = 3; // pro Stunde
const REPORTS_PER_DAY = 30; // insgesamt
const HOUR = 3_600_000;

const answer = (status, data = {}) => Response.json(data, { status });

/** Nimmt heraus, was nicht öffentlich werden soll, und alles, was den Codeblock verlassen könnte. */
export const safe = (v, n) =>
	String(v ?? "")
		.replace(/\r\n?/g, "\n")
		.replace(/[^\P{C}\n\t]/gu, "")
		.replace(/~{3,}/g, "~~")
		.replace(/([a-z]:[\\/]+users|\/home|\/users)[\\/]+[^\\/\s"']+/gi, "~")
		.replace(/[\w.+-]+@[\w-]+(\.[\w-]+)+/g, "[email removed]")
		.replace(/\b\d{1,3}(\.\d{1,3}){3}\b/g, "[address removed]")
		.trim()
		.slice(0, n);

/** Der Text des Tickets. Reporter.ticket_text() in scripts/reporter.gd zeigt im Spiel denselben als Vorschau. */
export function ticket(m) {
	const words = safe(m.text, 4000);
	const details = safe(m.details, 4000);
	const version = safe(m.version, 20).replace(/[^\w.-]/g, "");
	const first = words.split("\n")[0].replace(/@/g, "@\u200b");
	const parts = ["_Reported from the game._", "~~~text\n" + words + "\n~~~"];
	if (details) parts.push("**Technical details**", "~~~text\n" + details + "\n~~~");
	return { words, title: `[${version || "?"}] ` + (first.length > 80 ? first.slice(0, 79) + "…" : first), body: parts.join("\n\n") };
}

export async function report(request, env, mayReport) {
	if (request.method !== "POST") return answer(405);
	if (!env.GITHUB_TOKEN) return answer(503);
	// Das Spiel schickt JSON ohne Origin, fremde Webseiten kommen hier nicht durch.
	if (request.headers.has("Origin") || Number(request.headers.get("Content-Length") ?? Infinity) > 40_000) return answer(400);
	let m;
	try {
		m = await request.json();
	} catch {
		return answer(400);
	}
	if (!m || typeof m !== "object") return answer(400);
	const t = ticket(m);
	if (t.words.length < 10) return answer(400);
	if (!(await mayReport(request.headers.get("CF-Connecting-IP") ?? ""))) return answer(429);
	const r = await fetch(`https://api.github.com/repos/${REPO}/issues`, {
		method: "POST",
		headers: { Authorization: `Bearer ${env.GITHUB_TOKEN}`, Accept: "application/vnd.github+json", "User-Agent": "buildit-lobby", "Content-Type": "application/json" },
		body: JSON.stringify({ title: t.title, body: t.body, labels: ["bug"] }),
	});
	if (!r.ok) {
		console.error("GitHub antwortet", r.status);
		return answer(502);
	}
	return answer(201, { number: (await r.json()).number });
}

/** Zählt Meldungen je Adresse und insgesamt, einen Tag lang. Die Adresse liegt nur als Prüfsumme mit Tagesdatum da. */
export async function countReport(storage, address, now = Date.now()) {
	const day = new Date(now).toISOString().slice(0, 10);
	const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(day + address));
	const who = [...new Uint8Array(hash, 0, 8)].map((b) => b.toString(16).padStart(2, "0")).join("");
	const log = ((await storage.get("reports")) ?? []).filter((e) => now - e.at < 24 * HOUR);
	if (log.length >= REPORTS_PER_DAY || log.filter((e) => e.who === who && now - e.at < HOUR).length >= REPORTS_PER_ADDRESS) return false;
	await storage.put("reports", [...log, { who, at: now }]);
	return true;
}
