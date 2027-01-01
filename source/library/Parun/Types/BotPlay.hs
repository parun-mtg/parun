{-# LANGUAGE Safe #-}

module Parun.Types.BotPlay where

import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.Weights as Weights

-- | How the search bot plays a seat, by name where it has one
-- (Parun.Play.Opponent.described).
data BotPlay = MkBotPlay
  { level :: Either SearchBudget.SearchBudget Difficulty.Difficulty,
    style :: Either Weights.Weights Persona.Persona
  }
  deriving (Eq, Ord, Show)
