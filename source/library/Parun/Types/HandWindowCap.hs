{-# LANGUAGE Safe #-}

module Parun.Types.HandWindowCap where

-- | CR 103.5b / CR 103.6: whether a pre-game window re-offers a card whose
-- action has already been taken. The rule the window implements says which, so
-- the window passes it in.
data HandWindowCap
  = -- | CR 103.5b: no cap across a declaration, nor before the shuffle; a card drawn back is fresh.
    --
    -- (docs/decisions/whether-a-mulligan-time-action-can-be-repeated-before-declaring.md)
    Repeatable
  | -- | CR 103.6b: one reveal per CARD, not per action; CR 103.6a's action is uncapped.
    RevealOncePerCard
  deriving (Bounded, Enum, Eq, Ord, Show)
