# Whether one choice between damage replacements covers simultaneous damage

- **Question**: Two attackers damage alice at once, and Pariah and Force
  Bubble, or two Palisade Giants, could each take it. Does she choose once for
  all of it, or once per attacker, splitting it?
- **Rules**: CR 510.2, 616.1, 616.1f, 700.1; CR of 2026-11-06. Rulings settle
  two of a kind: Gideon's Sacrifice (2019-05-03), Pariah (2024-04-12), Force
  Bubble (2004-10-04), Soul Echo (2004-10-04). Palisade Giant's (2012-10-01)
  and Ancient Adamantoise's (2025-06-06) speak of one source's damage only, and
  none speaks of two different wordings.
- **Decision**: Once, between any two effects worded "if damage would be dealt"
  or "all damage that would be dealt". The one chosen takes every hit it
  reaches, damage to you and to your permanents together where it names both;
  a hit it doesn't reach still meets the other. An effect worded "if a source
  would deal damage" (Nine Lives) is a choice for each source, one speaking of
  one damaged creature (Vigor) a choice for each creature, and a "may" keeps its
  own answers. A shield counter (CR 122.1c) is one of these effects. A
  prevention chosen for damage that can't be prevented (CR 615.12) applies to
  every hit, and the effect chosen after it then meets them all.
- **Rejected**: Once per attacker: the text of each effect defines the event it
  looks for (CR 700.1), here everything dealt at once, so the first applied
  leaves the second nothing to modify (CR 616.1f). One choice only for two
  copies: Pariah's and Palisade Giant's texts take the damage alike.
- **Site**: `Parun.Engine.Replacement.withoutPassedOver`, proved by the
  scenarios "two-pariahs-cannot-split-damage-two-attackers-deal-at-once",
  "two-gideons-sacrifices-are-one-choice-for-a-player-and-their-creature",
  "force-bubble-beside-pariah-is-one-choice-for-simultaneous-combat-damage",
  "two-palisade-giants-ask-once-and-the-damage-ends-on-the-one-applied-last",
  "nine-lives-beside-pariah-is-a-choice-for-each-source",
  "two-vigors-are-a-choice-for-each-damaged-creature",
  "a-shield-counter-chosen-over-palisade-giant-prevents-both-simultaneous-hits"
  and
  "angel-of-suffering-chosen-before-pariah-mills-for-every-unpreventable-hit".
- **Issue**: #14769, #15005.
