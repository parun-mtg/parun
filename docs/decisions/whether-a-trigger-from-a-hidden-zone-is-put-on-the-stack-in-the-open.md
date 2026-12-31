# Whether a trigger from a hidden zone is put on the stack in the open

- **Question**: Summitfest Closing Ceremony's covercast triggers from its
  owner's hand or library. Do the other players see which ability it is, and so
  which card holds it?
- **Rules**: CR 113.7a, 400.2, 405.1, 603.3; none says what a player is shown of
  an ability whose source they can't see, a digital-only case; CR of 2026-11-06.
- **Decision**: No, as on Arena. A player who couldn't see the source as it
  triggered sees an ability, its controller and its targets, and nothing else,
  until it leaves the stack, wherever the source goes meanwhile. Its controller
  sees it whole, and so does anyone who saw the source. What it does as it
  resolves is public as usual.
- **Rejected**: Putting it on the stack in the open, since the stack is a public
  zone (CR 400.2): that tells an opponent a card in a hidden hand or library.
  Revealing the source, as CR 602.2a has an activated ability do: no rule says
  so of a triggered one.
- **Site**: `Parun.Engine.Visibility.triggerAudience`, proved by
  `Parun.PlayerViewSpec`'s "CR 400.2 a trigger from a hidden zone is shown to its
  controller and whoever saw its source" and the scenario
  `data/scenarios/summitfest-closing-ceremony-covercast-from-library-and-graveyard.json`.
- **Issue**: #6391.
