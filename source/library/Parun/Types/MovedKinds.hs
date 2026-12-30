{-# LANGUAGE Safe #-}

module Parun.Types.MovedKinds where

import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity

-- | CR 122.5: which counters a move carries, and how many of each.
--
-- Chosen takes its whole count out of the one kind picked, which is exact while
-- no kindless printing moves a stated count above one (Scryfall
-- @oracle:\/(^|[^a-z])move [^.]*counter\/@ with
-- @unique=cards&include_extras=true@, 2026-08-30). "Move two counters" would
-- refute it.
data MovedKinds
  = -- | Every kind on the first object, the whole tally of each (CR 122.5).
    Every
  | -- | The kind the card names, that many of it (CR 122.5).
    Named (CounterKind.CounterKind Keyword.Keyword) Quantity.Quantity
  | -- | The kind the card names, the whole tally of it on each first object (CR 122.5).
    EveryOfKind (CounterKind.CounterKind Keyword.Keyword)
  | -- | One kind the player picks, that many of it (CR 122.5).
    Chosen Quantity.Quantity
  | -- | However many of however many kinds the player picks (CR 122.5).
    AnyNumber
  | -- | 'AnyNumber' with the empty answer excluded (CR 122.5).
    AtLeastOne
  | -- | The kind the card names, however many of it the player picks (CR 122.5).
    AnyNumberOfKind (CounterKind.CounterKind Keyword.Keyword)
  | -- | One counter of each kind the destination does not already bear (CR 122.5).
    EachAbsentKind
  | -- | One counter of one kind the player picks, or none at all (CR 122.5).
    UpToOneChosen
  deriving (Eq, Ord, Show)

-- | The count the card asks for, for a caller that reads every Quantity an
-- effect holds; 'Nothing' for a tally, for the player's answer, and for an
-- unwritten one.
quantityOf :: MovedKinds -> Maybe Quantity.Quantity
quantityOf x = case x of
  Every -> Nothing
  Named _ quantity -> Just quantity
  EveryOfKind _ -> Nothing
  Chosen quantity -> Just quantity
  AnyNumber -> Nothing
  AtLeastOne -> Nothing
  AnyNumberOfKind _ -> Nothing
  EachAbsentKind -> Nothing
  UpToOneChosen -> Nothing

-- | The kind the card names, for a caller that reads every CounterKind an effect holds.
kindOf :: MovedKinds -> Maybe (CounterKind.CounterKind Keyword.Keyword)
kindOf x = case x of
  Every -> Nothing
  Named kind _ -> Just kind
  EveryOfKind kind -> Just kind
  Chosen _ -> Nothing
  AnyNumber -> Nothing
  AtLeastOne -> Nothing
  AnyNumberOfKind kind -> Just kind
  EachAbsentKind -> Nothing
  UpToOneChosen -> Nothing
