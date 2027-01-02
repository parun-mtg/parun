{-# LANGUAGE Safe #-}

module Parun.Types.Aggregation where

import qualified Data.Set as Set
import qualified Parun.Types.DistinctOf as DistinctOf
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Trait as Trait

-- | How a Parun.Types.Count turns its matched set into a number.
--
-- Parametric in `quantity` to break a module cycle: Greatest reads a
-- Parun.Types.Quantity, which already embeds a Count.
data Aggregation quantity
  = -- | How many members the Filter kept, objects or players (Parun.Types.Scope.OverPlayers).
    Members
  | -- | How many distinct values of one characteristic the members have among them (Tarmogoyf).
    Distinct DistinctOf.DistinctOf
  | -- | The most members that share one value of the Trait (Synchronized Eviction).
    MostSharing Trait.Trait
  | -- | The most members with different names (CR 201.2b).
    DistinctNames
  | -- | The most members that are each a different one of these subtypes, as a party is (CR 700.8a).
    OneOfEach (Set.Set Subtype.Subtype)
  | -- | The largest per-member quantity; the least is this arm between two Arithmetic.Negate.
    Greatest quantity
  | -- | The most consecutive integers among a per-member quantity's values, repeats counting once.
    LongestRun quantity
  | -- | The sum of a per-member quantity.
    --
    -- (planeswalker/cr-107-3-202-3-the-7-s-x-is-the-total-mana-value-of-the-cards)
    Total quantity
  deriving (Eq, Ord, Show)
