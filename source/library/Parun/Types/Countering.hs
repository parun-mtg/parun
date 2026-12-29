{-# LANGUAGE Safe #-}

module Parun.Types.Countering where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 701.6a: one act of COUNTERING a spell or ability, recorded by
-- Parun.Engine.Event.Counterspell.counter, the one funnel. A record because
-- `countered` and `source` are both ObjectIds, so a caller that swapped
-- positional fields would still typecheck.
--
-- TWO GameEvent arms over it, SpellCountered and AbilityCountered: Baral, Chief
-- of Compliance's "counters A SPELL" must stay silent when an ability is
-- countered. Parun.BoardEffectSpec's GlenElendrasAnswer groups are the fence.
data Countering = MkCountering
  { -- | CR 701.6a: the spell or ability that was countered, as it was on the
    -- stack. The id is already dead by the time any reader sees this (CR
    -- 400.7); carried so two counters in one batch are distinguishable
    -- entries.
    countered :: ObjectId.ObjectId,
    -- | The spell or ability that did the countering: the resolving spell
    -- itself for a spell, and CR 113.7's SOURCE PERMANENT, not the ability
    -- object, for an ability. Parun.Engine.Event.Trigger.participants reads
    -- it for CR 801.7's range.
    source :: ObjectId.ObjectId,
    -- | CR 405.4: who controlled `source` AT THE MOMENT IT COUNTERED, the
    -- player "a spell or ability YOU CONTROL" compares against CR 109.5's
    -- "you".
    --
    -- Captured rather than re-derived from `source` at match time: a countering
    -- SPELL is already in a graveyard under a new id (CR 400.7, 608.2n), a
    -- countering ABILITY's source may have been sacrificed, and even a source
    -- still there would answer with control at the scan rather than at the
    -- event.
    controller :: PlayerId.PlayerId,
    -- | CR 601.2i, 603.10e: who cast `countered`, read as it left the stack.
    -- Nothing for an ability and for a spell nobody cast (CR 707.10's copy).
    caster :: Maybe PlayerId.PlayerId
  }
  deriving (Eq, Ord, Show)
