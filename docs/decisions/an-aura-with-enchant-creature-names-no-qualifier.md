# An Aura with enchant creature names no qualifier

- **Question**: Tallowisp searches for "an Aura card with enchant creature".
  Does an Aura whose enchant ability is "enchant creature you control" (or
  another qualified creature) qualify?
- **Rules**: CR 702.5a, 702.5c, 702.1; CR of 2026-11-06.
- **Decision**: No. "Enchant creature" names one enchant ability as written,
  "Enchant [object or player]" with the bracket filled by "creature" alone;
  a qualified instance is a different ability. An Aura with several enchant
  instances qualifies if one of them is "enchant creature". An as-cast
  restriction on the spell's target (Enthralling Hold) is a separate ability
  and does not qualify the enchant ability.
- **Rejected**: Any enchant ability whose objects are all creatures, which
  would admit "enchant creature you control". The card names the ability's
  wording, as "with toxic 2" does, not what the Aura could enchant.
- **Site**: `Parun.Engine.Filter`'s `enchantsBare`, read by
  `Filter.HasEnchant` in `data/cards/tallowisp.json`. Proved by the scenario
  `cr-702-5a-tallowisp-finds-only-an-aura-with-enchant-creature` and its two
  `cr-702-5a-tallowisp-finds-an-aura-whose-enchant-slot-*` siblings.
- **Issue**: #12280.
