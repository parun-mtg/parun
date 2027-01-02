{-# LANGUAGE Safe #-}

module Parun.Codec.ProjectedCharacteristicsSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CardSpec as CardSpec
import qualified Parun.Codec.FaceSpec as FaceSpec
import qualified Parun.Codec.ProjectedCharacteristics as PC
import qualified Parun.Codec.RuleAbilitiesSpec as RuleAbilitiesSpec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AlternativeCost as AlternativeCost
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.CastingRestriction as CastingRestriction
import qualified Parun.Types.CastsCounted as CastsCounted
import qualified Parun.Types.ChangeWord as ChangeWord
import qualified Parun.Types.CharacteristicColors as CharacteristicColors
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CombatDamageAmount as CombatDamageAmount
import qualified Parun.Types.CombatDamageObligation as CombatDamageObligation
import qualified Parun.Types.CombatDamageOption as CombatDamageOption
import qualified Parun.Types.ControllerGrant as ControllerGrant
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostDirection as CostDirection
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.Face as Face.Type
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.LentKeyword as LentKeyword
import qualified Parun.Types.LethalDamage as LethalDamage
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.LoyaltyMeasure as LoyaltyMeasure
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.OptionalCost as OptionalCost
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SpecialAction as SpecialAction
import qualified Parun.Types.SpendManaAsThough as SpendManaAsThough
import qualified Parun.Types.SpendScope as SpendScope
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapCount as TapCount
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.Timestamp as Timestamp

-- | `name` and `cardTypes` are the only required keys. This fixture gives every
-- collection at least one element and leaves 'loyalty'/'characteristicPT' at
-- Nothing; `minimalCharacteristics` below is its counterpart with everything
-- but the two required keys defaulted.
--
-- This layer sits above Parun.Registry, so the round trip over an engine-built
-- snapshot is in Parun.CodecIntegrationSpec.

-- | A synthetic snapshot, not any real card's projection: its supertype and
-- subtype are chosen to exercise every collection field.
testCharacteristics :: PC.ProjectedCharacteristics
testCharacteristics =
  PC.MkProjectedCharacteristics
    { PC.names = Set.singleton . CardName.MkCardName $ Text.pack "Test Creature",
      PC.supertypes = Set.singleton (Supertype.Listed ListedSupertype.Legendary),
      PC.keywords = Map.singleton Keyword.Flying 1,
      PC.colors = Set.singleton Color.Blue,
      PC.underlyingColors = Set.singleton Color.Green,
      PC.strippedColors = Set.singleton Color.Red,
      PC.damageColors = Just Set.empty,
      PC.manaCost = Just (ManaCost.MkManaCost [ManaSymbol.Generic 2, ManaSymbol.OfType (ManaType.Colored Color.Blue)]),
      PC.manaValue = Just 3,
      PC.power = Just 1,
      PC.toughness = Just 2,
      PC.basePower = Just 1,
      PC.baseToughness = Just 2,
      PC.printedPower = Nothing,
      PC.printedToughness = Nothing,
      PC.loyalty = Nothing,
      PC.defense = Nothing,
      PC.intensity = Nothing,
      PC.characteristicPT = Nothing,
      PC.cardTypes = Set.singleton CardType.Creature,
      PC.subtypes = Set.singleton (Subtype.Listed ListedSubtype.Human),
      PC.printedSubtypes = [Subtype.Listed ListedSubtype.Human],
      PC.staticAbilities = [StaticAbility.MkStaticAbility Affected.Attached Nothing Set.empty Nothing Nothing False (NonEmpty.singleton (Modification.GainKeyword Keyword.Flying))],
      PC.playerAbilities = [PlayerStaticAbility.MkPlayerStaticAbility {PlayerStaticAbility.scope = PlayerScope.Related PlayerRelation.AnyPlayer, PlayerStaticAbility.condition = Nothing, PlayerStaticAbility.functionsFrom = Set.empty, PlayerStaticAbility.name = Nothing, PlayerStaticAbility.effect = PlayerEffect.CantCastMoreThan (Filter.And []) 1 CastsCounted.EachTurn}],
      PC.grantedPlayerAbilities = [(Timestamp.MkTimestamp 3, PlayerStaticAbility.MkPlayerStaticAbility {PlayerStaticAbility.scope = PlayerScope.Related PlayerRelation.You, PlayerStaticAbility.condition = Nothing, PlayerStaticAbility.functionsFrom = Set.empty, PlayerStaticAbility.name = Nothing, PlayerStaticAbility.effect = PlayerEffect.NoMaximumHandSize})],
      PC.grantedStaticAbilities = [(Timestamp.MkTimestamp 4, StaticAbility.MkStaticAbility Affected.Attached Nothing Set.empty Nothing Nothing False (NonEmpty.singleton (Modification.GainKeyword Keyword.Trample)))],
      PC.grantedRuleAbilities = RuleAbilitiesSpec.testRuleAbilities,
      PC.storedStaticAbilities = [StaticAbility.MkStaticAbility Affected.Attached Nothing Set.empty Nothing Nothing False (NonEmpty.singleton (Modification.GainKeyword Keyword.Haste))],
      PC.storedRuleAbilities = RuleAbilitiesSpec.testRuleAbilities,
      PC.specialActions = [SpecialAction.DiscardThisAnyTime],
      PC.activatedAbilities = [],
      PC.replacementEffects = [],
      PC.triggeredAbilities = [FaceSpec.minimalTriggeredAbility],
      PC.delayedAbilities = Map.singleton (AbilityName.MkAbilityName (Text.pack "later")) FaceSpec.minimalTriggeredAbility,
      PC.enchant = [TargetSlot.required Pool.Creatures Nothing],
      PC.castingPermissions = [CastingPermission.CastFromLibraryWhileSearching],
      -- Parun.Codec.RuleAbilitiesSpec's own fixture, which is where the twelve
      -- keys inside it are checked; here the case is only that the bundle rides
      -- one key of this record's own object.
      PC.ruleAbilities = RuleAbilitiesSpec.testRuleAbilities,
      -- True rather than the default, so an arm that dropped the field would not
      -- round trip to the same JSON.
      PC.lostAbilities = Set.fromList [AbilityKind.ManaAbility, AbilityKind.NonManaAbility],
      PC.lostRulesText = True,
      PC.barredKeywords = Set.singleton (KeywordDesignator.OfKeyword Keyword.Shroud),
      PC.barredAbilities = Set.singleton AbilityKind.NonManaAbility,
      PC.lentKeywords = [LentKeyword.MkLentKeyword {LentKeyword.keyword = Keyword.Flanking, LentKeyword.instances = 2, LentKeyword.lender = AbilityName.MkAbilityName (Text.pack "acquiredFrom7"), LentKeyword.triggered = True, LentKeyword.restrictions = []}],
      PC.hasFullText = True,
      PC.wordChanges = [ChangeWord.MkChangeWord (TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Spirit)) (TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Elf))],
      -- A different keyword from `keywords` above, so a codec arm reading the
      -- wrong field would not round trip to the same JSON.
      PC.textChangedKeywords = Map.singleton Keyword.Trample 1,
      PC.rewordedKeywords = Map.singleton Keyword.Trample (Map.singleton Keyword.Flash 2),
      PC.combatDamageAmounts = Set.singleton (CombatDamageAmount.EqualTo Measure.Toughness),
      PC.combatDamageOptions = Map.singleton CombatDamageOption.ToDefendingCreature CombatDamageObligation.Optional,
      PC.controllerGrants = Set.singleton ControllerGrant.SpeedBeyondFour,
      PC.goadedBy = Set.singleton (PlayerId.MkPlayerId 2),
      PC.tapCounts = Map.fromList [(TapKeyword.Crew, [(Filter.HasSubtype (Subtype.Listed ListedSubtype.Vehicle), TapCount.GreaterBy 2), (Filter.HasSubtype (Subtype.Listed ListedSubtype.Vehicle), TapCount.Multiplied 3)]), (TapKeyword.Station, [(Filter.HasSubtype (Subtype.Listed ListedSubtype.Spacecraft), TapCount.UsingToughness)])],
      PC.loyaltyMeasure = Just LoyaltyMeasure.Toughness,
      PC.loyaltyCount = Just 4,
      PC.countersExchanged = True,
      PC.lethalDamage = Set.fromList [LethalDamage.MeasuredByPower, LethalDamage.DealtByOneSource],
      PC.notesExiled = True,
      PC.cantBeGoaded = True,
      -- Parun.Codec.FaceSpec's own values for the four cost fields.
      PC.castingCosts =
        CastingCosts.MkCastingCosts
          { CastingCosts.additionalCosts = [CostComponent.TapThis],
            CastingCosts.additionalCostChoices = [CostChoice.MkCostChoice (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.TapThis] :| [Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1])) []])],
            CastingCosts.becomesAsPaid = [],
            CastingCosts.optionalCosts = [OptionalCost.MkOptionalCost (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) []) (Just 1)],
            CastingCosts.alternativeCosts = [AlternativeCost.MkAlternativeCost Nothing (Cost.MkCost (Just (ManaCost.MkManaCost [])) []) Nothing Nothing],
            CastingCosts.costReductions = [CostReduction.MkCostReduction (ManaCost.MkManaCost [ManaSymbol.Generic 3]) [] (Quantity.Literal 1) Nothing Nothing False CostDirection.Less]
          },
      PC.castingRestrictions = [CastingRestriction.AttackedThisStep],
      PC.actsBeforeGame = True,
      PC.grantedCostReductions = [CostReduction.MkCostReduction (ManaCost.MkManaCost [ManaSymbol.Generic 1]) [] (Quantity.Literal 1) Nothing Nothing False CostDirection.Less],
      PC.costIncreases = [ManaCost.MkManaCost [ManaSymbol.Generic 3]],
      PC.setManaCost = Just (ManaCost.MkManaCost [ManaSymbol.Generic 5]),
      PC.grantedAlternativeCosts = [AlternativeCost.MkAlternativeCost Nothing (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) []) Nothing Nothing],
      PC.grantedSpendManaAsThough = [SpendManaAsThough.MkSpendManaAsThough ManaFilter.Any (Set.singleton ManaType.Colorless) True SpendScope.EveryPayment False],
      -- Synthetic like the rest of this value: a Mountain has no halves, and
      -- what the case is about is that the field carries a whole card through
      -- the wire (CR 709.5).
      PC.halves = Just CardSpec.mountainCard,
      -- CR 707.9b, synthetic for halves' reason.
      PC.exceptions = [CopyException.NoManaCost],
      -- CR 702.140e, synthetic for halves' reason.
      PC.mergedDonors = [minimalCharacteristics],
      -- Synthetic for halves' reason: a Mountain has no inset frame, and what
      -- the case is about is that the field carries a whole FACE through the
      -- wire (CR 723.2b).
      PC.prepare = Just (NonEmpty.head (Card.Type.faces CardSpec.mountainCard)),
      -- Synthetic for prepare's reason (CR 716.2b).
      PC.alternativeSpell = Just (NonEmpty.head (Card.Type.faces CardSpec.mountainCard)),
      -- Synthetic for prepare's reason: a Mountain is no prototype card (CR
      -- 719.2a).
      PC.prototyped = True,
      -- Two empty modes, off the default of one (CR 707.2).
      PC.spell = Face.Type.defaultSpell {Modal.modes = Modal.modes (Face.Type.defaultSpell :: Modal.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) <> Modal.modes Face.Type.defaultSpell},
      -- Off both defaults (CR 113.6g).
      PC.counterability = Counterability.CantBeCountered Nothing,
      PC.copyability = Copyability.CantBeCopied,
      PC.circled = Set.fromList [Color.Blue, Color.Black],
      PC.textSymbols = Set.singleton (ManaSymbol.Generic 2),
      PC.textNumerals = Set.singleton 2,
      PC.boxNumerals = Set.fromList [3, 4],
      -- Synthetic for prepare's reason: a Mountain has no colour-defining
      -- ability (CR 604.3).
      PC.characteristicColors = Just CharacteristicColors.MkCharacteristicColors {CharacteristicColors.colors = Set.singleton Color.White, CharacteristicColors.chosen = True, CharacteristicColors.outsideIdentity = False},
      PC.countsAsNamedFor = Set.singleton (CardName.MkCardName (Text.pack "Muscle Burst")),
      PC.countsAsCreatures = Just 5,
      PC.oracleText = Text.pack "Flying",
      -- The recursive field, carrying the all-default record so the nested
      -- object's own defaults are exercised too (CR 707.3).
      PC.flipped = Just minimalCharacteristics
    }

