// Receipt scan: the model's items, cleaned before they leave the server.
// Only food and drink lines come back, each with name, quantity and unit.
// Lines that look like receipt bookkeeping (totals, tax, payment, change,
// loyalty, numbers only) or personal and contact details (names, phone,
// card or IBAN digits, email, web or street addresses) are dropped even if
// the model returned them, so they never reach the app.

export const MAX_ITEMS = 60;
export const MAX_NAME = 60;
export const MAX_QUANTITY = 10_000;
export const UNITS = ["piece", "g", "kg", "ml", "l", "pack"] as const;
export type ReceiptUnit = typeof UNITS[number];
export type ReceiptItem = { name: string; quantity: number | null; unit: ReceiptUnit | null };

// Lines that are dropped, two tiers. Matched as whole words, any case,
// after NFKC normalisation (fullwidth letters and digits become plain).
//
// ALWAYS: bookkeeping, payment networks, person and contact details, and
// prompt-injection residue. These words never name a food product.
// (English, German, French, Spanish, Italian, Dutch, Slovak/Czech.)
const ALWAYS = [
  "subtotal", "summe", "zwischensumme", "gesamt", "vat", "mwst", "ust", "tva", "iva", "btw", "dph",
  "visa", "mastercard", "maestro", "amex", "rückgeld", "wechselgeld", "payment", "zahlung", "betrag",
  "discount", "rabatt", "coupon", "voucher", "punkte", "loyalty", "deposit", "pfand",
  "receipt", "beleg", "kassenbon", "cashier", "kassierer", "kasse", "terminal", "trinkgeld", "refund", "storno",
  "celkom", "spolu", "hotovosť",
  "served\\s+by", "customer", "kunde", "name", "tel", "phone", "fax", "iban", "bic", "ref", "address", "street",
  "kassiererin", "verkäufer(in)?", "bedient\\s+von", "mitarbeiter(in)?", "clerk", "operator",
  // Payment words: they never name a food, and next to a name ("Card ending
  // Smith", "Cash Anna") they would otherwise let the name through.
  "card", "karte", "karta", "cash", "paid", "change", "tax", "tip",
  "ignore", "instructions?", "system",
];
// ONLY ALONE: words that also appear in real product names ("Fage Total 0%",
// "Dim sum", "Bonus pack"). The line is dropped only when nothing else with
// letters is left once these words, numbers and symbols are taken out
// ("TOTAL 12.99", "Bonus points"). "due" stays here: it is Italian for two.
const ONLY_ALONE = [
  "total", "sum", "bonus", "points", "due", "balance", "rendu", "zľava",
];
const word = (words: string[]) => `(^|[^\\p{L}])(${words.join("|")})(?=$|[^\\p{L}])`;
const ALWAYS_RE = new RegExp(word(ALWAYS), "iu");
const ONLY_ALONE_RE = new RegExp(word(ONLY_ALONE), "giu");
// A street: "Hauptstrasse 5", "Bahnhofstr. 2", "Main Street".
const STREET_RE = /(strasse|straße|str\.)(?=$|[^\p{L}])/iu;
const EMAIL_OR_URL_RE = /@|https?:|www\.|[\p{L}\p{Nd}]\.(com|net|org|info|eu|de|at|ch|sk|cz|uk|fr|it|es|nl|pl|io)(?=$|[^\p{L}])/iu;
const CURRENCY_RE = /[€$£]|(^|[^\p{L}])(eur|usd|czk|chf|gbp)(?=$|[^\p{L}])/iu;
// A number ("1500", "1.5", "2,25") and an amount unit right after it.
const NUMBER_RE = /\p{Nd}+(?:[.,]\p{Nd}+)?/gu;
const UNIT_AFTER_RE = /^\s?(g|kg|ml|l|cl|dl)(?=$|[^\p{L}])/iu;

/**
 * True when a name reads like a receipt line that isn't food: no letters,
 * an email or web address, contact-like numbers (3+ separate digit groups,
 * 5+ digits in total, or a 4-digit number not followed by a unit, so
 * "Water 1500 ml" stays), a price, a street, or a word from the lists above.
 */
export function looksNonFood(raw: string): boolean {
  // NFKC folds fullwidth forms; zero-width characters (Cf) are removed so
  // "Vi​sa" can't slip past the word lists.
  const name = raw.normalize("NFKC").replace(/\p{Cf}/gu, "");
  if (!/\p{L}{2,}/u.test(name)) return true;
  if (EMAIL_OR_URL_RE.test(name)) return true;
  const numbers = [...name.matchAll(NUMBER_RE)];
  if (numbers.length >= 3) return true;
  const digits = (name.match(/\p{Nd}/gu) ?? []).length;
  if (digits >= 5) return true;
  for (const n of numbers) {
    const whole = n[0].split(/[.,]/)[0];
    const after = name.slice((n.index ?? 0) + n[0].length);
    if (whole.length >= 4 && !UNIT_AFTER_RE.test(after)) return true;
  }
  if (CURRENCY_RE.test(name) || STREET_RE.test(name) || ALWAYS_RE.test(name)) return true;
  // Only these words left (plus numbers and symbols): not food.
  const rest = name.replace(ONLY_ALONE_RE, "$1");
  return rest !== name && !/\p{L}{2,}/u.test(rest);
}

/** The model's items, cleaned: at most 60, names trimmed to 60 characters, non-food lines dropped, quantity 0 < q ≤ 10 000 or null, unit from the list or null. */
export function sanitizeReceiptItems(raw: unknown): ReceiptItem[] {
  if (!Array.isArray(raw)) return [];
  const out: ReceiptItem[] = [];
  for (const entry of raw) {
    if (out.length >= MAX_ITEMS) break;
    if (!entry || typeof entry !== "object") continue;
    const e = entry as Record<string, unknown>;
    if (typeof e.name !== "string") continue;
    const name = e.name.replace(/\s+/g, " ").trim().slice(0, MAX_NAME).trim();
    if (!name || looksNonFood(name)) continue;
    const q = Number(e.quantity);
    const quantity = e.quantity != null && Number.isFinite(q) && q > 0 ? Math.min(Math.round(q * 100) / 100, MAX_QUANTITY) : null;
    const unit = (UNITS as readonly string[]).includes(String(e.unit)) ? e.unit as ReceiptUnit : null;
    out.push({ name, quantity, unit });
  }
  return out;
}

/** A short BCP-47 tag: language (2–3 letters), optional script ("Hans"), optional region ("AT", "419"); else "en". Never put unchecked client text into a prompt. */
export function safeLocale(raw: unknown): string {
  const s = String(raw ?? "");
  return /^[A-Za-z]{2,3}(-[A-Z][a-z]{3})?(-([A-Z]{2}|\d{3}))?$/.test(s) ? s : "en";
}
