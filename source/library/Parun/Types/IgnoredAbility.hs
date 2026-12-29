{-# LANGUAGE Safe #-}

module Parun.Types.IgnoredAbility where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 116.2d: one player has taken the special action that lets them ignore
-- the effect of a permanent's static ability, and for how long. A player-aimed
-- effect stops applying to them (Parun.Engine.PlayerEffect.applying), and an
-- object-aimed one stops restricting the permanents THEY control
-- (Parun.Engine.IgnoredAbility).
--
-- On Parun.Types.GameState rather than on the object: CR 604.2 ends the ability
-- with the permanent, so nothing has to travel with it.
--
-- Keyed by the source AND the ability's name (CR 116.2d's "the effect from that
-- ability"): one permanent may grant the permission on one of two abilities,
-- and two permanents may print the same name.
data IgnoredAbility = MkIgnoredAbility
  { -- | Who ignores it. The printed sentence's "that player" (CR 116.2d's "a
    -- player") -- always the player who took the action, since the action is the
    -- payment.
    player :: PlayerId.PlayerId,
    -- | The permanent whose static ability is ignored.
    source :: ObjectId.ObjectId,
    -- | CR 116.2d's "that ability", by the name its face gives it
    -- (PlayerStaticAbility.name, AffectedUnless.name, ActivationProhibition.name).
    -- Every row on that face carrying this name is suppressed, which is one row
    -- for a card naming one ability, two for Damping Engine's one sentence and
    -- three for Volrath's Curse's.
    ability :: AbilityName.AbilityName,
    -- | CR 116.2d's "for a duration", in the stored form Parun.Engine.Expiry
    -- sweeps. Every printed producer says "until end of turn", which arms as CR
    -- 514.2's Expiry.AtCleanup.
    expiry :: Expiry.Expiry
  }
  deriving (Eq, Ord, Show)
