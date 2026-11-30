{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.LifeChange where

import qualified Data.Data as Data
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 119.3: a player's life total moved, by how much, a loss's cause, the
-- spell or ability that caused it, and whether it was their first record in that direction this turn, stamped as it
-- happened (Parun.Engine.Event.lifeChanged) and again if CR 734.1 cuts an
-- earlier one (Parun.Engine.Event.restampLifeChanges).
data LifeChange = MkLifeChange
  { player :: PlayerId.PlayerId,
    amount :: Natural.Natural,
    first :: Bool,
    -- | CR 119.3 / 119.4 / 120.3a: what caused a loss, Nothing on a gain.
    cause :: Maybe LifeLossCause.LifeLossCause,
    -- | CR 609.1: the spell or ability whose effect caused the change, gain or
    -- loss (Scratch.causing); Nothing for one no spell or ability caused (a
    -- combat damage lifelink gain).
    causedBy :: Maybe Cause.Cause
  }
  deriving (Data.Data, Eq, Ord, Show)
