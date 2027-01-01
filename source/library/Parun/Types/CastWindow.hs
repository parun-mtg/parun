{-# LANGUAGE Safe #-}

module Parun.Types.CastWindow where

-- | Which casts a count over EventShape.SpellCast folds.
data CastWindow
  = -- | CR 601.2i: every spell cast this turn, the event log's own extent.
    ThisTurn
  | -- | CR 601.2i: every spell cast this game (Game.castsThisGame).
    ThisGame
  | -- | CR 601.2i / 109.5: every spell cast since your last turn began, this turn included.
    SinceYourLastTurnBegan
  | -- | CR 702.40a: this turn's casts before the evaluated object was cast, or played as a land.
    BeforeEvaluated
  | -- | CR 601.2i / 707.10 / 400.7d: this turn's casts but the one that is, or became, the asker.
    OtherThanEvaluated
  deriving (Bounded, Enum, Eq, Ord, Show)
