# When Tadeas's greater power is compared

- **Question**: Tadeas, Juniper Ascendant says an attacker "can't be blocked by
  creatures with greater power this combat". Is that greater than the power
  the attacker had as the ability resolved, or than the power it has as blockers
  are declared?
- **Rules**: CR 509.1b, 608.2h, 611.2c, 702.118b; CR of 2026-11-06. The card has
  no rulings.
- **Decision**: As blockers are declared. The effect changes no characteristic,
  so it modifies the rules of the game (CR 611.2c), and the rule it states is
  skulk's, which is checked then. Immobilizer Eldrazi's ruling has another
  resolved "can't block" compare power and toughness "as you declare blockers,
  not as Immobilizer Eldrazi's ability resolves".
- **Rejected**: The power at resolution, by CR 608.2h's "determined only once".
  Rumbling Ruin's ruling fixes its number so, but that card counts first and
  compares with "that number"; Tadeas names no number.
- **Site**: `data/cards/tadeas-juniper-ascendant.json`'s `OfSource` operand,
  which `Parun.Engine.CombatRestriction`'s `storedEvasions` reads off the
  attacker, proved by the scenario
  `tadeas-compares-blockers-with-the-attacker-s-power-as-blockers-are-declared`.
- **Issue**: #15934.
