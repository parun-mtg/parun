{-# LANGUAGE Safe #-}

module Parun.Codec.FaceSpec where

import qualified Control.Monad as Monad
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.Face as Face
import qualified Parun.Codec.Filter as Filter.Codec
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.ActivationProhibition as ActivationProhibition
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedUnless as AffectedUnless
import qualified Parun.Types.AlternativeCost as AlternativeCost
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.AttachRestriction as AttachRestriction
import qualified Parun.Types.AttackCost as AttackCost
import qualified Parun.Types.AttackCostScope as AttackCostScope
import qualified Parun.Types.AttackRequirement as AttackRequirement
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.BlockCost as BlockCost
import qualified Parun.Types.BlockPermission as BlockPermission
import qualified Parun.Types.BlockRequirement as BlockRequirement
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.CastingRestriction as CastingRestriction
import qualified Parun.Types.CharacteristicColors as CharacteristicColors
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.CopyRecipient as CopyRecipient
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostDirection as CostDirection
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterLimit as CounterLimit
import qualified Parun.Types.CounterRestriction as CounterRestriction
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.DeckLimit as DeckLimit
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRestriction as EntryRestriction
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HandAction as HandAction
import qualified Parun.Types.InterveningCheck as InterveningCheck
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCostPart as KeywordCostPart
import qualified Parun.Types.KeywordCostRestriction as KeywordCostRestriction
import qualified Parun.Types.LentKeyword as LentKeyword
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ObjectRestriction as ObjectRestriction
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PerCreature as PerCreature
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerSlot as PlayerSlot
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Power as Power
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.RequiredBlockers as RequiredBlockers
import qualified Parun.Types.RequirementArity as RequirementArity
import qualified Parun.Types.RestrictedAction as RestrictedAction
import qualified Parun.Types.RulePermission as RulePermission
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpecialAction as SpecialAction
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TargetRestriction as TargetRestriction
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TargetStance as TargetStance
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.UntapHold as UntapHold
import qualified Parun.Types.UntapRestriction as UntapRestriction
import qualified Parun.Types.Vanguard as Vanguard
import qualified Parun.Types.Zone as Zone

-- Fixtures --------------------------------------------------------------------
--
-- No registry here: the codec layer sits above the test suite in the
-- dependency table, so it cannot reach Parun.Registry or a real Printing. Every
-- fixture below is a synthetic Face built by hand.

-- | The face codec at the card knot Parun.Codec.Card ties, which is the only
-- instantiation of it that exists: the six card-shaped fields need a card codec
-- passed in, and Card's is the one.
faceCodec :: Codec.Codec (Face.Face Card.Card)
faceCodec = Face.codec Card.codec

encodeFace :: Face.Face Card.Card -> Value.Value
encodeFace = Codec.encode faceCodec

decodeFace :: Value.Value -> Either Text.Text (Face.Face Card.Card)
decodeFace = Codec.decode faceCodec

-- | CR 700.2's non-modal shape, which is what a land or vanilla creature's
-- spell payload is: one mode, no effects, forced.
minimalModal :: Modal.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card)
minimalModal =
  Modal.MkModal
    (Seq.singleton (Mode.MkMode Seq.empty Map.empty))
    (ModeSelection.ChooseExactly 1)
    ModeMemory.NoMemory
    Seq.empty

-- | CR 603.6a's simplest trigger. The shape does not matter here, only that it
-- is a well-typed TriggeredAbility Card.
minimalTriggeredAbility :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
minimalTriggeredAbility =
  TriggeredAbility.MkTriggeredAbility (TriggerCondition.Enters EntersTrigger.defaultValue) minimalModal Nothing InterveningCheck.OnTriggerAndResolution Nothing TriggerLimit.Unlimited Set.empty Nothing []

-- | Every required field set to a simple value, 'manaCost', 'power' and
-- 'toughness' set to non-default values, and every other defaulted field left at
-- its Haskell default. 'baseFaceJson' therefore carries no key for any of those
-- defaulted fields, which is what lets one round-trip assertion prove both halves
-- of every field's elision at once: an encoder that emitted a default, or a
-- decoder that mis-defaulted an absent key, breaks the equality.
baseFace :: Face.Face Card.Card
baseFace =
  Face.MkFace
    { Face.name = CardName.MkCardName $ Text.pack "Test Card",
      Face.oracleText = Nothing,
      Face.manaCost = Just (ManaCost.MkManaCost [ManaSymbol.Generic 1]),
      Face.typeLine = TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Creature) [],
      Face.power = Just (Power.MkPower (Quantity.Literal 1)),
      Face.toughness = Just (Toughness.MkToughness (Quantity.Literal 1)),
      Face.loyalty = Nothing,
      Face.defense = Nothing,
      Face.startingIntensity = Nothing,
      Face.vanguard = Nothing,
      Face.canBeYourCommander = False,
      Face.claimsStartingPlayer = False,
      Face.additionalHand = Nothing,
      Face.startingHandSize = Nothing,
      Face.anteOnly = False,
      Face.circlesTwo = False,
      Face.deckLimit = Nothing,
      Face.deckRules = Set.empty,
      Face.pregameExile = Nothing,
      Face.draftAbilities = [],
      Face.countsAsNamedFor = Set.empty,
      Face.keywords = Map.empty,
      Face.staticAbilities = [],
      Face.spell = minimalModal,
      Face.activatedAbilities = [],
      Face.replacementEffects = [],
      Face.triggeredAbilities = [],
      Face.castingPermissions = [],
      Face.castingRestrictions = [],
      Face.colorIndicator = Set.empty,
      Face.characteristicPT = Nothing,
      Face.characteristicColors = Nothing,
      Face.delayedAbilities = Map.empty,
      Face.lentKeywords = [],
      Face.rooms = Seq.empty,
      Face.dungeonEntryQuality = Nothing,
      Face.playerAbilities = [],
      Face.blockRequirements = [],
      Face.blockPermissions = [],
      Face.attackRequirements = [],
      Face.combatRestrictions = [],
      Face.objectRestrictions = [],
      Face.untapRestrictions = [],
      Face.attachRestrictions = [],
      Face.counterRestrictions = [],
      Face.keywordCostRestrictions = [],
      Face.targetRestrictions = [],
      Face.rulePermissions = [],
      Face.activationProhibitions = [],
      Face.entryRestrictions = [],
      Face.attackCosts = [],
      Face.blockCosts = [],
      Face.counterLimits = [],
      Face.castingCosts = CastingCosts.none,
      Face.modeCosts = Map.empty,
      Face.modeChooser = PlayerRelation.You,
      Face.maximumX = [],
      Face.minimumX = 0,
      Face.definedX = Nothing,
      Face.chosenPlayer = Nothing,
      Face.mulliganActions = [],
      Face.openingHandActions = [],
      Face.gameStartActions = [],
      Face.specialActions = [],
      Face.enchant = [],
      Face.counterability = Counterability.Counterable,
      Face.copyability = Copyability.Copyable
    }

