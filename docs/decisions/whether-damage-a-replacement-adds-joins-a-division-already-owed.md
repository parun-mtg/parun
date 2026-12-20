# Whether damage a replacement adds joins a division already owed

- **Question**: Eye for an Eye adds a damage event as it applies, of an amount
  CR 616.1's choices fix. Bob, active, owes a CR 615.7 division over two hits,
  and alice's Eye would add a third. Does his division span it? Lifelink
  observes it. And if alice has a second effect on her event, and so a choice,
  whose question comes first? Harm's Way moving damage onto the shielded
  recipient asks the same.
- **Rules**: CR 101.4, 101.4b, 615.7, 616.1, 616.1f, 805.6; CR of 2026-11-06.
- **Decision**: A row that adds or moves damage, is its event's only effect
  and that nobody may decline asks no one anything, so it applies first and
  the division spans what it adds or moves. A row beside another effect is its
  chooser's choice, and a lone row its controller may decline (Blood of the
  Martyr) is that player's question; either takes its APNAP turn: earlier
  seats' questions and CR 616.1 choices come first and cannot see what it may
  add, and whatever of a shield they leave is divided afterwards. A player with neither waits, keeping a shield for the
  added damage. A row's "may" (Battletide Alchemist) is its controller's
  question, asked in that seat's turn whoever chooses for the event, unless
  the chooser has a CR 616.1 choice there, which comes first; the answer
  covers damage later joining that event, since the card's ruling makes the
  choice once per player. Under the shared team turns option the active team
  names its players' order (CR 805.6) where it decides which of them waits.
- **Rejected**: Every seat answering first over what exists: bob's shield could
  never meet damage no one had any say in. Every adding row first: bob, the
  nonactive player, would spend a shared shield ahead of alice by a choice
  nothing puts first. Expanding the batch up front: the amount depends on the
  choices. A "may" asked again for damage joining its event: two answers on
  one event. Holding a "may" back until nothing more can join: a later seat's
  choice would come first.
- **Site**: `Parun.Engine.Event.Damage.settlesFirst` and `settlingSeat`, proved by the scenarios
  `eye-for-an-eye-damage-back-joins-a-division-over-two-hits`,
  `eye-for-an-eye-waits-its-apnap-turn-behind-a-shared-shield` and
  `eye-for-an-eye-waits-behind-an-earlier-seats-own-choice`; for a move,
  `harms-way-onto-a-shielded-creature-joins-the-shields-division` and
  `harms-way-onto-a-shielded-player-joins-a-division-already-owed`; for a
  row its chooser may decline,
  `battletide-alchemist-asks-its-active-controller-before-a-later-seat-moves-damage`,
  `battletide-alchemist-asks-its-active-controller-before-a-later-seat-divides-a-shield`
  (the division asked in its seat's turn, at `Parun.Engine.Replacement.orderBatch`),
  `battletide-alchemist-on-another-player-s-damage-waits-behind-an-earlier-seat`
  and `battletide-alchemist-on-another-player-s-damage-asks-in-its-controller-s-seat`,
  its answer covering what joins at `Parun.Engine.Replacement.earlierAnswer`,
  proved by `battletide-alchemist-asks-once-per-player-though-more-damage-joins-hers`
  and `battletide-alchemist-declined-once-stays-declined-for-more-damage-joining-it`;
  for a lone row its controller may decline,
  `blood-of-the-martyr-lone-waits-for-an-earlier-seat-s-battletide-alchemist`
  and `blood-of-the-martyr-lone-waits-for-an-earlier-seat-s-order-choice`;
  for a team,
  `cr-805-6-the-active-team-names-which-teammate-s-damage-choice-comes-first`
  and its `--control`,
  `cr-805-6-damage-a-teammate-s-own-battletide-alchemist-raises-the-order` and
  `cr-805-6-damage-a-teammate-s-alchemist-on-an-opponent-s-damage-raises-the-order`;
  the order asked of the team at `teamOrderMatters`, a lone "may" there its
  decliner's, proved by
  `cr-805-6-damage-blood-of-the-martyr-on-an-opponent-s-creature-raises-the-order`
  and `cr-805-6-damage-blood-of-the-martyr-on-a-teammate-s-creature-raises-no-order`.
- **Issue**: #5991, #6047, #9273, #11775, #11780, #11783, #13738, #13745.
