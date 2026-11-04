import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { logTokens } from "../_shared/ai_tokens.ts";

// UMEVA approximate prices (Redesign/docs/PRICES-API.md).
// Country only. Every price is an estimate, never a quote.
// Sources in order: Open Food Facts Open Prices (barcodes, >= 3 reports in the country, last 12 months),
// the shared typical-price table, then a Claude Haiku estimate (cached per country and food for 30 days).
// v2: foods no source could price are remembered per country (price_unknown: AI unknown 7 days, unnamed barcode 1 day).
// The server stores prices per country and food, never who asked. The JWT is only checked for an account
// and for the 60-a-minute limit (counted under a one-way hash, kept 2 minutes). No user id is logged.

const DAY = 86400;
const OP_TTL = 7 * DAY, AI_TTL = 30 * DAY, CACHE_SECONDS = 7 * DAY, UNKNOWN_TTL = 7 * DAY, NO_LABEL_TTL = DAY;
const MAX_ITEMS = 100, AI_BATCH = 40, RATE_PER_MIN = 60;
const UA = "UMEVA/1.0 (https://umeva.app; support@umeva.app)";

const CURRENCY: Record<string, string> = {
  AT: "EUR", BE: "EUR", HR: "EUR", CY: "EUR", EE: "EUR", FI: "EUR", FR: "EUR", DE: "EUR", GR: "EUR", IE: "EUR",
  IT: "EUR", LV: "EUR", LT: "EUR", LU: "EUR", MT: "EUR", NL: "EUR", PT: "EUR", SK: "EUR", SI: "EUR", ES: "EUR",
  MC: "EUR", SM: "EUR", VA: "EUR", AD: "EUR", ME: "EUR", XK: "EUR",
  CZ: "CZK", PL: "PLN", HU: "HUF", RO: "RON", BG: "BGN", DK: "DKK", SE: "SEK", NO: "NOK", IS: "ISK", CH: "CHF",
  LI: "CHF", GB: "GBP", UA: "UAH", RS: "RSD", BA: "BAM", MK: "MKD", AL: "ALL", MD: "MDL", GE: "GEL", AM: "AMD",
  TR: "TRY", IL: "ILS", US: "USD", CA: "CAD", MX: "MXN", BR: "BRL", AR: "ARS", CL: "CLP", CO: "COP", PE: "PEN",
  AU: "AUD", NZ: "NZD", JP: "JPY", KR: "KRW", CN: "CNY", HK: "HKD", TW: "TWD", SG: "SGD", MY: "MYR", TH: "THB",
  ID: "IDR", PH: "PHP", VN: "VND", IN: "INR", AE: "AED", SA: "SAR", QA: "QAR", ZA: "ZAR", EG: "EGP", MA: "MAD",
  KZ: "KZT", RU: "RUB", BY: "BYN",
};
const countryName = (cc: string) => { try { return new Intl.DisplayNames(["en"], { type: "region" }).of(cc) ?? cc; } catch { return cc; } };

type Item = { id: string; barcode?: string; usda_ndb?: string; usda_description?: string; name?: string; grams: number; key: string; label: string };
type Price = { amount: number; basis: "kg" | "unit"; unit_grams?: number | null; source: "open_prices" | "typical" | "ai_estimate"; reports: number | null; confidence: "high" | "medium" | "low"; as_of: string };

const cors = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type" };
const json = (body: unknown, status = 200, extra: Record<string, string> = {}) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json", ...extra } });
const today = () => new Date().toISOString().slice(0, 10);
const round2 = (n: number) => Math.round(n * 100) / 100;
const normName = (s: string) => s.toLowerCase().normalize("NFKC").replace(/[^\p{L}\p{N} ]+/gu, " ").replace(/\s+/g, " ").trim();

async function sha256(s: string) {
  const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return Array.from(new Uint8Array(d)).map((b) => b.toString(16).padStart(2, "0")).join("");
}

async function timed(url: string, ms: number, init: RequestInit = {}) {
  const c = new AbortController(); const t = setTimeout(() => c.abort(), ms);
  try { return await fetch(url, { ...init, signal: c.signal }); } finally { clearTimeout(t); }
}

