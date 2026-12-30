{-# LANGUAGE Safe #-}

module Parun.Types.Playout where

-- | Who answers every seat's prompts in the search bot's playouts
-- (Parun.Play.Search.Rollout.rollout).
data Playout
  = -- | The random bot (Parun.Play.Game.bot).
    Random
  | -- | The greedy policy (Parun.Play.Search.Policy.greedy).
    Greedy
  | -- | The greedy policy, each target chosen by its effect's polarity.
    Polar
  | -- | The polar policy, its modes and payments too chosen by their effects' classification.
    Classified
  | -- | The classified policy, combat and the choice among cards and permanents by rules of thumb.
    Tactical
  deriving (Bounded, Enum, Eq, Ord, Show)