-- | Every field at the default an omitted key means, which is what the minimal
-- JSON above has to decode to.
minimalFace :: Face.Face Card.Card
minimalFace =
  Face.MkFace
    { Face.name = CardName.MkCardName (Text.pack "Mountain"),
      Face.oracleText = Nothing,
      Face.manaCost = Nothing,
      Face.typeLine = TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Land) [],
      Face.power = Nothing,
      Face.toughness = Nothing,
      Face.loyalty = Nothing,
      Face.defense = Nothing,
      Face.startingIntensity = Nothing,
      Face.vanguard = Nothing,
      Face.canBeYourCommander = False,
      Face.claimsStartingPlayer = False,
      Face.additionalHand = Nothing,
      Face.startingHandSize = Nothing,
      Face.anteOnly = False,
      Face.circlesTwo = False,
      Face.deckLimit = Nothing,
      Face.deckRules = Set.empty,
      Face.pregameExile = Nothing,
      Face.draftAbilities = [],
      Face.countsAsNamedFor = Set.empty,
      Face.keywords = Map.empty,
      Face.colorIndicator = Set.empty,
      Face.characteristicPT = Nothing,
      Face.characteristicColors = Nothing,
      Face.staticAbilities = [],
      Face.spell = Face.defaultSpell,
      Face.activatedAbilities = [],
      Face.replacementEffects = [],
      Face.triggeredAbilities = [],
      Face.delayedAbilities = Map.empty,
      Face.lentKeywords = [],
      Face.rooms = Seq.empty,
      Face.dungeonEntryQuality = Nothing,
      Face.castingPermissions = [],
      Face.castingRestrictions = [],
      Face.enchant = [],
      Face.counterability = Counterability.Counterable,
      Face.copyability = Copyability.Copyable,
      Face.castingCosts = CastingCosts.none,
      Face.modeCosts = Map.empty,
      Face.modeChooser = PlayerRelation.You,
      Face.maximumX = [],
      Face.minimumX = 0,
      Face.definedX = Nothing,
      Face.chosenPlayer = Nothing,
      Face.playerAbilities = [],
      Face.blockRequirements = [],
      Face.blockPermissions = [],
      Face.attackRequirements = [],
      Face.combatRestrictions = [],
      Face.objectRestrictions = [],
      Face.untapRestrictions = [],
      Face.attachRestrictions = [],
      Face.counterRestrictions = [],
      Face.keywordCostRestrictions = [],
      Face.targetRestrictions = [],
      Face.rulePermissions = [],
      Face.activationProhibitions = [],
      Face.entryRestrictions = [],
      Face.attackCosts = [],
      Face.blockCosts = [],
      Face.counterLimits = [],
      Face.mulliganActions = [],
      Face.openingHandActions = [],
      Face.gameStartActions = [],
      Face.specialActions = []
    }

-- The same face the verbose literal below spells out: minimalFace's fields,
-- with the type line a real basic land carries.
mountainFace :: Face.Face Card.Card
mountainFace =
  minimalFace
    { Face.typeLine =
        TypeLine.MkTypeLine
          (Set.singleton Supertype.Basic)
          (Set.singleton CardType.Land)
          [Subtype.Mountain]
    }

baseFaceJson :: String
baseFaceJson =
  "{\"name\":\"Test Card\",\"manaCost\":[{\"type\":\"Generic\",\"value\":1}],"
    <> "\"typeLine\":{\"types\":[\"Creature\"]},"
    <> "\"power\":{\"type\":\"Literal\",\"value\":1},\"toughness\":{\"type\":\"Literal\",\"value\":1}}"

