{-# LANGUAGE Safe #-}

module Parun.Types.ModifyTarget where

import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | Apply this modification to the objects the ObjectRef names, for this duration.
data ModifyTarget ability = MkModifyTarget
  { duration :: Duration.Duration,
    modification :: Modification.Modification ability,
    ref :: ObjectRef.ObjectRef,
    -- | The slot for each object as its quantities freeze (CR 701.10b); Nothing freezes them once.
    --
    -- (data/scenarios/power-toughness/cr-701-10b-611-2c-god-eternal-rhonas-doubles-each-creature-s-own-power-frozen.json)
    each :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
