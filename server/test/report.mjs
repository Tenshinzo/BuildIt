// Prüft die Fehlermeldungen ohne Cloudflare und ohne echtes GitHub: node server/test/report.mjs
import { countReport, report, safe, ticket } from "../src/report.js";

let bad = 0;
const check = (ok, what) => { console.log((ok ? "ok      " : "FEHLER  ") + what); bad += !ok; };
const data = new Map();
const storage = { get: async (k) => data.get(k), put: async (k, v) => void data.set(k, v) };
let sent = null;
let status = 201;
globalThis.fetch = async (url, o) => ((sent = { url, headers: o.headers, body: JSON.parse(o.body) }), new Response(JSON.stringify({ number: 7 }), { status }));
const env = { GITHUB_TOKEN: "geheim" };
const post = (body, headers = {}, e = env, ip = "1.2.3.4") => {
	const text = typeof body === "string" ? body : JSON.stringify(body);
	return report(new Request("https://x/report", { method: "POST", body: text, headers: { "Content-Length": String(text.length), "CF-Connecting-IP": ip, ...headers } }), e, (a) => countReport(storage, a));
};
const good = { text: "The saw does not work\nSecond line", details: "Version 0.2.0", version: "0.2.0" };

let r = await post(good);
check(r.status === 201 && (await r.json()).number === 7 && sent.url.endsWith("/repos/Tenshinzo/BuildIt/issues"), "Meldung wird ein Ticket");
check(sent.body.title === "[0.2.0] The saw does not work" && sent.body.body.includes("Second line"), "Titel und Text stimmen");
check(!JSON.stringify(sent.body).includes("geheim") && !JSON.stringify([...data]).includes("1.2.3.4"), "Schlüssel und Adresse tauchen nirgends auf");
check((await post(good, {}, {})).status === 503, "Ohne Schlüssel: nicht eingerichtet");
check((await post(good, { Origin: "https://evil.example" })).status === 400, "Fremde Webseite abgewiesen");
for (const b of ["{kaputt", "null", { text: "kurz" }]) check((await post(b)).status === 400, "Unbrauchbar abgewiesen: " + JSON.stringify(b));
check((await report(new Request("https://x/report"), env, async () => true)).status === 405, "Nur POST");
await post(good); await post(good);
check((await post(good)).status === 429 && (await post(good, {}, env, "5.6.7.8")).status === 201, "Vierte Meldung einer Adresse in einer Stunde wartet, andere nicht");
for (let i = 0; i < 40; i++) await countReport(storage, "ip" + i);
check((await post(good, {}, env, "9.9.9.9")).status === 429, "Höchstens 30 am Tag");
check(await countReport(storage, "x", Date.now() + 25 * 3_600_000), "Am nächsten Tag geht es weiter");
data.clear(); status = 401;
check((await post(good)).status === 502, "GitHub lehnt ab");
const s = safe("C:\\Users\\Mia\\x /home/tom/y a.b@c.de 10.0.0.1 ~~~~", 500);
check(!/Mia|tom|c\.de|10\.0|~~~/.test(s), "Privates ist weg: " + s);
check(!/@[a-z]/.test(ticket({ text: "@someone hello there" }).title), "Niemand wird im Titel erwähnt");
console.log(bad ? `FEHLER: ${bad}` : "OK");
process.exit(bad ? 1 : 0);
