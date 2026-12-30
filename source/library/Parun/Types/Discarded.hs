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

-- The cause is a field rather than a second event: cycling is one discard
-- (CR 702.29a), and a reader matching two events would answer twice
-- (CR 702.29d).
data Discarded = MkDiscarded
  { player :: PlayerId.PlayerId,
    card :: ObjectId.ObjectId,
    cause :: DiscardCause.DiscardCause,
    -- | CR 702.35a: the madness ability whose replacement exiled this card; Nothing otherwise.
    --
    -- Recorded at the discard, never re-read off the exiled card: a granted
    -- madness still triggers once its grantor has left (CR 603.2).
    madness :: Maybe (KeywordCost.KeywordCost Keyword.Keyword),
    -- | CR 609.1: the spell or ability whose effect made the discard.
    causedBy :: Maybe Cause.Cause,
    -- | CR 107.3e: the X of the ability this discard paid for, kept as the ability may be gone.
    announcedX :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
