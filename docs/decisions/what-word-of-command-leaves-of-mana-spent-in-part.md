# What Word of Command leaves of mana spent in part

- **Question**: Word of Command lets the controlled player activate mana
  abilities of their lands "only if mana they produce is spent" to play the
  card or to activate other mana abilities of their lands. Sungrass Prairie's
  {G}{W} pays Llanowar Elves' {G}. Was the activation allowed, and what becomes
  of the {W}? And a land none of whose mana was spent?
- **Rules**: CR 106.4, 724.7, 734.1. The rulings of 2009-10-01 and 2011-01-01
  leave the choice of lands and abilities to Word of Command's controller, and
  none covers unspent mana.
- **Decision**: An activation some of whose mana is spent stands, the rest of
  its mana staying in the pool. One none of whose mana is spent was not allowed:
  it is taken back as the cost is paid, land and mana both, whether or not the
  other lands would have paid without it being tapped. No source is offered once
  the cost is covered.
- **Rejected**: Requiring every mana an activation makes to be spent. "Mana
  they produce is spent" does not say "all", and a two-mana land could then
  never cast a one-mana card the ruling says must be played if possible. Also
  rejected: refusing the unspent land when it is tapped, since what a later
  land lets the cost use is not known then.
- **Site**: `Parun.Engine.Cost.payManaWindowThen`, proved by the scenarios
  "cr-724-7-word-of-command-keeps-a-land-tapped-for-another-lands-mana-ability",
  "cr-724-7-word-of-command-takes-back-a-land-whose-mana-the-cost-leaves" and
  "cr-724-7-word-of-command-taps-no-land-past-the-covered-cost".
- **Issue**: #14902.
