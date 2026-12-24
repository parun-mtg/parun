# What intensity a copy of a spell has

- **Question**: A spell whose intensity (Alchemy) has risen is copied. Is the
  copy's intensity the raised number or the starting one?
- **Rules**: CR 109.3, 707.2, 707.10; no rule names intensity, and no ruling
  covers this; CR of 2026-11-06.
- **Decision**: The starting one. Intensity is not a characteristic in CR
  109.3's list. Wizards' Alchemy: Kamigawa article (2022-03-16) calls it "a
  card designation that starts at a certain value", and the CR leaves
  designations out of the copiable values (CR 701.37b, 701.60b). "Starting
  intensity" is rules text, which the copy has.
- **Rejected**: The raised number, as a copy keeps the value of X. CR 707.10
  copies decisions made for the spell, and nobody decides an intensity.
- **Site**: `Parun.Engine.Resolve.Arms.Objects.copyStackObject`, proved by the
  scenario `data/scenarios/a-copy-of-an-intensified-static-discharge-deals-its-starting-intensity.json`.
- **Issue**: #14892.
