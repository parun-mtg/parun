# Whether a nonactive team names its players' order

- **Question**: CR 805.6 lets the active team's players act "in whatever
  order they like", then has "the players on each nonactive team in turn
  order do the same". Does a nonactive team also pick the order its own
  players act in?
- **Rules**: CR 101.4, 608.2f, 805.3a, 805.6, 805.6a, 805.7; CR of
  2026-11-06.
- **Decision**: No. A nonactive team's players act in seat order, unasked.
  The rule grants the choice to the active team by name and says "in turn
  order" of the rest, the contrast CR 805.3a and 805.6a draw too.
- **Rejected**: Each nonactive team naming its order, reading "do the same"
  as carrying the choice and "in turn order" as ordering the teams alone.
  CR 805.7's "do the same" does carry a choice, but there the choice is the
  action itself, ordering triggers.
- **Site**: `Parun.Engine.Event.Record.inActiveTeamOrder`, through
  `Parun.Engine.Resolve.Arms.Zones.forEach`,
  `Parun.Engine.Event.Record.inDrawOrder`, `Parun.Engine.Event.Record.orderEntries` and
  `Parun.Engine.Event.Deal.settleThreads`. The scenario "CR 805.6 a nonactive
  team's Hive Mind copies go in seat order, unasked" proves it.
- **Issue**: #8206.
