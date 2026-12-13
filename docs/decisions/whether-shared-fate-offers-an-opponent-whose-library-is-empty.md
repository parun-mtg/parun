# Whether Shared Fate offers an opponent whose library is empty

- **Question**: Shared Fate replaces a draw with "that player exiles the top
  card of one of their opponents' libraries face down". Is an opponent whose
  library is empty offered while another opponent's is not?
- **Rules**: CR 608.2d, 609.3, 101.3, 614.6; CR of 2026-11-06. Shared Fate's
  rulings say only that the draw is replaced even when every opponent's
  library is empty.
- **Decision**: Yes. The choice is of an opponent, and every opponent is a
  legal one; the exile that follows does as much as it can (CR 609.3), which
  for an empty library is nothing.
- **Rejected**: No, by CR 608.2d's "can't choose an option that's ...
  impossible": the option is a player, not the exile, and the rule's own
  carve-out names an action (drawing), not a choice of player.
- **Site**: `Parun.Engine.Resolve.Arms.Damage.choosePlayer`. Proved by the
  scenario `shared-fate-offers-an-opponent-whose-library-is-empty`.
- **Issue**: #12662.
