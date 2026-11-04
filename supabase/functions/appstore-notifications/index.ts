import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { verifyAppleJWS } from "../_shared/apple_jws.ts";

// App Store Server Notifications V2 for UMEVA+.
// Deploy with verify_jwt = false: Apple calls it without a Supabase token. Every request is
// authenticated by verifying Apple's signature on `signedPayload` (_shared/apple_jws.ts); anything
// unverified is ignored. v4: own WebCrypto chain check (the Apple library's can't run on Deno),
// checks bundle, environment and, for Production, the App Apple ID; logs why a payload was ignored.

const BUNDLE_ID = Deno.env.get("APP_BUNDLE_ID") ?? "app.umeva.ios";
const APP_APPLE_ID = Deno.env.get("APP_APPLE_ID") ? Number(Deno.env.get("APP_APPLE_ID")) : undefined;
const PRODUCTS = (Deno.env.get("PLUS_PRODUCT_IDS") ?? `${BUNDLE_ID}.plus.monthly,${BUNDLE_ID}.plus.annual`).split(",");

type Tx = { originalTransactionId?: string; productId?: string; bundleId?: string; appAccountToken?: string; expiresDate?: number; revocationDate?: number; environment?: string };

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("method_not_allowed", { status: 405 });
  let signedPayload: string | undefined;
  try { signedPayload = (await req.json()).signedPayload; } catch { return new Response("bad_json", { status: 400 }); }
  if (typeof signedPayload !== "string" || signedPayload.length > 100000) return new Response("bad_payload", { status: 400 });

  // deno-lint-ignore no-explicit-any
  let note: any;
  try { note = await verifyAppleJWS(signedPayload); } catch (e) {
    const m = (e as Error).message;
    if (m === "apple_roots_unavailable") { console.error("asn", m); return new Response("retry", { status: 503 }); }
    // Unverified: answer 200 so Apple doesn't retry forged traffic, and change nothing.
    console.error("asn unverified", m); return new Response("ok");
  }
  const d = note.data ?? {};
  if (d.bundleId !== BUNDLE_ID) { console.error("asn wrong bundle"); return new Response("ok"); }
  if (d.environment !== "Production" && d.environment !== "Sandbox") { console.error("asn environment", d.environment ?? ""); return new Response("ok"); }
  if (d.environment === "Production" && APP_APPLE_ID && d.appAppleId !== APP_APPLE_ID) { console.error("asn wrong app id"); return new Response("ok"); }

  const signedTx = d.signedTransactionInfo;
  if (!signedTx) { console.log("asn", note.notificationType, note.subtype ?? "", d.environment, "no transaction"); return new Response("ok"); }
  let t: Tx;
  try { t = await verifyAppleJWS(signedTx) as Tx; } catch (e) { console.error("asn tx unverified", (e as Error).message); return new Response("ok"); }
  if (t.bundleId !== BUNDLE_ID || !t.productId || !PRODUCTS.includes(t.productId) || !t.originalTransactionId) { console.error("asn wrong_product", t.productId ?? ""); return new Response("ok"); }

  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const row = {
    product_id: t.productId,
    environment: t.environment ?? d.environment,
    expires_at: t.expiresDate ? new Date(t.expiresDate).toISOString() : null,
    revoked_at: t.revocationDate ? new Date(t.revocationDate).toISOString() : null,
    updated_at: new Date().toISOString(),
  };
  const { data: existing } = await admin.from("subscriptions").select("user_id").eq("original_transaction_id", t.originalTransactionId).maybeSingle();
  if (existing) {
    await admin.from("subscriptions").update(row).eq("original_transaction_id", t.originalTransactionId);
  } else if (t.appAccountToken) {
    // First sight of this purchase: bind it to the account it was bought for, if that account exists.
    const { data: u } = await admin.auth.admin.getUserById(t.appAccountToken.toLowerCase());
    if (u?.user) await admin.from("subscriptions").insert({ original_transaction_id: t.originalTransactionId, user_id: u.user.id, ...row });
    else console.error("asn no account for token");
  } else {
    console.error("asn no appAccountToken");
  }
  console.log("asn", note.notificationType, note.subtype ?? "", t.environment ?? "");
  return new Response("ok");
});
