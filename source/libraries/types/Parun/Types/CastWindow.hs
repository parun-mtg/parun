{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.CastWindow where

import qualified Data.Data as Data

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
  | -- | CR 601.2i / 707.10: this turn's casts but the evaluated object's own,
    -- so "another spell" leaves out the spell asking (Burrog Barrage).
    OtherThanEvaluated
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
