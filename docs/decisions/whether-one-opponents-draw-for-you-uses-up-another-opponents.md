# Whether one opponent's draw for you uses up another opponent's

- **Question**: Two opponents may each have you draw a card (Decoy Gambit), and
  Narset, Parter of Veils lets you draw only one more this turn. The first has
  you draw. May the second, before anything is drawn?
- **Rules**: CR 101.4b, 118.3, 121.2b, 121.3a; Decoy Gambit's rulings of
  2020-04-17, which have every choice made before you draw; CR of 2026-11-06.
  Neither says whether a draw already chosen counts against the limit.
- **Decision**: No. The second opponent knows of the first's choice, and the
  draw it costs is one you can no longer make, so the cost can't be paid and they
  aren't asked. A teammate's life payment is weighed the same way (CR 810.9b).
- **Rejected**: Weighing each offer against the cards drawn so far, which are
  none. The second opponent would keep their creature for a draw that never
  happens, the choice CR 121.3a denies them.
- **Site**: `Parun.Engine.Resolve.Effect.loopOffers`, through `Cost.drawPart`,
  proved by the scenario
  `decoy-gambit/cr-121-2b-a-draw-an-earlier-opponent-chose-counts-against-the-limit`.
- **Issue**: #15935.
