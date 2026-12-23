# Whether a creature that left before its Aura still deals the damage the Aura gives it

- **Question**: Dizzying Gaze's "Enchanted creature deals 1 damage to target
  creature with flying" is on the stack when the enchanted creature leaves and
  the Aura follows it. Is damage dealt? Enslave asks the same.
- **Rules**: CR 608.2h, 113.7a, 704.5m; Pain for All's ruling of 2025-07-25 and
  Bind the Monster's of 2021-02-05; CR of 2026-11-06.
- **Decision**: Yes, by the creature last enchanted, as it last existed. CR
  608.2h has an object that left still do what an ability says it does, and
  both rulings read "enchanted creature deals damage" so, Pain for All's with
  the creature alone removed. The two cards print the same words.
- **Rejected**: No damage, the Aura having last existed attached to nothing.
  That is Followed Footsteps', Mechanized Production's and Spellweaver Volute's
  rulings, about copying the enchanted object, and it stays their reading.
- **Site**: `leftFirst` on `Parun.Types.HostOfBound`, read by
  `Parun.Engine.Resolve.Slots`'s `objectRefObjects`. Proved by
  `data/scenarios/dizzying-gaze-still-deals-its-damage-when-its-creature-left-in-response.json`.
- **Issue**: #14584.
