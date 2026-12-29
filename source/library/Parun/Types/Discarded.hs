{-# LANGUAGE Safe #-}

module Parun.Types.Discarded where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 701.9a: a player discarded a card, and what the discard WAS.

-- The cause is a FIELD rather than a sibling constructor because CR 702.29a makes
-- cycling a discard: one act has to be visible to both a "when you cycle this
-- card" trigger and a "whenever a player discards a card" one, and CR 702.29d
-- caps a "cycles or discards" ability at one trigger per card. A separate Cycled
-- event beside this one would be a second record of a single discard, and any
-- reader matching both would answer twice.
data Discarded = MkDiscarded
  { player :: PlayerId.PlayerId,
    card :: ObjectId.ObjectId,
    cause :: DiscardCause.DiscardCause,
    -- | CR 702.35a's "exiled this way": the madness ability whose replacement,
    -- applied by CR 616.1, redirected this discard into exile. Nothing where
    -- another row applied (Rest in Peace's).
    --
    -- RECORDED at the discard rather than re-read off the exiled card (CR
    -- 603.2): a granted madness whose grantor has left by the time triggers are
    -- gathered still triggers.
    madness :: Maybe (KeywordCost.KeywordCost Keyword.Keyword),
    -- | CR 609.1: the spell or ability whose effect made the
    -- discard, Parun.Types.Moved's `causedBy` for the same act.
    causedBy :: Maybe Cause.Cause,
    -- | CR 107.3e: the X announced for the ability whose activation cost this
    -- discard of the card itself paid; Nothing for every other discard, and
    -- for an ability with no X. Carried on the event, Parun.Types.TurnedFaceUp's
    -- reason: CR 702.29c's trigger reads it, and the ability may be gone by then.
    announcedX :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
