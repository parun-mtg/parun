{-# LANGUAGE Safe #-}

-- CR 607.2d: reading and writing one of an ability's ordered choices of a
-- quality by its Parun.Types.ChoiceOrdinal.
module Parun.Engine.ChoiceOrdinal where

import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChoiceReading as ChoiceReading

-- | How many choices come before the ordinal's: every one before Latest.
earlier :: ChoiceOrdinal.ChoiceOrdinal -> [a] -> Int
earlier ordinal choices = case ordinal of
  ChoiceOrdinal.First -> 0
  ChoiceOrdinal.Second -> 1
  ChoiceOrdinal.Third -> 2
  ChoiceOrdinal.Latest -> Foldable.length choices

-- | The choice the ordinal names, Nothing where fewer were made; Latest names
-- the newest.
chosenAt :: ChoiceOrdinal.ChoiceOrdinal -> NonEmpty.NonEmpty a -> Maybe a
chosenAt ordinal choices = case ordinal of
  ChoiceOrdinal.Latest -> Just (NonEmpty.last choices)
  _ -> Maybe.listToMaybe (drop (earlier ordinal []) (NonEmpty.toList choices))

-- | The choices the reading names: the one at its ordinal, or every one.
chosenBy :: ChoiceReading.ChoiceReading -> NonEmpty.NonEmpty a -> [a]
chosenBy reading = case reading of
  ChoiceReading.At ordinal -> Maybe.maybeToList . chosenAt ordinal
  ChoiceReading.AnyChoice -> NonEmpty.toList

-- | The choices before the ordinal's: the options a Distinct choice leaves out.
before :: ChoiceOrdinal.ChoiceOrdinal -> Maybe (NonEmpty.NonEmpty a) -> [a]
before ordinal old = let choices = foldMap NonEmpty.toList old in take (earlier ordinal choices) choices

-- | `x` written at the ordinal, replacing the choice there and every later one;
-- at Latest, after every one.
chooseAt :: ChoiceOrdinal.ChoiceOrdinal -> a -> Maybe (NonEmpty.NonEmpty a) -> NonEmpty.NonEmpty a
chooseAt ordinal x old = NonEmpty.prependList (before ordinal old) (NonEmpty.singleton x)
