{-# LANGUAGE Safe #-}

module Parun.Types.ManaProduction where

import qualified Parun.Types.ColorAmong as ColorAmong
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.CouldProduce as CouldProduce
import qualified Parun.Types.ManaAmong as ManaAmong
import qualified Parun.Types.ManaCostOf as ManaCostOf
import qualified Parun.Types.ManaCount as ManaCount
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.NoteList as NoteList

-- | CR 106.3: how an AddMana effect decides which mana it puts into the pool.
data ManaProduction
  = OfType ManaType.ManaType
  | -- | CR 105.4 / 608.2d: mana of types among those printed, chosen as the instruction applies.
    OneOf ManaAmong.ManaAmong
  | -- | CR 105.4: mana of colours the producing player chooses, spread as given.
    AnyColor ColorSpread.ColorSpread
  | -- | CR 607.2d: the colour a linked ability chose, or an earlier choice applying it (CR 608.2d).
    --
    -- No colour chosen yields no option: a fallback colour would be the engine
    -- making the choice.
    Chosen
  | -- | CR 106.11: one colorless mana for one {S}, snow only if its source is (CR 107.4h).
    --
    -- Card data writes this and never `OfType Colorless`.
    SnowSymbol
  | -- | CR 607.2e: the mana a linked ability noted: whole under Nothing, else one of its types.
    Noted (Maybe ColorSpread.ColorSpread)
  | -- | CR 106.7: a type other permanents could produce.
    CouldProduce CouldProduce.CouldProduce
  | -- | CR 701.10f: as much of each type as the counted pool holds, doubling it.
    Pooled ManaCount.ManaCount
  | -- | CR 106.12a: a type the permanent this ability saw tapped for mana produced.
    ProducedByTapped
  | -- | CR 903.4 / 702.124c: a colour in the player's commanders' identity, if any (CR 903.4f).
    InCommanderIdentity
  | -- | CR 207.5: one mana of a colour circled on the source as its deck was built.
    Circled
  | -- | CR 905.2b: mana of colours on this list of the producing player's notes, chosen and spread as given.
    NotedColors NoteList.NoteList ColorSpread.ColorSpread
  | -- | CR 105.2 / 106.1a: colours among the matched objects, each settled or one chosen.
    ColorAmong ColorAmong.ColorAmong
  | -- | CR 106.8-106.11: what the matched mana costs represent, a half chosen per hybrid symbol.
    ManaCostOf ManaCostOf.ManaCostOf
  deriving (Eq, Ord, Show)
