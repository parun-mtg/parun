# What a commander's life bonus adds to a shared life total

- **Question**: Theopholos, Order Acolyte increases "your starting life total"
  by 10, and The Zonian Brawler makes it 30. What do they do where a team shares
  one life total?
- **Rules**: CR 103.4, 810.4, 810.9a, 903.7; CR of 2026-11-06.
- **Decision**: The team's starting life total is increased by 10, once for each
  teammate whose Theopholos does it. CR 810.9a reads the team's life total for a
  player's, and the team's is the only total CR 810.4 gives a teammate. The
  Brawler makes the team's 30 likewise, and a bonus is added to that.
- **Rejected**: No increase, as a vanguard's life modifier has none there: that
  modifier applies to a player's own number (CR 902.4), which the shared total
  replaces, while this effect names whatever total the player starts with.
- **Site**: `Parun.Engine.Setup.commandedLife`, proved by the scenarios
  `theopholos-adds-ten-to-his-team-s-shared-life-total` and
  `its-commander-sets-a-shared-life-total-to-30`.
- **Issue**: #16849, #16926.
