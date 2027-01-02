{-# LANGUAGE Safe #-}

module Parun.Codec.Modification where

import qualified Data.Foldable as Foldable
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.AbilityKind as AbilityKind
import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.CardAbilities as CardAbilities
import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.CastingPermission as CastingPermission
import qualified Parun.Codec.ChangeMode as ChangeMode
import qualified Parun.Codec.ChangeWord as ChangeWord
import qualified Parun.Codec.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.ColorScope as ColorScopeCodec
import qualified Parun.Codec.CombatDamageAmount as CombatDamageAmount
import qualified Parun.Codec.CombatDamageObligation as CombatDamageObligationCodec
import qualified Parun.Codec.CombatDamageOption as CombatDamageOption
import qualified Parun.Codec.ControllerGrant as ControllerGrant
import qualified Parun.Codec.CostKeyword as CostKeyword
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.FullText as FullText
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordDesignator as KeywordDesignator
import qualified Parun.Codec.KeywordFamily as KeywordFamily
import qualified Parun.Codec.KeywordHolders as KeywordHolders
import qualified Parun.Codec.LentKeyword as LentKeyword
import qualified Parun.Codec.LethalDamage as LethalDamage
import qualified Parun.Codec.LoyaltyMeasure as LoyaltyMeasure
import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.Codec.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Codec.NameInsertion as NameInsertion
import qualified Parun.Codec.NameSource as NameSource
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.PrintedQuality as PrintedQuality
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Codec.SoleDesignation as SoleDesignation
import qualified Parun.Codec.SourceAbilities as SourceAbilities
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.SubtypeFamily as SubtypeFamily
import qualified Parun.Codec.Supertype as Supertype
import qualified Parun.Codec.TapCount as TapCount
import qualified Parun.Codec.TapKeyword as TapKeyword
import qualified Parun.Codec.TargetSlot as TargetSlot
import qualified Parun.Codec.TextBoxMove as TextBoxMove
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ColorScope as ColorScope
import qualified Parun.Types.CombatDamageObligation as CombatDamageObligation
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.PrintedQuality as PrintedQuality.Type

-- | Takes the codec for the GRANTED ABILITY rather than for a card, since that is
-- what Parun.Types.Modification is parametric in -- and because naming
-- Parun.Codec.GrantedAbility here would close the same module cycle the type's
-- own parameter opens.
codec :: (Typeable.Typeable ability, Eq ability) => Codec.Codec ability -> Codec.Codec (Modification.Modification ability)
codec abilityCodec =
  let colors =
        Fields.object $
          (,,)
            <$> Fields.defaulted "scope" ColorScope.AsCharacteristic ColorScopeCodec.codec (\(scope, _, _) -> scope)
            <*> Fields.required "mode" ChangeMode.codec (\(_, mode, _) -> mode)
            <*> Fields.required "colors" (Common.set Color.codec) (\(_, _, cs) -> cs)
      subtype =
        Fields.object $
          (,)
            <$> Fields.required "mode" ChangeMode.codec fst
            <*> Fields.required "subtype" Subtype.codec snd
      naming =
        Fields.object $
          (,)
            <$> Fields.required "mode" ChangeMode.codec fst
            <*> Fields.required "name" NameSource.codec snd
      fixed =
        Fields.object $
          (,)
            <$> Fields.required "power" Common.integer fst
            <*> Fields.required "toughness" Common.integer snd
      chosenSubtype =
        Fields.object $
          (,,)
            <$> Fields.defaulted "ordinal" ChoiceOrdinal.First ChoiceOrdinal.codec (\(o, _, _) -> o)
            <*> Fields.required "mode" ChangeMode.codec (\(_, m, _) -> m)
            <*> Fields.required "family" SubtypeFamily.codec (\(_, _, f) -> f)
      keywordsAmong =
        Fields.object $
          (,,)
            <$> Fields.required "keyword" (KeywordDesignator.codec Keyword.codec) (\(d, _, _) -> d)
            <*> Fields.required "from" KeywordHolders.codec (\(_, h, _) -> h)
            <*> Fields.required "among" (Filter.codec Keyword.codec) (\(_, _, f) -> f)
      -- Optional is the unmarked value, every printed "you may", so a card says
      -- nothing unless it means Outmaneuver's forced form.
      tapsCounting =
        Fields.object $
          (,)
            <$> Fields.required "keywords" (Common.keyedList tapsFor) fst
            <*> Fields.required "count" TapCount.codec snd
      tapsFor =
        Fields.object $
          (,)
            <$> Fields.required "keyword" TapKeyword.codec fst
            <*> Fields.required "permanent" (Filter.codec Keyword.codec) snd
      combatDamageAs =
        Fields.object $
          (,)
            <$> Fields.defaulted "obligation" CombatDamageObligation.Optional CombatDamageObligationCodec.codec fst
            <*> Fields.required "option" CombatDamageOption.codec snd
      cardType =
        Fields.object $
          (,)
            <$> Fields.required "mode" ChangeMode.codec fst
            <*> Fields.required "cardType" CardType.codec snd
      -- Unprinted: an effect changing a watermark.
      setPrinted =
        Fields.objectWith changeable $
          (,)
            <$> Fields.required "quality" PrintedQuality.codec fst
            <*> Fields.defaulted "value" Nothing (Common.maybe Common.text) snd
      changeable (quality, value)
        | Foldable.elem quality [PrintedQuality.Type.Artist, PrintedQuality.Type.Set] = Right (quality, value)
        | otherwise = Left (Text.pack "SetPrinted: no effect changes but an artist or a set")
   in Arm.tagged
        tagOf
        [ Arm.payload "GainAbility" abilityCodec Modification.GainAbility (\x -> case x of Modification.GainAbility y -> Just y; _ -> Nothing),
          Arm.payload "GainKeyword" Keyword.codec Modification.GainKeyword (\x -> case x of Modification.GainKeyword y -> Just y; _ -> Nothing),
          Arm.payload "GainKeywordAtManaCost" CostKeyword.codec Modification.GainKeywordAtManaCost (\x -> case x of Modification.GainKeywordAtManaCost y -> Just y; _ -> Nothing),
          Arm.payload "GainEnchant" TargetSlot.codec Modification.GainEnchant (\x -> case x of Modification.GainEnchant y -> Just y; _ -> Nothing),
          Arm.payload "LoseEnchant" TargetSlot.codec Modification.LoseEnchant (\x -> case x of Modification.LoseEnchant y -> Just y; _ -> Nothing),
          Arm.payload "GainCastingPermission" CastingPermission.codec Modification.GainCastingPermission (\x -> case x of Modification.GainCastingPermission y -> Just y; _ -> Nothing),
          Arm.payload "GainAbilitiesOfSource" SourceAbilities.codec Modification.GainAbilitiesOfSource (\x -> case x of Modification.GainAbilitiesOfSource y -> Just y; _ -> Nothing),
          Arm.nullary "GainThisAbility" Modification.GainThisAbility,
          Arm.nullary "GainChosenKeyword" Modification.GainChosenKeyword,
          Arm.nullary "GainAbilitiesOfChosenCard" Modification.GainAbilitiesOfChosenCard,
          Arm.payload "GainKeywordsAmong" keywordsAmong (\(d, h, f) -> Modification.GainKeywordsAmong d h f) (\x -> case x of Modification.GainKeywordsAmong d h f -> Just (d, h, f); _ -> Nothing),
          Arm.payload "GainCardAbilities" CardAbilities.codec Modification.GainCardAbilities (\x -> case x of Modification.GainCardAbilities y -> Just y; _ -> Nothing),
          Arm.payload "GainLentKeyword" LentKeyword.codec Modification.GainLentKeyword (\x -> case x of Modification.GainLentKeyword y -> Just y; _ -> Nothing),
          Arm.payload "GainAbilitiesOfStickers" (Filter.codec Keyword.codec) Modification.GainAbilitiesOfStickers (\x -> case x of Modification.GainAbilitiesOfStickers y -> Just y; _ -> Nothing),
          Arm.optionalPayload "LoseAllAbilities" AbilityKind.codec Modification.LoseAllAbilities (\x -> case x of Modification.LoseAllAbilities y -> Just y; _ -> Nothing),
          Arm.payload "LoseNamedAbility" AbilityName.codec Modification.LoseNamedAbility (\x -> case x of Modification.LoseNamedAbility y -> Just y; _ -> Nothing),
          Arm.payload "LoseKeyword" Keyword.codec Modification.LoseKeyword (\x -> case x of Modification.LoseKeyword y -> Just y; _ -> Nothing),
          Arm.payload "LoseKeywordFamily" KeywordFamily.codec Modification.LoseKeywordFamily (\x -> case x of Modification.LoseKeywordFamily y -> Just y; _ -> Nothing),
          Arm.payload "CantHaveKeyword" (KeywordDesignator.codec Keyword.codec) Modification.CantHaveKeyword (\x -> case x of Modification.CantHaveKeyword y -> Just y; _ -> Nothing),
          Arm.optionalPayload "CantHaveAbilities" AbilityKind.codec Modification.CantHaveAbilities (\x -> case x of Modification.CantHaveAbilities y -> Just y; _ -> Nothing),
          Arm.payload "SetBasePowerToughness" SetBasePowerToughness.codec Modification.SetBasePowerToughness (\x -> case x of Modification.SetBasePowerToughness y -> Just y; _ -> Nothing),
          Arm.payload "ModifyPowerToughness" ModifyPowerToughness.codec Modification.ModifyPowerToughness (\x -> case x of Modification.ModifyPowerToughness y -> Just y; _ -> Nothing),
          Arm.payload "LandSubtype" subtype (uncurry Modification.LandSubtype) (\x -> case x of Modification.LandSubtype mode y -> Just (mode, y); _ -> Nothing),
          Arm.payload "ChosenSubtype" chosenSubtype (\(ordinal, mode, y) -> Modification.ChosenSubtype ordinal mode y) (\x -> case x of Modification.ChosenSubtype ordinal mode y -> Just (ordinal, mode, y); _ -> Nothing),
          Arm.payload "CreatureSubtype" subtype (uncurry Modification.CreatureSubtype) (\x -> case x of Modification.CreatureSubtype mode y -> Just (mode, y); _ -> Nothing),
          Arm.payload "AddEverySubtype" SubtypeFamily.codec Modification.AddEverySubtype (\x -> case x of Modification.AddEverySubtype y -> Just y; _ -> Nothing),
          Arm.payload "LoseEverySubtype" CardType.codec Modification.LoseEverySubtype (\x -> case x of Modification.LoseEverySubtype y -> Just y; _ -> Nothing),
          Arm.payload "SetCreatureSubtypesOfLastCardExiledWith" (Filter.codec Keyword.codec) Modification.SetCreatureSubtypesOfLastCardExiledWith (\x -> case x of Modification.SetCreatureSubtypesOfLastCardExiledWith y -> Just y; _ -> Nothing),
          Arm.payload "Subtype" subtype (uncurry Modification.Subtype) (\x -> case x of Modification.Subtype mode y -> Just (mode, y); _ -> Nothing),
          Arm.payload "RemoveSubtype" Subtype.codec Modification.RemoveSubtype (\x -> case x of Modification.RemoveSubtype y -> Just y; _ -> Nothing),
          Arm.payload "CardType" cardType (uncurry Modification.CardType) (\x -> case x of Modification.CardType mode y -> Just (mode, y); _ -> Nothing),
          Arm.payload "LoseCardType" CardType.codec Modification.LoseCardType (\x -> case x of Modification.LoseCardType y -> Just y; _ -> Nothing),
          Arm.payload "AddSupertype" Supertype.codec Modification.AddSupertype (\x -> case x of Modification.AddSupertype y -> Just y; _ -> Nothing),
          Arm.payload "RemoveSupertype" Supertype.codec Modification.RemoveSupertype (\x -> case x of Modification.RemoveSupertype y -> Just y; _ -> Nothing),
          Arm.payload "ChangeWord" ChangeWord.codec Modification.ChangeWord (\x -> case x of Modification.ChangeWord y -> Just y; _ -> Nothing),
          Arm.nullary "ChosenColorWord" Modification.ChosenColorWord,
          Arm.payload "SetController" PlayerId.codec Modification.SetController (\x -> case x of Modification.SetController y -> Just y; _ -> Nothing),
          Arm.optionalPayload "SetControllerToSource" SoleDesignation.codec Modification.SetControllerToSource (\x -> case x of Modification.SetControllerToSource y -> Just y; _ -> Nothing),
          Arm.payload "Colors" colors (\(scope, mode, cs) -> Modification.Colors scope mode cs) (\x -> case x of Modification.Colors scope mode cs -> Just (scope, mode, cs); _ -> Nothing),
          Arm.payload "ChosenColor" ChangeMode.codec Modification.ChosenColor (\x -> case x of Modification.ChosenColor y -> Just y; _ -> Nothing),
          Arm.payload "MoveTextBoxes" TextBoxMove.codec Modification.MoveTextBoxes (\x -> case x of Modification.MoveTextBoxes y -> Just y; _ -> Nothing),
          Arm.nullary "HasExiledTextBoxes" Modification.HasExiledTextBoxes,
          Arm.payload "AddNamesMatching" (Filter.codec Keyword.codec) Modification.AddNamesMatching (\x -> case x of Modification.AddNamesMatching y -> Just y; _ -> Nothing),
          Arm.payload "HasFullText" (FullText.codec abilityCodec) Modification.HasFullText (\x -> case x of Modification.HasFullText y -> Just y; _ -> Nothing),
          Arm.payload "SetName" naming (uncurry Modification.SetName) (\x -> case x of Modification.SetName mode y -> Just (mode, y); _ -> Nothing),
          Arm.payload "InsertNameWords" NameInsertion.codec Modification.InsertNameWords (\x -> case x of Modification.InsertNameWords y -> Just y; _ -> Nothing),
          Arm.nullary "DeleteNameInitial" Modification.DeleteNameInitial,
          Arm.nullary "SwitchPowerToughness" Modification.SwitchPowerToughness,
          Arm.payload "FixPowerToughness" fixed (uncurry Modification.FixPowerToughness) (\x -> case x of Modification.FixPowerToughness p t -> Just (p, t); _ -> Nothing),
          Arm.payload "AssignCombatDamage" CombatDamageAmount.codec Modification.AssignCombatDamage (\x -> case x of Modification.AssignCombatDamage y -> Just y; _ -> Nothing),
          Arm.payload "AssignCombatDamageAs" combatDamageAs (uncurry Modification.AssignCombatDamageAs) (\x -> case x of Modification.AssignCombatDamageAs o y -> Just (o, y); _ -> Nothing),
          Arm.payload "GrantsController" ControllerGrant.codec Modification.GrantsController (\x -> case x of Modification.GrantsController y -> Just y; _ -> Nothing),
          Arm.payload "TapsCounting" tapsCounting (uncurry Modification.TapsCounting) (\x -> case x of Modification.TapsCounting k n -> Just (k, n); _ -> Nothing),
          Arm.payload "Intensify" Quantity.codec Modification.Intensify (\x -> case x of Modification.Intensify y -> Just y; _ -> Nothing),
          Arm.payload "IncreaseCost" ManaCost.codec Modification.IncreaseCost (\x -> case x of Modification.IncreaseCost y -> Just y; _ -> Nothing),
          Arm.payload "SetManaCost" ManaCost.codec Modification.SetManaCost (\x -> case x of Modification.SetManaCost y -> Just y; _ -> Nothing),
          Arm.payload "SetManaValue" Common.natural Modification.SetManaValue (\x -> case x of Modification.SetManaValue y -> Just y; _ -> Nothing),
          Arm.payload "LoyaltyIs" LoyaltyMeasure.codec Modification.LoyaltyIs (\x -> case x of Modification.LoyaltyIs y -> Just y; _ -> Nothing),
          Arm.nullary "ExchangeCounterBonuses" Modification.ExchangeCounterBonuses,
          Arm.payload "LethalDamage" LethalDamage.codec Modification.LethalDamage (\x -> case x of Modification.LethalDamage y -> Just y; _ -> Nothing),
          Arm.nullary "NotesExiled" Modification.NotesExiled,
          Arm.payload "SetPrinted" setPrinted (uncurry Modification.SetPrinted) (\x -> case x of Modification.SetPrinted quality value -> Just (quality, value); _ -> Nothing),
          Arm.nullary "CantBeGoaded" Modification.CantBeGoaded,
          Arm.payload "SharesBonuses" (Filter.codec Keyword.codec) Modification.SharesBonuses (\x -> case x of Modification.SharesBonuses y -> Just y; _ -> Nothing),
          Arm.optionalPayload "Goaded" PlayerId.codec Modification.Goaded (\x -> case x of Modification.Goaded y -> Just y; _ -> Nothing)
        ]

tagOf :: Modification.Modification ability -> String
tagOf x = case x of
  Modification.GainAbility {} -> "GainAbility"
  Modification.GainKeyword {} -> "GainKeyword"
  Modification.GainKeywordAtManaCost {} -> "GainKeywordAtManaCost"
  Modification.GainEnchant {} -> "GainEnchant"
  Modification.LoseEnchant {} -> "LoseEnchant"
  Modification.GainCastingPermission {} -> "GainCastingPermission"
  Modification.GainAbilitiesOfSource {} -> "GainAbilitiesOfSource"
  Modification.GainThisAbility {} -> "GainThisAbility"
  Modification.GainChosenKeyword {} -> "GainChosenKeyword"
  Modification.GainAbilitiesOfChosenCard {} -> "GainAbilitiesOfChosenCard"
  Modification.GainKeywordsAmong {} -> "GainKeywordsAmong"
  Modification.GainCardAbilities {} -> "GainCardAbilities"
  Modification.GainLentKeyword {} -> "GainLentKeyword"
  Modification.GainAbilitiesOfStickers _ -> "GainAbilitiesOfStickers"
  Modification.LoseAllAbilities {} -> "LoseAllAbilities"
  Modification.LoseNamedAbility {} -> "LoseNamedAbility"
  Modification.LoseKeyword {} -> "LoseKeyword"
  Modification.LoseKeywordFamily {} -> "LoseKeywordFamily"
  Modification.CantHaveKeyword {} -> "CantHaveKeyword"
  Modification.CantHaveAbilities {} -> "CantHaveAbilities"
  Modification.SetBasePowerToughness {} -> "SetBasePowerToughness"
  Modification.ModifyPowerToughness {} -> "ModifyPowerToughness"
  Modification.LandSubtype {} -> "LandSubtype"
  Modification.ChosenSubtype {} -> "ChosenSubtype"
  Modification.CreatureSubtype {} -> "CreatureSubtype"
  Modification.AddEverySubtype {} -> "AddEverySubtype"
  Modification.LoseEverySubtype {} -> "LoseEverySubtype"
  Modification.SetCreatureSubtypesOfLastCardExiledWith {} -> "SetCreatureSubtypesOfLastCardExiledWith"
  Modification.Subtype {} -> "Subtype"
  Modification.RemoveSubtype {} -> "RemoveSubtype"
  Modification.CardType {} -> "CardType"
  Modification.LoseCardType {} -> "LoseCardType"
  Modification.AddSupertype {} -> "AddSupertype"
  Modification.RemoveSupertype {} -> "RemoveSupertype"
  Modification.ChangeWord {} -> "ChangeWord"
  Modification.ChosenColorWord {} -> "ChosenColorWord"
  Modification.SetController {} -> "SetController"
  Modification.SetControllerToSource {} -> "SetControllerToSource"
  Modification.Colors {} -> "Colors"
  Modification.ChosenColor {} -> "ChosenColor"
  Modification.MoveTextBoxes {} -> "MoveTextBoxes"
  Modification.HasExiledTextBoxes {} -> "HasExiledTextBoxes"
  Modification.AddNamesMatching {} -> "AddNamesMatching"
  Modification.HasFullText {} -> "HasFullText"
  Modification.SetName {} -> "SetName"
  Modification.InsertNameWords {} -> "InsertNameWords"
  Modification.DeleteNameInitial -> "DeleteNameInitial"
  Modification.SwitchPowerToughness {} -> "SwitchPowerToughness"
  Modification.FixPowerToughness {} -> "FixPowerToughness"
  Modification.AssignCombatDamage {} -> "AssignCombatDamage"
  Modification.AssignCombatDamageAs {} -> "AssignCombatDamageAs"
  Modification.GrantsController {} -> "GrantsController"
  Modification.TapsCounting {} -> "TapsCounting"
  Modification.Intensify {} -> "Intensify"
  Modification.IncreaseCost {} -> "IncreaseCost"
  Modification.SetManaCost {} -> "SetManaCost"
  Modification.SetManaValue {} -> "SetManaValue"
  Modification.LoyaltyIs {} -> "LoyaltyIs"
  Modification.ExchangeCounterBonuses {} -> "ExchangeCounterBonuses"
  Modification.NotesExiled -> "NotesExiled"
  Modification.SetPrinted {} -> "SetPrinted"
  Modification.CantBeGoaded -> "CantBeGoaded"
  Modification.SharesBonuses {} -> "SharesBonuses"
  Modification.LethalDamage {} -> "LethalDamage"
  Modification.Goaded {} -> "Goaded"
