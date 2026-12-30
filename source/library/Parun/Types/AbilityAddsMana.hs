{-# LANGUAGE Safe #-}

module Parun.Types.AbilityAddsMana where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | CR 605.1b's "mana being added to a player's mana pool", read by a
-- bystander: which player has to add it, what the ability's source has to be,
-- and which mana they have to add.
data AbilityAddsMana = MkAbilityAddsMana
  { player :: PlayerRelation.PlayerRelation,
    source :: Filter.Filter Keyword.Keyword,
    mana :: ManaSpecification.ManaSpecification
  }
  deriving (Eq, Ord, Show)
