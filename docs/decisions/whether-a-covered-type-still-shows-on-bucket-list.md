# Whether a covered type still shows on Bucket List

- **Question**: Bucket List triggers "whenever you cast a spell of a type
  showing on Bucket List" and puts a counter "over that type". Does a second
  artifact spell trigger it?
- **Rules**: CR 603.2; its rulings say a spell with several types covers each,
  and that the fifth counter "covers the last card type"; CR of 2026-11-06.
- **Decision**: No. A type with a counter over it is covered, so it no longer
  shows. What shows is read as the spell is cast: two instants cast before
  either trigger resolves both trigger, and each draws its card.
- **Rejected**: (a) The printed types always showing, so that every spell of the
  five draws a card. (b) "If it is showing" asked again on resolution: the card
  prints no "if" (CR 603.4).
- **Site**: `data/cards/bucket-list.json`; proved by the scenarios
  `bucket-list-is-sacrificed-as-its-fifth-type-is-covered` and
  `a-second-instant-finds-bucket-list-already-full-and-draws-one-more`.
- **Issue**: #16896.
