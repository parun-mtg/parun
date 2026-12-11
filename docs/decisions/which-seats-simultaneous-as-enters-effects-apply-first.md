# Which seat's simultaneous as-enters effects apply first

- **Question**: Alice's Ixidron and bob's Clone enter together with Grizzly
  Bears out. Each entering object has one effect, so neither player has a CR
  616.1 choice. Does one seat's effect apply first, so the Clone copies a
  face-down 2/2 or face-up Bears by turn, or are the choices made against the
  board before either applies, so the Clone copies face-up Bears whoever is
  active?
- **Rules**: CR 101.4, 614.1c, 614.12a, 616.1, 616.1g, 805.6; CR of
  2026-11-06. Ixidron's and Clone's rulings say only that neither reaches an
  object entering beside it.
- **Decision**: The seats apply their members' effects in turn, in APNAP
  order, each member's effects run before the next member's entry applies:
  the turn that CR 616.1g's Voice of All example gives one player's two
  entries, and the order "Whether damage a replacement adds joins a division
  already owed" settles lone rows in, since there every row that is its
  event's only effect applies in the batch's APNAP order. The Clone's copy is
  a CR 614.12a choice made as its row applies, not a CR 616.1 choice, so it
  gives the row no turn of its own. Under the shared team turns option the
  active team names its seats' order (CR 805.6).
- **Rejected**: Every choice made over the pre-batch board, then every action
  at once (CR 101.4's "Then the actions happen simultaneously", and CR
  805.6's "Once all choices have been made, the actions happen
  simultaneously"). Neither rule is about replacement effects, and CR 616.1g's
  Voice of All example, whose two choices commute, settles no order between
  actions; sequential application is preferred because an as-enters action
  happens as its effect is applied (CR 614.1c), so the next member's choice
  sees it, and because the damage entry already applies lone rows that way.
  Rows with no question first: whether an as-enters row asks anything
  depends on the effects it runs, where the damage entry's lone row is known
  by its event's shape alone.
- **Site**: `Parun.Engine.Event.Record.orderEntries`, proved by the scenario
  `cr-616-1-ixidron-and-a-clone-returning-together-apply-in-apnap-order` and
  its `--control`; on Resolve's move by
  `cr-616-1-ixidron-and-a-clone-exhumed-together-apply-in-apnap-order` and
  `cr-616-1-ixidron-and-a-clone-of-two-nonactive-players-exhumed-together-apply-in-turn-order`;
  for a team by
  `cr-805-6-the-active-team-names-which-teammate-s-entry-applies-first` and
  its `--control`.
- **Issue**: #9259, #9265.
