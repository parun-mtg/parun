{-# LANGUAGE Safe #-}

module Parun.Types.PickedAct where

import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SlotName as SlotName

-- | CR 608.2d: what a later instruction does with an object
-- Parun.Types.ChoosePermanents or Parun.Types.BindObjects picks, so one it can't
-- be done to is not offered.
data PickedAct
  = -- | The act is performed on the pick.
    Caused CausedAct.CausedAct
  | -- | CR 701.3a: the pick is attached to what the slot names (Unexpected Request).
    AttachTo SlotName.SlotName
  | -- | CR 701.3a: the source is attached to the pick (Kudzu).
    AttachSource
  | -- | CR 122.6: a counter of the kind is put on the pick (Hunted Nightmare).
    PutCounter (CounterKind.CounterKind Keyword.Keyword)
  | -- | CR 608.2d: the pick is put onto the battlefield (Turntimber Symbiosis).
    PutOntoBattlefield
  deriving (Eq, Ord, Show)
