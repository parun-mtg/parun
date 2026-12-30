{-# LANGUAGE Safe #-}

module Parun.Types.LoopMembers where

-- | Which of the players and objects a CR 608.2f loop sweeps it actually runs
-- over (Parun.Types.ForEach).
data LoopMembers
  = -- | Every swept member, CR 608.2f's "for each ...".
    Every
  | -- | CR 608.2d: any number, chosen once by the resolving controller before the first iteration.
    AnyNumber
  | -- | CR 608.2d: exactly one of them, chosen likewise.
    One
  deriving (Bounded, Enum, Eq, Ord, Show)
