{-# LANGUAGE Safe #-}

module Parun.Types.ObjectRestriction where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.RestrictedAction as RestrictedAction

-- | CR 101.2: an effect saying permanents can't undergo one game action, a cost
-- calling for that action included (CR 118.3). Not a Parun.Types.Modification:
-- CR 613.11 puts this among the effects that change game rules.
--
-- Only Parun.Engine.ObjectRestriction may interpret it, live on every read.
data ObjectRestriction = MkObjectRestriction
  { -- | Which game action it forbids.
    action :: RestrictedAction.RestrictedAction,
    -- | Which permanents can't undergo it, re-derived every time it is asked (CR 611.3a).
    affected :: Affected.Affected,
    -- | CR 611.3a's "as long as"; Nothing is the ungated prohibition.
    while :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
