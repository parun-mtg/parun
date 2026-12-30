{-# LANGUAGE Safe #-}

module Parun.Types.GrantLookAtExiled where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 406.3's look permission as an instruction gives it, and CR 702.75a's
-- rider on top of it, together because hideaway gives BOTH at once.
data GrantLookAtExiled = MkGrantLookAtExiled
  { -- | The exiled cards the permission is written onto.
    cards :: ObjectRef.ObjectRef,
    -- | CR 406.3: who may look, CR 109.5's "you" by default.
    player :: PlayerRef.PlayerRef,
    -- | CR 702.75a: whether it ALSO follows control of the permanent that exiled the card.
    followsExiler :: Bool
  }
  deriving (Eq, Ord, Show)