testCharacteristicsJson :: String
testCharacteristicsJson =
  "{\"names\":[\"Test Creature\"],\"supertypes\":[\"Legendary\"],\"keywords\":[{\"key\":{\"type\":\"Flying\"},\"value\":1}],"
    <> "\"colors\":[\"Blue\"],\"underlyingColors\":[\"Green\"],\"strippedColors\":[\"Red\"],\"damageColors\":[],"
    <> "\"manaCost\":[{\"type\":\"Generic\",\"value\":2},{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Blue\"}}],"
    <> "\"manaValue\":3,\"power\":1,\"toughness\":2,\"basePower\":1,\"baseToughness\":2,"
    <> "\"cardTypes\":[\"Creature\"],\"subtypes\":[\"Human\"],\"printedSubtypes\":[\"Human\"],"
    <> "\"staticAbilities\":[{\"affected\":{\"type\":\"Attached\"},\"modifications\":[{\"type\":\"GainKeyword\",\"value\":{\"type\":\"Flying\"}}]}],"
    <> "\"playerAbilities\":[{\"scope\":{\"type\":\"AnyPlayer\"},\"effect\":{\"type\":\"CantCastMoreThan\",\"value\":{\"count\":1}}}],"
    <> "\"grantedPlayerAbilities\":[{\"key\":3,\"value\":{\"scope\":{\"type\":\"You\"},\"effect\":{\"type\":\"NoMaximumHandSize\"}}}],"
    <> "\"grantedStaticAbilities\":[{\"key\":4,\"value\":{\"affected\":{\"type\":\"Attached\"},\"modifications\":[{\"type\":\"GainKeyword\",\"value\":{\"type\":\"Trample\"}}]}}],"
    <> "\"grantedRuleAbilities\":"
    <> RuleAbilitiesSpec.testRuleAbilitiesJson
    <> ","
    <> "\"storedStaticAbilities\":[{\"affected\":{\"type\":\"Attached\"},\"modifications\":[{\"type\":\"GainKeyword\",\"value\":{\"type\":\"Haste\"}}]}],"
    <> "\"storedRuleAbilities\":"
    <> RuleAbilitiesSpec.testRuleAbilitiesJson
    <> ","
    <> "\"specialActions\":[{\"type\":\"DiscardThisAnyTime\"}],"
    <> "\"triggeredAbilities\":[{\"condition\":{\"type\":\"Enters\",\"value\":{}},"
    <> "\"modal\":{\"modes\":[{}]}}],"
    <> "\"delayedAbilities\":{\"later\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},\"modal\":{\"modes\":[{}]}}},"
    <> "\"enchant\":[{\"pool\":{\"type\":\"Creatures\"}}],"
    <> "\"castingPermissions\":[{\"type\":\"CastFromLibraryWhileSearching\"}],"
    <> "\"ruleAbilities\":"
    <> RuleAbilitiesSpec.testRuleAbilitiesJson
    <> ","
    <> "\"lostAbilities\":[\"ManaAbility\",\"NonManaAbility\"],"
    <> "\"lostRulesText\":true,"
    <> "\"barredKeywords\":[{\"type\":\"OfKeyword\",\"value\":{\"type\":\"Shroud\"}}],"
    <> "\"barredAbilities\":[\"NonManaAbility\"],"
    <> "\"lentKeywords\":[{\"keyword\":{\"type\":\"Flanking\"},\"instances\":2,\"lender\":\"acquiredFrom7\",\"triggered\":true}],"
    <> "\"hasFullText\":true,"
    <> "\"wordChanges\":[{\"from\":{\"type\":\"Spirit\"},\"to\":{\"type\":\"Elf\"}}],"
    <> "\"textChangedKeywords\":[{\"key\":{\"type\":\"Trample\"},\"value\":1}],"
    <> "\"rewordedKeywords\":[{\"key\":{\"type\":\"Trample\"},\"value\":[{\"key\":{\"type\":\"Flash\"},\"value\":2}]}],"
    <> "\"combatDamageAmounts\":[{\"EqualTo\":\"Toughness\"}],"
    <> "\"combatDamageOptions\":[{\"key\":\"ToDefendingCreature\",\"value\":\"Optional\"}],"
    <> "\"controllerGrants\":[\"SpeedBeyondFour\"],"
    <> "\"goadedBy\":[2],"
    <> "\"tapCounts\":[{\"key\":\"Crew\",\"value\":[{\"key\":{\"type\":\"HasSubtype\",\"value\":\"Vehicle\"},\"value\":{\"type\":\"GreaterBy\",\"value\":2}},{\"key\":{\"type\":\"HasSubtype\",\"value\":\"Vehicle\"},\"value\":{\"type\":\"Multiplied\",\"value\":3}}]},{\"key\":\"Station\",\"value\":[{\"key\":{\"type\":\"HasSubtype\",\"value\":\"Spacecraft\"},\"value\":{\"type\":\"UsingToughness\"}}]}],"
    <> "\"loyaltyMeasure\":{\"type\":\"Toughness\"},"
    <> "\"loyaltyCount\":4,"
    <> "\"countersExchanged\":true,"
    <> "\"lethalDamage\":[\"MeasuredByPower\",\"DealtByOneSource\"],"
    <> "\"notesExiled\":true,"
    <> "\"cantBeGoaded\":true,"
    <> "\"additionalCosts\":[{\"type\":\"TapThis\"}],"
    <> "\"additionalCostChoices\":[[{\"components\":[{\"type\":\"TapThis\"}],\"mana\":[]},{\"mana\":[{\"type\":\"Generic\",\"value\":1}]}]],"
    <> "\"optionalCosts\":[{\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]},\"limit\":1}],"
    <> "\"alternativeCosts\":[{\"cost\":{\"mana\":[]}}],"
    <> "\"costReductions\":[{\"amount\":[{\"type\":\"Generic\",\"value\":3}],\"perEach\":{\"type\":\"Literal\",\"value\":1}}],"
    <> "\"castingRestrictions\":[{\"type\":\"AttackedThisStep\"}],"
    <> "\"actsBeforeGame\":true,"
    <> "\"grantedCostReductions\":[{\"amount\":[{\"type\":\"Generic\",\"value\":1}],\"perEach\":{\"type\":\"Literal\",\"value\":1}}],"
    <> "\"costIncreases\":[[{\"type\":\"Generic\",\"value\":3}]],"
    <> "\"setManaCost\":[{\"type\":\"Generic\",\"value\":5}],"
    <> "\"grantedAlternativeCosts\":[{\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]}}],"
    <> "\"grantedSpendManaAsThough\":[{\"which\":{\"type\":\"Any\"},\"asThough\":[{\"type\":\"Colorless\"}],\"only\":true}],"
    <> "\"halves\":{\"faces\":[{\"name\":\"Mountain\",\"typeLine\":{\"supertypes\":[\"Basic\"],\"types\":[\"Land\"],\"subtypes\":[\"Mountain\"]}}]},"
    <> "\"exceptions\":[{\"type\":\"NoManaCost\"}],"
    <> "\"mergedDonors\":[{\"names\":[\"Mountain\"],\"cardTypes\":[\"Land\"]}],"
    <> "\"prepare\":{\"name\":\"Mountain\",\"typeLine\":{\"supertypes\":[\"Basic\"],\"types\":[\"Land\"],\"subtypes\":[\"Mountain\"]}},"
    <> "\"alternativeSpell\":{\"name\":\"Mountain\",\"typeLine\":{\"supertypes\":[\"Basic\"],\"types\":[\"Land\"],\"subtypes\":[\"Mountain\"]}},"
    <> "\"prototyped\":true,"
    <> "\"spell\":{\"modes\":[{},{}]},"
    <> "\"counterability\":{\"type\":\"CantBeCountered\"},"
    <> "\"copyability\":\"CantBeCopied\","
    <> "\"circled\":[\"Blue\",\"Black\"],"
    <> "\"textSymbols\":[{\"type\":\"Generic\",\"value\":2}],"
    <> "\"textNumerals\":[2],"
    <> "\"boxNumerals\":[3,4],"
    <> "\"characteristicColors\":{\"colors\":[\"White\"],\"chosen\":true},"
    <> "\"countsAsNamedFor\":[\"Muscle Burst\"],"
    <> "\"countsAsCreatures\":5,"
    <> "\"oracleText\":\"Flying\","
    <> "\"flipped\":{\"names\":[\"Mountain\"],\"cardTypes\":[\"Land\"]}}"

