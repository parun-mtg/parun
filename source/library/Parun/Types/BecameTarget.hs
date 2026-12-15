{-# LANGUAGE Safe #-}

module Parun.Types.BecameTarget where

import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.StackObjectKind as StackObjectKind

-- | CR 601.2c: one object or player BECOMING A TARGET of a spell or ability --
-- "the chosen objects and\/or players each become a target of that spell. (Any
-- abilities that trigger when those objects and\/or players become the target of
-- a spell trigger at this point ...)". Recorded by Parun.Engine.Event.Caused.becameTarget,
-- the one funnel every announcement goes through, once per targeted recipient.
-- CR 602.2b and CR 603.3d put an activated and a triggered ability through the
-- same rule, and `kind` tells all three apart.
--
-- An announcement is not the only way in. CR 115.1 has the targets declared "as
-- part of the process of putting the spell or ability on the stack", and CR
-- 707.10c puts a COPY there with targets nobody announced, so
-- Parun.Engine.Resolve's CopyStackObject arm records them the same way.
--
-- A record rather than positional fields, Parun.Types.Countering's reason: `source`
-- and the ObjectId inside `targeted` are the two ends of the same act, so a
-- caller that swapped them would still typecheck.
data BecameTarget = MkBecameTarget
  { -- | What became a target -- the permanent CR 702.21a's ward is on, or CR
    -- 115.1's targeted PLAYER, which that rule makes a target in its own right.
    -- A Recipient rather than an ObjectId because rule 601.2c names the two in
    -- one breath, so one event with a Recipient beats two events. The live id on
    -- the stack or battlefield, as of the announcement.
    targeted :: Recipient.Recipient,
    -- | The spell or ability that named it. CR 701.6a's countering takes this id,
    -- so it is the STACK object either way: the spell itself for a spell, and the
    -- ability object -- not CR 113.7's source permanent -- for an ability, since
    -- that is what a ward trigger counters.
    source :: ObjectId.ObjectId,
    -- | Which of CR 601.2c's announcement roads `source` came by. Dormant Gomazoa reads
    -- "the target of A SPELL" (CR 112.1) where ward and Amulet of Safekeeping read
    -- "a spell or ability",
    -- and the matcher that answers both is pure with no GameState, so the
    -- classification has to ride on the event rather than be looked up from it.
    kind :: StackObjectKind.StackObjectKind,
    -- | CR 405.4: who controlled `source` as it was put onto the stack. The player
    -- an "an opponent controls" clause compares against CR 109.5's "you" -- rule
    -- 702.21a's ward and Amulet of Safekeeping's alike -- and the one each of them
    -- offers its cost to.
    --
    -- Captured here rather than re-derived at match time, for
    -- Countering.controller's reason: the targeting object can leave the stack
    -- before anything reads this, and re-deriving would then read control at the
    -- scan boundary rather than at the event.
    controller :: PlayerId.PlayerId,
    -- | CR 702.165a: the family of the keyword that represents `source`, for a
    -- triggered or activated ability a keyword mints (Event.keywordOf);
    -- Nothing for every other spell or ability. Captured at the event, for
    -- `controller`'s reason.
    keyword :: Maybe KeywordFamily.KeywordFamily,
    -- | CR 115.7: the source of the effect that changed `source`'s targets to
    -- this one; Nothing for an announcement and a copy's (CR 707.10c). What
    -- Psychic Battle's "changing targets this way" reads.
    changedBy :: Maybe ObjectId.ObjectId,
    -- | Whether a player chose it (CR 601.2c, 707.10c, 115.7); False for a
    -- target its effect fixed or drew at random (CR 707.10, 707.10d, 707.10e,
    -- 115.7a). What Psychic Battle's "a player chooses" reads.
    chosen :: Bool
  }
  deriving (Eq, Ord, Show)
