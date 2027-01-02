{-# LANGUAGE Safe #-}

module Parun.Types.Untap where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef

-- | The payload of Parun.Types.Effect's Untap arm (CR 701.26b).
data Untap = MkUntap
  { ref :: ObjectRef.ObjectRef,
    -- | CR 608.2c: the player told to untap; Nothing for the resolving object's controller.
    untapper :: Maybe PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)

-- | Untap what the ObjectRef names, untapped by the controller.
plain :: ObjectRef.ObjectRef -> Untap
plain r = MkUntap {ref = r, untapper = Nothing}
