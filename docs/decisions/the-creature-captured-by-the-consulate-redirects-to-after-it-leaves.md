# The creature Captured by the Consulate redirects to after it leaves

- **Question**: Captured by the Consulate's trigger: "change the target to
  enchanted creature if able". With Captured gone by resolution and its last
  host still on the battlefield, is "creature" judged from the host now, or
  from Captured's last known information (it enchanted a creature)? They differ
  when the host's creature status changed after Captured left (Opalescence on
  Glorious Anthem, destroyed or re-cast).
- **Rules**: CR 608.2h, 400.7, 115.7a, 704.5m; CR of 2026-11-06. Spellweaver
  Volute's ruling (2007-05-01) identifies the "enchanted" object from the
  Aura's last existence; no ruling says which characteristics then describe it.
- **Decision**: The host now. Captured's last existence says which object it
  enchanted; whether that object is a creature is information from that
  object, and CR 608.2h reads its current information while it is still in the
  public zone it was expected to be in. A host that left is a new object (CR
  400.7), so no target changes to it (CR 115.7a).
- **Rejected**: Captured's last known information decides "creature". It
  extends the Aura's last existence from which object it enchanted to the
  object's characteristics, which CR 608.2h sends to the object itself.
- **Site**: `Parun.Engine.Resolve.Slots`'s `objectRefObjects`, the
  `HostOfBound` arm, proved by the scenarios
  `captured-by-the-consulate-redirects-nothing-to-a-host-no-longer-a-creature`
  and
  `captured-by-the-consulate-redirects-to-a-host-a-creature-again-after-it-left`.
- **Issue**: #13177.