-- | Every field but the two required ones at its default.
minimalCharacteristics :: PC.ProjectedCharacteristics
minimalCharacteristics =
  PC.MkProjectedCharacteristics
    { PC.names = Set.singleton (CardName.MkCardName (Text.pack "Mountain")),
      PC.supertypes = Set.empty,
      PC.keywords = Map.empty,
      PC.colors = Set.empty,
      PC.underlyingColors = Set.empty,
      PC.strippedColors = Set.empty,
      PC.damageColors = Nothing,
      PC.manaCost = Nothing,
      PC.manaValue = Nothing,
      PC.power = Nothing,
      PC.toughness = Nothing,
      PC.basePower = Nothing,
      PC.baseToughness = Nothing,
      PC.printedPower = Nothing,
      PC.printedToughness = Nothing,
      PC.loyalty = Nothing,
      PC.defense = Nothing,
      PC.intensity = Nothing,
      PC.characteristicPT = Nothing,
      PC.cardTypes = Set.singleton CardType.Land,
      PC.subtypes = Set.empty,
      PC.printedSubtypes = [],
      PC.staticAbilities = [],
      PC.playerAbilities = [],
      PC.grantedPlayerAbilities = [],
      PC.grantedStaticAbilities = [],
      PC.grantedRuleAbilities = mempty,
      PC.storedStaticAbilities = [],
      PC.storedRuleAbilities = mempty,
      PC.specialActions = [],
      PC.activatedAbilities = [],
      PC.replacementEffects = [],
      PC.triggeredAbilities = [],
      PC.delayedAbilities = Map.empty,
      PC.enchant = [],
      PC.castingPermissions = [],
      PC.ruleAbilities = mempty,
      PC.lostAbilities = Set.empty,
      PC.lostRulesText = False,
      PC.barredKeywords = Set.empty,
      PC.barredAbilities = Set.empty,
      PC.lentKeywords = [],
      PC.hasFullText = False,
      PC.wordChanges = [],
      PC.textChangedKeywords = Map.empty,
      PC.rewordedKeywords = Map.empty,
      PC.combatDamageAmounts = Set.empty,
      PC.combatDamageOptions = Map.empty,
      PC.controllerGrants = Set.empty,
      PC.goadedBy = Set.empty,
      PC.tapCounts = Map.empty,
      PC.loyaltyMeasure = Nothing,
      PC.loyaltyCount = Nothing,
      PC.countersExchanged = False,
      PC.lethalDamage = Set.empty,
      PC.notesExiled = False,
      PC.cantBeGoaded = False,
      PC.castingCosts = CastingCosts.none,
      PC.castingRestrictions = [],
      PC.actsBeforeGame = False,
      PC.grantedCostReductions = [],
      PC.costIncreases = [],
      PC.setManaCost = Nothing,
      PC.grantedAlternativeCosts = [],
      PC.grantedSpendManaAsThough = [],
      PC.halves = Nothing,
      PC.exceptions = [],
      PC.mergedDonors = [],
      PC.prepare = Nothing,
      PC.alternativeSpell = Nothing,
      PC.prototyped = False,
      PC.spell = Face.Type.defaultSpell,
      PC.counterability = Counterability.Counterable,
      PC.copyability = Copyability.Copyable,
      PC.circled = Set.empty,
      PC.textSymbols = Set.empty,
      PC.textNumerals = Set.empty,
      PC.boxNumerals = Set.empty,
      PC.characteristicColors = Nothing,
      PC.countsAsNamedFor = Set.empty,
      PC.countsAsCreatures = Nothing,
      PC.oracleText = Text.empty,
      PC.flipped = Nothing
    }

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ProjectedCharacteristics" $ do
  Spec.it s "MkProjectedCharacteristics, every collection populated, loyalty and characteristicPT omitted at Nothing" $
    CommonSpec.assertCodec s PC.codec testCharacteristics testCharacteristicsJson
  Spec.it s "an all-default value omits every optional key" $
    CommonSpec.assertCodec
      s
      PC.codec
      minimalCharacteristics
      " {\"names\":[\"Mountain\"],\"cardTypes\":[\"Land\"]} "
  -- CR 205.3a: Elf before Druid, as Llanowar Elves prints them.
  Spec.it s "its printed subtypes in printed order" $
    CommonSpec.assertCodec s PC.codec minimalCharacteristics {PC.printedSubtypes = [Subtype.Listed ListedSubtype.Elf, Subtype.Listed ListedSubtype.Druid]} "{\"names\":[\"Mountain\"],\"cardTypes\":[\"Land\"],\"printedSubtypes\":[\"Elf\",\"Druid\"]}"
