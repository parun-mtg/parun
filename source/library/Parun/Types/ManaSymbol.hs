{-# LANGUAGE Safe #-}

module Parun.Types.ManaSymbol where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.HybridPhyrexian as HybridPhyrexian
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.SourceQuality as SourceQuality

-- | CR 107.4.
data ManaSymbol
  = Generic Natural.Natural
  | OfType ManaType.ManaType
  | -- | CR 107.4e: {W/U}, one mana of either type; the order is only the printed one.
    Hybrid Hybrid.Hybrid
  | -- | CR 107.4e: {2/B}, one mana of this type or two of any. {C/W}, always one mana, is a Hybrid.
    MonocoloredHybrid ManaType.ManaType
  | -- | CR 107.4f: one mana of this colour or 2 life, announced before paying (CR 118.13a-c).
    Phyrexian Color.Color
  | -- | CR 107.4f: {G/U/P}, one mana of either colour or 2 life.
    --
    -- Two prompts, each filtered by payability, reach exactly the three
    -- announcements of CR 601.2b's one question (Parun.Engine.Mana.announce).
    HybridPhyrexian HybridPhyrexian.HybridPhyrexian
  | -- | CR 107.4h: {S} and its kin in a cost, one mana of any type such a source made; not generic mana.
    FromSource SourceQuality.SourceQuality
  | -- | CR 107.3 / 601.2b: {X} in a cost, the X chosen once there is one and 0 before (CR 202.3e).
    Variable
  | -- | CR 601.2h / 609.4b: one generic mana of a confined X, payable only by these actual types.
    --
    -- Unprinted: a printed cost never says this, so Parun.CardSpec's "no card
    -- writes a confined X symbol, or an endless one" keeps it out of card data.
    ConfinedX (Set.Set ManaType.ManaType)
  | -- | CR 118.3 / 605.3a: any number of this symbol, paid only by a mana ability costing nothing.
    --
    -- Unprinted: a printed cost never says this, so Parun.CardSpec's "no card
    -- writes a confined X symbol, or an endless one" keeps it out of card data.
    Endless ManaSymbol
  deriving (Eq, Ord, Show)
