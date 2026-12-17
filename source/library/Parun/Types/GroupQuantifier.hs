{-# LANGUAGE Safe #-}

module Parun.Types.GroupQuantifier where

-- | How many members of a Parun.Types.Anchor.AnyObject group the candidate must relate to, or which of their values.
data GroupQuantifier
  = -- | CR 109.2: at least one member, "a creature you control" (Pattern Matcher).
    AnyMember
  | -- | CR 608.2c: every member, "each creature tapped this way" (Cryptic Gateway).
    EachMember
  | -- | CR 105.2: a value held by as many members as any other value, "the most common color ... or a color tied for most common" (Heroic Defiance).
    MostCommon
  | -- | CR 105.2: a value every member holds, "as long as they all share a color" (Common Cause).
    CommonToEach
  | -- | CR 601.2i: the latest member in the order its members joined, "the spell most recently cast this turn" (Mana Maze).
    LatestMember
  deriving (Bounded, Enum, Eq, Ord, Show)
