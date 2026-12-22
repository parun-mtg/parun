{-# LANGUAGE Safe #-}

module Parun.Types.GuessOver where

-- | What a Parun.Types.Guess's proposition is matched over: the one card its
-- subject names, or the cards it names taken together.
data GuessOver
  = -- | The one card named -- Master of Predicaments; no card is a wrong guess
    -- (Gollum, Scheming Guide's ruling), and several are none (CR 609.3).
    TheCard
  | -- | Whether any card named matches, none being a guess too -- Liar's
    -- Pendulum's "whether a card with that name is in your hand".
    AnyCard
  deriving (Bounded, Enum, Eq, Ord, Show)
