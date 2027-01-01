{-# LANGUAGE Safe #-}

module Parun.Types.SearchBudget where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Playout as Playout
import qualified Parun.Types.SearchMethod as SearchMethod

-- | How hard the search bot (Parun.Play.Search) looks at a decision, and
-- how it plays each playout out.
data SearchBudget = MkSearchBudget
  { -- | The playouts of each option, each in a world of its own.
    samples :: Natural.Natural,
    -- | The turns a playout may begin after the decision's before it is cut off and scored.
    turns :: Natural.Natural,
    -- | The prompts a playout is answered, concessions aside, before it is cut off and scored.
    prompts :: Natural.Natural,
    -- | The worlds dealt once, weighed and drawn among; none deals each playout's world fresh.
    candidates :: Natural.Natural,
    -- | Who answers every seat's prompts in a playout.
    playout :: Playout.Playout,
    -- | The percent of decisions taking the best of the options below the best, none below a pass.
    mistakes :: Natural.Natural,
    -- | The standard errors a priority action must lead passing by to be taken; 0, any lead.
    margin :: Natural.Natural,
    -- | The further playouts of each of the options leading after `samples`.
    finals :: Natural.Natural,
    -- | How the playouts are spent across the options.
    method :: SearchMethod.SearchMethod
  }
  deriving (Eq, Ord, Show)
