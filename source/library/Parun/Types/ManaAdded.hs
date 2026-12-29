{-# LANGUAGE Safe #-}

module Parun.Types.ManaAdded where

import qualified Data.Set as Set
import qualified Parun.Types.ManaAddedCause as ManaAddedCause
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 605.1b's "mana being added to a player's mana pool": which player added
-- it, whose ability made them, and which types of mana they added.
--
-- One per PLAYER per activation: CR 106.4 fills the pool each addition names,
-- and "causes you to add one or more mana" (Caged Sun) asks once of each
-- player's share however much of it there was.
data ManaAdded = MkManaAdded
  { player :: PlayerId.PlayerId,
    source :: ObjectId.ObjectId,
    mana :: Set.Set ManaType.ManaType,
    -- | CR 605.5a's question about this addition: was it an activated mana
    -- ability that added the mana? Parun.Engine.ManaAbility.isTriggeredManaAbility
    -- is the one reader.
    cause :: ManaAddedCause.ManaAddedCause
  }
  deriving (Eq, Ord, Show)