function validate(body: unknown): { country: string; items: Item[] } | { error: string } {
  const b = body as { country?: unknown; items?: unknown };
  if (typeof b?.country !== "string" || !/^[A-Z]{2}$/.test(b.country)) return { error: "bad_country" };
  if (!Array.isArray(b.items) || b.items.length < 1) return { error: "bad_items" };
  if (b.items.length > MAX_ITEMS) return { error: "too_many_items" };
  const seen = new Set<string>(); const items: Item[] = [];
  for (const r of b.items as Record<string, unknown>[]) {
    const id = r?.id, grams = r?.grams;
    if (typeof id !== "string" || !id || id.length > 64 || seen.has(id)) return { error: "bad_items" };
    if (typeof grams !== "number" || !(grams > 0) || grams > 100000) return { error: "bad_items" };
    const has = ["barcode", "usda_ndb", "name"].filter((k) => r[k] !== undefined && r[k] !== null);
    if (has.length !== 1) return { error: "bad_items" };
    seen.add(id);
    if (has[0] === "barcode") {
      if (typeof r.barcode !== "string" || !/^\d{6,14}$/.test(r.barcode)) return { error: "bad_items" };
      items.push({ id, grams, barcode: r.barcode, key: `b:${r.barcode}`, label: "" });
    } else if (has[0] === "usda_ndb") {
      if (typeof r.usda_ndb !== "string" || !/^\d{1,8}$/.test(r.usda_ndb)) return { error: "bad_items" };
      if (typeof r.usda_description !== "string" || !r.usda_description.trim() || r.usda_description.length > 200) return { error: "bad_items" };
      items.push({ id, grams, usda_ndb: r.usda_ndb, key: `u:${r.usda_ndb}`, label: r.usda_description.trim() });
    } else {
      if (typeof r.name !== "string") return { error: "bad_items" };
      const n = normName(r.name);
      if (!n || n.length > 80) return { error: "bad_items" };
      items.push({ id, grams, name: n, key: `n:${n}`, label: n });
    }
  }
  return { country: b.country, items };
}

// ---- Open Prices: median per kg for one barcode in one country, last 12 months, >= 3 reports.
async function openPrices(barcode: string, country: string, currency: string): Promise<{ price: Price; label: string } | { label: string } | null> {
  const since = new Date(Date.now() - 365 * DAY * 1000).toISOString().slice(0, 10);
  const q = new URLSearchParams({ product_code: barcode, currency, date__gte: since, order_by: "-date", size: "100" });
  let data: { items?: Record<string, any>[] };
  try {
    const r = await timed(`https://prices.openfoodfacts.org/api/v1/prices?${q}`, 4000, { headers: { "User-Agent": UA } });
    if (!r.ok) return null;
    data = await r.json();
  } catch { return null; }
  const rows = (data.items ?? []).filter((p) => (p.location?.osm_address_country_code ?? "").toUpperCase() === country && !p.duplicate_of);
  const first = (data.items ?? [])[0];
  const label = [first?.product?.product_name, first?.product?.brands, first?.product?.product_quantity ? `${first.product.product_quantity} ${first.product.product_quantity_unit ?? "g"}` : ""].filter(Boolean).join(", ");
  const perKg: number[] = []; let newest = "";
  for (const p of rows) {
    const price = Number(p.price_is_discounted && p.price_without_discount ? p.price_without_discount : p.price);
    if (!(price > 0)) continue;
    let v: number | null = null;
    if (p.price_per === "KILOGRAM") v = price;
    else if (!p.price_per || p.price_per === "UNIT") {
      const qty = Number(p.product?.product_quantity), unit = String(p.product?.product_quantity_unit ?? "g").toLowerCase();
      if (qty > 0 && (unit === "g" || unit === "ml")) v = price / (qty / 1000);
      else if (qty > 0 && (unit === "kg" || unit === "l")) v = price / qty;
    }
    if (v && v > 0 && v < 100000) { perKg.push(v); if (p.date > newest) newest = p.date; }
  }
  if (perKg.length < 3) return { label };
  perKg.sort((a, b) => a - b);
  const m = perKg.length % 2 ? perKg[(perKg.length - 1) / 2] : (perKg[perKg.length / 2 - 1] + perKg[perKg.length / 2]) / 2;
  return { label, price: { amount: round2(m), basis: "kg", unit_grams: null, source: "open_prices", reports: perKg.length, confidence: perKg.length >= 10 ? "high" : "medium", as_of: newest || today() } };
}

// Name of a barcode product for the AI estimate, from Open Food Facts.
async function productLabel(barcode: string): Promise<string> {
  try {
    const r = await timed(`https://world.openfoodfacts.org/api/v2/product/${barcode}?fields=product_name,brands,quantity`, 3000, { headers: { "User-Agent": UA } });
    if (!r.ok) return "";
    const p = (await r.json()).product ?? {};
    return [p.product_name, p.brands, p.quantity].filter(Boolean).join(", ").slice(0, 200);
  } catch { return ""; }
}

