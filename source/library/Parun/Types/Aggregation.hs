{-# LANGUAGE Safe #-}

module Parun.Types.Aggregation where

import qualified Parun.Types.DistinctOf as DistinctOf
import qualified Parun.Types.Trait as Trait

-- | How a Parun.Types.Count turns its matched set into a number: not always
-- "length", since CR 208.2a's Tarmogoyf counts the distinct card types.
--
-- Parametric in `quantity` to break a module cycle: Greatest reads a
-- Parun.Types.Quantity, which already embeds a Count.
data Aggregation quantity
  = -- | How many members the Filter kept. Named for the SCOPE's candidates
    -- rather than for objects: Parun.Types.Scope.OverPlayers folds over players,
    -- and CR 109.1's list of what an object is has no player in it.
    Members
  | -- | How many distinct values of one characteristic the members have among
    -- them: Tarmogoyf's card types, Vivid's "the number of colors among
    -- permanents you control" (Volatile Rift), domain's "the number of basic
    -- land types among lands you control" (Tribal Flames).
    Distinct DistinctOf.DistinctOf
  | -- | The most members that share one value of the Trait: Synchronized
    -- Eviction's creature type (CR 205.3m), Rowdy Crew's card type (CR 205.2a),
    -- Sphinx's Tutelage's colour (CR 105.2).
    MostSharing Trait.Trait
  | -- | The most members with different names (CR 201.2b) -- The Necrobloom's
    -- "seven or more lands with different names".
    DistinctNames
  | -- | The largest value of a per-member quantity: "the greatest mana value
    -- among artifacts you control" (Karn, Legacy Reforged). The least is this
    -- arm between two Arithmetic.Negate (Balance).
    Greatest quantity
  | -- | The sum of a per-member quantity: "the total mana value of cards you
    -- own in exile" (Ashiok, Wicked Manipulator's -7). Proved apart from
    -- Members and Greatest by
    -- planeswalker/cr-107-3-202-3-the-7-s-x-is-the-total-mana-value-of-the-cards.
    Total quantity
  deriving (Eq, Ord, Show)
