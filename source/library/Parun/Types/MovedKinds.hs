{-# LANGUAGE Safe #-}

module Parun.Types.MovedKinds where

import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity

-- | WHICH counters a CR 122.5 move carries, and how many of each.
--
-- The kind and the count are each settled by the card, by the player or by what
-- the objects bear. EachAbsentKind alone reads the second object for more than CR
-- 122.5's own impossibilities.
--
-- The count rides on the two arms that HAVE one rather than on a field beside
-- them, which every other arm would have to ignore.
--
-- Chosen takes its whole count out of the one kind picked, which is exact while
-- no kindless printing moves a stated count above one (Scryfall
-- @oracle:\/(^|[^a-z])move [^.]*counter\/@ with
-- @unique=cards&include_extras=true@, 2026-08-30). "Move two counters" would
-- refute it.
--
-- EveryOfKind is not Named with a clever count: a first side naming a GROUP has
-- no slot for a Quantity to aim at, and the tally is per first object.
data MovedKinds
  = -- | Fate Transfer's "move all counters": every kind on the first object, the
    -- whole tally of each (CR 122.5).
    Every
  | -- | Explorer's Cache's "move a +1\/+1 counter": the kind the card names, that
    -- many of it (CR 122.5).
    Named (CounterKind.CounterKind Keyword.Keyword) Quantity.Quantity
  | -- | Spike Cannibal's "move all +1\/+1 counters": the kind the card names, the
    -- whole tally of it on each first object (CR 122.5).
    EveryOfKind (CounterKind.CounterKind Keyword.Keyword)
  | -- | Agent's Toolkit's "move a counter": one kind the player picks, that many
    -- of it (CR 122.5).
    Chosen Quantity.Quantity
  | -- | Resourceful Defense's "move any number of counters": however many of
    -- however many kinds the player picks (CR 122.5).
    AnyNumber
  | -- | Goldberry, River-Daughter's "move one or more counters": 'AnyNumber' with
    -- the empty answer excluded, the card's own floor (CR 122.5).
    AtLeastOne
  | -- | Scrounging Bandar's "move any number of +1\/+1 counters": the kind the
    -- card names, however many of it the player picks (CR 122.5).
    AnyNumberOfKind (CounterKind.CounterKind Keyword.Keyword)
  | -- | Goldberry, River-Daughter's "move a counter of each kind not on
    -- Goldberry": one counter of each kind the DESTINATION does not already bear
    -- (CR 122.5).
    EachAbsentKind
  | -- | Takesies' "move up to one counter from each permanent": one counter of
    -- one kind the player picks, or none at all (CR 122.5).
    UpToOneChosen
  deriving (Eq, Ord, Show)

-- | The count the card asks for, for a caller that reads every Quantity an
-- effect holds. 'Nothing' under 'Every' and 'EveryOfKind', which ask for a tally
-- read off the first object rather than a number, under 'AnyNumber',
-- 'AtLeastOne' and 'AnyNumberOfKind', whose count is the player's answer, and
-- under
-- 'EachAbsentKind' and 'UpToOneChosen', whose one the card never writes down.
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

-- | The kind the CARD names, for a caller that reads every CounterKind an effect
-- holds -- 'quantityOf''s sibling, one field over. 'Nothing' wherever the card
-- writes no kind down: 'Every' reads the first object's whole tally,
-- 'EachAbsentKind' reads the destination's, and 'Chosen', 'AnyNumber',
-- 'AtLeastOne' and 'UpToOneChosen' ask the player.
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
