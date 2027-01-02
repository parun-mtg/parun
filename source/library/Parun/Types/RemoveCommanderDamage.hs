{-# LANGUAGE Safe #-}

module Parun.Types.RemoveCommanderDamage where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 903.10a: commander damage taken back, without a change in life.
data RemoveCommanderDamage = MkRemoveCommanderDamage
  { -- | The commanders whose damage is forgotten.
    commanders :: ObjectRef.ObjectRef,
    -- | The players it was dealt to.
    from :: PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
