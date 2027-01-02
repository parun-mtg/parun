{-# LANGUAGE Safe #-}

module Parun.Codec.Measure where

import qualified Parun.Codec.KeywordFamily as KeywordFamily
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.Measure as Measure

-- | 'Arm.keyed', so a nullary measure stays the bare tag the former 'Arm.enum'
-- wrote.
codec :: Codec.Codec Measure.Measure
codec = Arm.keyed tagOf arms

arms :: [Arm.Arm Measure.Measure]
arms =
  [ Arm.nullary "Power" Measure.Power,
    Arm.nullary "Toughness" Measure.Toughness,
    Arm.nullary "TotalPowerAndToughness" Measure.TotalPowerAndToughness,
    Arm.nullary "TotalToughnessAndManaValue" Measure.TotalToughnessAndManaValue,
    Arm.nullary "BasePower" Measure.BasePower,
    Arm.nullary "BaseToughness" Measure.BaseToughness,
    Arm.nullary "PrintedPower" Measure.PrintedPower,
    Arm.nullary "PrintedToughness" Measure.PrintedToughness,
    Arm.nullary "ManaValue" Measure.ManaValue,
    Arm.nullary "ColorCount" Measure.ColorCount,
    Arm.nullary "NameCount" Measure.NameCount,
    Arm.nullary "CreatureTypeCount" Measure.CreatureTypeCount,
    Arm.nullary "CardTypeCount" Measure.CardTypeCount,
    Arm.nullary "Loyalty" Measure.Loyalty,
    Arm.nullary "MarkedDamage" Measure.MarkedDamage,
    Arm.nullary "UnlockedDoors" Measure.UnlockedDoors,
    Arm.nullary "LockedDoors" Measure.LockedDoors,
    Arm.nullary "AlphabeticalPlace" Measure.AlphabeticalPlace,
    Arm.nullary "ModesChosen" Measure.ModesChosen,
    Arm.nullary "TargetCount" Measure.TargetCount,
    Arm.nullary "ActivatedAbilityCount" Measure.ActivatedAbilityCount,
    Arm.payload "TotalKeywordValue" KeywordFamily.codec Measure.TotalKeywordValue (\x -> case x of Measure.TotalKeywordValue y -> Just y; _ -> Nothing),
    Arm.nullary "CastOrdinal" Measure.CastOrdinal,
    Arm.nullary "NameWords" Measure.NameWords,
    Arm.nullary "ReleaseCount" Measure.ReleaseCount,
    Arm.nullary "CollectorNumber" Measure.CollectorNumber,
    Arm.nullary "ReleaseYear" Measure.ReleaseYear,
    Arm.nullary "CapitalLetterCount" Measure.CapitalLetterCount,
    Arm.nullary "NamedAbilityCount" Measure.NamedAbilityCount
  ]

tagOf :: Measure.Measure -> String
tagOf x = case x of
  Measure.Power -> "Power"
  Measure.Toughness -> "Toughness"
  Measure.TotalPowerAndToughness -> "TotalPowerAndToughness"
  Measure.TotalToughnessAndManaValue -> "TotalToughnessAndManaValue"
  Measure.BasePower -> "BasePower"
  Measure.BaseToughness -> "BaseToughness"
  Measure.PrintedPower -> "PrintedPower"
  Measure.PrintedToughness -> "PrintedToughness"
  Measure.ManaValue -> "ManaValue"
  Measure.ColorCount -> "ColorCount"
  Measure.NameCount -> "NameCount"
  Measure.CreatureTypeCount -> "CreatureTypeCount"
  Measure.CardTypeCount -> "CardTypeCount"
  Measure.Loyalty -> "Loyalty"
  Measure.MarkedDamage -> "MarkedDamage"
  Measure.UnlockedDoors -> "UnlockedDoors"
  Measure.LockedDoors -> "LockedDoors"
  Measure.AlphabeticalPlace -> "AlphabeticalPlace"
  Measure.ModesChosen -> "ModesChosen"
  Measure.TargetCount -> "TargetCount"
  Measure.ActivatedAbilityCount -> "ActivatedAbilityCount"
  Measure.TotalKeywordValue {} -> "TotalKeywordValue"
  Measure.CastOrdinal -> "CastOrdinal"
  Measure.NameWords -> "NameWords"
  Measure.ReleaseCount -> "ReleaseCount"
  Measure.CollectorNumber -> "CollectorNumber"
  Measure.ReleaseYear -> "ReleaseYear"
  Measure.CapitalLetterCount -> "CapitalLetterCount"
  Measure.NamedAbilityCount -> "NamedAbilityCount"
