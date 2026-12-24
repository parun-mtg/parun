# Whether a card that has moved still intensifies

- **Question**: Summitfest Closing Ceremony's covercast says "this card
  intensifies", from any zone. If the card changes zones after the ability
  triggers and before it resolves, does it still intensify?
- **Rules**: CR 400.7, 400.7e, 611.2c; no rule names intensify, and no ruling
  covers this; CR of 2026-11-06.
- **Decision**: No. The card is a new object with no relation to the one that
  triggered (CR 400.7), and none of that rule's exceptions reaches it: CR 400.7e
  is for abilities that trigger on the move itself.
- **Rejected**: Following the card, since the ability works in every zone and
  says "this card". That would be an exception to CR 400.7 which no rule makes.
- **Site**: `Parun.Engine.Resolve.Common.frozenAffected`, proved by the scenario
  `data/scenarios/summitfest-closing-ceremony-cast-under-its-own-covercast-trigger-does-not-intensify.json`.
- **Issue**: #14892.
