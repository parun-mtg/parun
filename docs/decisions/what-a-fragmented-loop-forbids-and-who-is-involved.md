# What a fragmented loop forbids, and who is involved

- **Question**: CR 733.3 names the players "involved in the loop", and has them
  "make a different game choice". Over what span is a player involved, and how
  fine is a choice?
- **Rules**: CR 733.1, 733.3, 733.5; CR of 2026-11-06.
- **Decision**:
  - Involvement runs from when the state first occurred, not over the last lap.
  - An activation with something to announce or pay is refused as it was
    completed. Aiming or paying it another way is a different choice.
  - A choice made later at resolution is separate, and doesn't make a repeated
    activation a new one.
- **Rejected**: Involvement over the last lap only, which lets a shorter loop
  nested inside a longer one hide the longer one's players. Refusing a targeted or
  paid activation as a whole, which CR 733.1's "taking an action" would allow and
  CR 733.3's example, with no target, doesn't settle.
- **Site**: `Parun.Engine.Fragmented.forbidden`, proved by
  `Parun.FragmentedSpec`'s "a state that does not recur leaves the activation
  offered" and the scenarios under `data/scenarios/fragmented/`: the Grim Poppet
  one (refused as announced, not as a whole), the Freed from the Real ones (as paid,
  not as announced) and the Fatestitcher one (a choice the resolution offers does
  not make a repeated activation a new one).
- **Issue**: #951.
