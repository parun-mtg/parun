{-# LANGUAGE Safe #-}

module Parun.Types.GroupQuantifier where

import qualified Parun.Types.Ties as Ties

-- | How many of a Parun.Types.Anchor.AnyObject group the candidate must relate
-- to, or by which value.
data GroupQuantifier
  = -- | CR 109.2: at least one member.
    AnyMember
  | -- | CR 608.2c: every member.
    EachMember
  | -- | CR 105.2: a value held by as many members as any other, by more where ties are excluded.
    MostCommon Ties.Ties
  | -- | CR 105.2: a value every member holds.
    CommonToEach
  | -- | CR 601.2i: the latest member in the order its members joined.
    LatestMember
  deriving (Eq, Ord, Show)
