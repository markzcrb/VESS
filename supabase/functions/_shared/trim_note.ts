// Short model notes shown under a photo estimate. The model is asked for under 160 characters;
// if it runs long, the note is cut at the last sentence end that fits, else at a word boundary with "…".

export const NOTE_LIMIT = 200;

export function trimNote(raw: unknown, limit = NOTE_LIMIT): string {
  const text = String(raw ?? "").replace(/\s+/g, " ").trim();
  if (text.length <= limit) return text;
  const head = text.slice(0, limit);
  // A sentence ends at . ! or ? followed by a space ("1.5 cups" is not an end).
  let sentenceEnd = -1;
  for (let i = head.length - 1; i > 0; i--) {
    if (".!?".includes(head[i]) && text[i + 1] === " ") { sentenceEnd = i; break; }
  }
  if (sentenceEnd > 0) return head.slice(0, sentenceEnd + 1);
  // Leave room for the ellipsis; cut at the last space so no word is split.
  const room = text.slice(0, limit - 1);
  const space = room.lastIndexOf(" ");
  const cut = (space > 0 ? room.slice(0, space) : room).replace(/[\s,;:–—-]+$/, "");
  return `${cut}…`;
}
