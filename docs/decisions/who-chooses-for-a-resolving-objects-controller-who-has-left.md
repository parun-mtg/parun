# Who chooses for a resolving object's controller who has left

- **Question**: The controller of a resolving spell or ability leaves the game
  during its resolution. Who makes the choices it still requires of them?
- **Rules**: CR 608.2m, 800.4a, 800.4f, 800.4g, 800.4h; CR of 2026-11-06. No
  ruling covers it.
- **Decision**: The next player in turn order. It goes on resolving (CR
  608.2m). CR 800.4g has the object's controller choose who chooses instead,
  and here they are the player gone; CR 800.4h's answer for a rule's choice is
  the one left. A cost stays unpaid (CR 800.4f).
- **Rejected**: Dropping what the choice decides: CR 800.4g reassigns a choice,
  and drops only a cost. The engine picking someone: no player's choice is the
  engine's to make.
- **Site**: `Parun.Engine.Decide.deciderFor`. Proved by `Parun.RestartSpec`'s
  "CR 800.4g / 800.4h".
- **Issue**: #9646.
