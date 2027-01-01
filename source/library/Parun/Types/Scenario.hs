{-# LANGUAGE Safe #-}

module Parun.Types.Scenario where

import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Parun.Types.Check as Check
import qualified Parun.Types.Played as Played
import qualified Parun.Types.Start as Start
import qualified Parun.Types.Timed as Timed

-- | A game in the terms a person would say it: set up this board, make these
-- decisions, check these facts.
data Scenario = MkScenario
  { description :: Text.Text,
    start :: Start.Start,
    timeline :: Seq.Seq Timed.Timed,
    -- | Checked where the run stopped, the one place a finished game can be.
    final :: Seq.Seq Check.Check,
    -- | What a recorded game was played with; the runner ignores it.
    played :: Maybe Played.Played
  }
  deriving (Eq, Ord, Show)
