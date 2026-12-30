{-# LANGUAGE Safe #-}

module Parun.Types.ManaAdded where

import qualified Data.Set as Set
import qualified Parun.Types.ManaAddedCause as ManaAddedCause
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 605.1b: a player added mana to their pool: who, whose ability made it,
-- and its types. One per player per activation (CR 106.4).
data ManaAdded = MkManaAdded
  { player :: PlayerId.PlayerId,
    source :: ObjectId.ObjectId,
    mana :: Set.Set ManaType.ManaType,
    -- | CR 605.5a: what added the mana.
    cause :: ManaAddedCause.ManaAddedCause
  }
  deriving (Eq, Ord, Show)
