{-# LANGUAGE Safe #-}

module Parun.Types.CastWindow where

-- | Which casts a count over EventShape.SpellCast folds. Bounded and Enum for
-- Parun.Codec.CastWindow's Arm.enum.
data CastWindow
  = -- | CR 601.2i: every spell cast this turn, the event log's own extent.
    ThisTurn
  | -- | CR 601.2i: every spell cast this game (Game.castsThisGame).
    ThisGame
  | -- | CR 702.40a: this turn's casts before the object the count is evaluated
    -- against, so a spell cast in response isn't counted.
    BeforeEvaluated
  | -- | CR 601.2i / 707.10 / 400.7d: this turn's casts but the evaluated
    -- object's own, or that of the spell that became it, so "another spell"
    -- leaves out the asker (Burrog Barrage, Hotheaded Giant).
    OtherThanEvaluated
  deriving (Bounded, Enum, Eq, Ord, Show)
