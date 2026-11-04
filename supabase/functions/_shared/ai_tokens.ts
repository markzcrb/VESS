// Anonymous daily totals of AI usage (public.ai_token_usage, migrations 20261104000200 and 0300): after a
// successful upstream call, one call and its token counts are added to today's row for the kind,
// provider and model. Nothing about the user, the messages, the photo or the answer is sent.
import { createClient } from "jsr:@supabase/supabase-js@2";

export type AIKind = "coach" | "photo" | "menu" | "chef" | "prices";
export type AIProvider = "gemini" | "anthropic";
export type TokenCounts = { input: number; output: number; cacheRead: number; cacheWrite: number };

/**
 * Token counts from a provider's response: Anthropic `usage`, Gemini `usageMetadata` (thinking counts as output).
 * Anthropic's input_tokens excludes cached input, which comes back as cache_read / cache_creation tokens.
 */
export function tokenCounts(provider: AIProvider, out: unknown): TokenCounts {
  const n = (v: unknown) => (typeof v === "number" && Number.isFinite(v) && v > 0 ? Math.round(v) : 0);
  const o = (out ?? {}) as Record<string, Record<string, unknown> | undefined>;
  if (provider === "anthropic") {
    const u = o.usage;
    return {
      input: n(u?.input_tokens), output: n(u?.output_tokens),
      cacheRead: n(u?.cache_read_input_tokens), cacheWrite: n(u?.cache_creation_input_tokens),
    };
  }
  const u = o.usageMetadata;
  return { input: n(u?.promptTokenCount), output: n(u?.candidatesTokenCount) + n(u?.thoughtsTokenCount), cacheRead: 0, cacheWrite: 0 };
}

/** Fire and forget: the answer never waits for it, and a failure is only logged. */
export function logTokens(kind: AIKind, provider: AIProvider, model: string, out: unknown): void {
  const t = tokenCounts(provider, out);
  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const done = (async () => {
    try {
      const { error } = await admin.rpc("log_ai_tokens", {
        p_kind: kind, p_provider: provider, p_model: model, p_in: t.input, p_out: t.output,
        p_cache_read: t.cacheRead, p_cache_write: t.cacheWrite,
      });
      if (error) console.error("log_ai_tokens failed", kind, error.message);
    } catch (e) {
      console.error("log_ai_tokens failed", kind, (e as Error).message);
    }
  })();
  // Keeps the instance alive until it's written, after the response has gone.
  (globalThis as { EdgeRuntime?: { waitUntil(p: Promise<unknown>): void } }).EdgeRuntime?.waitUntil(done);
}
