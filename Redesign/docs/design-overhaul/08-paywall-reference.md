# 08 · Paywall against its references

References: `Redesign/References/paywall/trial-timeline.webp` (first screen with a trial) and
`plan-cards.webp` (plan cards and the "Everything in free plus" checklist). We take structure
and hierarchy from them, not their colours, photo or copy.

Captures: `Redesign/Captures/paywall-reference/{before,after}/` (`-capturePaywall`, plus
`-plusTrialUsed` for no trial and `-plusSubscribed` for a subscriber; Dark, Light, Dark AX5).

## Differences found (before)

| # | Reference | Ours before |
|---|---|---|
| 1 | Title "Start your free trial" first | Editorial headline "Coach, Chef and photo estimates, every day." plus a sub-line, in every state |
| 2 | Three-step timeline right under the title, an icon per step: Today / In N days (reminder) / In N days (charged) | Timeline below the plans and the Compare link, off the first screen; dots instead of icons; steps read "Day N" |
| 3 | Plan cards directly after the timeline | Feature list (4 rows) between the headline and the plans |
| 4 | Price large with a small "/mo" suffix, "Billed monthly / annually" under it | Price large without a period suffix; under it "7 days free, then 39,99 € a year" and the per-month figure |
| 5 | Selected card outlined, with a check | Same (outline + check). Kept |
| 6 | "No payment now" above the button (trial only) | Missing |
| 7 | One button, then one plain line: "3 days free, then 89,99 €/year" | One button, then a three-line renewal paragraph |
| 8 | "Everything in free plus" checklist with check icons, below the plans | Feature list with feature icons above the plans, no heading |
| 9 | (not shown) | Compare link is a small centred caption |
| 10 | — | AX5: headline, sub-line and list fill three screens before the first plan card |

Not taken from the references: the photo hero, colours, urgency wording, the weekly plan and the
"SAVE 78%" figure (ours comes from StoreKit prices).

## Target order

With a trial: title "Start your free trial" → timeline (Today · In N days · In N days; the
reminder step only when `reminders.canRemind`) → two plan cards → "No payment now" → button →
one plain line "N days free, then <price>/<period>" → scroll: "Everything in Free, plus"
checklist with the real daily limits (`UMEVAPlusLimits.plus`) → Compare row → renewal terms,
Terms, Privacy.

Without a trial: current headline, no timeline, no "No payment now"; otherwise the same.

Subscribed: current headline, plans, the disabled "You have UMEVA+" button, Manage subscription.

The full renewal terms (App Review 3.1.2) stay on the screen; the plain line is a summary, not a
replacement.

## After

Done (6e82551, 82ab55b, 05d8970): items 1–4 and 6–10. With a trial the first screen reads title →
timeline (lock.open / bell or calendar / checkmark.seal) → plans → No payment now → button →
"7 days free, then 39,99 € a year. Renews automatically." Plan cards show "39,99 € /year" and
"Billed yearly". Below: "Everything in Free, plus" checklist, Compare as a card row, the full
renewal terms, Terms, Privacy.

Still different, for Mark:
- The full renewal terms and Terms/Privacy now sit at the end of the scroll; the pinned line
  carries price, period and auto-renewal.
- Without reminder permission the middle step is a calendar with "Cancel anytime in Settings
  before day 7" (existing copy; inaccurate against the 24-hour rule).
- At AX5 the title and timeline take about 1.5 screens before the first plan card.
- A subscriber's cards still show the trial wording (only reachable via the DEBUG flag).

Compare images: `Redesign/Captures/paywall-reference/compare/trial-dark.png` (reference,
before, after), `states.png`, `after-fix.png`.