// ---- AI estimate: one Haiku call for up to 40 foods. The prompt has only country, currency and foods.
const ESTIMATE = {
  type: "object",
  properties: {
    items: {
      type: "array",
      items: {
        type: "object",
        properties: {
          key: { type: "string" },
          known: { type: "boolean", description: "false if you cannot give a sensible typical price" },
          amount: { type: "number", description: "typical regular supermarket price per basis, in the given currency" },
          basis: { type: "string", enum: ["kg", "unit"] },
          unit_grams: { type: "number", description: "with basis unit: typical weight of one piece in grams" },
        },
        required: ["key", "known"],
      },
    },
  },
  required: ["items"],
};

async function aiEstimate(country: string, currency: string, foods: { key: string; label: string }[]): Promise<Map<string, Price>> {
  const out = new Map<string, Price>();
  const key = Deno.env.get("ANTHROPIC_API_KEY");
  if (!key || !foods.length) return out;
  const list = foods.map((f) => `${f.key}\t${f.label}`).join("\n");
  const model = Deno.env.get("PRICES_MODEL") ?? "claude-haiku-5-5";
  const r = await timed("https://api.anthropic.com/v1/messages", 25000, {
    method: "POST",
    headers: { "x-api-key": key, "anthropic-version": "2023-06-01", "content-type": "application/json" },
    body: JSON.stringify({
      model,
      max_tokens: 4000,
      system: "You estimate typical regular (non-discount) supermarket prices for groceries in one country. " +
        "Give the price per kilogram (for drinks per litre, as basis kg) or, for foods normally sold by the piece (eggs, avocados, lemons), per piece with its typical weight. " +
        "Use the currency given, in major units. For raw or generic foods, assume the most common form sold. If a food is not something sold in shops or you are unsure, set known to false. " +
        "Never invent brands. Answer only with the tool.",
      tools: [{ name: "prices", description: "Return one entry per key.", input_schema: ESTIMATE }],
      tool_choice: { type: "tool", name: "prices" },
      messages: [{ role: "user", content: `Country: ${countryName(country)} (${country}). Currency: ${currency}.\nFoods (key<TAB>food):\n${list}` }],
    }),
  });
  if (!r.ok) throw new Error(`anthropic ${r.status}`);
  const res = await r.json();
  logTokens("prices", "anthropic", model, res);
  const use = (res.content ?? []).find((c: { type: string }) => c.type === "tool_use");
  const wanted = new Set(foods.map((f) => f.key));
  for (const e of (use?.input?.items ?? []) as Record<string, unknown>[]) {
    const k = String(e.key ?? ""), amount = Number(e.amount), basis = e.basis === "unit" ? "unit" : "kg";
    if (!wanted.has(k) || e.known !== true || !(amount > 0) || amount > 1e7) continue;
    const ug = Number(e.unit_grams);
    if (basis === "unit" && !(ug > 0 && ug < 20000)) continue;
    out.set(k, { amount: round2(amount), basis, unit_grams: basis === "unit" ? Math.round(ug) : null, source: "ai_estimate", reports: null, confidence: "low", as_of: today() });
  }
  return out;
}

