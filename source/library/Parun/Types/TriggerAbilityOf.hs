{-# LANGUAGE Safe #-}

module Parun.Types.TriggerAbilityOf where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.TriggerChoice as TriggerChoice

-- | The payload of Parun.Types.Effect's TriggerAbilityOf arm (CR 603.2).
data TriggerAbilityOf = MkTriggerAbilityOf
  { ref :: ObjectRef.ObjectRef,
    which :: TriggerChoice.TriggerChoice
  }
  deriving (Eq, Ord, Show)
