{-# LANGUAGE Safe #-}

module Parun.Types.LearnMode where

-- | CR 701.48a: which of learning's two branches a learning player takes. The
-- rule's sequential "you may"s are offered together, so declining both is the
-- ABSENCE of a mode rather than a third constructor.
data LearnMode
  = -- | Rule 701.48a's first two sentences: discard a card, then draw a card.
    DiscardAndDraw
  | -- | Rule 701.48a's third sentence: reveal a Lesson card this player owns
    -- from outside the game and put it into their hand.
    TakeLesson
  deriving (Bounded, Enum, Eq, Ord, Show)
