# Who a fragmented loop inside a resolution refuses

- **Question**: Inside a repeated process (Thieves' Auction), when does CR
  733.3's loop close, who is involved, and what is a different choice?
- **Rules**: CR 733.3; CR of 2026-11-06.
- **Decision**: A run closes a loop when the next run begins in the state it
  began in. The involved players are those asked to pick in it; a pick with one
  option asks nobody. The first of them in APNAP order may not pick what they
  picked again while the state recurs.
- **Rejected**: Counting an unasked pick as involvement, which refuses a player
  their only option while another involved player could still vary theirs.
- **Site**: `Parun.Engine.Resolve.Arms.Zones.repeatIf` and
  `Parun.Engine.Resolve.Common.pickByChooser`, proved by the scenarios
  `thieves-auction-refuses-the-active-player-a-stranded-aura-both-players-chose`
  and
  `thieves-auction-goes-on-for-an-aura-that-can-enter-and-ends-on-one-that-cannot`.
- **Issue**: #6179.
