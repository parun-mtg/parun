# Whether a permanent that phased out indirectly was phased out with an Attraction

- **Question**: Ferris Wheel targets a "creature that hasn't been phased out
  with this Attraction". It phases out a creature equipped with Lizard Blades,
  which phases out indirectly (CR 702.26g). Later the Blades are unattached and
  are a creature again (CR 702.151b). Can the same Ferris Wheel target them?
- **Rules**: CR 610.4, 702.26g, 702.26h; Ferris Wheel's rulings of 2022-10-07
  (Auras and Equipment "also phase out at the same time"); CR of 2026-11-06.
- **Decision**: Yes. "Phased out with this Attraction" is what its ability's
  own instruction phased out, "that creature". The Blades phased out because
  their host did, by rule 702.26g, as `Parun.Types.PhaseOut`'s "phased out this
  way" count already has it.
- **Rejected**: Everything that phased out in the event counts. Not chosen
  because the ability names one creature, and no rule or ruling says an
  indirect phase-out is the effect's own.
- **Site**: `Parun.Engine.Resolve.Arms.Counters.phaseOut`.
- **Issue**: #16816.
