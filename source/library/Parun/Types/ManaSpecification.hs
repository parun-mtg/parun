{-# LANGUAGE Safe #-}

module Parun.Types.ManaSpecification where

import qualified Data.Set as Set
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ProductionTag as ProductionTag

-- | Which mana a tap must have produced for the ability to trigger
-- (CR 106.12a), or may pay for an activation or a spell (the SpendOnly
-- restrictions and Parun.Types.AlternativeCost.spendOnly).
data ManaSpecification
  = -- | CR 106.12a: any mana at all.
    AnyMana
  | -- | CR 607.2d: the colour chosen for the ability's own object; with none chosen, no mana.
    ChosenColor
  | -- | CR 106.1b: mana of this printed type.
    OfType ManaType.ManaType
  | -- | CR 106.3: mana whose source carried every one of these production tags.
    ProducedBy (Set.Set ProductionTag.ProductionTag)
  | -- | CR 601.2h: no mana at all (Hogaak, Arisen Necropolis).
    NoMana
  deriving (Eq, Ord, Show)
