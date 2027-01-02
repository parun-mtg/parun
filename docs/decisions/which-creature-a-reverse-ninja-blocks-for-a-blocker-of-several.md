# Which creature a Reverse Ninja blocks for a blocker of several

- **Question**: Ustujnin returns a blocking creature and puts Reverse Ninja
  onto the battlefield "blocking the same creature". Where the returned
  creature blocked two or more (Palace Guard), which does the Ninja block?
- **Rules**: CR 509.4, 509.4a, 608.2h (CR of 2026-11-06). The card has no
  rulings.
- **Decision**: One of them, which its controller chooses as it enters, among
  those still attacking; none left, it enters not blocking (CR 509.4a).
- **Rejected**: All of them: the text names one creature, and CR 509.4 has a
  creature put onto the battlefield blocking block one. Any attacker at all:
  the effect does specify.
- **Site**: `Parun.Types.EntryBlock`'s `SameAs`, read by
  `Parun.Engine.Resolve.Common.entryBlock`, proved by the scenario
  `combat/cr-509-4-reverse-ninja-blocks-one-of-the-creatures-a-returned-blocker-blocked`.
- **Issue**: #16869.
