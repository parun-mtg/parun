# Whether a combat phase under way is its controller's next

- **Question**: Sizzling Soloist's target "attacks during its controller's next
  combat phase if able". If the ability resolves after a combat phase of that
  controller's has begun and before attackers are declared (a flash creature
  cast in their beginning of combat step), is the window that combat phase or
  their next one to begin?
- **Rules**: CR 500.11, 506.1, 508.1d, 611.2a; Moment of Silence's 2004-10-04
  ruling, "It must be used before the combat phase starts or it has no
  effect"; Stonehorn Dignitary's 2021-03-19 ruling that one entering during
  combat "won't affect that combat"; CR of 2026-11-06.
- **Decision**: The next one to begin. A combat phase under way as the ability
  resolves is not its controller's next, so declining to attack in it stands.
- **Rejected**: The phase under way, its declare attackers step still ahead.
  Both rulings are on skipping, and a phase that has begun "can't be
  skipped" (Stonehorn's ruling), so neither forces this; but both read "next
  combat phase" as one not yet begun, and nothing sets the attack wording
  apart.
- **Site**: `Parun.Engine.Expiry.arm`'s `NextWindow.CombatPhase` arm, pinned
  by `Parun.Engine.Expiry.reachCombatPhase`, proved by the scenario
  `sizzling-soloist-resolving-in-its-target-s-controller-s-combat-names-his-next-turn-s`.
- **Issue**: #8993.
