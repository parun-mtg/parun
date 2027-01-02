{-# LANGUAGE Safe #-}

module Parun.Types.Pair where

import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ObjectRef as ObjectRef

-- | CR 702.95a: the permanent an effect pairs its source with, and what it must
-- be, and stay, for the pairing to hold (CR 702.95c, 702.95e).
data Pair = MkPair
  { partner :: ObjectRef.ObjectRef,
    -- | Creature for soulbond, Battle for battlebond.
    partnerType :: CardType.CardType
  }
  deriving (Eq, Ord, Show)
