{-# LANGUAGE Safe #-}

module Parun.Types.CostDirection where

-- | CR 601.2f: whether a spell's own cost sentence takes mana off its total,
-- puts mana on it, or restates an additional cost the rules put there. Rides Parun.Types.CostReduction. Not a Bool, for
-- Parun.Types.CostScale's reason.
data CostDirection
  = -- | "This spell costs {2} less to cast", Bury in Books.
    Less
  | -- | "This spell costs {2} more to cast", Dragon's Prey.
    More
  | -- | CR 903.8: paid in place of the {2} for each previous cast, Liesa, Shroud of Dusk.
    InsteadOfTax
  deriving (Bounded, Enum, Eq, Ord, Show)
