# What a mandatory blight puts its counters on when no creature can take them

- **Question**: An effect says "blight N" and every creature the player
  controls can't have -1/-1 counters put on it (Solemnity, Melira, Sylvok
  Outcast). Does the player still choose one, so the blight happens, or is it
  CR 101.3's no-op? Where some creature can take them, CR 608.2d forbids
  choosing one that can't.
- **Rules**: CR 608.2d, 609.3, 701.68a, 701.68b, 701.68c, 701.68d; High Perfect
  Morcant's and Shadow Urchin's rulings of 2025-11-17; Ms. Bumbleflower, No
  Longer Kind has none; CR of 2026-11-06.
- **Decision**: The player chooses among every creature they control, nothing
  is put, and they have blighted: the chosen creature is CR 701.68c's
  "blighted creature" and "whenever a player blights" triggers.
- **Rejected**: No choice and no blight, which reads CR 608.2d's impossible
  option as emptying the pool. CR 609.3 has the effect do as much as it can,
  and choosing the creature can be done; CR 701.68d's "regardless of what
  events actually occurred" says a blight putting nothing still counts.
  High Perfect Morcant and Shadow Urchin, both mandatory, carry the ruling "If you
  can't place -1/-1 counters on any creatures you control ... you can't choose to
  blight"; printed beside a ruling about blight costs neither card has, it reads
  as CR 701.68b's limit on a choice, and this entry takes it so.
- **Site**: `Parun.Engine.Blight.instructed`, proved by
  `Parun.EventTriggerSpec`'s "CR 701.68d Solemnity keeps every counter off
  and the Chronicler still triggers", on Synthetic Blight Chronicler. Ms.
  Bumbleflower, No Longer Kind (playtest) observes it on a real card:
  data/scenarios/ms-bumbleflower-no-longer-kind/the-blighted-creature-loses-flying-under-solemnity.json.
- **Issue**: #5830, #12148.
