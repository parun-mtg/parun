# The creature Captured by the Consulate redirects to after it leaves

- **Question**: Captured by the Consulate's trigger: "change the target to
  enchanted creature if able". With Captured gone by resolution, is its last
  host still "enchanted creature" once it has stopped being a creature
  (Opalescence on Glorious Anthem, destroyed)?
- **Rules**: CR 608.2h, 400.7, 115.7a, 704.5m; CR of 2026-11-06. Mantle of the
  Ancients' ruling (2021-07-23): once that Aura has left, the last permanent it
  was attached to is the "enchanted creature", "even if that permanent is no
  longer a creature". Spellweaver Volute's ruling (2007-05-01) identifies the
  "enchanted" object the same way.
- **Decision**: Yes. The ruling is on another card but defines the same words,
  so the phrase names the last permanent the Aura was attached to and asks
  nothing more of it. T-45 Power Armor's "equipped creature" is read alike. A
  host that left is a new object (CR 400.7), so no target changes to it (CR
  115.7a).
- **Rejected**: "Creature" judged from the host now, as CR 608.2h's current
  information: the Mantle ruling refuses it. Judged from the Aura's last known
  information: an Aura put into a graveyard because its host stopped being a
  creature (CR 704.5m) last enchanted no creature, and the ruling excepts no
  such Aura.
- **Site**: `data/cards/captured-by-the-consulate.json` and
  `data/cards/t-45-power-armor.json`, whose `HostOfBound` has no filter, read by
  `Parun.Engine.Resolve.Slots`'s `objectRefObjects`. Proved by the scenarios
  `captured-by-the-consulate-redirects-to-a-host-no-longer-a-creature`,
  `captured-by-the-consulate-redirects-to-the-host-it-fell-off` and
  `t-45-power-armor-untaps-its-last-host-though-it-is-no-creature`.
- **Issue**: #13177, #15628.
