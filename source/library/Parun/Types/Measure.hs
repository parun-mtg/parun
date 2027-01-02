{-# LANGUAGE Safe #-}

module Parun.Types.Measure where

import qualified Parun.Types.KeywordFamily as KeywordFamily

-- | A numeric characteristic read off an object's projected view (Parun.Engine.Filter.measureOf).
data Measure
  = -- | CR 208.1: power.
    Power
  | -- | CR 208.1: toughness.
    Toughness
  | -- | CR 208.1: power plus toughness, where the object has both.
    TotalPowerAndToughness
  | -- | CR 208.1 / 202.3: toughness plus mana value, where the object has a toughness.
    TotalToughnessAndManaValue
  | -- | CR 208.4b: power through layer 7b, before what modifies it.
    BasePower
  | -- | CR 208.4b: toughness through layer 7b, before what modifies it.
    BaseToughness
  | -- | CR 208.2: the printed power, whatever set or modified it since.
    PrintedPower
  | -- | CR 208.2: the printed toughness, whatever set or modified it since.
    PrintedToughness
  | -- | CR 202.3: mana value.
    ManaValue
  | -- | CR 105.2: how many of the five colours the object is.
    ColorCount
  | -- | CR 201.2b: how many names the object has, 0 for one with none.
    NameCount
  | -- | CR 205.3m: how many creature types the object has.
    CreatureTypeCount
  | -- | CR 205.2a: how many card types the object has.
    CardTypeCount
  | -- | CR 306.5c: a planeswalker's loyalty, its loyalty counters.
    Loyalty
  | -- | CR 120.3e / 120.6: the damage marked on a permanent.
    MarkedDamage
  | -- | CR 709.5c / 709.5j: how many unlocked doors a permanent has.
    UnlockedDoors
  | -- | CR 709.5c / 709.5j: how many locked doors a permanent has.
    LockedDoors
  | -- | CR 201.1: its first name's place in alphabetical order (NameWords.alphabeticalPlace).
    AlphabeticalPlace
  | -- | CR 700.2d / 700.2e: how many modes were chosen for a modal spell, repeats counting.
    ModesChosen
  | -- | CR 115.9a / 601.2c: how many targets a stack object had chosen, once per word "target".
    TargetCount
  | -- | CR 602.1 / 113.2c: how many activated abilities the object has, each instance counting.
    ActivatedAbilityCount
  | -- | CR 702.164b: the sum of the N of every ability of that keyword family the object has.
    TotalKeywordValue KeywordFamily.KeywordFamily
  | -- | CR 601.2i: a spell's place among every spell cast this turn, itself included.
    CastOrdinal
  | -- | CR 123.6a: how many words its names together have, a blank not being one.
    NameWords
  | -- | How many releases its card was printed in (PrintingFacts.releases), no characteristic (CR 109.3).
    ReleaseCount
  | -- | Its printing's collector number, no characteristic (CR 109.3); none for one with no digit.
    CollectorNumber
  | -- | The year its printing was released (PrintingFacts.year), no characteristic (CR 109.3).
    ReleaseYear
  | -- | CR 207.1: how many capital letters are in its rules text (RulesText.capitalLetters).
    CapitalLetterCount
  | -- | CR 207.2c / 701 / 702: how many keywords and ability words it has (Trait.NamedAbility).
    NamedAbilityCount
  deriving (Eq, Ord, Show)

-- | Every value (Parun.Codec.MeasureSpec's "lists every constructor").
every :: [Measure]
every =
  [ Power,
    Toughness,
    TotalPowerAndToughness,
    TotalToughnessAndManaValue,
    BasePower,
    BaseToughness,
    PrintedPower,
    PrintedToughness,
    ManaValue,
    ColorCount,
    NameCount,
    CreatureTypeCount,
    CardTypeCount,
    Loyalty,
    MarkedDamage,
    UnlockedDoors,
    LockedDoors,
    AlphabeticalPlace,
    ModesChosen,
    TargetCount,
    ActivatedAbilityCount,
    CastOrdinal,
    NameWords,
    ReleaseCount,
    CollectorNumber,
    ReleaseYear,
    CapitalLetterCount,
    NamedAbilityCount
  ]
    <> fmap TotalKeywordValue [minBound .. maxBound]
