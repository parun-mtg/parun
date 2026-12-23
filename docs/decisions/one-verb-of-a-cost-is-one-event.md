# One verb of a cost is one event

- **Question**: Say Its Name's cost is "Exile this card and two other cards
  named Say Its Name from your graveyard", Foil's "discard an Island card and
  another card", Angel's Herald's "Sacrifice a green creature, a white creature,
  and a blue creature". Are the several things one verb names paid as one event
  or one after another? Observable: Willow Geist, Inti, Seneschal of the Sun
  and Vengeful Townsfolk trigger once or two or three times, and a sacrificed
  Zulaport Cutthroat sees the creatures sacrificed beside it or only some.
- **Rules**: CR 118.1, 601.2h, 603.2c, 608.2f, 700.1; CR of 2026-11-06. No
  ruling on such a cost. Rakshasa Vizier's (2014-09-20) calls delve's exile "a
  single action"; Angel's Herald's (2008-10-01) has the payer say which part
  each creature satisfies.
- **Decision**: One event. CR 118.1 pays a cost by carrying out its
  instructions, and one printed verb is one instruction, as it is in an effect.
  The payer still chooses which object pays which part, all of them before any
  moves, and no order among the parts is asked. Card data marks the parts
  (`CostComponent.OneInstruction`).
- **Rejected**: One event per part, reading CR 601.2h's "in any order" as
  ordering what one verb names. That rule orders a total cost's costs, which
  print as separate instructions between commas: Lunar Hatchling's "Exile a land
  you control, Exile five other cards from your graveyard" stays two events.
- **Site**: `Parun.Engine.Cost.payInstruction`, proved by the scenarios
  cost/cr-118-1-say-its-name-exiles-its-three-cards-in-one-event,
  cost/cr-118-1-foil-discards-its-two-cards-in-one-event,
  cost/cr-118-1-demon-s-herald-sacrifices-its-three-creatures-in-one-event and
  cost/cr-603-10a-a-cutthroat-sacrificed-to-demon-s-herald-sees-all-three-die.
- **Issue**: #14796.
