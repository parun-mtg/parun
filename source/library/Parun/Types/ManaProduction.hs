{-# LANGUAGE Safe #-}

module Parun.Types.ManaProduction where

import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ColorAmong as ColorAmong
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.CouldProduce as CouldProduce
import qualified Parun.Types.ManaAmong as ManaAmong
import qualified Parun.Types.ManaCostOf as ManaCostOf
import qualified Parun.Types.ManaCount as ManaCount
import qualified Parun.Types.ManaType as ManaType

-- | CR 106.3: how an AddMana effect decides WHICH mana it puts into the pool.
-- The rules core does not case on this: it asks Production.produced for the
-- options and prompts among them.
data ManaProduction
  = OfType ManaType.ManaType
  | -- | CR 105.4 / 608.2d: mana of types among those printed, chosen as the instruction is carried out (Domri, Chaos Bringer's "Add {R} or {G}").
    OneOf ManaAmong.ManaAmong
  | -- | CR 105.4: mana of colours the producing player chooses, spread as given.
    AnyColor ColorSpread.ColorSpread
  | -- | CR 607.2d: one mana of the colour an ability linked to this one chose
    -- (Coldsteel Heart), or an earlier ChooseQuality in the same resolution
    -- (CR 608.2d; Radiant Lotus). Read off ObjectChoices.colors, last known
    -- information included (CR 608.2h).
    --
    -- NOT A CHOICE: the colour is settled, so nothing prompts. No colour chosen
    -- yields NO option rather than a fallback colour, which would be the engine
    -- making a player's choice.
    Chosen
  | -- | CR 106.11: an effect that would add mana represented by a snow mana
    -- symbol adds that much COLORLESS mana instead. One symbol, one mana. NOT
    -- spelled `OfType Colorless` in card data:
    -- Parun.Engine.Production.produced owns the rewrite.
    --
    -- Carries NO snow-ness: CR 107.4h asks whether the SOURCE is snow, so a
    -- nonsnow permanent that adds {S} adds mana that cannot pay {S}.
    SnowSymbol
  | -- | CR 607.2e: the run of mana a linked ability noted for the source (GameState.notes), settled whole (Ice Cauldron) or chosen among its types, spread as given (Jeweled Amulet).
    Noted (Maybe ColorSpread.ColorSpread)
  | -- | CR 106.7: a type other permanents could produce (Star Compass).
    CouldProduce CouldProduce.CouldProduce
  | -- | CR 701.10f: as much of each type as the counted pool holds, doubling
    -- it (Doubling Cube).
    Pooled ManaCount.ManaCount
  | -- | CR 106.12a: a type the permanent this ability saw tapped for mana
    -- produced (Binding.manaSource), Mana Flare's "any type that land produced".
    ProducedByTapped
  | -- | CR 903.4 / 702.124c: one mana of a colour in the producing player's
    -- commanders' combined colour identity (Command Tower); none without a
    -- commander (CR 903.4f).
    InCommanderIdentity
  | -- | CR 207.5: one mana of either colour circled on the source as its deck
    -- was built (Cryptic Spires), read off ProjectedCharacteristics.circled.
    Circled
  | -- | CR 905.2b: one mana of a colour the producing player noted during the draft for cards of this name (Paliano, the High City).
    DraftNoted CardName.CardName
  | -- | CR 105.2 / 106.1a: mana of the colours among the objects the filter matches, each settled (Bloom Tender) or one chosen (Pit of Offerings).
    ColorAmong ColorAmong.ColorAmong
  | -- | CR 106.8-106.11: the mana the mana costs of the objects the filter matches represent, a half chosen per hybrid symbol (Elemental Resonance, Charmed Pendant).
    ManaCostOf ManaCostOf.ManaCostOf
  deriving (Eq, Ord, Show)
