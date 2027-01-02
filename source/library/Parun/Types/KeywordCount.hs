{-# LANGUAGE Safe #-}

module Parun.Types.KeywordCount where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Devotion as Devotion
import qualified Parun.Types.KeywordTally as KeywordTally
import qualified Parun.Types.PlayerCounterTally as PlayerCounterTally
import qualified Parun.Types.PlayerRef as PlayerRef

-- | The N of a keyword, CR 702.21b's ward X (Parun.Types.Ward.perEach) or an
-- echo cost's X (Parun.Types.Echo.definedX): a printed number, or one the card
-- restates as a value its ability reads (CR 608.2h; soulshift's as it
-- triggers).
data KeywordCount keyword
  = -- | A printed number.
    Fixed Natural.Natural
  | -- | CR 208.1: the power of the object carrying the keyword.
    Power
  | -- | How many objects in the scope the filter keeps.
    Tally (KeywordTally.KeywordTally keyword)
  | -- | CR 122.1: how many counters of a kind, or of every kind, the players named have, summed.
    PlayerCounters PlayerCounterTally.PlayerCounterTally
  | -- | CR 119.1: a player's life total.
    LifeTotal PlayerRef.PlayerRef
  | -- | CR 122.1: how many counters of a kind are on the object carrying the keyword.
    ObjectCounters (CounterKind.CounterKind keyword)
  | -- | CR 700.5: a player's devotion.
    Devotion Devotion.Devotion
  deriving (Eq, Ord, Show)
