{-# LANGUAGE Safe #-}

module Parun.Types.GroupQuantifier where

-- | How many members of a Parun.Types.Anchor.AnyObject group the candidate must relate to.
data GroupQuantifier
  = -- | CR 109.2: at least one member, "a creature you control" (Pattern Matcher).
    AnyMember
  | -- | CR 608.2c: every member, "each creature tapped this way" (Cryptic Gateway).
    EachMember
  deriving (Bounded, Enum, Eq, Ord, Show)