-- | 'baseFace' with every field populated at once, except 'Face.spell', which
-- nothing here overrides -- so 'populatedFaceJson' has no @"spell"@ key. That
-- literal was produced by running 'encodeFace' on this exact value rather than
-- transcribed by hand.
populatedFace :: Face.Face Card.Card
populatedFace =
  baseFace
    { Face.keywords = Map.singleton Keyword.Deathtouch 1,
      Face.staticAbilities = [StaticAbility.MkStaticAbility Affected.Attached Nothing Set.empty Nothing Nothing False (NonEmpty.singleton (Modification.LoseAllAbilities Nothing))],
      Face.activatedAbilities = [ActivatedAbility.MkActivatedAbility (Cost.MkCost (Just (ManaCost.MkManaCost [])) []) [] [] Nothing minimalModal [] (Activator.Related PlayerRelation.You) Nothing (Just (AbilityName.MkAbilityName (Text.pack "activated"))) Nothing Copyability.Copyable Nothing],
      Face.replacementEffects = [PrintedReplacement.MkPrintedReplacement Nothing (ReplacementEffect.EntryR (EntryR.MkEntryR Filter.IsSource (EntryRewrite.AsCopy (AsCopy.MkAsCopy (Filter.HasCardType CardType.Creature) Nothing [] False Seq.empty (CopyDomain.InZone Zone.Battlefield) Nothing CopyRecipient.ThisObject True)))) Set.empty Nothing],
      Face.triggeredAbilities = [minimalTriggeredAbility],
      Face.castingPermissions = [CastingPermission.CastFromLibraryWhileSearching],
      Face.loyalty = Just (Loyalty.Literal 3),
      Face.colorIndicator = Set.singleton Color.White,
      Face.characteristicPT = Just CharacteristicPT.MkCharacteristicPT {CharacteristicPT.power = Quantity.Measure Measure.ManaValue, CharacteristicPT.toughness = Quantity.Measure Measure.ManaValue},
      Face.delayedAbilities = Map.singleton (AbilityName.MkAbilityName (Text.pack "trigger")) minimalTriggeredAbility,
      Face.lentKeywords = [LentKeyword.MkLentKeyword {LentKeyword.keyword = Keyword.Flanking, LentKeyword.instances = 1, LentKeyword.lender = AbilityName.MkAbilityName (Text.pack "acquiredFrom7"), LentKeyword.triggered = True, LentKeyword.restrictions = []}],
      Face.rooms = Seq.empty,
      Face.dungeonEntryQuality = Nothing,
      Face.playerAbilities = [PlayerStaticAbility.MkPlayerStaticAbility {PlayerStaticAbility.scope = PlayerScope.Related PlayerRelation.You, PlayerStaticAbility.condition = Nothing, PlayerStaticAbility.functionsFrom = Set.empty, PlayerStaticAbility.name = Nothing, PlayerStaticAbility.effect = PlayerEffect.CantCastSpells}],
      Face.blockRequirements = [BlockRequirement.MkBlockRequirement Nothing (Just Affected.Attached) Nothing RequirementArity.EachSubject (RequiredBlockers.AtLeast 1)],
      Face.blockPermissions = [BlockPermission.MkBlockPermission Affected.Attached (Just (Quantity.Literal 1)) Nothing],
      Face.attackRequirements = [AttackRequirement.MkAttackRequirement Affected.Attached Nothing Nothing Nothing CandidateScope.SameController RequirementArity.EachSubject],
      Face.combatRestrictions = [CombatRestriction.CantAttack (AffectedUnless.MkAffectedUnless Affected.Attached Nothing Nothing Nothing)],
      Face.objectRestrictions = [ObjectRestriction.MkObjectRestriction RestrictedAction.Sacrifice Affected.Attached Nothing],
      Face.untapRestrictions = [UntapRestriction.MkUntapRestriction Affected.Attached UntapHold.Forbidden Nothing],
      Face.attachRestrictions = [AttachRestriction.MkAttachRestriction Affected.Attached (Filter.HasSubtype Subtype.Aura) Nothing Nothing],
      Face.counterRestrictions = [CounterRestriction.MkCounterRestriction CounterAct.Put Affected.Attached (Just CounterKind.MinusOneMinusOne)],
      Face.activationProhibitions = [ActivationProhibition.MkActivationProhibition Affected.Attached Filter.Codec.everyActivation {ActivationCriteria.whichKind = Just AbilityKind.NonManaAbility} Nothing],
      Face.entryRestrictions = [EntryRestriction.MkEntryRestriction Affected.Attached (Set.singleton Zone.Graveyard)],
      Face.attackCosts = [AttackCost.MkAttackCost Affected.Attached (PerCreature.Fixed (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) [])) (AttackCostScope.Protecting (Set.singleton AttackTargetKind.OfPlayer)) Nothing],
      Face.blockCosts = [BlockCost.MkBlockCost Affected.Attached (PerCreature.Fixed (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 3])) [])) Nothing PairwiseFrame.Counterpart Nothing],
      Face.counterLimits = [CounterLimit.MkCounterLimit CounterKind.Age 7],
      Face.castingCosts =
        CastingCosts.none
          { CastingCosts.additionalCosts = [CostComponent.TapThis],
            CastingCosts.alternativeCosts = [AlternativeCost.MkAlternativeCost Nothing (Cost.MkCost (Just (ManaCost.MkManaCost [])) []) Nothing],
            CastingCosts.costReductions = [CostReduction.MkCostReduction (ManaCost.MkManaCost [ManaSymbol.Generic 3]) [] (Quantity.Literal 1) Nothing Nothing False CostDirection.Less]
          },
      Face.modeCosts = Map.empty,
      Face.modeChooser = PlayerRelation.You,
      Face.maximumX = [Quantity.Measure Measure.ManaValue],
      Face.minimumX = 1,
      Face.definedX = Nothing,
      Face.chosenPlayer = Nothing,
      Face.counterability = Counterability.CantBeCountered Nothing,
      Face.copyability = Copyability.Copyable,
      Face.mulliganActions = [HandAction.MkHandAction Nothing [Effect.ExileHandThenDraw]],
      Face.openingHandActions = [HandAction.MkHandAction Nothing [Effect.ExileHandThenDraw]],
      Face.gameStartActions = [HandAction.MkHandAction Nothing [Effect.ExileHandThenDraw]],
      Face.specialActions = [SpecialAction.DiscardThisAnyTime],
      Face.enchant = [TargetSlot.required Pool.Creatures Nothing],
      Face.castingRestrictions = [CastingRestriction.AttackedThisStep]
    }

