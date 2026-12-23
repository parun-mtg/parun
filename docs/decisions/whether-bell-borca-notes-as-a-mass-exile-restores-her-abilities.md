# Whether Bell Borca notes as a mass exile restores her abilities

- **Question**: One event exiles Dress Down, which has taken Bell Borca's
  abilities, and Sphere of Safety. She notes a card "as it's put into exile".
  Is she judged on the board before the event, where she has no such ability,
  or the one after it, where she does?
- **Rules**: CR 603.10, 604.2, 607.2e, 608.2f, 611.3a, 614.4; Bell Borca's rulings of
  2020-11-10, which want her on the battlefield as the card is put there and
  its mana value read in exile; CR of 2026-11-06.
- **Decision**: The board after the event, once for all its cards: she notes
  both, and her power is 5. That is the board CR 603.10 has an event judged on
  unless it says otherwise, and the one the noted cards are read on. An event
  that takes her or her abilities away is noted by nothing, and one that puts
  her onto the battlefield is not noted by her, since she was not there for it.
- **Rejected**: The board before, by analogy with a replacement effect (CR
  614.4), giving 0: noting replaces nothing. Card by card, giving 2 or 5: CR
  608.2f's one event has no order to go by.
- **Site**: `Parun.Engine.Event.Record.noteExiled`, proved by the scenarios
  `cr-608-2f-a-mass-exile-that-restores-its-abilities-is-noted-whole-with-the-greatest-first`
  and `-last`.
- **Issue**: #15141.
