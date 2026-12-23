# Coach: reference pass

Pass at 5c38bd8 on `design-overhaul`. I viewed `Redesign/References/coach/chat-bubbles.jpg` (1206 × 848, dark) at full size and measured it in pixels. It is 3x, like the simulator captures, so 3 px = 1 pt and the two can be compared 1:1.

- **Fixture:** `-uiTesting -appearance system -seedSampleData -aiMock -captureCoach [chat|typing|error]`. `-captureCoachScroll N` scrolls message N to the top. DEBUG only. The messages go straight into the in-memory store, and the typing and error states are set directly, so nothing is sent.
- **Conversation:**
  - two questions, then two answers;
  - an answer with a 7-day protein chart;
  - an answer with the Sleep today card;
  - a long answer with a list, bold "estimates" and italics;
  - the typing and error captures end on one more question.
  - All of it is pescatarian and nut-free.
- **Before:** `Redesign/Captures/overhaul-coach/before/{chat-top,chat-end,typing,error}-{dark,light,ax5}.png` (AX5 is dark), plus `today-dark.png`.
- **Compare:** `Redesign/Captures/overhaul-coach/compare/coach.png`. It shows the reference on the left at 1:1, then ours: chat top (dark), chat end (dark), chat top (light) and chat top (AX5).

## What the reference shows (measured)

| Property | Reference | Ours before |
|---|---|---|
| Sides | User on the right, the other side on the left. Both sides are bubbles. | The user is a bubble on the right. Coach is plain text across the full width, with a "∿ COACH" caps label above every answer. |
| Shape | One shape for both sides. A single-line bubble is 44 pt tall with a 22 pt radius, which makes it a capsule. | The user bubble has a 16 pt radius (`VESSRadius.control`). Coach has no shape. |
| Padding | 15 pt horizontal, 11 pt vertical (17 pt text, 22 pt line). | 16 pt horizontal, 12 pt vertical (`md`/`sm`), which makes a 46 pt single line. |
| Colours (dark) | User #313330 on #101010, light text. The other side is #E4E8EB with dark text. | User is `fill` (#1E2123) with `text`. Coach is `text` on the background. |
| Max width | The left bubbles are 262 pt and 210 pt wide; they hug their text. The user bubble is 283 pt. | The user bubble hugs its text and keeps 48 pt free on the left (`huge`). Coach is full width. |
| Grouping | Two bubbles from one sender sit 10 pt apart. The crop shows only one sender change (user → other), also about 10 pt apart. | Every message is 24 pt apart (`xl`), whoever sent it. |
| Tail | A small tail on the user bubble at the bottom right. It reaches about 9 pt past the bubble's edge, level with its bottom. The other side has none. | None. |
| Timestamp | "01:46 AM" in small grey text, about 8 pt under the last bubble of the group, aligned to that side's text. | None. |
| Side margins | 16 pt on the left. The user bubble ends 24 pt from the right edge; its tail ends 15 pt from it. | 20 pt on both sides (`screenInset`). |

## How the rest sits in the system

The reference shows only text bubbles. Everything else here is our own call and keeps the existing behaviour.

| Element | Now | Proposal |
|---|---|---|
| Long answer with a list | Plain paragraphs and bullet lists (`CoachAnswer`). | The text goes in one Coach bubble, with paragraphs and the hanging bullets kept inside it. Bold and italic stay. |
| CoachChart (7d / 30d) | A full-width card inside the answer. | It stays a full-width card and is **not** put inside a bubble, because a card inside a bubble would mean two surfaces. It sits between the answer's bubbles at the tight group gap, so it reads as part of the same turn. |
| Today card (`CoachTodayCard`, the only embedded card) | A full-width card. | The same as the chart. |
| "∿ COACH" label | Above every answer. | Shown once above each Coach group, which is one turn. It still names who is speaking before every turn, so the label is not lost. |
| Typing | "∿ COACH" with three dots on the background. | The label, then the three dots inside a Coach bubble, the way the next answer will appear. `coach.thinking` stays. |
| Error | Warning text and a quick "Try again" button. | Unchanged. This is the app's state, not a message, so it gets no bubble. |
| Disclosures | The footer reads "Coach can make mistakes. Check anything important." When the plan is known, it reads "N questions left today · … Coach can make mistakes." The settings sheet has the processor line and "What Coach sees". | Unchanged in size, place and wording. |
| Greeting line | Plain bodyM text above the conversation. | Unchanged. It is not a message. |

## Proposed fixes

1. **One bubble component, `VESSChatBubble`.**
   - One shape and one set of padding for both sides:
     - radius 22, scaled with Dynamic Type and capped at 1.5x so long AX5 bubbles don't cut into their text;
     - padding 15 × 11.
   - It hugs its text. The side opposite the sender keeps 48 pt free (`huge`).
   - The user side uses `fill` / `text` in both modes. This is the reference's quiet dark grey, and it is what the user bubble uses today.
   - Coach in dark uses `accentFill` / `onAccent`, the reference's light bubble with dark text.
   - Coach in light uses `card` / `text`: a white bubble on the warm background, the usual card contrast. An ink bubble for long answers would be very heavy.
   - Only existing palette tokens are used; no colour assets are added.
   - Coach text inherits the bubble's foreground, so `CoachAnswer` no longer sets `text` itself.
