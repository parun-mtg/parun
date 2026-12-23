# Whether Animate Dead can enchant a creature card returning beside it

- **Question**: Replenish returns Animate Dead ("Enchant creature card in a
  graveyard") together with Fang of Shigeki, an enchantment creature, the only
  creature card in a graveyard. May Animate Dead's controller choose Fang's
  card as what it enchants?
- **Rules**: CR 303.4f, 303.4g, 608.2f; CR of 2026-11-06. The rulings on
  Daybreak Coronet (2018-12-07) and Retether (2007-02-01) judge a host before
  any of the group moves, and speak only of hosts that stay where they are.
- **Decision**: No. The card leaves the graveyard in the event Animate Dead
  enters in, so there is no such card for it to enter attached to, whichever of
  the two the engine moves first. With no other host Animate Dead stays in the
  graveyard.
- **Rejected**: Yes, since the card is in the graveyard before the event.
  Animate Dead would enter attached to nothing and go back to the graveyard
  (CR 704.5m), which only a "whenever an enchantment enters" ability sees
  (Historian's Boon).
- **Site**: `Parun.Engine.Attach`'s `hostStands`, proved by the scenarios
  `aura/cr-303-4f-animate-dead-returned-with-the-only-creature-card-has-nothing-to-enchant`
  and
  `aura/cr-303-4f-animate-dead-returned-after-the-only-creature-card-has-nothing-to-enchant`,
  and for a copy of it by
  `aura/cr-303-4g-a-copy-of-animate-dead-returned-before-the-only-creature-card-stays-in-the-graveyard`.
- **Issue**: #14658, #14979.
