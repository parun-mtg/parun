# Which factions The Faction Dragon may be

- **Question**: "Choose a faction during deck building. This card's mana cost is
  that faction's mana symbols." Which factions are there to choose, and what are
  their symbols?
- **Rules**: CR 202.1, 207.3 (CR of 2026-11-06), which speak of faction icons
  and list none. No ruling. The card's example is Abzan, {W}{B}{G}.
- **Decision**: The thirty-five with a watermark in `data/printings.json` whose
  cards keep to two or three colours, each colour one symbol: Ravnica's guilds,
  Tarkir's clans and broods, New Capenna's families, Strixhaven's colleges and
  Unstable's five. One that is no commander has no faction and no mana cost.
- **Rejected**: The Mirrans and the Phyrexians, whose cards are of every colour.
  The four nations of Avatar: The Last Airbender, whose cards stray from the one
  colour each has most of, so no symbol is the nation's. A promotional or a
  set's watermark, no faction's. A faction for a Dragon in the deck: the
  sentence begins "If The Faction Dragon is your commander".
- **Site**: `deckOptions` in `data/cards/the-faction-dragon.json`, read by
  `Parun.Engine.DeckOption`; the scenarios `the-faction-dragon-*`.
- **Issue**: #16925.
