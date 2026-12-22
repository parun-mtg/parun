# "If you do" after entering tapped asks what was chosen

- **Question**: Mariposa Military Base reads "You may have this land enter
  tapped. If you do, you get two rad counters." If an effect already puts it
  onto the battlefield tapped (Embrace the Paradox, Primeval Titan), is the
  choice still offered, and does it still give the counters? If another
  replacement effect then has it enter untapped (Spelunking), are the counters
  kept?
- **Rules**: CR 118.12, 614.5, 614.6, 614.12a, 616.1f; CR of 2026-11-06.
  Rulings: Spelunking 2023-11-10 (the controller orders its effect and the
  land's own).
- **Decision**: Yes to all three. The choice is offered on every entry, and
  choosing it gives the counters whatever the land's status ends up being.
  Declining gives none, even if the land enters tapped anyway.
- **Rejected**: Looking at the status instead of the choice. CR 118.12 has an
  "if you do" clause check what the player chose "regardless of what events
  actually occurred"; it speaks of spells and of activated and triggered
  abilities, so it reaches this static ability by analogy only. Not offering the
  choice to a land already entering tapped also fails: nothing in CR 614 stops
  a replacement effect applying because the event already has what it adds.
- **Site**: `Parun.Engine.Event.Core.apply`'s `EntryRewrite.InOrder` arm. Proved
  by the scenarios
  mariposa-military-base-put-onto-the-battlefield-tapped-still-offers-the-rad-counters,
  mariposa-military-base-put-onto-the-battlefield-tapped-gives-nothing-when-declined and
  mariposa-military-base-enters-untapped-under-spelunking-and-keeps-the-rad-counters.
- **Issue**: #14283.
