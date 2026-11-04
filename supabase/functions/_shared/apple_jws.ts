// Verifies Apple-signed JWS (StoreKit 2 transactions, App Store Server Notifications V2) with WebCrypto.
// The official library's chain check relies on Node's X509Certificate, which Deno's Node layer doesn't
// fully support, so real (Sandbox/Production) signatures always failed there.
// Checks, as Apple documents: ES256 header with a 3-certificate x5c chain; the root is byte-identical to
// an Apple root CA fetched from apple.com; leaf signed by intermediate, intermediate by root; the Apple
// marker extensions on leaf (1.2.840.113635.100.6.11.1) and intermediate (1.2.840.113635.100.6.2.1);
// both valid at the payload's signedDate; and the JWS signature with the leaf key.
// Not done: Apple's online revocation (OCSP) check.
import * as x509 from "npm:@peculiar/x509@1.14.3";
import { compactVerify, importX509 } from "npm:jose@5.10.0";

x509.cryptoProvider.set(crypto);

const LEAF_OID = "1.2.840.113635.100.6.11.1";
const INTERMEDIATE_OID = "1.2.840.113635.100.6.2.1";
const ROOT_URLS = [
  "https://www.apple.com/certificateauthority/AppleRootCA-G3.cer",
  "https://www.apple.com/certificateauthority/AppleRootCA-G2.cer",
];

let roots: Uint8Array[] | null = null;
export async function appleRootDER(): Promise<Uint8Array[]> {
  if (roots) return roots;
  const out: Uint8Array[] = [];
  for (const u of ROOT_URLS) {
    try {
      const r = await fetch(u);
      if (r.ok) out.push(new Uint8Array(await r.arrayBuffer()));
      else console.error("apple root fetch", u.split("/").pop(), r.status);
    } catch (e) { console.error("apple root fetch", u.split("/").pop(), (e as Error).message); }
  }
  if (!out.length) throw new Error("apple_roots_unavailable");
  roots = out;
  return out;
}

function b64urlToBytes(s: string): Uint8Array {
  const b = s.replace(/-/g, "+").replace(/_/g, "/").padEnd(Math.ceil(s.length / 4) * 4, "=");
  return Uint8Array.from(atob(b), (c) => c.charCodeAt(0));
}
function b64ToBytes(s: string): Uint8Array {
  return Uint8Array.from(atob(s), (c) => c.charCodeAt(0));
}
function same(a: Uint8Array, b: Uint8Array) {
  if (a.length !== b.length) return false;
  for (let i = 0; i < a.length; i++) if (a[i] !== b[i]) return false;
  return true;
}

export class AppleJWSError extends Error {}

// deno-lint-ignore no-explicit-any
export async function verifyAppleJWS(jws: string, rootsDer?: Uint8Array[]): Promise<any> {
  const rs = rootsDer ?? await appleRootDER();
  const parts = jws.split(".");
  if (parts.length !== 3) throw new AppleJWSError("not_jws");
  let header: { alg?: string; x5c?: string[] };
  try { header = JSON.parse(new TextDecoder().decode(b64urlToBytes(parts[0]))); } catch { throw new AppleJWSError("bad_header"); }
  if (header.alg !== "ES256") throw new AppleJWSError("alg");
  if (!Array.isArray(header.x5c) || header.x5c.length !== 3) throw new AppleJWSError("chain_length");

  const der = header.x5c.map(b64ToBytes);
  const [leaf, inter, root] = der.map((d) => new x509.X509Certificate(d));
  if (!rs.some((r) => same(r, der[2]))) throw new AppleJWSError("root_not_apple");
  if (!(await inter.verify({ publicKey: root.publicKey, signatureOnly: true }))) throw new AppleJWSError("intermediate_signature");
  if (!(await leaf.verify({ publicKey: inter.publicKey, signatureOnly: true }))) throw new AppleJWSError("leaf_signature");
  if (!leaf.getExtension(LEAF_OID)) throw new AppleJWSError("leaf_oid");
  if (!inter.getExtension(INTERMEDIATE_OID)) throw new AppleJWSError("intermediate_oid");

  const key = await importX509(leaf.toString("pem"), "ES256");
  let payload: Uint8Array;
  try { ({ payload } = await compactVerify(jws, key)); } catch { throw new AppleJWSError("jws_signature"); }
  // deno-lint-ignore no-explicit-any
  const p: any = JSON.parse(new TextDecoder().decode(payload));

  const at = new Date(typeof p.signedDate === "number" ? p.signedDate : Date.now());
  for (const c of [leaf, inter, root]) {
    if (at < c.notBefore || at > c.notAfter) throw new AppleJWSError("certificate_dates");
  }
  return p;
}
