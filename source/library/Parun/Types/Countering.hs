{-# LANGUAGE Safe #-}

module Parun.Types.Countering where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 701.6a: one act of COUNTERING a spell or ability. Recorded by
-- Parun.Engine.Event.Counterspell.counter, the one funnel every countering in the engine goes
-- through.
--
-- A record rather than three positional fields on the GameEvent arms that carry
-- it: two of the three are ObjectIds, and `countered` and `source` are the two
-- ends of the same act, so a caller that swapped them would still typecheck.
--
-- ONE record for both of rule 701.6a's subjects, and TWO GameEvent arms over it
-- --- GameEvent.SpellCountered and GameEvent.AbilityCountered. The act is the
-- same act, and the difference the readers care about is which KIND of object
-- was cancelled: Baral, Chief of Compliance's "counters A SPELL" must stay
-- silent when an ability is countered, and that is the constructor's job rather
-- than a field's. Widening one arm to carry both is what would make Baral fire;
-- Parun.BoardEffectSpec's GlenElendrasAnswer groups are the fence.
data Countering = MkCountering
  { -- | CR 701.6a: the spell or ability that was countered, as it was on the
    -- stack. The id is already dead by the time any reader sees this: a
    -- countered spell leaves the stack through Parun.Engine.Event.Core.changeZone and
    -- CR 400.7 mints a fresh incarnation in the graveyard, and a countered
    -- ability just leaves the stack (CR 701.6a). Carried anyway, because it
    -- is WHAT HAPPENED -- the event otherwise says only that somebody countered
    -- something, and two counters in one batch would be indistinguishable
    -- entries.
    countered :: ObjectId.ObjectId,
    -- | The spell or ability that did the countering, which is what Baral, Chief
    -- of Compliance's "a spell or ability YOU CONTROL counters a spell" names.
    -- Whichever object Parun.Engine.Resolve calls the effect's source: the
    -- resolving spell itself for a spell, and CR 113.7's SOURCE PERMANENT -- not
    -- the ability object -- for an ability.
    --
    -- Nothing reads it yet. Carried because it is the other end of the act this
    -- record describes, and because a condition scoped to the bearer ("whenever
    -- THIS creature counters a spell") is the one thing `controller` below could
    -- not answer.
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
