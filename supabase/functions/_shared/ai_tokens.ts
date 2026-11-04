// Anonymous daily totals of AI usage (public.ai_token_usage, migration 20261104000200): after a
// successful upstream call, one call and its token counts are added to today's row for the kind,
// provider and model. Nothing about the user, the messages, the photo or the answer is sent.
import { createClient } from "jsr:@supabase/supabase-js@2";

export type AIKind = "coach" | "photo" | "menu" | "chef" | "prices";
export type AIProvider = "gemini" | "anthropic";

/** Token counts from a provider's response: Anthropic `usage`, Gemini `usageMetadata` (thinking counts as output). */
export function tokenCounts(provider: AIProvider, out: unknown): { input: number; output: number } {
  const n = (v: unknown) => (typeof v === "number" && Number.isFinite(v) && v > 0 ? Math.round(v) : 0);
  const o = (out ?? {}) as Record<string, Record<string, unknown> | undefined>;
  if (provider === "anthropic") {
    return { input: n(o.usage?.input_tokens), output: n(o.usage?.output_tokens) };
  }
  const u = o.usageMetadata;
  return { input: n(u?.promptTokenCount), output: n(u?.candidatesTokenCount) + n(u?.thoughtsTokenCount) };
}

/** Fire and forget: the answer never waits for it, and a failure is only logged. */
export function logTokens(kind: AIKind, provider: AIProvider, model: string, out: unknown): void {
  const { input, output } = tokenCounts(provider, out);
  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const done = (async () => {
    try {
      const { error } = await admin.rpc("log_ai_tokens", { p_kind: kind, p_provider: provider, p_model: model, p_in: input, p_out: output });
      if (error) console.error("log_ai_tokens failed", kind, error.message);
    } catch (e) {
      console.error("log_ai_tokens failed", kind, (e as Error).message);
    }
  })();
  // Keeps the instance alive until it's written, after the response has gone.
  (globalThis as { EdgeRuntime?: { waitUntil(p: Promise<unknown>): void } }).EdgeRuntime?.waitUntil(done);
}
