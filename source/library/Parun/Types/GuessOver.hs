{-# LANGUAGE Safe #-}

module Parun.Types.GuessOver where

-- | What a Parun.Types.Guess's proposition is matched over: the one card its
-- subject names, or the cards it names taken together.
data GuessOver
  = -- | The one card named; no card, or several, is no guess (CR 609.3) --
    -- Master of Predicaments.
    TheCard
  | -- | Whether any card named matches, none being a guess too -- Liar's
    -- Pendulum's "whether a card with that name is in your hand".
    AnyCard
  deriving (Bounded, Enum, Eq, Ord, Show)
