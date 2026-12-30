// deno test supabase/functions/_shared/trim_note_test.ts
import { assertEquals } from "jsr:@std/assert@1";
import { trimNote } from "./trim_note.ts";

Deno.test("short notes pass through, whitespace collapsed", () => {
  assertEquals(trimNote("  Portion  looks large. "), "Portion looks large.");
  assertEquals(trimNote(undefined), "");
});

Deno.test("long notes end at the last full sentence within the limit", () => {
  assertEquals(trimNote("Rice looks cooked. Sauce is a guess and may add more", 30), "Rice looks cooked.");
  assertEquals(trimNote("Is that butter? Hard to tell from this angle", 25), "Is that butter?");
  assertEquals(trimNote("About 1.5 cups of rice, maybe more", 20), "About 1.5 cups of…");
});

Deno.test("without a sentence end, cut at a word boundary with an ellipsis", () => {
  const out = trimNote("the sauce on the pasta could be cream based or tomato based", 30);
  assertEquals(out, "the sauce on the pasta could…");
  assertEquals(out.length <= 30, true);
});

Deno.test("a single long word is cut hard with an ellipsis", () => {
  assertEquals(trimNote("x".repeat(40), 10), `${"x".repeat(9)}…`);
});
