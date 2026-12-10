# Whether a player with an empty library clashes

- **Question**: To clash, a player reveals the top card of their library. Has
  a player with no library card clashed, so that Entangling Trap's "whenever
  you clash" triggers?
- **Rules**: CR 701.30a-d, 609.3, 701.22d, 701.25d, 701.44b; CR of
  2026-11-06. No clash card has a ruling on an empty library.
- **Decision**: Yes. CR 701.30b instructs both players to clash, and CR 609.3
  does as much of it as possible; the player reveals nothing, so wins nothing
  (CR 701.30d), but still clashed. Scry, surveil and explore each state that
  they happen "even if some or all of those actions were impossible".
- **Rejected**: No, nothing being revealed: it reads "reveal" as the whole of
  the action, where those three siblings say the opposite, and only scry 0 and
  surveil 0 (CR 701.22b, 701.25c) are carved out as no event.
- **Site**: `Parun.Engine.Resolve.Common.clash`'s final `forM_ clashers`. Proved
  by the scenario
  `cr-701-30b-a-player-with-an-empty-library-still-clashes-and-nobody-wins-a-tie`.
- **Issue**: #11832.