async function pool<T>(xs: T[], n: number, f: (x: T) => Promise<void>) {
  let i = 0;
  await Promise.all(Array.from({ length: Math.min(n, xs.length) }, async () => { while (i < xs.length) await f(xs[i++]); }));
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL")!;
  const userClient = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, { global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } } });
  const { data: { user } } = await userClient.auth.getUser();
  if (!user || user.is_anonymous) return json({ error: "not_authenticated" }, 401);
  const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

  let body: unknown;
  try { body = await req.json(); } catch { return json({ error: "bad_items" }, 400); }
  const v = validate(body);
  if ("error" in v) return json({ error: v.error }, 400);
  const { country, items } = v;
  const currency = CURRENCY[country];
  if (!currency) return json({ error: "bad_country" }, 400);

  // 60 requests a minute per account, counted under a one-way hash, kept 2 minutes.
  const { data: hits, error: rErr } = await admin.rpc("price_rate_hit", { p_caller: await sha256(`prices:${user.id}`) });
  if (rErr) return json({ error: "not_configured" }, 503);
  if ((hits as number) > RATE_PER_MIN) return json({ error: "rate_limited" }, 429, { "Retry-After": String(60 - new Date().getUTCSeconds()) });

  const found = new Map<string, Price>(); // by item key
  const keys = [...new Set(items.map((i) => i.key))];

  // 1. Shared cache (Open Prices medians and AI estimates).
  const { data: cached } = await admin.from("price_cache").select("item_key, currency, amount, basis, unit_grams, source, reports, confidence, as_of")
    .eq("country", country).in("item_key", keys).gt("expires_at", new Date().toISOString());
  for (const c of cached ?? []) if (c.currency === currency) found.set(c.item_key, { amount: Number(c.amount), basis: c.basis, unit_grams: c.unit_grams === null ? null : Number(c.unit_grams), source: c.source, reports: c.reports, confidence: c.confidence, as_of: c.as_of });

  // Foods recently found unpriceable in this country are not asked again (negative cache).
  const skip = new Set<string>();
  const notFound = keys.filter((k) => !found.has(k));
  if (notFound.length) {
    const { data: neg } = await admin.from("price_unknown").select("item_key").eq("country", country).in("item_key", notFound).gt("expires_at", new Date().toISOString());
    for (const n of neg ?? []) skip.add(n.item_key);
  }
  const unknownWrites: Record<string, unknown>[] = [];

  // 2. Open Prices for barcodes not cached (also gives the product name for the AI step).
  const labels = new Map<string, string>(items.map((i) => [i.key, i.label]));
  const writes: Record<string, unknown>[] = [];
  const expires = (s: number) => new Date(Date.now() + s * 1000).toISOString();
  const barcodes = [...new Set(items.filter((i) => i.barcode && !found.has(i.key) && !skip.has(i.key)).map((i) => i.barcode!))];
  await pool(barcodes, 8, async (code) => {
    const r = await openPrices(code, country, currency);
    const k = `b:${code}`;
    if (r && "price" in r && r.price) {
      found.set(k, r.price);
      writes.push({ country, item_key: k, currency, ...r.price, expires_at: expires(OP_TTL) });
    }
    if (r?.label) labels.set(k, r.label);
  });

  // 3. Typical table (keyed like the items: b:, u:, n:).
  const missing = keys.filter((k) => !found.has(k));
  if (missing.length) {
    const { data: typ } = await admin.from("price_typical").select("food_key, currency, amount, basis, unit_grams, updated_at").eq("country", country).in("food_key", missing);
    for (const t of typ ?? []) if (t.currency === currency) found.set(t.food_key, { amount: Number(t.amount), basis: t.basis, unit_grams: t.unit_grams === null ? null : Number(t.unit_grams), source: "typical", reports: null, confidence: "medium", as_of: String(t.updated_at).slice(0, 10) });
  }

  // 4. AI estimate for the rest, in batches of 40, under the project-wide daily cap.
  const rest = keys.filter((k) => !found.has(k) && !skip.has(k));
  if (rest.length) {
    for (const k of rest.filter((k) => k.startsWith("b:") && !labels.get(k))) labels.set(k, await productLabel(k.slice(2)));
    for (const k of rest.filter((k) => !labels.get(k))) unknownWrites.push({ country, item_key: k, expires_at: expires(NO_LABEL_TTL) });
    const foods = rest.filter((k) => labels.get(k)).map((k) => ({ key: k, label: labels.get(k)! }));
    for (let i = 0; i < foods.length; i += AI_BATCH) {
      const { data: ok } = await admin.rpc("consume_price_ai");
      if (!ok) break;
      const batch = foods.slice(i, i + AI_BATCH);
      try {
        const est = await aiEstimate(country, currency, batch);
        for (const [k, p] of est) { found.set(k, p); writes.push({ country, item_key: k, currency, ...p, expires_at: expires(AI_TTL) }); }
        // Only after a successful AI answer: what it couldn't price is remembered as unknown.
        for (const f of batch) if (!est.has(f.key)) unknownWrites.push({ country, item_key: f.key, expires_at: expires(UNKNOWN_TTL) });
      } catch (e) { console.error("prices ai failed", (e as Error).message); }
    }
  }

  if (writes.length) {
    const { error } = await admin.from("price_cache").upsert(writes);
    if (error) console.error("prices cache write failed", error.code);
  }
  if (unknownWrites.length) {
    const { error } = await admin.from("price_unknown").upsert(unknownWrites);
    if (error) console.error("prices unknown write failed", error.code);
  }

  return json({
    currency,
    cache_seconds: CACHE_SECONDS,
    items: items.map((i) => {
      const p = found.get(i.key);
      if (!p) return { id: i.id, status: "unknown" };
      const o: Record<string, unknown> = { id: i.id, status: "ok", amount: p.amount, basis: p.basis, source: p.source, reports: p.reports, confidence: p.confidence, as_of: p.as_of };
      if (p.basis === "unit") o.unit_grams = p.unit_grams;
      return o;
    }),
  });
});
