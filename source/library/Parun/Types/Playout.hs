{-# LANGUAGE Safe #-}

module Parun.Types.Playout where

-- | Who answers every seat's prompts in the search bot's playouts
-- (Parun.Play.Search.Rollout.rollout).
data Playout
  = -- | The random bot (Parun.Play.Game.bot).
    Random
  | -- | The greedy policy (Parun.Play.Search.Policy.greedy).
    Greedy
  | -- | The greedy policy, each target chosen by its effect's polarity
    -- (Parun.Play.Search.Policy.polar).
    Polar
  | -- | The polar policy, its modes and payments too chosen by their effects'
    -- classification (Parun.Play.Search.Policy.classified).
    Classified
  | -- | The classified policy, combat and the choice among cards and permanents
    -- made by rules of thumb (Parun.Play.Search.Policy.tactical).
    Tactical
  deriving (Bounded, Enum, Eq, Ord, Show)
