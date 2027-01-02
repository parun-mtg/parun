{-# LANGUAGE Safe #-}

module Parun.Codec.ProjectedCharacteristics where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Codec.AbilityKind as AbilityKind
import qualified Parun.Codec.ActivatedAbility as ActivatedAbility
import qualified Parun.Codec.AlternativeCost as AlternativeCost
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.CastingCosts as CastingCosts
import qualified Parun.Codec.CastingPermission as CastingPermission
import qualified Parun.Codec.CastingRestriction as CastingRestriction
import qualified Parun.Codec.ChangeWord as ChangeWord
import qualified Parun.Codec.CharacteristicColors as CharacteristicColors
import qualified Parun.Codec.CharacteristicPT as CharacteristicPT
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.CombatDamageAmount as CombatDamageAmount
import qualified Parun.Codec.CombatDamageObligation as CombatDamageObligation
import qualified Parun.Codec.CombatDamageOption as CombatDamageOption
import qualified Parun.Codec.ControllerGrant as ControllerGrant
import qualified Parun.Codec.CopyException as CopyException
import qualified Parun.Codec.Copyability as Copyability
import qualified Parun.Codec.CostReduction as CostReduction
import qualified Parun.Codec.Counterability as Counterability
import qualified Parun.Codec.Defense as Defense
import qualified Parun.Codec.Effect as Effect
import qualified Parun.Codec.Face as Face
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordDesignator as KeywordDesignator
import qualified Parun.Codec.LentKeyword as LentKeyword
import qualified Parun.Codec.LethalDamage as LethalDamage
import qualified Parun.Codec.Loyalty as Loyalty
import qualified Parun.Codec.LoyaltyMeasure as LoyaltyMeasure
import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.Codec.ManaSymbol as ManaSymbol
import qualified Parun.Codec.Modal as Modal
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Codec.PrintedReplacement as PrintedReplacement
import qualified Parun.Codec.RuleAbilities as RuleAbilities
import qualified Parun.Codec.SpecialAction as SpecialAction
import qualified Parun.Codec.SpendManaAsThough as SpendManaAsThough
import qualified Parun.Codec.StaticAbility as StaticAbility
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.Supertype as Supertype
import qualified Parun.Codec.TapCount as TapCount
import qualified Parun.Codec.TapKeyword as TapKeyword
import qualified Parun.Codec.TargetSlot as TargetSlot
import qualified Parun.Codec.Timestamp as Timestamp
import qualified Parun.Codec.TriggeredAbility as TriggeredAbility
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Copyability as Copyability.Type
import qualified Parun.Types.Counterability as Counterability.Type
import qualified Parun.Types.Face as Face.Type
import qualified Parun.Types.ProjectedCharacteristics as PC

-- | RECURSIVE through `flipped`, Parun.Codec.Card's knot and for its reason.
codec :: Codec.Codec PC.ProjectedCharacteristics
codec =
  Fields.object $
    PC.MkProjectedCharacteristics
      <$> Fields.required "names" (Common.set CardName.codec) PC.names
      <*> Fields.defaulted "supertypes" Set.empty (Common.set Supertype.codec) PC.supertypes
      <*> Fields.defaulted "keywords" Map.empty (Common.multiset Keyword.codec) PC.keywords
      <*> Fields.defaulted "colors" Set.empty (Common.set Color.codec) PC.colors
      <*> Fields.defaulted "underlyingColors" Set.empty (Common.set Color.codec) PC.underlyingColors
      <*> Fields.defaulted "strippedColors" Set.empty (Common.set Color.codec) PC.strippedColors
      <*> Fields.defaulted "damageColors" Nothing (Common.maybe (Common.set Color.codec)) PC.damageColors
      <*> Fields.defaulted "manaCost" Nothing (Common.maybe ManaCost.codec) PC.manaCost
      <*> Fields.defaulted "manaValue" Nothing (Common.maybe Common.integer) PC.manaValue
      <*> Fields.defaulted "power" Nothing (Common.maybe Common.integer) PC.power
      <*> Fields.defaulted "toughness" Nothing (Common.maybe Common.integer) PC.toughness
      <*> Fields.defaulted "basePower" Nothing (Common.maybe Common.integer) PC.basePower
      <*> Fields.defaulted "baseToughness" Nothing (Common.maybe Common.integer) PC.baseToughness
      <*> Fields.defaulted "printedPower" Nothing (Common.maybe Common.integer) PC.printedPower
      <*> Fields.defaulted "printedToughness" Nothing (Common.maybe Common.integer) PC.printedToughness
      <*> Fields.defaulted "loyalty" Nothing (Common.maybe Loyalty.codec) PC.loyalty
      <*> Fields.defaulted "defense" Nothing (Common.maybe Defense.codec) PC.defense
      <*> Fields.defaulted "intensity" Nothing (Common.maybe Common.integer) PC.intensity
      <*> Fields.defaulted "characteristicPT" Nothing (Common.maybe CharacteristicPT.codec) PC.characteristicPT
      <*> Fields.required "cardTypes" (Common.set CardType.codec) PC.cardTypes
      <*> Fields.defaulted "subtypes" Set.empty (Common.set Subtype.codec) PC.subtypes
      <*> Fields.defaulted "printedSubtypes" [] (Common.distinctList Subtype.codec) PC.printedSubtypes
      <*> Fields.defaulted "staticAbilities" [] (Common.list (StaticAbility.codec (GrantedAbility.codec Card.codec))) PC.staticAbilities
      <*> Fields.defaulted "playerAbilities" [] (Common.list PlayerStaticAbility.codec) PC.playerAbilities
      <*> Fields.defaulted "grantedPlayerAbilities" [] (Common.list (Common.keyValue Timestamp.codec PlayerStaticAbility.codec)) PC.grantedPlayerAbilities
      <*> Fields.defaulted "grantedStaticAbilities" [] (Common.list (Common.keyValue Timestamp.codec (StaticAbility.codec (GrantedAbility.codec Card.codec)))) PC.grantedStaticAbilities
      <*> Fields.defaulted "grantedRuleAbilities" mempty RuleAbilities.codec PC.grantedRuleAbilities
      <*> Fields.defaulted "storedStaticAbilities" [] (Common.list (StaticAbility.codec (GrantedAbility.codec Card.codec))) PC.storedStaticAbilities
      <*> Fields.defaulted "storedRuleAbilities" mempty RuleAbilities.codec PC.storedRuleAbilities
      <*> Fields.defaulted "specialActions" [] (Common.list (SpecialAction.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))) PC.specialActions
      <*> Fields.defaulted "activatedAbilities" [] (Common.list (ActivatedAbility.codec Card.codec (GrantedAbility.codec Card.codec))) PC.activatedAbilities
      <*> Fields.defaulted "replacementEffects" [] (Common.list (PrintedReplacement.codec Card.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))) PC.replacementEffects
      <*> Fields.defaulted "triggeredAbilities" [] (Common.list (TriggeredAbility.codec Card.codec (GrantedAbility.codec Card.codec))) PC.triggeredAbilities
      <*> Fields.defaulted "delayedAbilities" Map.empty (TriggeredAbility.codecDelayed Card.codec (GrantedAbility.codec Card.codec)) PC.delayedAbilities
      <*> Fields.defaulted "enchant" [] (Common.list TargetSlot.codec) PC.enchant
      <*> Fields.defaulted "castingPermissions" [] (Common.list CastingPermission.codec) PC.castingPermissions
      <*> Fields.defaulted "ruleAbilities" mempty RuleAbilities.codec PC.ruleAbilities
      <*> Fields.defaulted "lostAbilities" Set.empty (Common.set AbilityKind.codec) PC.lostAbilities
      <*> Fields.defaulted "lostRulesText" False Common.boolean PC.lostRulesText
      <*> Fields.defaulted "barredKeywords" Set.empty (Common.set (KeywordDesignator.codec Keyword.codec)) PC.barredKeywords
      <*> Fields.defaulted "barredAbilities" Set.empty (Common.set AbilityKind.codec) PC.barredAbilities
      <*> Fields.defaulted "lentKeywords" [] (Common.list LentKeyword.codec) PC.lentKeywords
      <*> Fields.defaulted "hasFullText" False Common.boolean PC.hasFullText
      <*> Fields.defaulted "wordChanges" [] (Common.list ChangeWord.codec) PC.wordChanges
      <*> Fields.defaulted "textChangedKeywords" Map.empty (Common.multiset Keyword.codec) PC.textChangedKeywords
      <*> Fields.defaulted "rewordedKeywords" Map.empty (Common.keyedList (Common.keyValue Keyword.codec (Common.multiset Keyword.codec))) PC.rewordedKeywords
      <*> Fields.defaulted "combatDamageAmounts" Set.empty (Common.set CombatDamageAmount.codec) PC.combatDamageAmounts
      <*> Fields.defaulted "combatDamageOptions" Map.empty (Common.keyedList (Common.keyValue CombatDamageOption.codec CombatDamageObligation.codec)) PC.combatDamageOptions
      <*> Fields.defaulted "controllerGrants" Set.empty (Common.set ControllerGrant.codec) PC.controllerGrants
      <*> Fields.defaulted "goadedBy" Set.empty (Common.set PlayerId.codec) PC.goadedBy
      <*> Fields.defaulted "tapCounts" Map.empty (Common.keyedList (Common.keyValue TapKeyword.codec (Common.list (Common.keyValue (Filter.codec Keyword.codec) TapCount.codec)))) PC.tapCounts
      <*> Fields.optional "loyaltyMeasure" LoyaltyMeasure.codec PC.loyaltyMeasure
      <*> Fields.optional "loyaltyCount" Common.natural PC.loyaltyCount
      <*> Fields.defaulted "countersExchanged" False Common.boolean PC.countersExchanged
      <*> Fields.defaulted "lethalDamage" Set.empty (Common.set LethalDamage.codec) PC.lethalDamage
      <*> Fields.defaulted "notesExiled" False Common.boolean PC.notesExiled
      <*> Fields.defaulted "cantBeGoaded" False Common.boolean PC.cantBeGoaded
      <*> Fields.contramap PC.castingCosts CastingCosts.fields
      <*> Fields.defaulted "castingRestrictions" [] (Common.list CastingRestriction.codec) PC.castingRestrictions
      <*> Fields.defaulted "actsBeforeGame" False Common.boolean PC.actsBeforeGame
      <*> Fields.defaulted "grantedCostReductions" [] (Common.list CostReduction.codec) PC.grantedCostReductions
      <*> Fields.defaulted "costIncreases" [] (Common.list ManaCost.codec) PC.costIncreases
      <*> Fields.defaulted "setManaCost" Nothing (Common.maybe ManaCost.codec) PC.setManaCost
      <*> Fields.defaulted "grantedAlternativeCosts" [] (Common.list AlternativeCost.codec) PC.grantedAlternativeCosts
      <*> Fields.defaulted "grantedSpendManaAsThough" [] (Common.list SpendManaAsThough.codec) PC.grantedSpendManaAsThough
      <*> Fields.defaulted "halves" Nothing (Common.maybe Card.codec) PC.halves
      <*> Fields.defaulted "exceptions" [] (Common.list (CopyException.codec Common.integer (GrantedAbility.codec Card.codec))) PC.exceptions
      <*> Fields.defaulted "mergedDonors" [] (Common.list codec) PC.mergedDonors
      <*> Fields.defaulted "prepare" Nothing (Common.maybe (Face.codec Card.codec)) PC.prepare
      <*> Fields.defaulted "alternativeSpell" Nothing (Common.maybe (Face.codec Card.codec)) PC.alternativeSpell
      <*> Fields.defaulted "prototyped" False Common.boolean PC.prototyped
      <*> Fields.defaulted "spell" Face.Type.defaultSpell (Modal.codec Card.codec (GrantedAbility.codec Card.codec)) PC.spell
      <*> Fields.defaulted "counterability" Counterability.Type.Counterable Counterability.codec PC.counterability
      <*> Fields.defaulted "copyability" Copyability.Type.Copyable Copyability.codec PC.copyability
      <*> Fields.defaulted "circled" Set.empty (Common.set Color.codec) PC.circled
      <*> Fields.defaulted "textSymbols" Set.empty (Common.set ManaSymbol.codec) PC.textSymbols
      <*> Fields.defaulted "textNumerals" Set.empty (Common.set Common.natural) PC.textNumerals
      <*> Fields.defaulted "boxNumerals" Set.empty (Common.set Common.natural) PC.boxNumerals
      <*> Fields.defaulted "characteristicColors" Nothing (Common.maybe CharacteristicColors.codec) PC.characteristicColors
      <*> Fields.defaulted "countsAsNamedFor" Set.empty (Common.set CardName.codec) PC.countsAsNamedFor
      <*> Fields.defaulted "countsAsCreatures" Nothing (Common.maybe Common.natural) PC.countsAsCreatures
      <*> Fields.defaulted "oracleText" Text.empty Common.text PC.oracleText
      <*> Fields.defaulted "flipped" Nothing (Common.maybe codec) PC.flipped
