{-# LANGUAGE Safe #-}

module Parun.Types.KeywordCount where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.KeywordTally as KeywordTally
import qualified Parun.Types.PlayerCounterTally as PlayerCounterTally
import qualified Parun.Types.PlayerRef as PlayerRef

-- | The N of CR 702.181a's "mobilize N", CR 702.189a's "firebending N", CR
-- 702.45a's "bushido N", CR 702.46a's "soulshift N" and CR 702.86a's
-- "annihilator N", CR 702.21b's ward X (Parun.Types.Ward.perEach) and an echo
-- cost's X (Parun.Types.Echo.definedX): a printed number, or one the card
-- restates as a value its ability reads (CR 608.2h; soulshift's as it triggers).
--
-- PARAMETRIC in the keyword for Parun.Types.Devour's reason: the Filter can name
-- a Keyword and Keyword names this. Only @KeywordCount Keyword.Keyword@ is ever
-- written.
data KeywordCount keyword
  = -- | A printed number (Dalkovan Packbeasts' mobilize 3).
    Fixed Natural.Natural
  | -- | CR 208.1: the power of the object carrying the keyword (Firebending
    -- Student's "firebending X, where X is this creature's power").
    Power
  | -- | How many objects in the scope the filter keeps (Avenger of the Fallen's
    -- "the number of creature cards in your graveyard").
    Tally (KeywordTally.KeywordTally keyword)
  | -- | CR 122.1: how many counters of a kind, or of every kind, a player has (Zuko, Firebending
    -- Master's "the number of experience counters you have").
    PlayerCounters PlayerCounterTally.PlayerCounterTally
  | -- | CR 119.1: a player's life total (Volcano Hellion's "echo {X}, where X
    -- is your life total").
    LifeTotal PlayerRef.PlayerRef
  | -- | CR 122.1: how many counters of a kind are on the object carrying the
    -- keyword (Ulamog, the Defiler's "the number of +1/+1 counters on it").
    ObjectCounters (CounterKind.CounterKind keyword)
  deriving (Eq, Ord, Show)