2. **Grouping.**
   - Consecutive messages from one sender form a group.
   - Inside a group, gaps are 10 pt (a new token, `VESSBubble.groupGap`).
   - Between groups, gaps stay 24 pt (`xl`). This is what the brief asks for; the reference crop shows 10 pt even at a sender change.
   - The grouping is a pure function, not view logic.
3. **Tail.** The last bubble of a user group gets a small tail at the bottom right, drawn in the same fill as the bubble. Coach bubbles get none.
4. **Timestamps.**
   - One caption line in `tertiaryText` under each group, aligned to its side. It shows the time of the group's last message.
   - Today it is the time only (`VESSFormat.time`). An earlier day also gets the date, formatted as one localised date-time.
   - VoiceOver reads it as its own element.

Side margins stay 20 pt (`screenInset`), the app-wide grid, rather than the reference's 16 / 24.

## Status after the fixes

Commits on `design-overhaul`:

- 57a90ad: the bubble;
- 16d7f42: grouping;
- 2ff2c77: the tail;
- 1c88aff: the times.

Review fixes (round 6):

- f69c0cc: VoiceOver sender and "Sent" times;
- ced6350: scroll to a new turn's label;
- e0ac3ad: time-based grouping;
- fbd7210: a new group fades in as one;
- 06b6122: the radius and tail are clamped at a capsule;
- 9f6b72b: the Light user bubble and the chat colour names;
- 1174ab5: the fixture only runs in memory, from 09:30.

After: `Redesign/Captures/overhaul-coach/after/{chat-top,chat-end,typing,error}-{dark,light,ax5}.png` and `today-dark.png`. Compare: `compare/coach-after.png`. The reference is on the left at 1:1. Ours: chat top and chat end (dark), chat top and chat end (light), typing (AX5), and error (light). The fixture now starts at 09:30, with two questions 11 minutes apart.

| Property | Status | Notes |
|---|---|---|
| Both sides are bubbles, one shape | Changed | `VESSChatBubble`, used for the user, Coach and typing. |
| Radius / padding | Changed | Radius 22 (scales with Dynamic Type, capped at 1.5x), padding 15 × 11, which gives a 44 pt line. |
| Colours | Changed | The colours have chat names: `VESSColor.bubbleUser`, `bubbleCoach` and `onBubbleCoach`. They alias existing assets, so a CTA change doesn't recolour the chat. Dark: Coach is the `accentFill` ink with `onAccent` text (#EDEEEA), as in the reference. The user keeps `fill`, which is darker than the reference's #313330, so the user bubble is quieter. Light: Coach is a white `card`. **Fixed:** the user bubble is now the `divider` ink (8 % black), measured at 1.18:1 against the screen behind it in the capture. `fill` was about 1.05:1. |
| Max width / alignment | Changed | Bubbles hug their text, 48 pt is kept free opposite, and the user's bubbles end 24 pt from the edge with the tail at 15 pt, as in the reference. The left edge stays at 20 pt (`screenInset`), not the reference's 16 pt. |
| Grouping | Changed | 10 pt inside a group and 24 pt between groups. A new group starts at a change of sender, after a pause of more than 10 minutes (`CoachMessageGroup.maxGap`), or on a new day, so a group's time never stands for much earlier messages. **Still differs:** the reference crop shows 10 pt at a sender change too; the brief asked for more. |
| Tail | Changed | On the last bubble of each user group only. |
| Timestamps | Changed | One caption per group, in `tertiaryText`, aligned to that side's text. It shows the date too on an earlier day. **Still differs:** our caption is a little smaller than the reference's (about 15 pt), and it grows with Dynamic Type. |
| "∿ COACH" label | Changed | Once per Coach group instead of once per answer. **Still differs:** the reference has no label. We keep it so that every AI turn is named. |
| Charts, today card | Kept, re-placed | Full-width cards between Coach's bubbles at the 10 pt group gap, not inside a bubble. |
| Long answer, lists | Changed | In one bubble. Bullets use `.secondary` of the bubble's ink, and bold and italic are kept. |
| Typing | Changed | Three dots in a Coach bubble under the label. `coach.thinking` is unchanged. |
| Error | Same | Warning text and "Try again". It is not a message, so it has no bubble. |
| Footer disclosure, settings copy | Same | Same wording, size and place. |
| Today | Same | No shared component (Today only has the Coach icon button). `today-dark.png` before and after is pixel-identical below the status bar. |
| VoiceOver | Changed | The user's bubbles read "You: …". An answer's first text reads "Coach: …"; an answer that opens with a chart has no prefix. A group's time reads "Sent 9:41 AM". The bullets and the visual COACH label are hidden. No visible disclosure changed. New keys: "Coach: %@" and "Sent %@". |
