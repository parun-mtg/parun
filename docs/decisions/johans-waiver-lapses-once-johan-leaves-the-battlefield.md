# Johan's waiver lapses once Johan leaves the battlefield

- **Question**: Johan's trigger made "attacking doesn't cause creatures you
  control to tap this combat if Johan is untapped". Johan then leaves the
  battlefield before attackers are declared (Unsummon). Is "Johan is untapped"
  read off Johan's last known information, which was untapped, or is it
  false?
- **Rules**: CR 608.2h, 611.2c, 604.7, 110.5d, 400.7; CR of 2026-11-06. No
  ruling on Johan.
- **Decision**: False. Only a permanent is tapped or untapped (CR
  110.5d); the card that left is a new object (CR 400.7) and is neither. The
  effect's "if" is read live at each declaration, as every stored effect
  naming its source reads it, so the waiver lapses and attackers tap.
- **Rejected**: Johan's last known information keeps the waiver for the rest
  of combat. CR 608.2h sends a RESOLVING effect to last known information;
  this "if" is asked after the resolution, of a continuous effect (CR 611.2c),
  and no rule says such a condition reads it. CR 604.7 refuses it to the static
  ability's "as long as", the nearest stated genre.
- **Rejected**: "if Johan is untapped" is answered once, at resolution (CR
  608.2h's first sentence, 611.2d), so the waiver holds all combat. The "if"
  qualifies the continuous effect, not the resolving one; the scenario
  `cr-508-1f-johan-tapped-leaves-attackers-tapping` (Pressure Point after the
  trigger) tells the two apart.
- **Site**: `Parun.Engine.RulePermission.granted`'s `fromStored`, proved by the
  scenario `cr-611-2c-johan-s-waiver-lapses-once-johan-leaves`.
- **Issue**: #13768.
