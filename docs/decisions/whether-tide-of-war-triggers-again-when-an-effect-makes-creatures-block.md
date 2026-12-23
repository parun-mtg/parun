# Whether Tide of War triggers again when an effect makes creatures block

- **Question**: Sorrow's Path removes two blocking creatures from combat and
  has each block what the other was blocking. Tide of War triggers "whenever
  one or more creatures block", and its ruling says it "triggers only once
  each combat and only if at least one blocker is declared". Does the exchange
  trigger it again, and how often?
- **Rules**: CR 509.3a, 603.2c, 608.2f; Tide of War's ruling of 2004-12-01 and
  Sorrow's Path's of 2009-10-01; CR of 2026-11-06.
- **Decision**: Once more. Both creatures become blockers as the result of an
  effect, not having been blocking at that time, which CR 509.3a makes
  "blocks", and they do so in one action, so they are one trigger event.
  Balduvian Warlord and False Orders, having one creature block anew, add one
  trigger the same way.
- **Rejected**: No further trigger, reading Tide of War's ruling strictly. It
  describes a combat with one declaration, CR 509.3a has effects trigger
  "blocks", and the later Sorrow's Path ruling has abilities that already
  triggered this combat trigger again. One trigger per creature: "one or more"
  counts the event, not its creatures (CR 603.2c).
- **Site**: `Parun.Engine.Combat`'s `exchangeBlocks`, proved by
  `data/scenarios/card-trigger/tide-of-war-triggers-once-when-sorrows-path-has-two-creatures-block-anew.json`.
- **Issue**: #14844.
