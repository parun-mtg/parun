{-# LANGUAGE Safe #-}

module Parun.Types.TappedForMana where

import qualified Data.Set as Set
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 106.12a: which permanent was tapped for mana, and which types of mana
-- that activation produced. `snapshot` is the permanent as the activation
-- began, before a cost could remove it (CR 608.2i).
data TappedForMana = MkTappedForMana
  { permanent :: ObjectId.ObjectId,
    mana :: Set.Set ManaType.ManaType,
    -- | CR 113.8: who tapped it, not always the permanent's controller (Piracy).
    player :: PlayerId.PlayerId,
    snapshot :: ObjectSnapshot.ObjectSnapshot
  }
  deriving (Eq, Ord, Show)
