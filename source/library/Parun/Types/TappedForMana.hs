{-# LANGUAGE Safe #-}

module Parun.Types.TappedForMana where

import qualified Data.Set as Set
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 106.12a's event: which permanent was tapped for mana, and which types of
-- mana that activation produced.
--
-- The TYPES are here because CR 106.12a's second half asks for them and nothing
-- on the board can answer afterwards: a Parun.Types.ManaUnit carries no
-- reference to its source and may already have been spent. A SET, the rule
-- reading no amount.
--
-- The SNAPSHOT is the permanent as the activation began: Desolation asks
-- whether it was a land when it was tapped, and a cost such as Crystal Vein's
-- sacrifice may already have removed it (CR 608.2i).
data TappedForMana = MkTappedForMana
  { permanent :: ObjectId.ObjectId,
    mana :: Set.Set ManaType.ManaType,
    -- | The player who tapped it: the mana ability's controller (CR 113.8), who
    -- differs from the permanent's where an effect lets another player tap it
    -- (Piracy).
    player :: PlayerId.PlayerId,
    snapshot :: ObjectSnapshot.ObjectSnapshot
  }
  deriving (Eq, Ord, Show)
