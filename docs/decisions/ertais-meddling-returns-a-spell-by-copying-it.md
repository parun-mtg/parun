# Ertai's Meddling returns a spell by copying it

- **Question**: Ertai's Meddling has a player put an exiled card "onto the
  stack as a copy of the original spell". Is that copying the spell, or a card
  moving onto the stack that merely takes the spell's values?
- **Rules**: CR 113.6g, 614.1a, 707.2, 707.10; CR of 2026-11-06. The card's
  rulings say the spell is put back rather than cast, and that a copy of a
  face-down spell comes back as the face-down spell's values; none says
  whether the return copies.
- **Decision**: Copying, under CR 707.10's first sentence ("to copy a spell
  ... means to put a copy of it onto the stack"), of the original spell as it
  last existed on the stack. So the original's "can't be copied" (CR 113.6g),
  which functioned there, stops the return and the card stays exiled;
  magecraft's "or copy" sees the return; and Twinning Staff (CR 614.1a) adds
  a cardless copy beside the card.
- **Rejected**: A card moving onto the stack that is no copy event: CR 113.6g
  confines "can't be copied" to the stack, which the original has left, and
  the card "puts it onto the stack". It reads "as a copy of the original
  spell" as a characteristics rider rather than the CR's defined act, and
  would leave the returned object neither cast nor copied for every trigger
  that asks. CR 707.10's "a copy of a spell isn't cast" and the rulings'
  "put back onto the stack" fit both readings; neither picks one.
- **Site**: `Parun.Engine.Resolve.Arms.Objects.copyStackObject`'s carrier,
  proved by the scenarios
  `ertais-meddling/ertais-meddling-cannot-return-a-spell-that-cant-be-copied`
  and
  `ertais-meddling/twinning-staff-adds-a-cardless-copy-to-ertais-meddlings-returned-spell`.
- **Issue**: #13407.