populatedFaceJson :: String
populatedFaceJson =
  "{\"name\":\"Test Card\",\"manaCost\":[{\"type\":\"Generic\",\"value\":1}],"
    <> "\"typeLine\":{\"types\":[\"Creature\"]},"
    <> "\"power\":{\"type\":\"Literal\",\"value\":1},\"toughness\":{\"type\":\"Literal\",\"value\":1},"
    <> "\"keywords\":[{\"type\":\"Deathtouch\"}],"
    <> "\"staticAbilities\":[{\"affected\":{\"type\":\"Attached\"},\"modifications\":[{\"type\":\"LoseAllAbilities\"}]}],"
    <> "\"activatedAbilities\":[{\"cost\":{\"mana\":[]},"
    <> "\"modal\":{\"modes\":[{}]},\"name\":\"activated\"}],"
    <> "\"replacementEffects\":[{\"effect\":{\"type\":\"EntryR\",\"value\":{\"matching\":{\"type\":\"IsSource\"},\"rewrite\":{\"type\":\"AsCopy\",\"value\":{\"eligible\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}}}}}],"
    <> "\"triggeredAbilities\":[{\"condition\":{\"type\":\"Enters\",\"value\":{}},"
    <> "\"modal\":{\"modes\":[{}]}}],"
    <> "\"castingPermissions\":[{\"type\":\"CastFromLibraryWhileSearching\"}],"
    <> "\"loyalty\":{\"type\":\"Literal\",\"value\":3},\"colorIndicator\":[\"White\"],\"characteristicPT\":{\"power\":{\"type\":\"Measure\",\"value\":\"ManaValue\"},\"toughness\":{\"type\":\"Measure\",\"value\":\"ManaValue\"}},"
    <> "\"delayedAbilities\":{\"trigger\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},"
    <> "\"modal\":{\"modes\":[{}]}}},"
    <> "\"lentKeywords\":[{\"keyword\":{\"type\":\"Flanking\"},\"lender\":\"acquiredFrom7\",\"triggered\":true}],"
    <> "\"playerAbilities\":[{\"scope\":{\"type\":\"You\"},\"effect\":{\"type\":\"CantCastSpells\"}}],"
    <> "\"blockRequirements\":[{\"attacker\":{\"type\":\"Attached\"}}],"
    <> "\"blockPermissions\":[{\"affected\":{\"type\":\"Attached\"},\"additional\":{\"type\":\"Literal\",\"value\":1}}],"
    <> "\"attackRequirements\":[{\"subject\":{\"type\":\"Attached\"}}],"
    <> "\"combatRestrictions\":[{\"type\":\"CantAttack\",\"value\":{\"affected\":{\"type\":\"Attached\"}}}],"
    <> "\"objectRestrictions\":[{\"action\":{\"type\":\"Sacrifice\"},\"affected\":{\"type\":\"Attached\"}}],"
    <> "\"untapRestrictions\":[{\"affected\":{\"type\":\"Attached\"}}],"
    <> "\"attachRestrictions\":[{\"affected\":{\"type\":\"Attached\"},\"attachers\":{\"type\":\"HasSubtype\",\"value\":\"Aura\"}}],"
    <> "\"counterRestrictions\":[{\"affected\":{\"type\":\"Attached\"},\"kind\":{\"type\":\"MinusOneMinusOne\"}}],"
    <> "\"activationProhibitions\":[{\"affected\":{\"type\":\"Attached\"},\"criteria\":{\"whichKind\":\"NonManaAbility\"}}],"
    <> "\"entryRestrictions\":[{\"affected\":{\"type\":\"Attached\"},\"origins\":[\"Graveyard\"]}],"
    <> "\"attackCosts\":[{\"subject\":{\"type\":\"Attached\"},\"perAttacker\":{\"type\":\"Fixed\",\"value\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]}},\"scope\":{\"type\":\"Protecting\",\"value\":[\"OfPlayer\"]}}],"
    <> "\"blockCosts\":[{\"subject\":{\"type\":\"Attached\"},\"perBlocker\":{\"type\":\"Fixed\",\"value\":{\"mana\":[{\"type\":\"Generic\",\"value\":3}]}}}],"
    <> "\"counterLimits\":[{\"atMost\":7,\"kind\":{\"type\":\"Age\"}}],"
    <> "\"additionalCosts\":[{\"type\":\"TapThis\"}],"
    <> "\"maximumX\":[{\"type\":\"Measure\",\"value\":\"ManaValue\"}],"
    <> "\"minimumX\":1,"
    <> "\"alternativeCosts\":[{\"cost\":{\"mana\":[]}}],"
    <> "\"costReductions\":[{\"amount\":[{\"type\":\"Generic\",\"value\":3}],\"perEach\":{\"type\":\"Literal\",\"value\":1}}],"
    <> "\"counterability\":{\"type\":\"CantBeCountered\"},"
    <> "\"mulliganActions\":[{\"effects\":[{\"type\":\"ExileHandThenDraw\"}]}],"
    <> "\"openingHandActions\":[{\"effects\":[{\"type\":\"ExileHandThenDraw\"}]}],"
    <> "\"gameStartActions\":[{\"effects\":[{\"type\":\"ExileHandThenDraw\"}]}],"
    <> "\"specialActions\":[{\"type\":\"DiscardThisAnyTime\"}],"
    <> "\"enchant\":[{\"pool\":{\"type\":\"Creatures\"}}],"
    <> "\"castingRestrictions\":[{\"type\":\"AttackedThisStep\"}]}"

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Face" $ do
  -- name and typeLine are the only required keys: a face that says nothing else
  -- is a vanilla card's face rather than a malformed file.
  Spec.it s "a minimal face carries only name and typeLine" $
    CommonSpec.assertJsonCodec
      s
      encodeFace
      decodeFace
      minimalFace
      " {\"name\":\"Mountain\",\"typeLine\":{\"types\":[\"Land\"]}} "
  Spec.it s "MkFace, every required field present and every optional field absent" $
    CommonSpec.assertJsonCodec s encodeFace decodeFace baseFace baseFaceJson
  -- CR 702.85c, on the wire: Apex Devastator's "Cascade, cascade, cascade,
  -- cascade" is four array entries, and they come back as a count of four rather
  -- than collapsing the way a set would (data/cards/apex-devastator.json).
  Spec.it s "a keyword printed four times decodes to a count of four" $
    CommonSpec.assertJsonCodec
      s
      encodeFace
      decodeFace
      baseFace {Face.keywords = Map.singleton Keyword.Cascade 4}
      ( "{\"name\":\"Test Card\",\"manaCost\":[{\"type\":\"Generic\",\"value\":1}],"
          <> "\"typeLine\":{\"types\":[\"Creature\"]},"
          <> "\"power\":{\"type\":\"Literal\",\"value\":1},\"toughness\":{\"type\":\"Literal\",\"value\":1},"
          <> "\"keywords\":[{\"type\":\"Cascade\"},{\"type\":\"Cascade\"},{\"type\":\"Cascade\"},{\"type\":\"Cascade\"}]}"
      )
  -- Most defaulted fields also get their own absent-key assertion below, not
  -- just the aggregate round trip above: a decoder that defaulted the WRONG
  -- field could still pass the aggregate equality if two defaults happened to
  -- collide, and reading each field back out individually rules that out.
  Spec.describe s "each defaulted field takes its default when its key is absent from the JSON" $ do
    Spec.it s "loyalty (CR 306.5) defaults to Nothing" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.loyalty <$> decodeFace v) (Right Nothing)
    Spec.it s "vanguard (CR 313.6/313.7) defaults to Nothing" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.vanguard <$> decodeFace v) (Right Nothing)
    Spec.it s "colorIndicator (CR 204.1/204.2) defaults to the empty set" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.colorIndicator <$> decodeFace v) (Right Set.empty)
    Spec.it s "characteristicColors (CR 604.3/105.2) defaults to Nothing" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.characteristicColors <$> decodeFace v) (Right Nothing)
    Spec.it s "characteristicPT (CR 604.3/208.2a) defaults to Nothing" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.characteristicPT <$> decodeFace v) (Right Nothing)
    Spec.it s "delayedAbilities (CR 603.7) defaults to the empty map" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.delayedAbilities <$> decodeFace v) (Right Map.empty)
    Spec.it s "playerAbilities (CR 604.1/604.2/611.1) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.playerAbilities <$> decodeFace v) (Right [])
    Spec.it s "blockRequirements (CR 509.1c) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.blockRequirements <$> decodeFace v) (Right [])
    Spec.it s "blockPermissions (CR 509.1a) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.blockPermissions <$> decodeFace v) (Right [])
    Spec.it s "attackRequirements (CR 508.1d) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.attackRequirements <$> decodeFace v) (Right [])
    Spec.it s "combatRestrictions (CR 508.1c/509.1b) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.combatRestrictions <$> decodeFace v) (Right [])
    Spec.it s "objectRestrictions (CR 701.21a/101.2) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.objectRestrictions <$> decodeFace v) (Right [])
    Spec.it s "untapRestrictions (CR 502.3/101.2) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.untapRestrictions <$> decodeFace v) (Right [])
    Spec.it s "keywordCostRestrictions (CR 702.122d, 702.196b, 101.2) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.keywordCostRestrictions <$> decodeFace v) (Right [])
    Spec.it s "targetRestrictions (CR 115/101.2) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.targetRestrictions <$> decodeFace v) (Right [])
    Spec.it s "rulePermissions (CR 702.3b) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.rulePermissions <$> decodeFace v) (Right [])
    Spec.it s "attachRestrictions (CR 303.4/301.5/101.2) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.attachRestrictions <$> decodeFace v) (Right [])
    Spec.it s "counterRestrictions (CR 122.6/101.2) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.counterRestrictions <$> decodeFace v) (Right [])
    Spec.it s "activationProhibitions (CR 602.2/101.2) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.activationProhibitions <$> decodeFace v) (Right [])
    Spec.it s "entryRestrictions (CR 400.4a/101.2) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.entryRestrictions <$> decodeFace v) (Right [])
    Spec.it s "attackCosts (CR 508.1c/508.1h) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.attackCosts <$> decodeFace v) (Right [])
    Spec.it s "blockCosts (CR 509.1b/509.1d) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.blockCosts <$> decodeFace v) (Right [])
    Spec.it s "additionalCosts (CR 118.8) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (CastingCosts.additionalCosts . Face.castingCosts <$> decodeFace v) (Right [])
    Spec.it s "additionalCostChoices (CR 118.8) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (CastingCosts.additionalCostChoices . Face.castingCosts <$> decodeFace v) (Right [])
    Spec.it s "alternativeCosts (CR 118.9) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (CastingCosts.alternativeCosts . Face.castingCosts <$> decodeFace v) (Right [])
    Spec.it s "costReductions (CR 601.2f) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (CastingCosts.costReductions . Face.castingCosts <$> decodeFace v) (Right [])
    -- The registry-backed pair lives in Parun.CodecIntegrationSpec, which can
    -- reach real Printings; this layer cannot.
    Spec.it s "counterability (CR 113.6g) defaults to Counterable" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.counterability <$> decodeFace v) (Right Counterability.Counterable)
    Spec.it s "mulliganActions (CR 103.5b) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.mulliganActions <$> decodeFace v) (Right [])
    Spec.it s "openingHandActions (CR 103.6) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.openingHandActions <$> decodeFace v) (Right [])
    Spec.it s "gameStartActions defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.gameStartActions <$> decodeFace v) (Right [])
    Spec.it s "specialActions (CR 116.2) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.specialActions <$> decodeFace v) (Right [])
    Spec.it s "enchant (CR 702.5a) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.enchant <$> decodeFace v) (Right [])
    Spec.it s "castingRestrictions (CR 601.3) defaults to the empty list" $ do
      v <- CommonSpec.assertJson s baseFaceJson
      Spec.assertEq s (Face.castingRestrictions <$> decodeFace v) (Right [])
  -- The other half of every defaulted field's story: populated, it appears
  -- under its own key and round-trips. Each case is 'baseFace' with exactly one
  -- field changed, so its JSON is 'baseFaceJson' plus exactly one extra key.
  Spec.describe s "each defaulted field round-trips when present" $ do
    Spec.it s "loyalty" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.loyalty = Just (Loyalty.Literal 3)}
        (CommonSpec.withMembers baseFaceJson "\"loyalty\":{\"type\":\"Literal\",\"value\":3}")
    Spec.it s "colorIndicator" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.colorIndicator = Set.singleton Color.White}
        (CommonSpec.withMembers baseFaceJson "\"colorIndicator\":[\"White\"]")
    Spec.it s "characteristicColors" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.characteristicColors = Just (CharacteristicColors.MkCharacteristicColors {CharacteristicColors.colors = Set.fromList [Color.White, Color.Green], CharacteristicColors.chosen = False, CharacteristicColors.outsideIdentity = False})}
        (CommonSpec.withMembers baseFaceJson "\"characteristicColors\":{\"colors\":[\"White\",\"Green\"]}")
    Spec.it s "characteristicPT" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.characteristicPT = Just CharacteristicPT.MkCharacteristicPT {CharacteristicPT.power = Quantity.Measure Measure.ManaValue, CharacteristicPT.toughness = Quantity.Measure Measure.ManaValue}}
        (CommonSpec.withMembers baseFaceJson "\"characteristicPT\":{\"power\":{\"type\":\"Measure\",\"value\":\"ManaValue\"},\"toughness\":{\"type\":\"Measure\",\"value\":\"ManaValue\"}}")
    Spec.it s "delayedAbilities" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.delayedAbilities = Map.singleton (AbilityName.MkAbilityName (Text.pack "trigger")) minimalTriggeredAbility}
        ( CommonSpec.withMembers baseFaceJson $
            "\"delayedAbilities\":{\"trigger\":{\"condition\":{\"type\":\"Enters\",\"value\":{}},"
              <> "\"modal\":{\"modes\":[{}]}}}"
        )
    Spec.it s "playerAbilities" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.playerAbilities = [PlayerStaticAbility.MkPlayerStaticAbility {PlayerStaticAbility.scope = PlayerScope.Related PlayerRelation.You, PlayerStaticAbility.condition = Nothing, PlayerStaticAbility.functionsFrom = Set.empty, PlayerStaticAbility.name = Nothing, PlayerStaticAbility.effect = PlayerEffect.CantCastSpells}]}
        (CommonSpec.withMembers baseFaceJson "\"playerAbilities\":[{\"scope\":{\"type\":\"You\"},\"effect\":{\"type\":\"CantCastSpells\"}}]")
    Spec.it s "blockRequirements" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.blockRequirements = [BlockRequirement.MkBlockRequirement Nothing (Just Affected.Attached) Nothing RequirementArity.EachSubject (RequiredBlockers.AtLeast 1)]}
        (CommonSpec.withMembers baseFaceJson "\"blockRequirements\":[{\"attacker\":{\"type\":\"Attached\"}}]")
    Spec.it s "blockPermissions" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.blockPermissions = [BlockPermission.MkBlockPermission Affected.Attached (Just (Quantity.Literal 1)) Nothing]}
        (CommonSpec.withMembers baseFaceJson "\"blockPermissions\":[{\"affected\":{\"type\":\"Attached\"},\"additional\":{\"type\":\"Literal\",\"value\":1}}]")
    Spec.it s "attackRequirements" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.attackRequirements = [AttackRequirement.MkAttackRequirement Affected.Attached Nothing Nothing Nothing CandidateScope.SameController RequirementArity.EachSubject]}
        (CommonSpec.withMembers baseFaceJson "\"attackRequirements\":[{\"subject\":{\"type\":\"Attached\"}}]")
    Spec.it s "combatRestrictions" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.combatRestrictions = [CombatRestriction.CantAttack (AffectedUnless.MkAffectedUnless Affected.Attached Nothing Nothing Nothing)]}
        (CommonSpec.withMembers baseFaceJson "\"combatRestrictions\":[{\"type\":\"CantAttack\",\"value\":{\"affected\":{\"type\":\"Attached\"}}}]")
    Spec.it s "objectRestrictions" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.objectRestrictions = [ObjectRestriction.MkObjectRestriction RestrictedAction.Sacrifice Affected.Attached Nothing]}
        (CommonSpec.withMembers baseFaceJson "\"objectRestrictions\":[{\"action\":{\"type\":\"Sacrifice\"},\"affected\":{\"type\":\"Attached\"}}]")
    Spec.it s "untapRestrictions" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.untapRestrictions = [UntapRestriction.MkUntapRestriction Affected.Attached UntapHold.Forbidden Nothing]}
        (CommonSpec.withMembers baseFaceJson "\"untapRestrictions\":[{\"affected\":{\"type\":\"Attached\"}}]")
    Spec.it s "keywordCostRestrictions" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.keywordCostRestrictions = [KeywordCostRestriction.MkKeywordCostRestriction KeywordCostPart.Crew Affected.Attached]}
        (CommonSpec.withMembers baseFaceJson "\"keywordCostRestrictions\":[{\"affected\":{\"type\":\"Attached\"},\"part\":\"Crew\"}]")
    Spec.it s "targetRestrictions" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.targetRestrictions = [TargetRestriction.MkTargetRestriction Affected.Attached StackObjectKind.Spell (Filter.And []) Nothing TargetStance.CantBeChosen]}
        (CommonSpec.withMembers baseFaceJson "\"targetRestrictions\":[{\"affected\":{\"type\":\"Attached\"},\"kind\":\"Spell\"}]")
    Spec.it s "rulePermissions" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.rulePermissions = [RulePermission.MkRulePermission Affected.Attached Nothing RuleWaiver.Defender Nothing Nothing]}
        (CommonSpec.withMembers baseFaceJson "\"rulePermissions\":[{\"affected\":{\"type\":\"Attached\"}}]")
    Spec.it s "attachRestrictions" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.attachRestrictions = [AttachRestriction.MkAttachRestriction Affected.Attached (Filter.HasSubtype Subtype.Aura) Nothing Nothing]}
        (CommonSpec.withMembers baseFaceJson "\"attachRestrictions\":[{\"affected\":{\"type\":\"Attached\"},\"attachers\":{\"type\":\"HasSubtype\",\"value\":\"Aura\"}}]")
    Spec.it s "counterRestrictions" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.counterRestrictions = [CounterRestriction.MkCounterRestriction CounterAct.Put Affected.Attached (Just CounterKind.MinusOneMinusOne)]}
        (CommonSpec.withMembers baseFaceJson "\"counterRestrictions\":[{\"affected\":{\"type\":\"Attached\"},\"kind\":{\"type\":\"MinusOneMinusOne\"}}]")
    Spec.it s "counterLimits" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.counterLimits = [CounterLimit.MkCounterLimit CounterKind.Age 7]}
        (CommonSpec.withMembers baseFaceJson "\"counterLimits\":[{\"atMost\":7,\"kind\":{\"type\":\"Age\"}}]")
    Spec.it s "activationProhibitions" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.activationProhibitions = [ActivationProhibition.MkActivationProhibition Affected.Attached Filter.Codec.everyActivation {ActivationCriteria.whichKind = Just AbilityKind.NonManaAbility} Nothing]}
        (CommonSpec.withMembers baseFaceJson "\"activationProhibitions\":[{\"affected\":{\"type\":\"Attached\"},\"criteria\":{\"whichKind\":\"NonManaAbility\"}}]")
    Spec.it s "entryRestrictions" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.entryRestrictions = [EntryRestriction.MkEntryRestriction Affected.Attached (Set.singleton Zone.Graveyard)]}
        (CommonSpec.withMembers baseFaceJson "\"entryRestrictions\":[{\"affected\":{\"type\":\"Attached\"},\"origins\":[\"Graveyard\"]}]")
    Spec.it s "attackCosts" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.attackCosts = [AttackCost.MkAttackCost Affected.Attached (PerCreature.Fixed (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) [])) (AttackCostScope.Protecting (Set.singleton AttackTargetKind.OfPlayer)) Nothing]}
        (CommonSpec.withMembers baseFaceJson "\"attackCosts\":[{\"subject\":{\"type\":\"Attached\"},\"perAttacker\":{\"type\":\"Fixed\",\"value\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]}},\"scope\":{\"type\":\"Protecting\",\"value\":[\"OfPlayer\"]}}]")
    Spec.it s "blockCosts" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.blockCosts = [BlockCost.MkBlockCost Affected.Attached (PerCreature.Fixed (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 3])) [])) Nothing PairwiseFrame.Counterpart Nothing]}
        (CommonSpec.withMembers baseFaceJson "\"blockCosts\":[{\"subject\":{\"type\":\"Attached\"},\"perBlocker\":{\"type\":\"Fixed\",\"value\":{\"mana\":[{\"type\":\"Generic\",\"value\":3}]}}}]")
    -- CR 700.2h, keyed by the mode's index into `spell` -- one mode here, so "0"
    -- is the only key Parun.Codec.Face's range check admits.
    Spec.it s "modeCosts" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.modeCosts = Map.singleton (ModeIndex.MkModeIndex 0) (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) [])}
        (CommonSpec.withMembers baseFaceJson "\"modeCosts\":{\"0\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]}}")
    -- The other half of the same rule: a key naming a mode `spell` does not have
    -- is refused rather than dropped, which is Parun.Codec.Face.modeCostsInRange.
    Spec.it s "modeCosts naming a mode the spell does not have is rejected" $
      Spec.assertEqWith
        s
        "CR 700.2h: mode 1 of a one-mode spell is not a mode"
        (Monad.void (Common.parse (Text.pack (CommonSpec.withMembers baseFaceJson "\"modeCosts\":{\"1\":{\"mana\":[]}}")) >>= decodeFace))
        (Left (Text.pack "modeCosts names a mode the spell does not have"))
    -- CR 700.2e, over two modes: the chooser chooses among modes, so a
    -- one-mode spell naming one is refused (Parun.Codec.Face.chooserHasModes).
    Spec.it s "modeChooser" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.modeChooser = PlayerRelation.Opponent, Face.spell = (Face.spell baseFace) {Modal.modes = Modal.modes (Face.spell baseFace) <> Modal.modes (Face.spell baseFace)}}
        (CommonSpec.withMembers baseFaceJson "\"modeChooser\":\"Opponent\",\"spell\":{\"modes\":[{},{}]}")
    Spec.it s "modeChooser on a one-mode spell is rejected" $
      Spec.assertEqWith
        s
        "CR 700.2e: a spell with one mode has no mode to choose"
        (Monad.void (Common.parse (Text.pack (CommonSpec.withMembers baseFaceJson "\"modeChooser\":\"Opponent\"")) >>= decodeFace))
        (Left (Text.pack "modeChooser names a chooser for a spell with one mode"))
    Spec.it s "additionalCosts" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.castingCosts = (Face.castingCosts baseFace) {CastingCosts.additionalCosts = [CostComponent.TapThis]}}
        (CommonSpec.withMembers baseFaceJson "\"additionalCosts\":[{\"type\":\"TapThis\"}]")
    Spec.it s "additionalCostChoices" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.castingCosts = (Face.castingCosts baseFace) {CastingCosts.additionalCostChoices = [CostChoice.MkCostChoice (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.TapThis] :| [Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1])) []])]}}
        (CommonSpec.withMembers baseFaceJson "\"additionalCostChoices\":[[{\"components\":[{\"type\":\"TapThis\"}],\"mana\":[]},{\"mana\":[{\"type\":\"Generic\",\"value\":1}]}]]")
    Spec.it s "alternativeCosts" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.castingCosts = (Face.castingCosts baseFace) {CastingCosts.alternativeCosts = [AlternativeCost.MkAlternativeCost Nothing (Cost.MkCost (Just (ManaCost.MkManaCost [])) []) Nothing]}}
        (CommonSpec.withMembers baseFaceJson "\"alternativeCosts\":[{\"cost\":{\"mana\":[]}}]")
    Spec.it s "costReductions" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.castingCosts = (Face.castingCosts baseFace) {CastingCosts.costReductions = [CostReduction.MkCostReduction (ManaCost.MkManaCost [ManaSymbol.Generic 3]) [] (Quantity.Literal 1) Nothing Nothing False CostDirection.Less]}}
        (CommonSpec.withMembers baseFaceJson "\"costReductions\":[{\"amount\":[{\"type\":\"Generic\",\"value\":3}],\"perEach\":{\"type\":\"Literal\",\"value\":1}}]")
    Spec.it s "counterability" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.counterability = Counterability.CantBeCountered Nothing}
        (CommonSpec.withMembers baseFaceJson "\"counterability\":{\"type\":\"CantBeCountered\"}")
    Spec.it s "mulliganActions" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.mulliganActions = [HandAction.MkHandAction Nothing [Effect.ExileHandThenDraw]]}
        (CommonSpec.withMembers baseFaceJson "\"mulliganActions\":[{\"effects\":[{\"type\":\"ExileHandThenDraw\"}]}]")
    -- A face may print two CR 103.5b actions, so they must survive the round trip AS TWO.
    -- The arms differ in length on purpose: a codec that flattened them would
    -- read back one action of three effects, which is a different face.
    Spec.it s "mulliganActions keeps two actions apart" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.mulliganActions = [HandAction.MkHandAction Nothing [Effect.ExileHandThenDraw], HandAction.MkHandAction Nothing [Effect.ExileHandThenDraw, Effect.ExileHandThenDraw]]}
        ( CommonSpec.withMembers baseFaceJson $
            "\"mulliganActions\":[{\"effects\":[{\"type\":\"ExileHandThenDraw\"}]},"
              <> "{\"effects\":[{\"type\":\"ExileHandThenDraw\"},{\"type\":\"ExileHandThenDraw\"}]}]"
        )
    Spec.it s "openingHandActions" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.openingHandActions = [HandAction.MkHandAction Nothing [Effect.ExileHandThenDraw]]}
        (CommonSpec.withMembers baseFaceJson "\"openingHandActions\":[{\"effects\":[{\"type\":\"ExileHandThenDraw\"}]}]")
    Spec.it s "gameStartActions" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.gameStartActions = [HandAction.MkHandAction Nothing [Effect.ExileHandThenDraw]]}
        (CommonSpec.withMembers baseFaceJson "\"gameStartActions\":[{\"effects\":[{\"type\":\"ExileHandThenDraw\"}]}]")
    Spec.it s "specialActions" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.specialActions = [SpecialAction.DiscardThisAnyTime]}
        (CommonSpec.withMembers baseFaceJson "\"specialActions\":[{\"type\":\"DiscardThisAnyTime\"}]")
    Spec.it s "enchant" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.enchant = [TargetSlot.required Pool.Creatures Nothing]}
        (CommonSpec.withMembers baseFaceJson "\"enchant\":[{\"pool\":{\"type\":\"Creatures\"}}]")
    Spec.it s "castingRestrictions" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.castingRestrictions = [CastingRestriction.AttackedThisStep]}
        (CommonSpec.withMembers baseFaceJson "\"castingRestrictions\":[{\"type\":\"AttackedThisStep\"}]")
    Spec.it s "definedX and chosenPlayer" $
      CommonSpec.assertJsonCodec
        s
        encodeFace
        decodeFace
        baseFace {Face.definedX = Just (Quantity.Literal 2), Face.chosenPlayer = Just PlayerSlot.MkPlayerSlot {PlayerSlot.players = PlayerRelation.Opponent, PlayerSlot.slot = SlotName.MkSlotName (Text.pack "opponent")}}
        (CommonSpec.withMembers baseFaceJson "\"definedX\":{\"type\":\"Literal\",\"value\":2},\"chosenPlayer\":{\"players\":\"Opponent\",\"slot\":\"opponent\"}")
  -- CR 313.6 / 313.7: the populated half of the field above. A decode and not a
  -- round trip, because the encoder writes this key in its codec position and
  -- baseFaceJson can only be extended by appending.
  Spec.it s "MkFace, a vanguard's printed modifiers" $ do
    v <- CommonSpec.assertJson s " {\"name\":\"Gerrard\",\"typeLine\":{\"types\":[\"Vanguard\"]},\"vanguard\":{\"handModifier\":-4,\"lifeModifier\":0}} "
    Spec.assertEq s (Face.vanguard <$> decodeFace v) (Right (Just Vanguard.MkVanguard {Vanguard.handModifier = -4, Vanguard.lifeModifier = 0}))
  -- CR 903.3a, here for the vanguard's reason: 'populatedFace' leaves this at its
  -- default, so the True half needs a case of its own. The False half is
  -- 'baseFace''s round trip, whose JSON carries no key at all.
  Spec.it s "MkFace, CR 903.3a's can-be-your-commander ability" $ do
    v <- CommonSpec.assertJson s " {\"name\":\"Freyalise\",\"typeLine\":{\"types\":[\"Planeswalker\"]},\"canBeYourCommander\":true} "
    Spec.assertEq s (Face.canBeYourCommander <$> decodeFace v) (Right True)
  -- CR 103.1c, for the same reason: the True half needs its own case.
  Spec.it s "MkFace, CR 103.1c's starting-player claim" $ do
    v <- CommonSpec.assertJson s " {\"name\":\"Power Play\",\"typeLine\":{\"types\":[\"Conspiracy\"]},\"claimsStartingPlayer\":true} "
    Spec.assertEq s (Face.claimsStartingPlayer <$> decodeFace v) (Right True)
  -- CR 315.5a, for the same reason: the populated half needs its own case.
  Spec.it s "MkFace, CR 315.5a's additional opening hand" $ do
    v <- CommonSpec.assertJson s " {\"name\":\"Backup Plan\",\"typeLine\":{\"types\":[\"Conspiracy\"]},\"additionalHand\":7} "
    Spec.assertEq s (Face.additionalHand <$> decodeFace v) (Right (Just 7))
    w <- CommonSpec.assertJson s " {\"name\":\"Sovereign's Realm\",\"typeLine\":{\"types\":[\"Conspiracy\"]},\"startingHandSize\":5} "
    Spec.assertEq s (Face.startingHandSize <$> decodeFace w) (Right (Just 5))
  -- CR 407.3: the printed "Remove this card from your deck before playing if
  -- you're not playing for ante", carried as a flag.
  Spec.it s "an ante card decodes its flag" $ do
    v <- CommonSpec.assertJson s " {\"name\":\"Contract from Below\",\"typeLine\":{\"types\":[\"Sorcery\"]},\"anteOnly\":true} "
    Spec.assertEq s (Face.anteOnly <$> decodeFace v) (Right True)
  -- CR 207.5: Cryptic Spires' "circle two of the colors below", carried as a
  -- flag.
  Spec.it s "a card instructing two colours circled decodes its flag" $ do
    v <- CommonSpec.assertJson s " {\"name\":\"Cryptic Spires\",\"typeLine\":{\"types\":[\"Land\"]},\"circlesTwo\":true} "
    Spec.assertEq s (Face.circlesTwo <$> decodeFace v) (Right True)
  -- CR 113.6b: Pardic Firecat's "count it as a card named Flame Burst", carried
  -- as the name.
  Spec.it s "a card counting as a named Burst in a graveyard decodes the name" $ do
    v <- CommonSpec.assertJson s " {\"name\":\"Pardic Firecat\",\"typeLine\":{\"types\":[\"Creature\"]},\"countsAsNamedFor\":[\"Flame Burst\"]} "
    Spec.assertEq s (Face.countsAsNamedFor <$> decodeFace v) (Right (Set.singleton (CardName.MkCardName (Text.pack "Flame Burst"))))
  -- CR 100.2a: Nazgûl's "A deck can have up to nine cards named Nazgûl.", and
  -- Nothing for a face that prints no such line.
  Spec.it s "MkFace, a deck limit" $ do
    v <- CommonSpec.assertJson s " {\"name\":\"Nazgûl\",\"typeLine\":{\"types\":[\"Creature\"]},\"deckLimit\":{\"type\":\"UpTo\",\"value\":9}} "
    Spec.assertEq s (Face.deckLimit <$> decodeFace v) (Right (Just (DeckLimit.UpTo 9)))
    w <- CommonSpec.assertJson s " {\"name\":\"Grizzly Bears\",\"typeLine\":{\"types\":[\"Creature\"]}} "
    Spec.assertEq s (Face.deckLimit <$> decodeFace w) (Right Nothing)
  -- Alchemy's starting intensity, for the vanguard's reason.
  Spec.it s "MkFace, a starting intensity" $ do
    v <- CommonSpec.assertJson s " {\"name\":\"Static Discharge\",\"typeLine\":{\"types\":[\"Sorcery\"]},\"startingIntensity\":3} "
    Spec.assertEq s (Face.startingIntensity <$> decodeFace v) (Right (Just 3))
  -- Every field at once, including the recursive card-in-card ones that only
  -- Card itself ties the knot on.
  Spec.it s "MkFace, every field populated at once" $
    CommonSpec.assertJsonCodec s encodeFace decodeFace populatedFace populatedFaceJson
  -- Omission is permitted on input, never required: a file that spells out
  -- every default must still load.
  Spec.it s "a pre-migration card file still decodes" $
    CommonSpec.assertFromJson
      s
      decodeFace
      " {\"name\":\"Mountain\",\"typeLine\":{\"supertypes\":[\"Basic\"],\"types\":[\"Land\"],\"subtypes\":[\"Mountain\"]},\"manaCost\":null,\"power\":null,\"toughness\":null,\"keywords\":[],\"staticAbilities\":[],\"activatedAbilities\":[],\"replacementEffects\":[],\"triggeredAbilities\":[],\"castingPermissions\":[],\"spell\":{\"modes\":[{\"clauses\":[],\"targetSlots\":{}}],\"selection\":{\"type\":\"ChooseExactly\",\"value\":1}}} "
      mountainFace
