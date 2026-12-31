{-# LANGUAGE Safe #-}

module Parun.Types.Misplay where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Answer as Answer

-- | A decision a player says the search bot gets wrong (Parun.Play.Advice).
data Misplay = MkMisplay
  { -- | How many entries the timeline holds before the decision's, which is the player's own answer.
    at :: Natural.Natural,
    -- | What the bot would have answered.
    bot :: Answer.Answer
  }
  deriving (Eq, Ord, Show)
