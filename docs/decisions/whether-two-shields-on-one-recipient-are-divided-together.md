# Whether two shields on one recipient are divided together

- **Question**: Two Healing Salves protect alice and two Hill Giants hit her at
  once, so she divides each 3 over 3 and 3. May both go to one Giant? With
  Furnace of Rath, may both go to one Giant's 6? And if Circle of Protection:
  Red takes the hit a shield was given to, what of the shield?
- **Rules**: CR 615.7, 616.1, 616.1f; CR of 2026-11-06. Angel of Salvation's
  ruling (2021-03-19) has the player choose, for each shield, which source's
  damage it prevents. A shield prevents each 1 damage until it is at 0, so
  neither may leave one unspent while damage it covers is dealt.
- **Decision**: The divisions are made one after another, each of what the
  earlier ones leave of the damage as proposed, so both can't be given to one
  Giant's 3, though a later doubling makes it 6. Points still unspent once the
  batch has settled apply again to the damage left (CR 616.1f), divided as
  before; so do a counted redirect's, a permanent's counters and what is left
  of a ceiling spanning recipients.
- **Rejected**: Dividing each as if alone: two shields given one hit leave the
  other its damage. Dividing the damage as doubled: it depends on CR 616.1
  choices not yet made
  (`docs/decisions/whether-a-ceiling-divided-across-recipients-meets-damage-a-replacement-adds.md`).
  Leaving out a hit another row could take whole: which applies first there is
  the player's choice, and the shield applied first keeps the Circle's use.
- **Site**: `Parun.Engine.Replacement.askAllocation`, proved by the scenarios
  `two-healing-salves-on-one-player-stop-two-hill-giants`,
  `a-second-shield-divides-only-what-the-first-leaves`,
  `two-healing-salves-dont-both-meet-one-giants-doubled-damage` and
  `rock-hydras-counters-and-its-shield-divide-one-double-block-together`; and
  `Parun.Engine.Event.Deal.reopened`, by
  `a-shield-circle-of-protection-red-left-unspent-stops-the-other-giant`,
  `a-second-shields-surplus-meets-damage-furnace-of-rath-adds`,
  `a-shield-left-unspent-meets-the-rest-of-the-hit-eye-for-an-eye-answered`,
  `harms-way-left-unspent-on-a-player-redirects-a-creatures-damage` and
  `cover-of-winter-left-unspent-on-you-stops-more-of-your-blockers-damage`.
- **Issue**: #15256.
