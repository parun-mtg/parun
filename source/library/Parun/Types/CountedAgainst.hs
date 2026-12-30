{-# LANGUAGE Safe #-}

module Parun.Types.CountedAgainst where

-- | What Parun.Types.CostModifier.perEach is counted against, and whose "you"
-- it reads (CR 109.5, CR 601.2f).
data CountedAgainst
  = -- | The cost change's source, with its controller as "you".
    ChangeSource
  | -- | The spell or activation being paid for, with the player paying as "you".
    PaidFor
  deriving (Bounded, Enum, Eq, Ord, Show)
