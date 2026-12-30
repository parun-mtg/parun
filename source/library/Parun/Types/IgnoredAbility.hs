{-# LANGUAGE Safe #-}

module Parun.Types.IgnoredAbility where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 116.2d: one player has taken the special action that lets them ignore
-- the effect of a permanent's static ability, and for how long. A player-aimed
-- effect stops applying to them, and an object-aimed one stops restricting the
-- permanents THEY control (Parun.Engine.IgnoredAbility).
--
-- Keyed by the source AND the ability's name: one permanent may grant the
-- permission on one of two abilities, and two permanents may print the same
-- name.
data IgnoredAbility = MkIgnoredAbility
  { -- | Who ignores it: always the player who took the action.
    player :: PlayerId.PlayerId,
    -- | The permanent whose static ability is ignored.
    source :: ObjectId.ObjectId,
    -- | CR 116.2d's "that ability", by name: every row on that face carrying it is suppressed.
    ability :: AbilityName.AbilityName,
    -- | CR 116.2d's "for a duration", in the stored form Parun.Engine.Expiry sweeps.
    expiry :: Expiry.Expiry
  }
  deriving (Eq, Ord, Show)
