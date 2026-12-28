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
    -- | The turns a playout may begin after the decision's before it is cut
    -- off and its position scored.
    turns :: Natural.Natural,
    -- | The prompts a playout is answered before it is cut off and its
    -- position scored.
    prompts :: Natural.Natural,
    -- | The worlds dealt once and weighed by how likely the opponents' plays
    -- were in each, every playout's world drawn among them; none, each
    -- playout's world dealt fresh.
    candidates :: Natural.Natural,
    -- | Who answers every seat's prompts in a playout.
    playout :: Playout.Playout,
    -- | The percent of searched decisions at which the option scored best
    -- among those scored below the best and no lower than a pass is taken, a
    -- mistake.
    mistakes :: Natural.Natural,
    -- | The standard errors a priority action's lead over passing must reach
    -- to be taken; 0, any lead.
    margin :: Natural.Natural,
    -- | The further playouts of each of the options leading after `samples`.
    finals :: Natural.Natural,
    -- | The further prompts a playout of a declaration of attackers is
    -- answered, through one more turn, to reach the attack back; none, it is
    -- cut off where any other is.
    swings :: Natural.Natural,
    -- | How the playouts are spent across the options.
    method :: SearchMethod.SearchMethod
  }
  deriving (Eq, Show)
