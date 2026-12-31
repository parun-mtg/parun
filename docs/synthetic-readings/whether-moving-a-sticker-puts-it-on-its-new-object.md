# Whether moving a sticker puts it on its new object

- **Question**: CR 122.5 defines "move" for a counter as removing it and
  putting it on the second object; no rule does for a sticker. Does a moved
  sticker trigger "whenever you put a sticker" (A Good Day to Pie, Tusk and
  Whiskers), and is a name sticker's position chosen again?
- **Rules**: CR 123.3c, 123.3d, 123.6b, 613.7k; CR 122.5 by analogy; CR of
  2026-11-06.
- **Decision**: Yes to both. CR 123.3c charges tickets "to put a sticker" on
  an object, so CR 123.3d's waiver has work to do only if a move puts it.
- **Rejected**: A move as its own action, which triggers nothing and keeps the
  name sticker's old position.
- **Site**: `Parun.Engine.Sticker.place`, proved on Synthetic Sticker Swap by
  the scenario
  `sticker/cr-123-3d-123-6b-a-moved-name-sticker-is-placed-anew-and-triggers-a-good-day-to-pie.json`.
  No printing moves a sticker.
- **Issue**: #4889.
