// Receipt scan: the model's items, cleaned before they leave the server.
// Only food and drink lines come back, each with name, quantity and unit.
// Lines that look like receipt bookkeeping (totals, tax, payment, change,
// loyalty, numbers only) are dropped even if the model returned them, so a
// price, card digits or a store line never reach the app.

export const MAX_ITEMS = 60;
export const MAX_NAME = 60;
export const MAX_QUANTITY = 10_000;
export const UNITS = ["piece", "g", "kg", "ml", "l", "pack"] as const;
export type ReceiptUnit = typeof UNITS[number];
export type ReceiptItem = { name: string; quantity: number | null; unit: ReceiptUnit | null };

// Words that mark a non-food line on a receipt (English, German, French,
// Spanish, Italian, Dutch, Slovak/Czech). Matched as whole words, any case.
const NON_FOOD = [
  "total", "subtotal", "sum", "summe", "gesamt", "zwischensumme", "tax", "vat", "mwst", "ust", "tva", "iva", "btw", "dph",
  "visa", "mastercard", "maestro", "amex", "card", "karte", "cash", "change", "rückgeld", "wechselgeld", "rendu",
  "payment", "paid", "zahlung", "betrag", "balance", "discount", "rabatt", "coupon", "voucher", "bonus", "points", "punkte",
  "loyalty", "deposit", "pfand", "receipt", "beleg", "kassenbon", "cashier", "kassierer", "kasse", "terminal",
  "tip", "trinkgeld", "refund", "storno", "celkom", "spolu", "zľava", "hotovosť", "karta",
];
const NON_FOOD_RE = new RegExp(`(^|[^\\p{L}])(${NON_FOOD.join("|")})(?=$|[^\\p{L}])`, "iu");

/** True when a name reads like a receipt line that isn't food: no letters, a run of digits (card, phone, date), or a bookkeeping word. */
export function looksNonFood(name: string): boolean {
  if (!/\p{L}{2,}/u.test(name)) return true;
  if (/\d{4,}/.test(name)) return true;
  if (/[€$£]|\b(eur|usd|czk|chf|gbp)\b/i.test(name)) return true;
  return NON_FOOD_RE.test(name);
}

/** The model's items, cleaned: at most 60, names trimmed to 60 characters, non-food lines dropped, quantity 0 < q ≤ 10 000 or null, unit from the list or null. */
export function sanitizeReceiptItems(raw: unknown): ReceiptItem[] {
  if (!Array.isArray(raw)) return [];
  const out: ReceiptItem[] = [];
  for (const entry of raw) {
    if (out.length >= MAX_ITEMS) break;
    if (!entry || typeof entry !== "object") continue;
    const e = entry as Record<string, unknown>;
    const name = String(e.name ?? "").replace(/\s+/g, " ").trim().slice(0, MAX_NAME).trim();
    if (!name || looksNonFood(name)) continue;
    const q = Number(e.quantity);
    const quantity = e.quantity != null && Number.isFinite(q) && q > 0 ? Math.min(Math.round(q * 100) / 100, MAX_QUANTITY) : null;
    const unit = (UNITS as readonly string[]).includes(String(e.unit)) ? e.unit as ReceiptUnit : null;
    out.push({ name, quantity, unit });
  }
  return out;
}

/** A short BCP-47 tag ("en", "de-AT", "zh-Hans-CN"), else "en": never put unchecked client text into a prompt. */
export function safeLocale(raw: unknown): string {
  const s = String(raw ?? "");
  return /^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}$/.test(s) ? s : "en";
}
