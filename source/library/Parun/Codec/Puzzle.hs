{-# LANGUAGE Safe #-}

module Parun.Codec.Puzzle where

import qualified Parun.Codec.Goal as Goal
import qualified Parun.Codec.Scenario as Scenario
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Puzzle as Puzzle

-- | A scenario's keys and two more. The brief is required, empty or not, so
-- that a misspelt key is refused.
codec :: Codec.Codec Puzzle.Puzzle
codec =
  Fields.object $
    Puzzle.MkPuzzle
      <$> Fields.contramap Puzzle.scenario Scenario.fields
      <*> Fields.required "goal" Goal.codec Puzzle.goal
      <*> Fields.required "brief" Common.text Puzzle.brief
