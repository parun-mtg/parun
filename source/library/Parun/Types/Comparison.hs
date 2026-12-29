{-# LANGUAGE Safe #-}

module Parun.Types.Comparison where

-- | How a measured number relates to its threshold
-- (Parun.Engine.Filter.compares).
--
-- The STRICT arms are for an operand that is another object's number (CR
-- 702.134a's mentor). Against a literal, a card writes the adjacent bound
-- instead: "fewer than ten" is AtMost 9.
data Comparison
  = Exactly
  | AtLeast
  | AtMost
  | LessThan
  | GreaterThan
  deriving (Bounded, Enum, Eq, Ord, Show)
