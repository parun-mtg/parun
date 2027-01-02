{-# LANGUAGE Safe #-}

-- Reading an object's characteristics: the printed and copiable characteristics
-- a projection starts from, the last-known view, control grants and the
-- controller question. Sits below Parun.Engine.Projection, which layers the
-- continuous effects on top.
module Parun.Engine.Projection.View where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Functor.Identity as Identity
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Monoid as Monoid
import qualified Data.Ord as Ord
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.AbilityZone as AbilityZone
import qualified Parun.Engine.Ante as Ante
import qualified Parun.Engine.Battle as Battle
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Defender as Defender
import qualified Parun.Engine.Deploy as Deploy
import qualified Parun.Engine.Devotion as Devotion
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Interchangeable.Mentions as Mentions
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Engine.ManaSymbolText as ManaSymbolText
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.NameWords as NameWords
import qualified Parun.Engine.NamesApart as NamesApart
import qualified Parun.Engine.Numeral as Numeral
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.Projection.Rewrite as Rewrite
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Referent as Referent
import qualified Parun.Engine.RulesText as RulesText
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Engine.Star as Star
import qualified Parun.Engine.Subtype as Subtype
import qualified Parun.Engine.TokenMaking as TokenMaking
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Vanguard as Vanguard
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilitySticker as AbilitySticker
import qualified Parun.Types.AbilityTrait as AbilityTrait
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.BlockStatus as BlockStatus
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSide as CardSide
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChangeWord as ChangeWord
import qualified Parun.Types.CharacteristicColors as CharacteristicColors
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyPowerToughness as CopyPowerToughness
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.ExileMark as ExileMark
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.InherentTriggerSource as InherentTriggerSource
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.LentKeyword as LentKeyword
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.LoyaltyMeasure as LoyaltyMeasure
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayPermissionOrigin as PlayPermissionOrigin
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Power as Power
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingFacts as PrintingFacts
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prototype as Prototype
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RetainedCharacteristic as RetainedCharacteristic
import qualified Parun.Types.RoomHalf as RoomHalf
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SetPowerToughness as SetPowerToughness
import qualified Parun.Types.ShownDie as ShownDie
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SpecialAction as SpecialAction
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.StickerContent as StickerContent
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype.Type
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TextBox as TextBox
import qualified Parun.Types.TextBoxPrint as TextBoxPrint
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.UnlistedSupertype as UnlistedSupertype
import qualified Parun.Types.Zone as Zone

-- The characteristics view of a printed card, from the FACE alone. An axis only
-- an OBJECT can have is Nothing, empty or False here. A reader that holds an
-- OBJECT takes viewOfObject instead, in whatever zone the object sits.
viewOfCard :: Face.Face Card.Type.Card -> Filter.View
viewOfCard = viewOfCardLapsed Set.empty

-- viewOfCard for a reader that holds a card outside the game by its printing:
-- the face the layout gives, with what only the card answers (CR 712.1) and
-- what only the printing does.
viewOfPrinting :: Printing.Printing -> Filter.View
viewOfPrinting printing =
  let card = Printing.card printing
   in (viewOfCard (Game.resolveFaceFor Nothing card)) {Filter.doubleFaced = Card.isDoubleFaced card, Filter.printing = Just (Game.printingShowing Nothing printing), Filter.createdTokens = createdTokensOf card}

-- viewOfCard less the activated abilities whose "as long as" clause (CR 611.3a)
-- is in `lapsed`: for a token lot's given text, all of whose clauses
-- Parun.Engine.Replacement.matchesTokenLot withholds.
viewOfCardLapsed :: Set.Set Condition.Type.Condition -> Face.Face Card.Type.Card -> Filter.View
viewOfCardLapsed lapsed face =
  let typeLine = Face.typeLine face
      subtypes = definedSubtypesOf face
      roster = filter (Count.grantHeld lapsed) (printedAbilitiesOf face)
      activated = ManaAbility.abilityCosts (Foldable.length (Subtype.intrinsicMana (TypeLine.types typeLine) subtypes)) roster
   in Filter.MkView
        { -- CR 201.1. A multi-faced card's combined view carries the halves
          -- joined for rendering; CR 709.4a's set is viewOfCharacteristics',
          -- which has an id to ask Game.namesOf about.
          Filter.names = NameWords.printed (Face.name face),
          Filter.countsAsNamedFor = Face.countsAsNamedFor face,
          Filter.countsAsCreatures = Face.countsAsCreatures face,
          Filter.rulesText = Text.Extra.withoutReminders (RulesText.ofFace face),
          Filter.textNames = RulesText.namesIn (Set.singleton (Face.name face)) (RulesText.ofFace face),
          Filter.cardTypes = TypeLine.types typeLine,
          Filter.supertypes = TypeLine.supertypes typeLine,
          -- CR 604.3 / 702.114a: this view enters no CR 613 fold, so devoid is
          -- applied here.
          Filter.colors =
            if definesColorless (\keyword -> Map.member keyword (Face.keywords face))
              then Set.empty
              else printedColorsOf face,
          Filter.damageColors = Nothing,
          -- CR 604.3, likewise.
          Filter.subtypes = subtypes,
          Filter.keywords = Face.keywords face,
          Filter.enchant = Face.enchant face,
          Filter.power = printedPower face,
          Filter.toughness = printedToughness face,
          -- CR 208.4b: no layer applies to a printed face.
          Filter.basePower = printedPower face,
          Filter.baseToughness = printedToughness face,
          Filter.printedPower = printedPower face,
          Filter.printedToughness = printedToughness face,
          Filter.intensity = fmap toInteger (Face.startingIntensity face),
          Filter.manaValue = Just (Quantity.manaValueOf face),
          -- CR 202.1b: Nothing for a land, which still has a mana value of 0.
          Filter.manaCost = Face.manaCost face,
          Filter.numerals = foldMap Numeral.inCost (Face.manaCost face) <> foldMap Numeral.inText (Face.oracleText face) <> Numeral.inBoxes face,
          Filter.controller = Nothing,
          Filter.owner = Nothing,
          Filter.zone = Nothing,
          Filter.castFrom = Nothing,
          Filter.castFromPileOf = Nothing,
          Filter.castBy = Nothing,
          Filter.landPlayedBy = Nothing,
          Filter.protector = Nothing,
          Filter.exiledBy = Nothing,
          Filter.putter = Nothing,
          Filter.targets = Set.empty,
          Filter.targetViews = Map.empty,
          Filter.targetCount = 0,
          Filter.identity = Nothing,
          Filter.playerIdentity = Nothing,
          Filter.attacking = False,
          Filter.attackingAlone = Set.empty,
          Filter.attackingPlayer = Nothing,
          Filter.attackingPlaneswalker = Nothing,
          Filter.attackingBattle = Nothing,
          Filter.blocking = False,
          Filter.blockingAlone = False,
          Filter.blockStatus = Nothing,
          Filter.blockers = Set.empty,
          Filter.blocked = Set.empty,
          Filter.bandmates = Set.empty,
          Filter.blockedViews = [],
          Filter.declaredThisTurn = Set.empty,
          Filter.blocksThisTurn = [],
          Filter.attackedInOwnLastTurns = Set.empty,
          Filter.couldAttackThisTurn = False,
          Filter.declaredAttackerThisCombat = False,
          Filter.declaredAttackedBy = Set.empty,
          Filter.declaredBlockerThisCombat = False,
          Filter.hadToAttackThisCombat = False,
          Filter.goaded = False,
          Filter.leftLibraryThisTurn = Set.empty,
          Filter.dealtDamageThisTurn = [],
          Filter.dealtDamageBeforeThisTurn = [],
          -- CR 119.3: only a player loses life.
          Filter.lostLifeThisTurn = False,
          Filter.activatedThisTurn = False,
          Filter.actedThisTurn = Set.empty,
          Filter.arrivalThisTurn = Nothing,
          Filter.arrivalSinceOwnLastTurn = Map.empty,
          Filter.arrivalThisCombat = Nothing,
          Filter.enteredUnderThisTurn = Nothing,
          Filter.discardedThisTurn = False,
          Filter.actedOnThisTurn = Set.empty,
          Filter.convokedThisTurn = Set.empty,
          Filter.tappedToPayThisTurn = Set.empty,
          Filter.countersMovedThisTurn = Map.empty,
          Filter.dealtDamageTo = Set.empty,
          Filter.dealtDamageEarlier = Set.empty,
          Filter.controlledSinceTurnBegan = False,
          Filter.attachedToView = Nothing,
          Filter.beforeMoveView = Nothing,
          Filter.attachedViews = [],
          Filter.attachedTo = Nothing,
          -- CR 701.3a: this and canAttachToSubject are overlaid onto
          -- viewOfObject, never filled here.
          Filter.canHostSubject = False,
          Filter.canAttachToSubject = False,
          Filter.canEnterBattlefield = False,
          -- CR 111.6: a token isn't a card.
          Filter.token = False,
          -- CR 108.2: a printed face is a card's.
          Filter.isCard = True,
          Filter.commander = False,
          -- The card the face is of says it, not the face.
          Filter.unCard = False,
          Filter.startingDeckOf = Nothing,
          Filter.activatedAbility = Nothing,
          Filter.activationCost = Nothing,
          Filter.ability = False,
          Filter.emblem = False,
          Filter.abilitySource = Nothing,
          Filter.tapped = False,
          Filter.faceDown = False,
          -- Empty rather than this very view, which would only recur
          -- (Filter.representedCard).
          Filter.representedCard = Map.empty,
          Filter.exiledFaceDown = False,
          Filter.exileMarks = Set.empty,
          Filter.transformed = False,
          -- CR 712.1 asks about the CARD, and this builder holds one printed
          -- face of it: each reader holding the card overlays the answer
          -- (viewOfReference below).
          --
          -- Unprinted: a card asking it of a token lot (Parun.Engine.Replacement)
          -- or of CR 612.7's reference faces would need the card here.
          Filter.doubleFaced = False,
          Filter.combined = False,
          -- The CARD's too, and a reader holding its printing takes
          -- viewOfPrinting.
          Filter.printing = Nothing,
          -- The CARD's, all its faces counted, and likewise overlaid.
          Filter.createdTokens = [],
          Filter.printedChanges = Map.empty,
          Filter.textBoxPrint = Nothing,
          Filter.counters = Map.empty,
          Filter.stickers = Seq.empty,
          Filter.ringBearerFor = Nothing,
          Filter.paired = Nothing,
          Filter.haunted = False,
          Filter.designations = Set.empty,
          Filter.sides = Map.empty,
          Filter.designationValues = Map.empty,
          Filter.storedResults = Map.empty,
          Filter.dieResult = Nothing,
          Filter.classLevel = Nothing,
          Filter.markedDamage = 0,
          Filter.unlockedHalves = Set.empty,
          Filter.lockedHalves = Set.empty,
          Filter.paidCosts = Map.empty,
          Filter.tributePaid = False,
          Filter.castUsing = Nothing,
          Filter.enteredUsing = Nothing,
          Filter.prototyped = False,
          Filter.preparedSpell = False,
          Filter.modesChosen = Nothing,
          Filter.countersSpell = Modal.countersSpell Seq.empty (Face.spell face),
          Filter.castOrdinal = Nothing,
          -- The inset frame is the card's and not the face's; no printed card
          -- asks for one outside the game.
          Filter.insetFrames = Set.empty,
          Filter.manaSpentTagColors = Map.empty,
          Filter.manaSpent = Mana.MkMana [],
          Filter.manaSpentOnX = Mana.MkMana [],
          -- CR 602.1 / 605.1a, through the roster every view builder reads
          -- (Keyword.activatedAbilitiesOf), battlefield abilities included: a
          -- Vehicle card HAS crew (CR 702.122a). CR 305.6's intrinsic ability
          -- counts too.
          Filter.activatedAbilityCosts = activated,
          Filter.hasAbility = printedHasAbility activated face,
          Filter.controllerGrants = Set.empty,
          -- CR 613.11: the grant is a static ability functioning on the
          -- battlefield.
          Filter.tapCounts = Map.empty,
          -- CR 700.5a: no text change reaches a printed face.
          Filter.devotionBonus = Devotion.bonusOf (Face.playerAbilities face),
          Filter.loyaltyIsToughness = False,
          -- CR 306.5a: in no zone, and so off the battlefield.
          Filter.printedLoyalty = Filter.loyaltyOffBattlefield Nothing (Face.loyalty face)
        }

-- CR 113.1a / 113.3: does a printed face have any ability at all, given the
-- kinds of activated ability viewOfCard measured?
-- Count.characteristicsHaveAbility off the face's own lists. A regression
-- fence: no card in the pool asks this of a card outside a game.
printedHasAbility :: [(AbilityKind.AbilityKind, Cost.Cost Keyword.Type.Keyword)] -> Face.Face Card.Type.Card -> Maybe AbilityTrait.AbilityTrait -> Bool
printedHasAbility activated face trait = case trait of
  Nothing -> printedHasAnyAbility activated face
  Just (AbilityTrait.IsNamed name) -> printedHasNamedAbility name face
  Just AbilityTrait.IsManaAbility -> ManaAbility.anyManaAbility activated (Face.triggeredAbilities face)
  Just AbilityTrait.IsNotKeyword -> printedHasNonkeywordAbility face
  Just (AbilityTrait.IsSacrificeForMana manaType) -> Foldable.any (ManaAbility.sacrificesForMana manaType) (Face.activatedAbilities face)
  Just AbilityTrait.RollsDice -> Monoid.getAny (Mentions.faceNames Mentions.rollsDice (const mempty) face)

-- CR 113.1a: does one of a printed face's own abilities carry this name? A
-- regression fence, as printedHasAbility is. Count.keepNamedAbilities is the
-- live read, granted carriers included.
--
-- Unprinted: a Filter.HasAbility read of a name a printed static, player or
-- rule ability carries, which neither read answers; Parun.AbilitySlotLintSpec's
-- abilityNameOffends keeps it out of card data.
printedHasNamedAbility :: AbilityName.AbilityName -> Face.Face Card.Type.Card -> Bool
printedHasNamedAbility name face =
  Foldable.elem (Just name) (fmap ActivatedAbility.name (Face.activatedAbilities face))
    || Foldable.elem (Just name) (fmap TriggeredAbility.name (Face.triggeredAbilities face))
    || Foldable.elem (Just name) (fmap PrintedReplacement.name (Face.replacementEffects face))

printedHasAnyAbility :: [(AbilityKind.AbilityKind, Cost.Cost Keyword.Type.Keyword)] -> Face.Face Card.Type.Card -> Bool
printedHasAnyAbility activated face =
  not (Map.member Keyword.Type.Deworded (Face.keywords face))
    && ( not (Foldable.null activated)
           || not (Map.null (Face.keywords face))
           || not (Foldable.null (Face.enchant face))
           || printedHasNonkeywordAbility face
       )

-- Count.characteristicsHaveNonkeywordAbility off the face's own lists.
printedHasNonkeywordAbility :: Face.Face Card.Type.Card -> Bool
printedHasNonkeywordAbility face =
  let types = TypeLine.types (Face.typeLine face)
   in Foldable.any (Maybe.isNothing . ActivatedAbility.keyword) (Face.activatedAbilities face)
        || Foldable.any Subtype.isBasicLandType (TypeLine.subtypes (Face.typeLine face))
        || Maybe.isJust (Face.characteristicPT face)
        || Maybe.isJust (Face.characteristicColors face)
        || not (Foldable.null (Face.triggeredAbilities face))
        || not (Foldable.null (Face.replacementEffects face))
        || not (Foldable.null (Face.staticAbilities face))
        || not (Foldable.null (Face.playerAbilities face))
        || Face.ruleAbilities face /= mempty
        || not (Foldable.null (Face.specialActions face))
        || Face.castingCosts face /= CastingCosts.none
        || not (Foldable.null (Face.castingPermissions face))
        || not (Foldable.null (Face.castingRestrictions face))
        || Card.actsBeforeGame face
        || Face.counterability face /= Counterability.Counterable
        || Face.copyability face /= Copyability.Copyable
        || Foldable.any (\x -> Set.member x types) [CardType.Planeswalker, CardType.Battle]
        || (Foldable.any (\x -> Set.member x types) [CardType.Instant, CardType.Sorcery] && not (Foldable.null (Modal.Type.modes (Face.spell face))))

-- viewOfCard's activated-ability roster: the face's own list and rule 702's.
printedAbilitiesOf :: Face.Face Card.Type.Card -> [ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
printedAbilitiesOf face =
  Keyword.activatedAbilitiesOf False (Face.keywordSet face) (Face.activatedAbilities face <> Keyword.battlefieldAbilitiesOf (Face.keywords face))

-- CR 108.1 / 400.11: does a card of the Oracle card reference match the filter
-- a conjure picks over it by (Parun.Types.ConjureCards.Reference)? The amount
-- is the bound an EnclosingAmount operand reads. The conjure asks this again of
-- the card Parun.Interpreter.lookingUpCards hands back rather than trusting it.
referenceAdmits :: Teams.Teams -> Maybe Integer -> Filter.Type.Filter Keyword.Type.Keyword -> Card.Type.Card -> Bool
referenceAdmits teams amount predicate card = referenceViewAdmits teams amount predicate (viewOfReference card)

-- CR 712.6a: is this reference card one the filter admits only for its back face
-- (Filter.RepresentedByCard over CardSide.Back)?
referenceAdmitsByBack :: Teams.Teams -> Maybe Integer -> Filter.Type.Filter Keyword.Type.Keyword -> Card.Type.Card -> Bool
referenceAdmitsByBack teams amount predicate card =
  let view = viewOfReference card
   in referenceViewAdmits teams amount predicate view
        && not (referenceViewAdmits teams amount predicate view {Filter.representedCard = Map.delete CardSide.Back (Filter.representedCard view)})

-- What the two above share.
referenceViewAdmits :: Teams.Teams -> Maybe Integer -> Filter.Type.Filter Keyword.Type.Keyword -> Filter.View -> Bool
referenceViewAdmits teams amount predicate view =
  Filter.matches ((Filter.contextFor teams Nothing Nothing) {Filter.slotAmount = const amount}) view predicate

-- Filter.createdTokens of a card: each token it could create, viewed as the card
-- defining it.
createdTokensOf :: Card.Type.Card -> [Maybe Filter.View]
createdTokensOf = fmap (fmap (\card -> (viewOfReference card) {Filter.isCard = False, Filter.token = True})) . TokenMaking.cardTokens

-- viewOfCard for a card of the reference, with what only the card answers: that
-- it is double-faced (CR 712.1), and its back face.
viewOfReference :: Card.Type.Card -> Filter.View
viewOfReference card =
  let sided face = (viewOfCard face) {Filter.doubleFaced = Card.isDoubleFaced card, Filter.createdTokens = createdTokensOf card}
   in (sided (Game.resolveFaceFor Nothing card)) {Filter.representedCard = foldMap (Map.singleton CardSide.Back . sided) (Card.backFace card)}

-- CR 208.1's PRINTED power box, for a card off the battlefield. Nothing for a
-- face with no power box (CR 208.3).
--
-- CR 208.2b's zero is the STAR's answer here, and only here:
-- Quantity.evaluate's Star arm stays Nothing, since there a star that survived
-- baseCharacteristics is a hole. A face with a characteristicPT answers
-- Nothing, since CR 208.2a's number is applyCharacteristicPT's, in every zone
-- (CR 604.3).
printedPower :: Face.Face Card.Type.Card -> Maybe Integer
printedPower face = case Face.characteristicPT face of
  Just _ -> Nothing
  Nothing -> case fmap Power.unwrap (Face.power face) of
    Just (Quantity.Type.Literal n) -> Just n
    Just Quantity.Type.Star -> Just 0
    -- No power box. A composite box like 1+* comes with a characteristicPT and
    -- left through the arm above.
    _ -> Nothing

-- printedPower's mirror on the printed toughness box.
printedToughness :: Face.Face Card.Type.Card -> Maybe Integer
printedToughness face = case Face.characteristicPT face of
  Just _ -> Nothing
  Nothing -> case fmap Toughness.unwrap (Face.toughness face) of
    Just (Quantity.Type.Literal n) -> Just n
    Just Quantity.Type.Star -> Just 0
    _ -> Nothing

-- CR 302.6: has `controller` had this object under their control continuously
-- since their most recent turn began? Object.sickness names a PLAYER, and
-- Parun.Engine.Summoning.checkControlContinuity drops a `Settled p` the moment
-- p stops controlling the object, so a creature stolen this turn answers False
-- under its NEW controller as well as its old one.
settledUnder :: ObjectId.ObjectId -> Maybe PlayerId.PlayerId -> GameState.GameState -> Bool
settledUnder oid controller gs = case (Game.lookupObject oid gs, controller) of
  (Just object, Just pid) -> Object.sickness object == Sickness.Settled pid
  _ -> False

-- CR 702.185b / 702.143c / 716.3d: the exile marks an object carries.
exileMarksOf :: Object.Object -> Set.Set ExileMark.ExileMark
exileMarksOf obj =
  Set.fromList
    ( ( do
          Monad.guard (Maybe.isJust (Object.warped obj))
          [ExileMark.Warped]
      )
        <> (Monad.guard (Maybe.isJust (Object.foretold obj)) *> [ExileMark.Foretold])
        <> (Monad.guard (Foldable.any ((== PlayPermissionOrigin.Adventure) . ExilePlayPermission.origin) (Object.playPermissions obj)) *> [ExileMark.OnAdventure])
    )

-- Shared assembly: fill a View from a projection's characteristics, a supplied
-- controller and supplied counters.
--
-- `peers` must be a bounded reader: a full projection taken here re-enters
-- gather, whose "as long as" gate (CR 611.3a) is object-independent, and loops.
--
-- A FENCE the compiler cannot keep: filling a new field through `peers` below,
-- or repointing an existing one at it, means giving the atom that reads it a
-- True arm in filterReadsPeers, or CR 613.8a's cheap arm in projectDeciding
-- skips real dependencies.
viewOfCharacteristics :: Count.ViewOf -> ObjectId.ObjectId -> PC.ProjectedCharacteristics -> Maybe PlayerId.PlayerId -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural -> GameState.GameState -> Filter.View
viewOfCharacteristics peers oid pc controller counters gs =
  Filter.MkView
    { -- CR 201.1 / 709.4a, copiable (CR 707.2).
      Filter.names = PC.names pc,
      Filter.countsAsNamedFor = PC.countsAsNamedFor pc,
      Filter.countsAsCreatures = PC.countsAsCreatures pc,
      Filter.rulesText = Text.Extra.withoutReminders (PC.oracleText pc),
      Filter.textNames = RulesText.textNames pc,
      Filter.cardTypes = PC.cardTypes pc,
      -- CR 205.4 / 613.1d: layer 4 writes supertypes too.
      Filter.supertypes = PC.supertypes pc,
      Filter.colors = PC.colors pc,
      Filter.damageColors = PC.damageColors pc,
      Filter.subtypes = PC.subtypes pc,
      -- CR 109.3 / 613.1f: abilities are characteristics and layer 6 writes
      -- them.
      Filter.keywords = Keyword.heldBy pc,
      Filter.enchant = PC.enchant pc,
      Filter.power = PC.power pc,
      Filter.toughness = PC.toughness pc,
      Filter.basePower = PC.basePower pc,
      Filter.baseToughness = PC.baseToughness pc,
      Filter.printedPower = PC.printedPower pc,
      Filter.printedToughness = PC.printedToughness pc,
      Filter.intensity = PC.intensity pc,
      -- CR 202.3 / 707.2: mana cost is copiable, so layer 1 replaces it.
      Filter.manaValue = PC.manaValue pc,
      -- CR 202.1 / 707.2: so CR 700.5's devotion counts a Clone's copied
      -- symbols (data/scenarios/devotion/).
      Filter.manaCost = PC.manaCost pc,
      Filter.numerals = Numeral.shown pc,
      Filter.controller = controller,
      -- CR 108.3 / 110.2 / 111.2: off the OBJECT rather than the `controller`
      -- parameter, since layer 2 moves control and nothing moves ownership.
      -- Nothing for an id naming nothing, which CR 608.2b wants of a gone
      -- target; Count.lastKnownView gives CR 608.2h's answer over it.
      Filter.owner = fmap Object.owner (Game.lookupObject oid gs),
      -- CR 400.1: a zone is no characteristic (CR 109.3), so no projection
      -- carries one. Nothing for an id naming nothing (CR 608.2h) and for an
      -- object outside the game (CR 400.11).
      Filter.zone = Game.zoneOf oid gs,
      -- CR 601.2a: CR 400.7 leaves the spell no memory of the zone it came
      -- from, so Parun.Engine.Cast's two stamps are the only place the answer
      -- exists.
      Filter.castFrom = Object.castFrom =<< Game.lookupObject oid gs,
      Filter.castFromPileOf = Object.castFromPileOf =<< Game.lookupObject oid gs,
      -- CR 400.7d: the caster is a second stamp, which a controller CR 616.1
      -- rewrote on entry does not move (Gather Specimens).
      Filter.castBy = Game.casterOf oid gs,
      Filter.landPlayedBy = Object.landPlayedBy =<< Game.lookupObject oid gs,
      -- CR 310.9e: a stored designation, which CR 310.9g keeps through a copy
      -- effect or the loss of the type.
      Filter.protector = Object.protector =<< Game.lookupObject oid gs,
      Filter.exiledBy = Object.exiledBy =<< Game.lookupObject oid gs,
      Filter.putter = Map.lookup oid (Scratch.enteringPutters (GameState.scratch gs)),
      -- CR 115.1 off the OBJECT's bindings, live, since CR 115.7 can move the
      -- targets.
      Filter.targets = targetsOfStackObject gs oid,
      -- Must stay lazy: only Filter.TargetsOnlyOne's and TargetsMatching's
      -- nests force this map.
      Filter.targetViews = targetViewsOfStackObject peers gs oid,
      Filter.targetCount = targetCountOfStackObject gs oid,
      Filter.identity = Just oid,
      Filter.playerIdentity = Nothing,
      -- CR 508.1k. CR 506.4 takes a departed creature out of the record, so
      -- Count.lastKnownView writes CR 608.2h's answer over this one.
      Filter.attacking = Game.isAttacking oid gs,
      -- CR 506.5 / 506.6: no other attacker, or none attacking the same player.
      Filter.attackingAlone = Game.attackingAloneAmong oid gs,
      -- CR 508.1b: a creature attacking a planeswalker or a battle answers
      -- Nothing here and True above, CR 509.1a's and CR 802.4a's three-way
      -- split. NOT Parun.Engine.Defender.playerOfAttacker, which answers
      -- CR 508.5 and would fold all three into one player.
      Filter.attackingPlayer = case Map.lookup oid (Combat.attackers (TurnRegisters.combat (GameState.turn gs))) of
        Just (AttackTarget.OfPlayer pid) -> Just pid
        _ -> Nothing,
      -- CR 508.1b: the attacked planeswalker and its CONTROLLER, which layer 2
      -- can move (CR 613.1b).
      --
      -- Battlefield membership guards the read: CR 506.4 removes a planeswalker
      -- that phases out or leaves, while CR 506.4c keeps the entry naming it,
      -- and controllerOf still answers for a phased-out permanent (CR 702.26d;
      -- data/scenarios/planeswalker-combat's "a planeswalker that phases out
      -- stops being attacked").
      --
      -- The two clauses of rule 506.4 that leave the object on the battlefield
      -- under the same id are the other two conjuncts:
      --
      -- CONTROLLER, compared against the seat recorded as this creature joined
      -- combat (Parun.Types.Combat's attackedUnder), rule 506.4's own
      -- comparand. Defender.defendingPlayers is the fallback where nothing was
      -- recorded -- a combat record built by hand -- and only an approximation:
      -- at TWO seats "its controller changes" and "its controller is no longer
      -- a defending player" name the same planeswalkers (CR 506.2), while
      -- CR 802.2's several defending players tell them apart. MEMBERSHIP rather
      -- than Maybe equality on that path, which two Nothings satisfy.
      --
      -- Only a read inside the resolution that moved control reaches this
      -- conjunct, THE RECORD answering at every moment CR 117.5 samples
      -- (data/scenarios/planeswalker-combat's "stolen mid-resolution" pair).
      --
      -- CARD TYPE, through `peers`, which is bounded at the caller's depth,
      -- where a call to project would re-enter the fold.
      --
      -- THE RECORD (Combat.attackingNothing) comes first: rule 506.4 lists
      -- EVENTS, so a controller who changes and changes back leaves the
      -- planeswalker removed while every conjunct below re-derives it back in.
      --
      -- controllerOf is the lean fold, not a projection, so it is safe inside
      -- the CR 613 layer fold.
      Filter.attackingPlaneswalker = case Map.lookup oid (Combat.attackers (TurnRegisters.combat (GameState.turn gs))) of
        Just target@(AttackTarget.OfPlaneswalker pw)
          | Set.notMember oid (Combat.attackingNothing (TurnRegisters.combat (GameState.turn gs))),
            Set.member pw (GameState.battlefield gs),
            Maybe.maybe
              (Foldable.any (\defending -> controllerOf pw gs == Just defending) (Defender.defendingPlayers gs))
              (\seat -> controllerOf pw gs == Just seat)
              (Map.lookup oid (Combat.attackedUnder (TurnRegisters.combat (GameState.turn gs)))),
            -- CR 506.4's protector clause for one that is a battle too. A
            -- regression fence: the battle field's twin arm is the proven one.
            attackedProtectorHeld oid target gs,
            Foldable.any (Set.member CardType.Planeswalker . Filter.cardTypes) (peers pw),
            -- CR 506.4e's second sentence, asked live. A regression fence: no
            -- test reads this field mid-resolution on that board.
            Map.notMember oid (Combat.attackedControlledBy (TurnRegisters.combat (GameState.turn gs)))
              || Foldable.any (Set.member CardType.Battle . Filter.cardTypes) (peers pw)
              || controllerOf pw gs == Battle.protectorOf pw gs ->
              fmap ((,) pw) (controllerOf pw gs)
        -- CR 506.4e: a battle announcement whose permanent stopped being a
        -- battle but is still a planeswalker its protector controls. A
        -- regression fence: no test puts Soul Snare on that board.
        Just target@(AttackTarget.OfBattle pw)
          | Set.notMember oid (Combat.attackingNothing (TurnRegisters.combat (GameState.turn gs))),
            Set.member pw (GameState.battlefield gs),
            attackedControllerHeld oid target gs,
            attackedProtectorHeld oid target gs,
            Maybe.isJust (Battle.protectorOf pw gs),
            controllerOf pw gs == Battle.protectorOf pw gs,
            Foldable.any (\defending -> controllerOf pw gs == Just defending) (Defender.defendingPlayers gs),
            Foldable.any (Set.member CardType.Planeswalker . Filter.cardTypes) (peers pw) ->
              fmap ((,) pw) (controllerOf pw gs)
        _ -> Nothing,
      -- CR 508.1b: the attacked battle's own view, through `peers`.
      --
      -- Battlefield membership guards the read: CR 506.4 stops a departed
      -- battle being attacked while CR 506.4c keeps the creature attacking. A
      -- regression fence: CR 400.7 already leaves a departed battle no
      -- designation to read (Parun.BattleSpec).
      --
      -- The other conjuncts are rule 506.4's battle clauses, as in the
      -- planeswalker field above: CONTROLLER (attackedControllerHeld),
      -- PROTECTOR (attackedProtectorHeld, CR 310.9d) and CARD TYPE, since
      -- CR 310.9g keeps the designation when a permanent stops being a battle.
      -- The type conjunct is a regression fence, Combat.attackingNothing
      -- answering ahead of it.
      --
      -- CONTROLLER and PROTECTOR answer only mid-resolution
      -- (data/scenarios/battle's "steals mid-resolution" pair). The CR 506.4e
      -- arms of both fields ask CONTROLLER unobserved.
      Filter.attackingBattle = case Map.lookup oid (Combat.attackers (TurnRegisters.combat (GameState.turn gs))) of
        Just target@(AttackTarget.OfBattle battle)
          | Set.notMember oid (Combat.attackingNothing (TurnRegisters.combat (GameState.turn gs))),
            Set.member battle (GameState.battlefield gs),
            attackedControllerHeld oid target gs,
            attackedProtectorHeld oid target gs ->
              Monad.mfilter (Set.member CardType.Battle . Filter.cardTypes) (peers battle)
        -- CR 506.4e: a planeswalker announcement whose permanent is a battle
        -- too, or is now only a battle, is a battle being attacked, whether or
        -- not its protector defends (data/scenarios/planeswalker-combat's
        -- CR 506.4e scenarios).
        Just target@(AttackTarget.OfPlaneswalker battle)
          | Set.notMember oid (Combat.attackingNothing (TurnRegisters.combat (GameState.turn gs))),
            Set.member battle (GameState.battlefield gs),
            attackedControllerHeld oid target gs,
            attackedProtectorHeld oid target gs ->
              Monad.mfilter (Set.member CardType.Battle . Filter.cardTypes) (peers battle)
        _ -> Nothing,
      -- CR 509.1g: Combat.blockers is keyed by ATTACKER, so blocking is
      -- membership in some attacker's set. Count.lastKnownView gives
      -- CR 608.2h's answer over this one too.
      Filter.blocking = Game.isBlocking oid gs,
      -- CR 506.5.
      Filter.blockingAlone = Game.isBlockingAlone oid gs,
      -- CR 509.1h: the key lookup, so a blocked creature stays blocked once
      -- every creature blocking it has left combat. Unblocked only once
      -- blockers are declared (CR 508.4d for one put onto the battlefield
      -- attacking afterwards). An effect saying it becomes unblocked deletes
      -- the key (Combat.removeUnblocking).
      Filter.blockStatus =
        let c = TurnRegisters.combat (GameState.turn gs)
         in if Map.member oid (Combat.blockers c)
              then Just BlockStatus.Blocked
              else
                if Map.member oid (Combat.attackers c) && Combat.blockersDeclared c
                  then Just BlockStatus.Unblocked
                  else Nothing,
      Filter.blockers = Map.findWithDefault Set.empty oid (Combat.blockers (TurnRegisters.combat (GameState.turn gs))),
      Filter.blocked = Maybe.fromMaybe Set.empty (Game.blockingOf oid gs),
      Filter.bandmates = Game.bandmatesOf oid (TurnRegisters.combat (GameState.turn gs)),
      -- CR 509.1g: the same attackers, through `peers` (attachedViews' reason).
      Filter.blockedViews = Maybe.mapMaybe peers (Set.toList (Maybe.fromMaybe Set.empty (Game.blockingOf oid gs))),
      -- CR 608.2i: what this object did this turn and this combat. Each reader
      -- is shared with Count.lastKnownView, which asks it of an id that has
      -- ceased.
      Filter.declaredThisTurn = Count.declaredThisTurn oid gs,
      Filter.blocksThisTurn = Count.blocksThisTurn peers oid gs,
      Filter.attackedInOwnLastTurns = Game.attackedInOwnLastTurns oid gs,
      Filter.couldAttackThisTurn = Count.couldAttackThisTurn oid gs,
      Filter.declaredAttackerThisCombat = Count.declaredAttackerThisCombat oid gs,
      Filter.declaredAttackedBy = Count.declaredAttackedBy oid gs,
      Filter.declaredBlockerThisCombat = Count.declaredBlockerThisCombat oid gs,
      Filter.hadToAttackThisCombat = Count.hadToAttackThisCombat oid gs,
      -- CR 701.15b: the one-shot carrier off the object and the continuous one
      -- off `pc`.
      Filter.goaded = not (Set.null (PC.goadedBy pc)) || maybe False (not . Set.null . Object.goadedBy) (Game.lookupObject oid gs),
      Filter.leftLibraryThisTurn = Count.leftLibraryThisTurn oid gs,
      Filter.dealtDamageThisTurn = Count.dealtDamageThisTurn oid gs,
      Filter.dealtDamageBeforeThisTurn = Count.dealtDamageBeforeThisTurn oid gs,
      -- CR 119.3: only a player loses life.
      Filter.lostLifeThisTurn = False,
      Filter.activatedThisTurn = Count.activatedThisTurn oid gs,
      Filter.actedThisTurn = Count.actedThisTurn oid gs,
      Filter.arrivalThisTurn = Game.arrivalThisTurn oid gs,
      Filter.arrivalSinceOwnLastTurn = Game.arrivalSinceOwnLastTurn oid gs,
      Filter.arrivalThisCombat = Game.arrivalThisCombat oid gs,
      Filter.enteredUnderThisTurn = Game.enteredUnderThisTurn oid controller gs,
      Filter.discardedThisTurn = Game.discardedThisTurn Nothing oid gs,
      Filter.beforeMoveView = Count.departedAs gs oid >>= Count.orLastZoned peers gs,
      Filter.actedOnThisTurn = Count.actedOnThisTurn oid gs,
      Filter.convokedThisTurn = Count.convokedThisTurn oid gs,
      Filter.tappedToPayThisTurn = Count.tappedToPayThisTurn oid gs,
      Filter.countersMovedThisTurn = Count.countersMovedThisTurn oid gs,
      Filter.dealtDamageTo = Count.dealtDamageTo oid gs,
      Filter.dealtDamageEarlier = Count.dealtDamageEarlier oid gs,
      -- CR 302.6, against the PROJECTED controller (settledUnder).
      Filter.controlledSinceTurnBegan = settledUnder oid controller gs,
      -- CR 701.3a: the HOST's characteristics are projected, so it arrives as a
      -- view of its own read through `peers` (CR 613.1). CR 303.4 / 110.1:
      -- narrowed to a host on the battlefield, which is what makes `AttachedTo
      -- (And [])` mean "attached to a permanent". The view under the Just must
      -- stay lazy: `peers` will project again.
      Filter.attachedToView =
        Game.lookupObject oid gs
          >>= Object.attachedTo
          >>= Recipient.objectOf
          >>= \host -> if Set.member host (GameState.battlefield gs) then peers host else Nothing,
      -- CR 303.4b / 301.5a: the permanents attached TO this candidate, each
      -- through `peers` at this caller's depth, which keeps a HasAttached
      -- reached from inside the layer fold out of a loop. The list must stay
      -- lazy in its spine: nothing forces the sweep unless a Filter names the
      -- atom.
      Filter.attachedViews = Maybe.mapMaybe peers (Set.toList (Game.attachments oid gs)),
      -- CR 701.3a / 301.5a / 303.4b: the same attachment as the host's id or
      -- the enchanted player. Not narrowed to the battlefield the way
      -- `attachedToView` is.
      Filter.attachedTo = Game.lookupObject oid gs >>= Object.attachedTo,
      -- CR 701.3a: filled only by Parun.Engine.Attach's hostsAmong and
      -- groupHostsFor, which are told what is being moved.
      Filter.canHostSubject = False,
      -- CR 701.3a's other side: filled only by
      -- Parun.Engine.Resolve.Arms.Damage.search, which knows the host the
      -- instruction fixed. Overlaid onto this builder's result, so a search
      -- pays for it only when its filter names the atom.
      Filter.canAttachToSubject = False,
      Filter.canEnterBattlefield = False,
      -- CR 111.6 / 731.2d: read live off Object.source, since a merge can
      -- change the answer. False for an id naming nothing, which CR 608.2b
      -- wants of a gone TARGET; Count.lastKnownView gives CR 608.2h's answer
      -- over it.
      Filter.token = Game.isToken oid gs,
      -- CR 108.2; Count.lastKnownView answers over it too.
      Filter.isCard = Game.isCardObject oid gs,
      -- CR 903.3.
      Filter.commander = Commander.isCommander oid gs,
      Filter.unCard = Game.isUnCard oid gs,
      -- CR 103.2a.
      Filter.startingDeckOf = Game.lookupObject oid gs >>= \obj -> Ante.startingDeckOf obj gs,
      -- CR 113.3b.
      Filter.activatedAbility = Game.activatedAbilityFacts oid gs,
      Filter.activationCost = Game.activationCost oid gs,
      -- CR 113.1c: CR 113.3c's triggered kind as well.
      Filter.ability = Game.isAbility oid gs,
      -- CR 114.5.
      Filter.emblem = Game.isEmblem oid gs,
      -- CR 113.7: the source's view, through `peers` while it exists and
      -- through CR 113.7a's last known information once it has left.
      --
      -- A departed source answers IsInZone from the zone it last existed in:
      -- CR 109.2's "an artifact" is a permanent (Kurkesh, Onakke Ancient), and
      -- not a card exiled from a graveyard.
      Filter.abilitySource = Game.abilitySourceOf oid gs >>= Count.orLastZoned peers gs,
      Filter.tapped = Game.isTapped oid gs,
      -- CR 110.5's other status, and CR 708.4's face-down SPELL, in every zone:
      -- Parun.Engine.Cast.asProposed stamps the facing on the card before the
      -- move, so the cast gate prices the cast the stack incarnation is paid
      -- for (the Goblin Maskmaker and Tin Street Gossip scenarios).
      Filter.faceDown = maybe False (Facing.isFaceDown . Object.facing) (Game.lookupObject oid gs),
      -- CR 708.12: the card representing this object, its shown side read off
      -- Game.faceUpFaceOf so that CR 708.2a's substitution in Game.faceOf does
      -- not reach it. Neither side where no card is behind the object -- a token
      -- (CR 108.2b), an ability on the stack.
      --
      -- CardSide.Original is a token's too (CR 111.3): the values a token copy
      -- was created with, or the face the token was made from.
      Filter.representedCard =
        let sided face = (viewOfCard face) {Filter.doubleFaced = Game.isDoubleFacedCard oid gs, Filter.printing = Game.lookupObject oid gs >>= \obj -> Game.shownPrinting False (Just (Face.name face)) (Object.source obj) gs}
            front = fmap (Game.resolveFaceFor Nothing) (Game.cardOf oid gs)
            sides faces = fmap sided (Map.mapMaybe id (Map.fromList faces))
         in if Game.isCardObject oid gs
              then sides [(CardSide.Shown, Game.faceUpFaceOf oid gs), (CardSide.Back, Game.cardOf oid gs >>= Card.backFace), (CardSide.Original, front)]
              else
                if Game.isToken oid gs
                  then case Binding.createdAs (Game.isFrontFaceUp oid gs) . Object.bindings =<< Game.lookupObject oid gs of
                    Just created -> Map.singleton CardSide.Original ((viewOfCharacteristics peers oid created controller Map.empty gs) {Filter.representedCard = Map.empty})
                    Nothing -> sides [(CardSide.Original, front)]
                  else Map.empty,
      -- CR 406.3's rider. NO zone conjunct: only the move into exile sets
      -- Object.exiledFaceDown, and CR 400.7 mints a fresh incarnation on the
      -- way out.
      Filter.exiledFaceDown = maybe False Object.exiledFaceDown (Game.lookupObject oid gs),
      -- CR 702.185b / 702.143c.
      Filter.exileMarks = foldMap exileMarksOf (Game.lookupObject oid gs),
      -- `transformed` below is CR 701.27h's three conjuncts. Game.isFrontFaceUp
      -- reads Object.face, never the Object.turnedOverAt beside it: a permanent
      -- front face up is untransformed however it got there. Game.componentsOf
      -- excludes a melded and a merged permanent, and Game.sourceIsBacked lets in
      -- one whose back face a card became.
      --
      -- That conjunct is LOAD-BEARING: EntryRewrite.EntersTransformed writes
      -- Object.face on a melded permanent too, so a combined face printing
      -- daybound enters back face up at night (CR 702.145b; Parun.MeldSpec's
      -- "entered with its back face up is still not one").
      --
      -- The battlefield conjunct is a regression fence: a double-faced spell
      -- with its back face up (CR 712.8a) is excluded.
      --
      -- CR 712.1, for `doubleFaced`; Count.lastKnownView answers over it.
      Filter.doubleFaced = Game.isDoubleFacedCard oid gs,
      Filter.combined = Foldable.any (Game.sourceIsCombined . Object.source) (Game.lookupObject oid gs),
      -- CR 109.3, as `doubleFaced` is; Count.lastKnownView answers over it.
      Filter.printing = Game.shownPrintingOf oid gs,
      Filter.createdTokens = foldMap (createdTokensOf . Printing.card) (Game.shownPrintingOf oid gs),
      Filter.printedChanges = Game.printedChanges oid gs,
      Filter.textBoxPrint = textBoxPrintOf oid pc gs,
      Filter.transformed =
        Game.isTransformedPermanent oid gs,
      Filter.counters = Count.countersGiven pc counters,
      -- CR 123.1; a departed object's are Count.lastKnownView's (CR 608.2h).
      Filter.stickers = Game.stickersOn oid gs,
      -- CR 701.54b: a designation dies with the permanent (CR 400.7).
      Filter.ringBearerFor = Game.lookupObject oid gs >>= Object.ringBearerFor,
      Filter.paired = Game.lookupObject oid gs >>= Object.paired,
      Filter.haunted = Game.isHaunted oid gs,
      Filter.designations = maybe Set.empty Object.designations (Game.lookupObject oid gs),
      Filter.sides = foldMap Object.sides (Game.lookupObject oid gs),
      -- CR 701.37c.
      Filter.designationValues = foldMap Object.designationValues (Game.lookupObject oid gs),
      -- CR 607.5: the results stored for the abilities layer 1a leaves it, so a
      -- copy's reading ability sees none its printed pair stored.
      Filter.storedResults = foldMap (Game.storedResultsUnder (Game.acquisitionOf oid gs)) (Game.lookupObject oid gs),
      Filter.dieResult = Game.lookupObject oid gs >>= fmap ShownDie.result . Object.die,
      -- CR 717.2b: Nothing reads as level 1. LastKnown files no level, so a
      -- CR 608.2h asker would get 1 and not the level it left with; no printed
      -- card reads a departed permanent's level.
      Filter.classLevel = Game.lookupObject oid gs >>= Object.classLevel,
      -- CR 709.5c.
      Filter.markedDamage = maybe 0 Object.damage (Game.lookupObject oid gs),
      Filter.unlockedHalves = foldMap Object.unlockedHalves (Game.lookupObject oid gs),
      Filter.lockedHalves = lockedHalvesOf oid gs,
      -- CR 601.2b: Count.lastKnownView overrides this with LastKnown.paidCosts,
      -- so a kicked spell that has left the stack still answers "kicked"
      -- (CR 608.2h).
      Filter.paidCosts = foldMap Object.paidCosts (Game.lookupObject oid gs),
      -- CR 702.104b: no last-known override, for the reason the field's own
      -- comment in Parun.Engine.Filter gives.
      Filter.tributePaid = Foldable.any Object.tributePaid (Game.lookupObject oid gs),
      -- CR 400.7d: Count.lastKnownView overrides this with LastKnown.castUsing.
      Filter.castUsing = Object.castUsing =<< Game.lookupObject oid gs,
      -- CR 400.7: Count.lastKnownView overrides this with
      -- LastKnown.enteredUsing.
      Filter.enteredUsing = Object.enteredUsing =<< Game.lookupObject oid gs,
      -- CR 719.3c / 719.3d: a copy's answer rides its copiable values (CR
      -- 719.2a); the object's own flag answers for an original whose copiable
      -- values are something else's, face down (CR 708.2) or a copy (CR 707.2).
      Filter.prototyped = PC.prototyped pc || Foldable.any Object.prototyped (Game.lookupObject oid gs),
      -- CR 723.3c / 723.3d.
      Filter.preparedSpell = Foldable.any Object.castPrepared (Game.lookupObject oid gs),
      -- CR 700.2 / 700.2d.
      Filter.modesChosen = modesChosenOf oid pc controller gs,
      -- CR 701.6a, of the modes announced so far (CR 601.2b).
      Filter.countersSpell = Modal.countersSpell (foldMap (Binding.modesOf . Object.bindings) (Game.lookupObject oid gs)) (PC.spell pc),
      Filter.castOrdinal = Game.castOrdinalOf oid gs,
      -- CR 716.2b / 721.2b / 723.2b: copiable values.
      Filter.insetFrames = Count.insetFramesOf pc,
      -- CR 400.7d / 107.4h: keyed by tag, with CR 106.1a's colours beside it.
      -- The object may be a CR 602.2a ability on the stack as well as a spell
      -- or the permanent one became; every one of them carries the field.
      Filter.manaSpentTagColors = foldMap (Filter.spentTagColors . Object.manaSpent) (Game.lookupObject oid gs),
      -- CR 601.2h.
      Filter.manaSpent = maybe (Mana.MkMana []) Object.manaSpent (Game.lookupObject oid gs),
      -- CR 107.3 / 601.2h.
      Filter.manaSpentOnX = Maybe.fromMaybe (Mana.MkMana []) (Game.lookupObject oid gs >>= Object.manaSpentOnX),
      -- CR 602.1 / 605.1a off the PROJECTION, since layer 6 writes abilities:
      -- every ability the object HAS, not those it can activate here. LAZY (the
      -- field's own comment in Parun.Engine.Filter).
      --
      -- CR 305.6's intrinsic ability is counted apart because Count.abilitiesOf
      -- does not mint it. Off the PROJECTION, so a land that lost its basic
      -- land type (CR 305.7) or all its abilities (CR 613.1f) has lost this one
      -- too.
      Filter.activatedAbilityCosts = ManaAbility.abilityCosts (Foldable.length (Subtype.intrinsicManaOf pc)) (abilitiesFromCharacteristics peers pc oid gs),
      -- CR 113.1a off the PROJECTION: a layer-6 grant or wipe moves it
      -- (CR 613.1f), and a face-down permanent's holds no ability (CR 708.2a).
      Filter.hasAbility = Count.characteristicsHaveAbility (ManaAbility.abilityCosts (Foldable.length (Subtype.intrinsicManaOf pc)) (abilitiesFromCharacteristics peers pc oid gs)) pc,
      -- CR 702.184c / 702.179d.
      Filter.controllerGrants = PC.controllerGrants pc,
      -- CR 613.11.
      Filter.tapCounts = PC.tapCounts pc,
      -- CR 700.5a off the copiable list, rewritten by layer 3 and emptied by no
      -- layer-6 removal (the field's own comment).
      Filter.devotionBonus = Devotion.bonusOf (PC.playerAbilities pc),
      Filter.loyaltyIsToughness = PC.loyaltyMeasure pc == Just LoyaltyMeasure.Toughness,
      -- CR 306.5a: loyalty is copiable (CR 707.2).
      Filter.printedLoyalty = Filter.loyaltyOffBattlefield (Game.zoneOf oid gs) (PC.loyalty pc)
    }

-- CR 506.4's controller clause, asked live: does the permanent this attacker's
-- announcement names still have the controller recorded as the attacker joined
-- combat (Parun.Types.Combat's attackedUnder for a planeswalker,
-- attackedControlledBy for a battle)? Parun.Engine.Combat.noteAttackingNothing
-- records the same at CR 117.5's moments; this answers at every other one. True
-- where nothing was recorded.
attackedControllerHeld :: ObjectId.ObjectId -> AttackTarget.AttackTarget -> GameState.GameState -> Bool
attackedControllerHeld attacker target gs =
  let c = TurnRegisters.combat (GameState.turn gs)
      held record attacked = maybe True (\seat -> controllerOf attacked gs == Just seat) (Map.lookup attacker (record c))
   in case target of
        AttackTarget.OfPlayer _ -> True
        AttackTarget.OfPlaneswalker pw -> held Combat.attackedUnder pw
        AttackTarget.OfBattle battle -> held Combat.attackedControlledBy battle

-- CR 506.4's protector clause, asked live: is the battle this attacker's
-- announcement names still protected by the player recorded for the attack
-- (Parun.Types.Combat's attackedUnder for a battle announcement,
-- attackedProtectedBy for a planeswalker one;
-- data/scenarios/planeswalker-combat's "a Siege whose protector changes" pair)?
-- Where nothing was recorded, a battle announcement -- a combat record built by
-- hand -- falls back on membership in Defender.defendingPlayers, only an
-- approximation under CR 802.2, and a planeswalker one, whose permanent need be
-- no battle, answers True.
attackedProtectorHeld :: ObjectId.ObjectId -> AttackTarget.AttackTarget -> GameState.GameState -> Bool
attackedProtectorHeld attacker target gs =
  let c = TurnRegisters.combat (GameState.turn gs)
      held attacked seat = Battle.protectorOf attacked gs == Just seat
   in case target of
        AttackTarget.OfPlayer _ -> True
        AttackTarget.OfPlaneswalker pw -> maybe True (held pw) (Map.lookup attacker (Combat.attackedProtectedBy c))
        AttackTarget.OfBattle battle ->
          maybe
            (Foldable.any (held battle) (Defender.defendingPlayers gs))
            (held battle)
            (Map.lookup attacker (Combat.attackedUnder c))

-- CR 122.1: none for an id naming nothing.
countersOf :: ObjectId.ObjectId -> GameState.GameState -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural
countersOf oid gs = maybe Map.empty Object.counters (Game.lookupObject oid gs)

-- CR 700.2 / 700.2d: for a spell on the stack printing two or more modes, how
-- many times its controller chose a mode for it, repeats counted; Nothing
-- otherwise. CR 700.2e: 0 when another player chose them (Binding.modeChooser).
modesChosenOf :: ObjectId.ObjectId -> PC.ProjectedCharacteristics -> Maybe PlayerId.PlayerId -> GameState.GameState -> Maybe Natural.Type.Natural
modesChosenOf oid pc controller gs = case Game.lookupObject oid gs of
  Just o
    | Game.zoneOf oid gs == Just Zone.Stack,
      not (Game.isAbility oid gs),
      Modal.isModal (PC.spell pc) ->
        Just
          ( if Foldable.any ((/= controller) . Just) (Map.lookup Binding.modeChooser (Binding.playerSlots (Object.bindings o)))
              then 0
              else Natural.length (Binding.modesOf (Object.bindings o))
          )
  _ -> Nothing

-- CR 707.2 / 613.1a: an object's layer-1 (copy) result -- its stamped copy
-- snapshot when it has one, the printed base otherwise. CR 731.2a's merge
-- arrives on the SAME arm as a copy: the two share layer 1a (CR 613.2a), and
-- whichever stamped LAST is what CR 613.7 leaves.
copiableCharacteristics :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
copiableCharacteristics oid gs =
  let rebuilt owed face =
        let excepted = withCopyExceptions Nothing Nothing (foldMap PC.exceptions owed) (baseCharacteristics face oid gs)
         in Foldable.foldl' (flip withMergedAbilities) excepted (foldMap PC.mergedDonors owed)
   in case copiableReadingOf oid gs of
        -- CR 406.3a / 121.8: a card with no characteristics has none to copy
        -- off a stamp either
        -- (cr-406-3a-a-foretold-duplicate-of-a-clone-is-no-creature-in-exile).
        Snapshot snapshot
          | hidesCharacteristics oid gs -> noCharacteristics
          | otherwise -> snapshot
        -- CR 709.5's last sentence puts a copy of a Room here: the rule copies
        -- the shared type line's two static abilities and which half each
        -- characteristic is in, not the subtraction they produced on the copied
        -- permanent. So the copiable values are rebuilt from the copied card's
        -- halves against THIS object's doors (CR 709.5c).
        --
        -- The stamp's CR 707.9 exceptions and the abilities a merge grafted
        -- onto it (CR 702.140e) are copiable values too, so both are re-applied
        -- over that rebuild (data/scenarios/room's "a copy of a Room keeps the
        -- changeling",
        -- data/scenarios/mutate/cr-702-140e-mutating-under-an-animated-room-keeps-the-abilities-from-under-it-cr.json).
        --
        -- None is owed for an object with no stamp or face down, since
        -- CR 708.2's listed characteristics replace the exceptions too.
        Rebuilt owed face -> rebuilt (Just owed) face
        Printed face -> rebuilt Nothing face

-- CR 707.9a / 707.9b: fold a copy effect's exceptions into copiable values and
-- record them there SETTLED (settleCopyException below), after any the values
-- already carried, so a rebuild of these values -- or of a copy of them
-- (CR 707.2) -- re-applies them in the order they first applied. `this` and
-- `own` are applyCopyException's; a re-application passes Nothing for both,
-- which the settled list no longer asks about.
withCopyExceptions :: Maybe Source.Source -> Maybe PC.ProjectedCharacteristics -> [CopyException.CopyException Integer (GrantedAbility.GrantedAbility Card.Type.Card)] -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
withCopyExceptions this own exceptions pc
  -- Nearly every projection.
  | Foldable.null exceptions = pc
  | otherwise =
      (Foldable.foldl' (applyCopyException this own) pc exceptions)
        { PC.exceptions = PC.exceptions pc <> Foldable.concatMap (settleCopyException this own) exceptions
        }

-- CR 707.9b: the exceptions of ONE copy effect that can apply to these copied
-- values, each judged against the card types the copy has once every exception
-- of the effect has applied, whatever their order. Run once, as the copy effect
-- applies: the list withCopyExceptions records is already pruned
-- (mirrorhall-mimic-copying-an-animated-room-is-no-spirit).
--
-- An added or set subtype correlating with none of those types is dropped
-- (CR 205.3d; Glasspool Mimic's ruling, 2020-09-25;
-- mirrorhall-mimic-copying-an-animated-treetop-village-is-no-spirit).
--
-- A stated power and toughness is dropped when the copy is no creature and what
-- it copied no Vehicle (Mindlink Mech's ruling, 2022-02-18; Quicksilver
-- Gargantuan's, 2011-01-01;
-- mindlink-mech-crewed-by-an-animated-mutavault-is-a-0-0-and-dies); a Vehicle
-- type the effect itself adds does not count. CR 208.5's 0 then stands if the
-- copy becomes a creature. An ability granted instead of numbers (CR 707.9a)
-- stays.
applicableCopyExceptions :: PC.ProjectedCharacteristics -> [CopyException.CopyException Integer (GrantedAbility.GrantedAbility Card.Type.Card)] -> [CopyException.CopyException Integer (GrantedAbility.GrantedAbility Card.Type.Card)]
applicableCopyExceptions copied exceptions =
  let types = Foldable.foldl' typesAfter (PC.cardTypes copied) exceptions
      typesAfter current exception = case exception of
        CopyException.CardTypes mode stated -> exceptedCardTypes mode stated current
        _ -> current
      numbers exception = if Set.member CardType.Creature types || Set.member (Subtype.Type.Listed ListedSubtype.Vehicle) (PC.subtypes copied) then Just exception else Nothing
      applicable exception = case exception of
        CopyException.AddSubtypes subtypes -> Just (CopyException.AddSubtypes (Set.filter (correspondsTo types) subtypes))
        CopyException.SetSubtypes subtypes -> Just (CopyException.SetSubtypes (Set.filter (correspondsTo types) subtypes))
        CopyException.SetPowerToughness stated -> case stated of
          CopyPowerToughness.Numbers _ -> numbers exception
          CopyPowerToughness.Own -> numbers exception
          CopyPowerToughness.Defined _ -> Just exception
        CopyException.GainKeywords _ -> Just exception
        CopyException.LoseKeywords _ -> Just exception
        CopyException.GainKeywordAtManaCost _ -> Just exception
        CopyException.GainThisAbility -> Just exception
        CopyException.LoseThisAbility -> Just exception
        CopyException.CardTypes {} -> Just exception
        CopyException.AddSupertypes _ -> Just exception
        CopyException.RemoveSupertypes _ -> Just exception
        CopyException.SetName _ -> Just exception
        CopyException.SetInitial _ -> Just exception
        CopyException.SetLoyalty _ -> Just exception
        CopyException.SetColors {} -> Just exception
        CopyException.ChooseColors _ -> Just exception
        CopyException.NoManaCost -> Just exception
        CopyException.GainAbility _ -> Just exception
        CopyException.DontCopy _ -> Just exception
   in Maybe.mapMaybe applicable exceptions

-- CR 707.9b / 205.1a / 205.1b: the card types a CardTypes exception leaves.
exceptedCardTypes :: ChangeMode.ChangeMode -> Set.Set CardType.CardType -> Set.Set CardType.CardType -> Set.Set CardType.CardType
exceptedCardTypes mode stated current = case mode of
  ChangeMode.InAddition -> Set.union current stated
  ChangeMode.Replace -> Set.union stated (Set.filter retainedThroughCardTypeSet current)

-- CR 707.9: an exception with the copy effect's context answered, so it means
-- the same thing re-applied later with none. GainThisAbility becomes the
-- ability it pointed at (CR 707.9a), DontCopy the value it retained
-- (CR 707.9c), supertypes as a clear and a re-add, and an Own power and
-- toughness the numbers it read (CR 707.9b); each drops where
-- applyCopyException's own arm does nothing.
--
-- Those three arms are a regression fence: only a rebuild of a Room's copied
-- halves (copiableCharacteristics) re-applies a settled list, which these
-- exceptions reach by copying an animated Room, and no test builds that board.
settleCopyException :: Maybe Source.Source -> Maybe PC.ProjectedCharacteristics -> CopyException.CopyException Integer (GrantedAbility.GrantedAbility Card.Type.Card) -> [CopyException.CopyException Integer (GrantedAbility.GrantedAbility Card.Type.Card)]
settleCopyException this own exception = case exception of
  CopyException.GainThisAbility -> foldMap (pure . CopyException.GainAbility) (this >>= thisAbility)
  -- A Room's copied halves never have it to lose, the effect being another
  -- card's.
  CopyException.LoseThisAbility -> []
  CopyException.DontCopy retained -> case own of
    Just mine -> case retained of
      RetainedCharacteristic.Colors -> [CopyException.SetColors ChangeMode.Replace (PC.colors mine)]
      RetainedCharacteristic.Supertypes -> [CopyException.RemoveSupertypes (Set.fromList Supertype.every), CopyException.AddSupertypes (PC.supertypes mine)]
      -- Implementation-defined: SetName holds one name, so a retained set of
      -- any other size (CR 709.4a's pair, a face-down permanent's none)
      -- settles to nothing.
      RetainedCharacteristic.Name -> case Set.toList (PC.names mine) of
        [name] -> [CopyException.SetName name]
        _ -> []
    Nothing -> []
  CopyException.SetPowerToughness CopyPowerToughness.Own -> case own >>= \mine -> SetPowerToughness.MkSetPowerToughness <$> PC.power mine <*> PC.toughness mine of
    Just numbers -> [CopyException.SetPowerToughness (CopyPowerToughness.Numbers numbers)]
    Nothing -> []
  CopyException.SetPowerToughness _ -> [exception]
  CopyException.GainKeywords _ -> [exception]
  CopyException.LoseKeywords _ -> [exception]
  CopyException.GainKeywordAtManaCost _ -> [exception]
  CopyException.CardTypes {} -> [exception]
  CopyException.AddSubtypes _ -> [exception]
  CopyException.AddSupertypes _ -> [exception]
  CopyException.SetSubtypes _ -> [exception]
  CopyException.RemoveSupertypes _ -> [exception]
  CopyException.SetName _ -> [exception]
  CopyException.SetInitial _ -> [exception]
  CopyException.SetLoyalty _ -> [exception]
  CopyException.SetColors {} -> [exception]
  -- Settled into SetColors as it was chosen (Event.Copy.becomeCopyAs).
  CopyException.ChooseColors _ -> []
  CopyException.NoManaCost -> [exception]
  CopyException.GainAbility _ -> [exception]

-- CR 707.9a: the ability "this ability" names; Nothing for a source that is no
-- ability.
thisAbility :: Source.Source -> Maybe (GrantedAbility.GrantedAbility Card.Type.Card)
thisAbility this = case this of
  Source.OfTrigger triggered -> Just (GrantedAbility.Triggered (TriggeredAbilitySource.ability triggered))
  Source.OfAbility activated -> Just (GrantedAbility.Activated (keptActivated activated))
  _ -> Nothing

-- CR 607.1a / 707.9a: the activated ability GainThisAbility lets its holder
-- keep, named as kept by it (Binding.keptAbility), so it stays linked to what
-- the holder's own abilities exiled and an instance the copy brought does not.
-- No triggered carrier is renamed: none in data/cards/ reads a link.
keptActivated :: ActivatedAbilitySource.ActivatedAbilitySource -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
keptActivated activated =
  let holder = ActivatedAbilitySource.source activated
      ability = ActivatedAbilitySource.ability activated
      name = ActivatedAbility.name ability
   in if maybe False (Binding.isKeptOn holder) name then ability else ability {ActivatedAbility.name = Just (Binding.keptAbility holder name)}

-- The object with what `left` leaves of each of its keywords, lent ones
-- included, every instance of one going together, and its printed words with
-- it. The last is a regression fence: no test takes a reworded evoke away by
-- name.
keepingKeywords :: (Keyword.Type.Keyword -> Maybe Keyword.Type.Keyword) -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
keepingKeywords left pc =
  let rekeyed :: (a -> a -> a) -> Map.Map Keyword.Type.Keyword a -> Map.Map Keyword.Type.Keyword a
      rekeyed combine = Map.fromListWith combine . Maybe.mapMaybe (\(keyword, held) -> fmap (\kept -> (kept, held)) (left keyword)) . Map.toList
   in pc
        { PC.keywords = rekeyed (+) (PC.keywords pc),
          PC.rewordedKeywords = rekeyed (Map.unionWith (+)) (PC.rewordedKeywords pc),
          PC.lentKeywords = Maybe.mapMaybe (\lent -> fmap (\kept -> lent {LentKeyword.keyword = kept}) (left (LentKeyword.keyword lent))) (PC.lentKeywords pc)
        }

-- CR 702.165c: copiable values less every ability their CR 707.9a exceptions
-- added, one instance per exception, so an ability both copied and excepted
-- keeps its copied instance. `PC.exceptions` survives a copy of the copy
-- (CR 707.9b), so that copy's go too (data/scenarios/keyword-trigger's
-- CR 702.165c scenarios).
withoutExceptedAbilities :: PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
withoutExceptedAbilities pc = Foldable.foldl' withoutExceptedAbility pc (PC.exceptions pc)

-- No wildcard, applyCopyException's reason. Each arm removes the LAST equal
-- instance, the one applyCopyException appended.
withoutExceptedAbility :: PC.ProjectedCharacteristics -> CopyException.CopyException Integer (GrantedAbility.GrantedAbility Card.Type.Card) -> PC.ProjectedCharacteristics
withoutExceptedAbility pc exception = case exception of
  CopyException.GainKeywords keywords -> pc {PC.keywords = Foldable.foldl' (flip lessOneKeyword) (PC.keywords pc) keywords}
  CopyException.GainKeywordAtManaCost keyword -> pc {PC.keywords = lessOneKeyword (Keyword.withCost keyword (Just pc)) (PC.keywords pc)}
  CopyException.GainAbility granted -> case granted of
    GrantedAbility.Activated activated -> pc {PC.activatedAbilities = deleteLast activated (PC.activatedAbilities pc)}
    GrantedAbility.Triggered triggered -> pc {PC.triggeredAbilities = deleteLast triggered (PC.triggeredAbilities pc)}
    GrantedAbility.Static static -> pc {PC.staticAbilities = deleteLast static (PC.staticAbilities pc)}
    GrantedAbility.Rules rules -> pc {PC.ruleAbilities = withoutRuleAbilities rules (PC.ruleAbilities pc)}
    GrantedAbility.Replacement replacement -> pc {PC.replacementEffects = deleteLast replacement (PC.replacementEffects pc)}
    GrantedAbility.Player player -> pc {PC.playerAbilities = deleteLast player (PC.playerAbilities pc)}
    GrantedAbility.SelfCostReduction reduction -> pc {PC.castingCosts = (PC.castingCosts pc) {CastingCosts.costReductions = deleteLast reduction (CastingCosts.costReductions (PC.castingCosts pc))}}
    GrantedAbility.SelfAlternativeCost alternative -> pc {PC.castingCosts = (PC.castingCosts pc) {CastingCosts.alternativeCosts = deleteLast alternative (CastingCosts.alternativeCosts (PC.castingCosts pc))}}
    GrantedAbility.SelfSpendManaAsThough clause -> pc {PC.grantedSpendManaAsThough = deleteLast clause (PC.grantedSpendManaAsThough pc)}
  -- Settled into GainAbility before it is recorded (settleCopyException).
  CopyException.GainThisAbility -> pc
  CopyException.LoseThisAbility -> pc
  CopyException.LoseKeywords _ -> pc
  CopyException.SetPowerToughness _ -> pc
  CopyException.CardTypes {} -> pc
  CopyException.AddSubtypes _ -> pc
  CopyException.AddSupertypes _ -> pc
  CopyException.SetSubtypes _ -> pc
  CopyException.RemoveSupertypes _ -> pc
  CopyException.SetName _ -> pc
  CopyException.SetInitial _ -> pc
  CopyException.SetLoyalty _ -> pc
  CopyException.SetColors {} -> pc
  CopyException.ChooseColors _ -> pc
  CopyException.NoManaCost -> pc
  CopyException.DontCopy _ -> pc

-- The keywords without one instance of this one (CR 113.2c).
lessOneKeyword :: Keyword.Type.Keyword -> Map.Map Keyword.Type.Keyword Natural.Type.Natural -> Map.Map Keyword.Type.Keyword Natural.Type.Natural
lessOneKeyword = Map.update (\n -> if n <= 1 then Nothing else Just (n - 1))

-- withoutExceptedAbility's subtraction over each list.
withoutRuleAbilities :: RuleAbilities.RuleAbilities -> RuleAbilities.RuleAbilities -> RuleAbilities.RuleAbilities
withoutRuleAbilities gone have =
  let less :: (Eq a) => (RuleAbilities.RuleAbilities -> [a]) -> [a]
      less field = Foldable.foldl' (flip deleteLast) (field have) (field gone)
   in RuleAbilities.MkRuleAbilities
        { RuleAbilities.activationProhibitions = less RuleAbilities.activationProhibitions,
          RuleAbilities.attachRestrictions = less RuleAbilities.attachRestrictions,
          RuleAbilities.attackCosts = less RuleAbilities.attackCosts,
          RuleAbilities.rulePermissions = less RuleAbilities.rulePermissions,
          RuleAbilities.attackRequirements = less RuleAbilities.attackRequirements,
          RuleAbilities.blockCosts = less RuleAbilities.blockCosts,
          RuleAbilities.blockPermissions = less RuleAbilities.blockPermissions,
          RuleAbilities.blockRequirements = less RuleAbilities.blockRequirements,
          RuleAbilities.combatRestrictions = less RuleAbilities.combatRestrictions,
          RuleAbilities.counterRestrictions = less RuleAbilities.counterRestrictions,
          RuleAbilities.keywordCostRestrictions = less RuleAbilities.keywordCostRestrictions,
          RuleAbilities.entryRestrictions = less RuleAbilities.entryRestrictions,
          RuleAbilities.objectRestrictions = less RuleAbilities.objectRestrictions,
          RuleAbilities.targetRestrictions = less RuleAbilities.targetRestrictions,
          RuleAbilities.untapRestrictions = less RuleAbilities.untapRestrictions,
          RuleAbilities.counterLimits = less RuleAbilities.counterLimits
        }

-- The list without its last element equal to `x`, unchanged when none is.
deleteLast :: (Eq a) => a -> [a] -> [a]
deleteLast x = reverse . List.delete x . reverse

-- No wildcard: a new exception shape must break the build here rather than
-- silently copy without it.
applyCopyException :: Maybe Source.Source -> Maybe PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> CopyException.CopyException Integer (GrantedAbility.GrantedAbility Card.Type.Card) -> PC.ProjectedCharacteristics
applyCopyException this own snapshot exception = case exception of
  -- CR 707.9b sets the pair, and CR 707.9d does not copy the
  -- characteristic-defining ability that defines it: left in the snapshot, it
  -- would let layer 7a overwrite the pair (Projection.applyCharacteristicPT).
  CopyException.SetPowerToughness (CopyPowerToughness.Numbers (SetPowerToughness.MkSetPowerToughness p t)) ->
    snapshot
      { PC.power = Just p,
        PC.toughness = Just t,
        PC.basePower = Just p,
        PC.baseToughness = Just t,
        PC.printedPower = Just p,
        PC.printedToughness = Just t,
        PC.boxNumerals = Numeral.inInteger p <> Numeral.inInteger t,
        PC.characteristicPT = Nothing
      }
  -- CR 707.9a / 604.3a(2): the quoted ability joins the copiable values as a
  -- characteristic-defining one, so layer 7a measures it (CR 613.4a) rather
  -- than layer 7b. It REPLACES the copied one:
  -- docs/decisions/whether-a-copy-exception-granting-a-power-and-toughness-ability-strips-the-copied-one.md.
  -- The copied boxes stay, since CR 707.9a states no number
  -- (colossal-clone-master-*).
  CopyException.SetPowerToughness (CopyPowerToughness.Defined defined) ->
    snapshot {PC.characteristicPT = Just defined}
  -- CR 707.9b with the subject's own copiable numbers, which on the CR 707.5
  -- entry road are its printed ones, or its inset frame's when cast prototyped
  -- (CR 719.3b; Hulking Metamorph's ruling; hulking-metamorph-cast-*).
  -- CR 707.9d's strip is the Numbers arm's. A copy of the copy keeps the
  -- numbers (CR 707.9b;
  -- a-clone-of-a-prototyped-hulking-metamorph-copy-is-a-3-3-artifact-too).
  --
  -- Unprinted: Nothing for `own` is a copy with no earlier object (CR 707.1's
  -- token, a copy of a stack object), whose "this creature" no printed card
  -- writes; it copies the numbers unchanged. Parun.EffectLintSpec's
  -- ownPowerToughnessOffends keeps it out of card data.
  CopyException.SetPowerToughness CopyPowerToughness.Own -> case own of
    Nothing -> snapshot
    Just mine ->
      snapshot
        { PC.power = PC.power mine,
          PC.toughness = PC.toughness mine,
          PC.basePower = PC.power mine,
          PC.baseToughness = PC.toughness mine,
          PC.printedPower = PC.power mine,
          PC.printedToughness = PC.toughness mine,
          PC.boxNumerals = PC.boxNumerals mine,
          PC.characteristicPT = Nothing
        }
  -- CR 707.9a: unionWith (+) and not a plain union, since an instance gained
  -- here is a second one on a copy that already had the keyword, and
  -- CR 702.105b makes each instance of dethrone trigger separately.
  --
  -- CR 604.3a(2) makes the ability characteristic-defining, and writing it here
  -- delivers that: Projection's layer-4 seed reads these keywords, so an
  -- excepted changeling reaches applySubtypeDefining (CR 613.3, 702.73a) rather
  -- than being granted in timestamp order. No CR 707.9d strip: gaining an
  -- ability provides no VALUES for a characteristic.
  CopyException.GainKeywords keywords ->
    snapshot {PC.keywords = Map.unionWith (+) (PC.keywords snapshot) (Map.fromSet (const 1) keywords)}
  -- CR 707.9b: a copy of the token has none either (CR 707.2;
  -- mirage-phalanx-*).
  CopyException.LoseKeywords keywords ->
    Foldable.foldl' (\pc lost -> keepingKeywords (Keyword.leftAfterLosing lost) pc) snapshot keywords
  -- CR 707.9a / 202.1a: priced off the snapshot, whose mana cost the copy has;
  -- with none, a cost that can't be paid (CR 118.6;
  -- the-miniaturizer-s-copy-of-dryad-arbor-can-t-be-equipped).
  CopyException.GainKeywordAtManaCost keyword ->
    snapshot {PC.keywords = Map.insertWith (+) (Keyword.withCost keyword (Just snapshot)) 1 (PC.keywords snapshot)}
  -- CR 707.9a: WHICH LIST is CR 113.3's classification of the carrier, never
  -- which ability it is. A spell, an emblem, CR 726.2's sourceless trigger and
  -- the CR 707.5 entry road's Nothing have no ability to point at.
  --
  -- The ability written here still CONTAINS this exception, so the reference is
  -- self-renewing: the copy's own instance resolves next and points at itself
  -- again (data/scenarios/copy's Unstable Shapeshifter scenarios).
  --
  -- Neither kind of ability is static, so CR 604.3a makes nothing here
  -- characteristic-defining.
  CopyException.GainThisAbility -> case this of
    Just (Source.OfTrigger triggered) ->
      snapshot {PC.triggeredAbilities = PC.triggeredAbilities snapshot <> [TriggeredAbilitySource.ability triggered]}
    Just (Source.OfAbility activated) ->
      snapshot {PC.activatedAbilities = PC.activatedAbilities snapshot <> [keptActivated activated]}
    _ -> snapshot
  -- CR 707.9b: every instance of it, in the snapshot, so a copy of the copy
  -- lacks it too (CR 707.2;
  -- data/scenarios/copy/inchblade-companion-s-token-makes-no-token-of-its-own.json).
  --
  -- Inside a reflexive ability (CR 603.12) it is the ability that created that
  -- one, here the as-enters replacement arming it: one printed paragraph is one
  -- ability (CR 113.2c;
  -- mirrored-lotus-s-token-offers-no-reflect-of-its-own).
  --
  -- Unprinted: a triggered or activated ability's delayed one saying so, which
  -- would take the ability arming it off those lists likewise. Parun.EffectLintSpec's
  -- "no card's triggered or activated ability arms" keeps it out of card data.
  CopyException.LoseThisAbility -> case this of
    Just (Source.OfTrigger triggered)
      | Maybe.isJust (TriggeredAbilitySource.createdAt triggered) ->
          let armsIt arm = Map.lookup (ArmDelayedTrigger.name arm) (PC.delayedAbilities snapshot) == Just (TriggeredAbilitySource.ability triggered)
              creates printed = Foldable.any (Foldable.any armsIt . Referent.armsOf) (Const.getConst (Children.replacementEffectChildren Children.replacementLeaves {Children.replacementEffect = \armed -> Const.Const [armed]} (PrintedReplacement.effect printed)))
           in snapshot {PC.replacementEffects = filter (not . creates) (PC.replacementEffects snapshot)}
    Just (Source.OfTrigger triggered) ->
      snapshot {PC.triggeredAbilities = filter (/= TriggeredAbilitySource.ability triggered) (PC.triggeredAbilities snapshot)}
    Just (Source.OfAbility activated) ->
      snapshot {PC.activatedAbilities = filter (/= ActivatedAbilitySource.ability activated) (PC.activatedAbilities snapshot)}
    _ -> snapshot
  -- CR 707.9a over a QUOTED ability, into the list CR 113.3's classification of
  -- it names. In the snapshot, so a Clone of the copy has it too (CR 707.2) and
  -- its source is whichever permanent carries it (CR 113.7;
  -- data/scenarios/copy's "Mercurial Pretender's copy has the quoted").
  CopyException.GainAbility granted -> case granted of
    GrantedAbility.Activated activated ->
      snapshot {PC.activatedAbilities = PC.activatedAbilities snapshot <> [activated]}
    GrantedAbility.Triggered triggered ->
      snapshot {PC.triggeredAbilities = PC.triggeredAbilities snapshot <> [triggered]}
    GrantedAbility.Static static ->
      snapshot {PC.staticAbilities = PC.staticAbilities snapshot <> [static]}
    GrantedAbility.Rules rules ->
      snapshot {PC.ruleAbilities = PC.ruleAbilities snapshot <> rules}
    -- A regression fence: no printing's copy exception grants a quoted
    -- replacement ability (MTGJSON 2026-08-23, `except ... has "If`, no hit).
    GrantedAbility.Replacement replacement ->
      snapshot {PC.replacementEffects = PC.replacementEffects snapshot <> [replacement]}
    -- Into the COPIABLE list, not the granted one. A regression fence: no
    -- printing's copy exception grants a player ability (MTGJSON 2026-08-23,
    -- `except ... has "You`, no hit).
    GrantedAbility.Player player ->
      snapshot {PC.playerAbilities = PC.playerAbilities snapshot <> [player]}
    -- Into the COPIABLE list likewise. A regression fence: no copy exception
    -- grants one (MTGJSON 2026-08-23, `except ... has "This spell costs`, no
    -- hit).
    GrantedAbility.SelfCostReduction reduction ->
      snapshot {PC.castingCosts = (PC.castingCosts snapshot) {CastingCosts.costReductions = CastingCosts.costReductions (PC.castingCosts snapshot) <> [reduction]}}
    -- Into the COPIABLE list likewise. Unproven: no card in data/cards/ writes
    -- a copy exception granting one.
    GrantedAbility.SelfAlternativeCost alternative ->
      snapshot {PC.castingCosts = (PC.castingCosts snapshot) {CastingCosts.alternativeCosts = CastingCosts.alternativeCosts (PC.castingCosts snapshot) <> [alternative]}}
    -- No face prints this permission, so there is no copiable list to put it
    -- in; it is recorded as granted. Unproven: no card in data/cards/ writes a
    -- copy exception granting one.
    GrantedAbility.SelfSpendManaAsThough clause ->
      snapshot {PC.grantedSpendManaAsThough = PC.grantedSpendManaAsThough snapshot <> [clause]}
  -- CR 707.9b / 205.1b's "in addition to its other types": CR 707.9d excludes
  -- that wording, so the copied characteristic-defining ability stays
  -- (data/scenarios/copy/clone-gargantuan-and-metamorph-copy-a-tarmogoyf-each-by-its-own-exception.json).
  --
  -- CR 707.9b / 205.1a's set: a subtype correlating with no card type the copy
  -- still has goes with the type that carried it
  -- (data/scenarios/dino-dna-copies-drop-the-copied-land-type-and-changeling.json).
  CopyException.CardTypes mode types ->
    let kept = exceptedCardTypes mode types (PC.cardTypes snapshot)
     in case mode of
          ChangeMode.InAddition -> snapshot {PC.cardTypes = kept}
          ChangeMode.Replace -> snapshot {PC.cardTypes = kept, PC.subtypes = Set.filter (correspondsTo kept) (PC.subtypes snapshot)}
  -- CR 707.9b / 205.3: in the snapshot, so the added subtype survives a second
  -- copy (CR 707.2 / 707.9b), where a layer-4 write would be left behind
  -- (data/scenarios/copy's "a token copy of Wall of Stolen Identity's copy").
  --
  -- Nothing else moves: CR 707.9d's carve-out names subtype alongside card
  -- type, so the copied characteristic-defining ability stays.
  CopyException.AddSubtypes subtypes ->
    snapshot {PC.subtypes = Set.union (PC.subtypes snapshot) subtypes}
  -- CR 707.9b / 205.1b / 205.4b: "in addition to its other types", so a UNION.
  -- Read by CR 704.5j (data/scenarios/copy's "two Sakashimas copying different
  -- creatures").
  --
  -- Nothing else moves: CR 707.9d's carve-out names supertype.
  CopyException.AddSupertypes supertypes ->
    snapshot {PC.supertypes = Set.union (PC.supertypes snapshot) supertypes}
  -- CR 707.9b / 205.1a's set: every copied subtype of the clause's own families
  -- goes and the clause's come in
  -- (shelob-child-of-ungoliant-s-copy-of-goldhound-is-a-food-and-no-treasure).
  -- CR 707.9d strips the abilities that would define them: changeling
  -- (CR 702.73a; dino-dna-copies-drop-the-copied-land-type-and-changeling) and
  -- a characteristic-defining static ability
  -- (the-scarab-god-s-copies-of-stonework-packbeast-and-mistform-ultimus-are-only-zombies).
  CopyException.SetSubtypes subtypes ->
    let families = foldMap Subtype.correlatedCardTypes subtypes
        set = snapshot {PC.subtypes = Set.union subtypes (Set.filter (Set.disjoint families . Subtype.correlatedCardTypes) (PC.subtypes snapshot))}
     in if Set.null subtypes
          then set
          else
            set
              { PC.keywords = Map.delete Keyword.Type.Changeling (PC.keywords set),
                PC.staticAbilities = filter (Set.null . definedSubtypes) (PC.staticAbilities set)
              }
  -- CR 707.9b / 205.4a: a DIFFERENCE rather than an empty set, so a copy of a
  -- snow legendary permanent is still snow. In the snapshot, so it survives a
  -- second copy (CR 707.2 / 707.9b; data/scenarios/copy's "Multiversal
  -- Recruitment's token copy is not legendary"). No characteristic-defining
  -- ability defines a supertype, so CR 707.9d strips nothing.
  CopyException.RemoveSupertypes supertypes ->
    snapshot {PC.supertypes = Set.difference (PC.supertypes snapshot) supertypes}
  -- CR 707.9b / 201.1: the one name REPLACES whatever the copied object's were
  -- (CR 709.4a's pair among them). No characteristic-defining ability defines a
  -- name, so CR 707.9d strips nothing.
  CopyException.SetName name ->
    snapshot {PC.names = Set.singleton name}
  -- CR 707.9b / 201.1: each name the copied object has keeps the rest of it. The
  -- result need be no card's name.
  CopyException.SetInitial letter ->
    let relettered name =
          let (before, rest) = Text.break Char.isAlpha (CardName.unwrap name)
           in if Text.null rest then name else CardName.MkCardName (before <> letter <> Text.drop 1 rest)
     in snapshot {PC.names = Set.map relettered (PC.names snapshot)}
  -- CR 707.9b / 306.5a
  -- (cr-702-153a-ob-nixilis-casualty-x-copies-it-as-a-nonlegendary-token-with-loyalty-x).
  CopyException.SetLoyalty loyalty ->
    snapshot {PC.loyalty = Just loyalty}
  -- CR 707.9b / 105.2 / 105.3: "in addition to its other colors" is a UNION
  -- over PC.strippedColors, since CR 707.9d strips the colour indicator and
  -- colour-defining ability either way: its carve-out names only card type,
  -- supertype and subtype. The result is copiable (CR 707.9b), so it is a later
  -- strip's starting point. Devoid (CR 702.114a) and PC.characteristicColors
  -- are what Projection.applyColorDefining would read off the snapshot at layer
  -- 5 (data/scenarios/the-jolly-balloon-man-copy-of-*).
  CopyException.SetColors mode colors ->
    let set = case mode of
          ChangeMode.Replace -> colors
          ChangeMode.InAddition -> Set.union (PC.strippedColors snapshot) colors
     in snapshot
          { PC.colors = set,
            PC.underlyingColors = set,
            PC.strippedColors = set,
            PC.keywords = Map.filterWithKey (\keyword _ -> not (definesColorless (== keyword))) (PC.keywords snapshot),
            PC.characteristicColors = Nothing
          }
  -- Unprinted: no colour is chosen outside an entry. Parun.EffectLintSpec's
  -- chosenColorsOffend keeps it out of card data.
  CopyException.ChooseColors _ -> snapshot
  -- CR 707.9b / 202.1 / 202.3a. The colours stay as copied, since the snapshot
  -- carries them apart from the cost. No characteristic-defining ability
  -- defines a mana cost, so CR 707.9d strips nothing.
  CopyException.NoManaCost ->
    snapshot {PC.manaCost = Nothing, PC.manaValue = Just 0}
  -- CR 707.9c: `own` is the subject's copiable values read off the pre-effect
  -- board: its printed card on the CR 707.5 entry road, whatever a previous
  -- copy effect left on CR 707.4's.
  --
  -- CR 707.9d strips the colour-defining ability too, so devoid (CR 702.114a)
  -- and PC.characteristicColors go: a regression fence, no test copying a
  -- devoid creature here. The retained colours are copiable (CR 707.9b), so a
  -- later strip starts from them
  -- (data/scenarios/the-jolly-balloon-man-copy-of-a-vesuvan-doppelganger-keeps-its-blue.json).
  --
  -- Nothing for `own` is the CR 707.1 token mint, with no earlier object to
  -- retain a value from. No printed card reaches it.
  --
  -- Supertypes are retained whole, being independent of the card types the copy
  -- changes (CR 205.4b; Bombardment's ruling;
  -- data/scenarios/bombardment-keeps-a-legendary-card-legendary.json). Names
  -- likewise. No characteristic-defining ability defines either, so CR 707.9d
  -- strips nothing.
  CopyException.DontCopy retained -> case own of
    Nothing -> snapshot
    Just mine -> case retained of
      RetainedCharacteristic.Supertypes -> snapshot {PC.supertypes = PC.supertypes mine}
      RetainedCharacteristic.Name -> snapshot {PC.names = PC.names mine}
      RetainedCharacteristic.Colors ->
        snapshot
          { PC.colors = PC.colors mine,
            PC.underlyingColors = PC.colors mine,
            PC.strippedColors = PC.colors mine,
            PC.keywords = Map.filterWithKey (\keyword _ -> not (definesColorless (== keyword))) (PC.keywords snapshot),
            PC.characteristicColors = Nothing
          }

-- CR 613.2a / 613.2b / 708.8: an object's LAYER 1a value --
-- `copiableCharacteristics` above with layer 1b's face-down substitution not
-- yet applied. For a reader that stamps what it reads (a merge, an entry
-- option), which would otherwise freeze CR 708.2a's nameless 2/2 into the
-- stamp.
--
-- A COUNTERFACTUAL BOARD rather than a second seed, because each fork that
-- answers it -- `copiableSnapshotOf` below, and Game.faceOf and Game.namesOf
-- under `baseCharacteristics` -- reads Object.facing off the board. No
-- CR 613.7f timestamp rides the rewrite: nothing here turns anything over.
copiableCharacteristicsFaceUp :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
copiableCharacteristicsFaceUp oid gs =
  copiableCharacteristics
    oid
    gs {GameState.objects = Map.adjust (\o -> o {Object.facing = Facing.FaceUp}) oid (GameState.objects gs)}

-- CR 731.2h: `copiableCharacteristicsFaceUp` above asked of a side that is
-- FLIPPED. Equal to the face-up read for a side that is not a flip card, so
-- Parun.Engine.Event.Merge.merge asks it of BOTH sides without testing for one.
--
-- The same COUNTERFACTUAL BOARD, stacked on that one (CR 110.5). On a side that
-- is already a MERGED permanent it reaches `stampedSnapshotOf` below, which
-- answers with the flipped reading that merge stamped, so the older merge's
-- flip component carries forward.
copiableCharacteristicsFlipped :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
copiableCharacteristicsFlipped oid gs =
  copiableCharacteristicsFaceUp oid (Game.withFlipped True oid gs)

-- CR 707.3: the copy snapshot an object's copiable RULES TEXT is read from.
-- Nothing for an object that is copying nothing, and for one whose snapshot
-- copied HALVES, whose rules text every reader must re-derive against this
-- object's own unlocked designations (copiableCharacteristics above).
--
-- The one road every copiable-text reader takes (copiableReadingOf, through
-- copiableOrFaceOf and carriedOrFaceOf), so no two can answer differently about
-- one object: Parun.Engine.Projection.replacementsAffecting's gate SKIPS the
-- projection on False, so a reader left behind hides a copy's ability.
--
-- copiableReplacementsOf is the proven reader (data/scenarios/room's "gathers
-- the replacement effect behind the door"). anyCopiableKeyword,
-- copiableMintsType and copiableSpecialActionsOf are regression fences: no
-- printed Room half gives them anything.
--
-- FACE DOWN answers Nothing first, so every reader falls to the printed read,
-- which Game.faceOf answers with Card.faceDownFace: CR 613.2b puts layer 1b
-- after 1a, so CR 708.2's listed characteristics replace a copy effect's stamp.
-- The stamp itself stays, which is what CR 708.8 reverts to.
copiableSnapshotOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe PC.ProjectedCharacteristics
copiableSnapshotOf oid gs = either (const Nothing) Just (copiableOrFaceOf oid gs)

-- copiableSnapshotOf's answer, or where it has none the face its readers fall
-- back on, Game.faceOf's.
copiableOrFaceOf :: ObjectId.ObjectId -> GameState.GameState -> Either (Maybe (Face.Face Card.Type.Card)) PC.ProjectedCharacteristics
copiableOrFaceOf oid gs = case copiableReadingOf oid gs of
  Snapshot stamp -> Right stamp
  Rebuilt _ face -> Left face
  Printed face -> Left face

-- Which road copiableSnapshotOf and copiableCharacteristics take, decided off
-- ONE lookup of the object, with Game.faceOf's face beside the roads that fall
-- back on it.
data CopiableReading
  = -- Face down, no object, or no stamp: the printed read.
    Printed (Maybe (Face.Face Card.Type.Card))
  | -- The stamp is the copiable values.
    Snapshot PC.ProjectedCharacteristics
  | -- The stamp is a set of halves, rebuilt against this object's own
    -- designations (Game.derivesFromCopiedHalves).
    Rebuilt PC.ProjectedCharacteristics (Maybe (Face.Face Card.Type.Card))

copiableReadingOf :: ObjectId.ObjectId -> GameState.GameState -> CopiableReading
copiableReadingOf oid gs =
  let fromLayered obj layered =
        let face = Game.faceOfObject gs layered
         in case stampedSnapshotOf layered of
              _ | Facing.isFaceDown (Object.facing obj) -> Printed face
              Just stamp
                | Game.derivesFromCopiedHalves obj stamp -> Rebuilt stamp face
                | otherwise -> Snapshot stamp
              Nothing -> Printed face
   in case Game.lookupObject oid gs of
        Nothing -> Printed Nothing
        -- A case rather than a lazy `fromMaybe`: a thunk for the layered object
        -- would capture every field of `obj` on each call.
        Just obj -> case Game.storedLayerOneOf oid gs obj of
          Nothing -> fromLayered obj obj
          Just layered -> fromLayered obj layered

-- CR 709.5c: the halves of this permanent that are locked, by position --
-- Parun.Engine.Room.lockedHalves' gate and halves, which that module cannot
-- lend here since it reads this one.
lockedHalvesOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set RoomHalf.RoomHalf
lockedHalvesOf oid gs = Maybe.fromMaybe Set.empty $ do
  obj <- Game.lookupObject oid gs
  Monad.guard (Object.zone obj == Zone.Battlefield)
  Card.lockedPositions (Object.unlockedHalves obj) <$> Game.halvesOf oid gs

-- CR 707.3's raw stamp (Game.copyStampOf), before rule 709.5's question is
-- asked of it.
--
-- LAYER 1a IS NOT THE BINDING ALONE. A copy effect that stated a duration is
-- stored rather than stamped (Parun.Types.ActiveCopy), so `object` must be as
-- Game.lookupLayerOne leaves it, a stored row laid over its binding.
--
-- CR 731.2h is the one fork: a FLIPPED merged permanent reads the flipped
-- reading its merge nested in the stamp (PC.flipped), CR 110.5a keeping status
-- out of the characteristics. CR 731.2i needs no fork here: Game.turnFaceOver
-- swaps the turned reading into Binding.copyOf itself.
--
-- CR 707.3 is the same fork for a COPY of a flip card: a flipped permanent
-- whose stamp carries no alternative reading keeps its status to no effect
-- (CR 110.5c).
stampedSnapshotOf :: Object.Object -> Maybe PC.ProjectedCharacteristics
stampedSnapshotOf object =
  let stamped = Game.copyStampOf object
   in if Object.flipped object
        then fmap (\stamp -> Maybe.fromMaybe stamp (PC.flipped stamp)) stamped
        else stamped

-- CR 113.6d / 113.6e / 613.1f: a face, less the abilities it prints about its
-- own casting where a layer-6 wipe reaches the spell (`spell`,
-- Parun.Engine.Cost.asSpellProjected): its additional and alternative costs
-- (CR 118.8, 118.9), its cost changes (CR 601.2f) and its casting restrictions
-- and X ceiling (CR 113.6e). CR 113.6g's "can't be countered" and "can't be
-- copied" are PC fields the wipe empties in the projection itself. A perpetual
-- wipe reaches the spell, one confined to graveyards does not
-- (data/scenarios/cost's "a humiliated Demon of Catastrophes",
-- patriars-humiliation/cr-113-6e-*).
wipedFace :: PC.ProjectedCharacteristics -> Face.Face card -> Face.Face card
wipedFace spell face
  | Set.member AbilityKind.NonManaAbility (PC.lostAbilities spell) =
      face
        { Face.castingCosts = CastingCosts.none,
          Face.castingRestrictions = [],
          Face.maximumX = []
        }
  | otherwise = face

-- CR 601.2a / 612.1: what a face prints about its own casting as the spell
-- `spell` (Parun.Engine.Cost.asSpellProjected) states it on the stack: less a
-- wipe (wipedFace), and with the text changes reaching the spell. A granted
-- cost is no part of the face, and takes no text change (CR 612.3;
-- text-change/cr-601-2a-*-under-swirl-the-mists-*).
faceAsCast :: PC.ProjectedCharacteristics -> Face.Face card -> Face.Face card
faceAsCast spell face =
  let wiped = statedCost spell (wipedFace spell face)
   in case PC.wordChanges spell of
        [] -> wiped
        swaps -> Rewrite.rewriteCasting (Rewrite.composeWordChanges (fmap (\swap -> (ChangeWord.from swap, ChangeWord.to swap)) swaps)) wiped

-- CR 202.1: a face with the mana cost its object has been given
-- (Modification.SetManaCost), which every face of the object then has, a
-- prototype's inset frame included. Every price read off a face goes through
-- this; a land face with no mana cost gains none.
-- (docs/decisions/what-a-mana-cost-set-on-a-card-with-several-faces-does.md)
statedCost :: PC.ProjectedCharacteristics -> Face.Face card -> Face.Face card
statedCost pc face = case PC.setManaCost pc of
  Just cost | Maybe.isJust (Face.manaCost face) || Set.notMember CardType.Land (TypeLine.types (Face.typeLine face)) -> face {Face.manaCost = Just cost}
  _ -> face

-- CR 707.2 / 608.2: the face a spell on the stack announces against and
-- resolves, its spell abilities and type line read off its COPIABLE values --
-- so CR 716.3d's and 721.3d's riders ask whether the COPY is an Adventure or an
-- Omen (Parun.Engine.Resolve.finishSpell; data/scenarios/copy's "an Adventure
-- that becomes a copy of a Bolt").
spellFaceOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
spellFaceOf oid gs =
  let copiable = copiableCharacteristics oid gs
      typeLine = TypeLine.MkTypeLine (PC.supertypes copiable) (PC.cardTypes copiable) (Subtype.inPrintedOrder copiable)
   in fmap (\face -> face {Face.spell = PC.spell copiable, Face.typeLine = typeLine}) (Game.faceOf oid gs)

-- CR 707.2 / 113.6: the face an object OFF the battlefield has its abilities
-- read from -- Game.faceOfObject with its copiable values' abilities, keywords
-- and type line laid over it. The ONE read every reader of "which abilities
-- does this card have where it is" takes
-- (data/scenarios/conjure/cr-707-2-113-6b-*, -113-6k-* and -702-35a-*).
--
-- PROJECTION-FREE: the gatherers run while the projection is being built. Only
-- the fields an ability read asks are laid over.
--
-- Walked per card in every hand and library on every projection behind
-- Parun.Engine.Projection.mayStateZone, so an object carrying no stamp on a
-- board storing no copy effect skips copiableSnapshotOf's lookups.
--
-- Nothing for a card CR 121.8 keeps face down (Parun.CastSpec's Progenitus
-- pair).
abilityFaceOf :: ObjectId.ObjectId -> Object.Object -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
abilityFaceOf oid obj gs
  | Game.keptFaceDown oid gs = Nothing
  | otherwise =
      let stamped =
            if Maybe.isNothing (Game.copyStampOf obj) && not (Object.flipped obj) && Foldable.null (StoredEffects.copyEffects (GameState.stored gs))
              then Nothing
              else copiableSnapshotOf oid gs
          overlay face pc =
            face
              { Face.typeLine = TypeLine.MkTypeLine (PC.supertypes pc) (PC.cardTypes pc) (Subtype.inPrintedOrder pc),
                Face.keywords = PC.keywords pc,
                Face.staticAbilities = PC.staticAbilities pc,
                Face.playerAbilities = PC.playerAbilities pc,
                Face.specialActions = PC.specialActions pc,
                Face.activatedAbilities = PC.activatedAbilities pc,
                Face.replacementEffects = PC.replacementEffects pc,
                Face.triggeredAbilities = PC.triggeredAbilities pc,
                Face.delayedAbilities = PC.delayedAbilities pc,
                Face.enchant = PC.enchant pc,
                Face.castingPermissions = PC.castingPermissions pc,
                Face.spell = PC.spell pc
              }
       in fmap (\face -> maybe face (overlay face) stamped) (Game.faceOfObject gs obj)

abilityFaceOfId :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
abilityFaceOfId oid gs = Game.lookupObject oid gs >>= \obj -> abilityFaceOf oid obj gs

-- CR 612.5: copiableOrFaceOf's answer for the text box `oid` carries: the one
-- an effect put on it (Game.textBoxOn), as that effect took it, or its own, with
-- every one it has beside that (addedTextBoxes).
-- A text box in play is read off the box alone, so the other creature leaving
-- or becoming a copy changes nothing here
-- (data/scenarios/projection/cr-612-5-the-sentry-keeps-akiri-s-pump-after-she-dies.json,
-- cr-612-5-the-sentry-keeps-akiri-s-pump-after-she-becomes-a-copy.json).
carriedOrFaceOf :: ObjectId.ObjectId -> GameState.GameState -> Either (Maybe (Face.Face Card.Type.Card)) PC.ProjectedCharacteristics
carriedOrFaceOf oid gs = case addedTextBoxes oid gs of
  [] -> ownTextOf oid gs
  added -> Right (withTextBoxes (fmap (TextBox.text . snd) added) (Either.fromRight (copiableCharacteristics oid gs) (ownTextOf oid gs)))

-- carriedOrFaceOf without the text boxes `oid` has beside that one.
ownTextOf :: ObjectId.ObjectId -> GameState.GameState -> Either (Maybe (Face.Face Card.Type.Card)) PC.ProjectedCharacteristics
ownTextOf oid gs = maybe (copiableOrFaceOf oid gs) (Right . TextBox.text . snd) (Game.textBoxOn oid gs)

-- The text boxes `oid` has beside its own, the most recently added last, each
-- with the timestamp of the effect that gave it (CR 613.7a): those an effect
-- took from other objects (Game.textBoxesBeside), and those of the cards exiled
-- with it, which its own text may say it has.
--
-- PROJECTION-FREE, as staticAbilitiesOf requires.
addedTextBoxes :: ObjectId.ObjectId -> GameState.GameState -> [(Timestamp.Timestamp, TextBox.TextBox)]
addedTextBoxes oid gs =
  let taken = Game.textBoxesBeside oid gs
      own = either (foldMap Face.staticAbilities) PC.staticAbilities (ownTextOf oid gs)
      -- The earliest static ability that says so; another says it over again
      -- (docs/decisions/whether-a-second-do-it-yourself-seraph-text-adds-the-text-boxes-again.md).
      saysSo :: [StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Type.Card)] -> Bool
      saysSo = Foldable.any hasExiledTextBoxes
      said = if saysSo own then Foldable.toList (fmap (\obj -> staticTimestampOf oid obj gs) (Game.lookupObject oid gs)) else []
      saying = said <> fmap fst (filter (saysSo . PC.staticAbilities . TextBox.text . snd) taken)
      exiled = case saying of
        stamp : _ | Set.member oid (GameState.battlefield gs) -> exiledTextBoxes stamp oid gs
        _ -> []
   in if Foldable.null exiled then taken else fmap snd (inOrderAdded (fmap (\(ts, box) -> (ts, (ts, box))) taken <> exiled))

-- | By when each was added, whichever effect added it.
inOrderAdded :: [(Timestamp.Timestamp, a)] -> [(Timestamp.Timestamp, a)]
inOrderAdded = List.sortOn fst

-- Does this static ability give the text boxes of the cards exiled with its
-- source (Modification.HasExiledTextBoxes)?
hasExiledTextBoxes :: StaticAbility.StaticAbility ability -> Bool
hasExiledTextBoxes sa =
  Foldable.any
    ( \m -> case m of
        Modification.HasExiledTextBoxes -> True
        _ -> False
    )
    (StaticAbility.modifications sa)

-- CR 607.2a: the text boxes of the cards exiled with `src`, given by its static
-- ability timestamped `stamp`, each under when it was added: as the card was
-- exiled, or as the ability came. Read live, off the cards' copiable values, and
-- without the ability itself, which the reader has already.
exiledTextBoxes :: Timestamp.Timestamp -> ObjectId.ObjectId -> GameState.GameState -> [(Timestamp.Timestamp, (Timestamp.Timestamp, TextBox.TextBox))]
exiledTextBoxes stamp src gs = do
  card <- Game.linkedPile Nothing Nothing (Game.acquisitionOf src gs) ExiledPile.OwnAbilities src gs
  obj <- Maybe.maybeToList (Game.lookupObject card gs)
  Monad.guard (not (Object.exiledFaceDown obj))
  let text = copiableCharacteristics card gs
  pure
    ( max stamp (Object.timestamp obj),
      ( stamp,
        TextBox.MkTextBox
          { TextBox.holder = card,
            TextBox.acquisition = Game.acquisitionOf card gs,
            TextBox.text = text {PC.staticAbilities = filter (not . hasExiledTextBoxes) (PC.staticAbilities text)},
            TextBox.wordChanges = [],
            TextBox.printed = ownTextBoxPrint card gs,
            TextBox.beside = True
          }
      )
    )

-- CR 207.2 / 207.3: what the text box of `oid`'s own printing bears beside rules
-- text.
ownTextBoxPrint :: ObjectId.ObjectId -> GameState.GameState -> TextBoxPrint.TextBoxPrint
ownTextBoxPrint oid gs =
  let bears facts = TextBoxPrint.MkTextBoxPrint {TextBoxPrint.marks = Set.filter Filter.inTextBox (PrintingFacts.marks facts), TextBoxPrint.watermarks = foldMap Set.singleton (PrintingFacts.watermark facts)}
   in foldMap bears (Game.shownPrintingOf oid gs >>= Printing.facts)

-- CR 207.2 / 207.3 / 612.5: what the text box `oid` has bears beside rules text,
-- where an effect moved it or gave it another; Nothing where its printing answers.
--
-- CR 612.6: under a full text, the top card's, and those of the text boxes
-- gained since.
textBoxPrintOf :: ObjectId.ObjectId -> PC.ProjectedCharacteristics -> GameState.GameState -> Maybe TextBoxPrint.TextBoxPrint
textBoxPrintOf oid pc gs =
  let added = addedTextBoxes oid gs
      printsOf :: [(Timestamp.Timestamp, TextBox.TextBox)] -> TextBoxPrint.TextBoxPrint
      printsOf = foldMap (TextBox.printed . snd)
      -- The graveyard is its controller's in the one card that reads one.
      top = controllerOf oid gs >>= \pid -> Game.topOfGraveyard pid gs
   in case Game.textBoxOn oid gs of
        _ | PC.hasFullText pc -> Just (foldMap (\card -> ownTextBoxPrint card gs) top <> printsOf (textBoxesStanding True oid gs))
        Nothing | Foldable.null added -> Nothing
        moved -> Just (maybe (ownTextBoxPrint oid gs) (TextBox.printed . snd) moved <> printsOf added)

-- addedTextBoxes, but where the object has a full text only those added since,
-- CR 612.6 having replaced the others.
textBoxesStanding :: Bool -> ObjectId.ObjectId -> GameState.GameState -> [(Timestamp.Timestamp, TextBox.TextBox)]
textBoxesStanding fullText oid gs = sinceFullText fullText oid gs (addedTextBoxes oid gs)

sinceFullText :: Bool -> ObjectId.ObjectId -> GameState.GameState -> [(Timestamp.Timestamp, a)] -> [(Timestamp.Timestamp, a)]
sinceFullText fullText oid gs added = case fullTextSince oid gs of
  Just since | fullText -> filter ((> since) . fst) added
  _ -> added

-- CR 612.6 / 613.7a: the timestamp of the full-text effect `oid`'s own rules
-- text generates, if it does; the latest one's.
fullTextSince :: ObjectId.ObjectId -> GameState.GameState -> Maybe Timestamp.Timestamp
fullTextSince oid gs =
  let gives m = case m of
        Modification.HasFullText _ -> True
        _ -> False
   in case fmap fst (filter (Foldable.any gives . StaticAbility.modifications . snd) (stampedStaticsOf oid gs)) of
        [] -> Nothing
        first : rest -> Just (Foldable.foldl' max first rest)

-- CR 612.5: `base` with these text boxes beside its own, the most recently added
-- last.
withTextBoxes :: [PC.ProjectedCharacteristics] -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
withTextBoxes added base = definedBy added (Foldable.foldl' (flip withTextBox) base added)

-- CR 612.5: `base` with `donor`'s rules text beside its own. What the two
-- define apart (CR 604.3) is definedBy's.
--
-- PC.textChangedKeywords takes them too, this being layer 3.
withTextBox :: PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
withTextBox donor base =
  let both = withMergedAbilities donor base
   in both
        { -- No graft: the copiable values are untouched (CR 707.2).
          PC.mergedDonors = PC.mergedDonors base,
          PC.colors = PC.colors base,
          PC.characteristicPT = PC.characteristicPT base,
          PC.characteristicColors = PC.characteristicColors base,
          PC.textChangedKeywords = PC.keywords both,
          PC.rewordedKeywords = Map.unionWith (Map.unionWith (+)) (PC.rewordedKeywords base) (PC.rewordedKeywords donor)
        }

-- CR 604.3: `base` with the characteristics these text boxes define, the last
-- winning (Do-It-Yourself Seraph's and Phoebe, Head of S.N.E.A.K.'s rulings).
definedBy :: [PC.ProjectedCharacteristics] -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
definedBy added base =
  let define pc donor =
        pc
          { PC.characteristicPT = Foldable.asum [fmap (definedOver pc) (PC.characteristicPT donor), PC.characteristicPT pc],
            PC.characteristicColors = Foldable.asum [PC.characteristicColors donor, PC.characteristicColors pc]
          }
   in Foldable.foldl' define base added

-- CR 604.3: another object's power- and toughness-defining ability, over an
-- object it isn't printed on. It defines only the box its own object prints a
-- star in (CR 208.2): the other, a number here (seedCharacteristicPT), stays
-- the receiver's.
definedOver :: PC.ProjectedCharacteristics -> CharacteristicPT.CharacteristicPT -> CharacteristicPT.CharacteristicPT
definedOver receiver defining =
  let side box defined printed = case box defining of
        Quantity.Type.Literal _ -> maybe (Quantity.Type.Literal (Maybe.fromMaybe 0 (printed receiver))) defined (PC.characteristicPT receiver)
        quantity -> quantity
   in CharacteristicPT.MkCharacteristicPT
        { CharacteristicPT.power = side CharacteristicPT.power CharacteristicPT.power PC.power,
          CharacteristicPT.toughness = side CharacteristicPT.toughness CharacteristicPT.toughness PC.toughness
        }

-- CR 613.7a: the timestamp of the effects generated by the static abilities of
-- the text box `carrier` carries
-- -- its own, or the later timestamp of the exchange that put another object's
-- text box on it, which is the effect that gave it those abilities
-- (data/scenarios/projection's "a levelled Student's text box"). One it has
-- beside that has a timestamp of its own (stampedStaticsOf).
staticTimestampOf :: ObjectId.ObjectId -> Object.Object -> GameState.GameState -> Timestamp.Timestamp
staticTimestampOf carrier obj gs = Foldable.foldl' max (Object.timestamp obj) (Game.textBoxMovedAt carrier gs)

-- CR 113.7a / 613.1f: `effect` with each delayed ability it arms by name
-- carried instead: the one the name means to the ability named `reader` among
-- `delayed` (Binding.delayedAsRead). For an ability CR 605.3b gives no object
-- to freeze its declarations on, and one whose text outlives the declarations
-- it read. A name `delayed` misses is left to armedDelayedAbility's fallbacks.
carryingDelayed :: Maybe AbilityName.AbilityName -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
carryingDelayed reader delayed =
  let declared = Binding.delayedAsRead reader delayed
      carry effect = case effect of
        Effect.ArmDelayedTrigger arm
          | Maybe.isNothing (ArmDelayedTrigger.ability arm),
            Just ability <- Map.lookup (ArmDelayedTrigger.name arm) declared ->
              Effect.ArmDelayedTrigger arm {ArmDelayedTrigger.ability = Just (GrantedAbility.Triggered ability)}
        _ -> Identity.runIdentity (Children.effectChildren Children.effectLeaves {Children.onEffect = Identity.Identity . carry} effect)
   in carry

-- CR 603.7 / 613.1f: `modal` with each delayed ability it arms by name carried
-- as the ability named `reader` among `delayed` means it (carryingDelayed).
modalCarryingDelayed :: Maybe AbilityName.AbilityName -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
modalCarryingDelayed reader delayed = Identity.runIdentity . Children.modalChildren Children.modalLeaves {Children.modalEffect = Identity.Identity . carryingDelayed reader delayed}

-- CR 613.1f: each of these abilities as a layer-6 grant, the rule abilities (CR
-- 613.11) as one bundle. Each activated or triggered ability's arms carry the
-- delayed ability `declared` has of the name they state (CR 603.7).
abilityGrants :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> [ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> [TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> [StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Type.Card)] -> RuleAbilities.RuleAbilities -> [PrintedReplacement.PrintedReplacement Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))] -> [PlayerStaticAbility.PlayerStaticAbility] -> [Modification.Modification (GrantedAbility.GrantedAbility Card.Type.Card)]
abilityGrants declared activated triggered statics rules replacements players =
  let activatedCarrying a = a {ActivatedAbility.modal = modalCarryingDelayed (ActivatedAbility.name a) declared (ActivatedAbility.modal a)}
      triggeredCarrying t = t {TriggeredAbility.modal = modalCarryingDelayed (TriggeredAbility.name t) declared (TriggeredAbility.modal t)}
   in fmap Modification.GainAbility $
        fmap (GrantedAbility.Activated . activatedCarrying) activated
          <> fmap (GrantedAbility.Triggered . triggeredCarrying) triggered
          <> fmap GrantedAbility.Static statics
          <> (Monad.guard (rules /= mempty) *> [GrantedAbility.Rules rules])
          <> fmap GrantedAbility.Replacement replacements
          <> fmap GrantedAbility.Player players

-- CR 607.2d: the face of the card last chosen for `oid`.
chosenCardFace :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
chosenCardFace oid gs = Card.frontFace <$> (Game.currentChoice Chosen.Card oid gs >>= \printingId -> Game.cardOfPrinting printingId gs)

-- CR 613.1f: every ability of a chosen plane as a grant. What would trigger on
-- a roll of the planar die is left out, a roll affecting no permanent that has
-- these abilities (Polis the Planeshifter's text). Its special actions are
-- `chosenCardActions`'.
chosenCardGrants :: Face.Face Card.Type.Card -> [Modification.Modification (GrantedAbility.GrantedAbility Card.Type.Card)]
chosenCardGrants face =
  let unrolled condition = case condition of
        TriggerCondition.PlayerRollsPlanarDie _ -> Nothing
        TriggerCondition.AnyOf conditions@(_ : _) -> TriggerCondition.AnyOf . NonEmpty.toList <$> NonEmpty.nonEmpty (Maybe.mapMaybe unrolled conditions)
        _ -> Just condition
      triggered = Maybe.mapMaybe (\t -> fmap (\condition -> t {TriggeredAbility.condition = condition}) (unrolled (TriggeredAbility.condition t))) (Face.triggeredAbilities face)
   in Foldable.concatMap (\(keyword, n) -> List.genericReplicate n (Modification.GainKeyword keyword)) (Map.toAscList (Face.keywords face))
        <> abilityGrants (Face.delayedAbilities face) (Face.activatedAbilities face) triggered (Face.staticAbilities face) (Face.ruleAbilities face) (Face.replacementEffects face) (Face.playerAbilities face)

-- CR 116.2 / 613.1f: the special actions `oid` has from the card chosen for it,
-- where its own text has that card's abilities
-- (polis-the-planeshifter-suspends-a-card-with-talon-gates).
chosenCardActions :: ObjectId.ObjectId -> GameState.GameState -> [SpecialAction.SpecialAction (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
chosenCardActions oid gs = case chosenCardFace oid gs of
  Just face | Foldable.any (Foldable.elem Modification.GainAbilitiesOfChosenCard . StaticAbility.modifications) (staticAbilitiesOf oid gs) -> Face.specialActions face
  _ -> []

-- CR 707.2a: the static abilities this object's copiable rules text gives it.
-- Equal to PC.staticAbilities (copiableCharacteristics oid gs) on an object no
-- exchange touches.
--
-- Its own read rather than copiableCharacteristics so that it stays
-- PROJECTION-FREE, which controlGrants below requires of everything it touches:
-- baseCharacteristics asks controllerOf, which is built on controlGrants. It is
-- also cheaper than the seed on the ordinary permanent.
--
-- CR 702.161a's living metal is APPENDED here rather than at the caller that
-- folds these into layers: the list's index is CR 613.6's memo key and
-- Parun.Engine.Event's departure handover indexes the same list, so the two
-- walks must agree on what is at each position.
--
-- Off the COPIABLE keywords: a living metal a resolution grants is minted by
-- grantedStaticAbilitiesOf below instead. Devoid and changeling need no ability
-- minted here, since grantedDefiningParts emits their defining half as a second
-- PART of whatever grants the keyword.
--
-- CR 612.5: off carriedOrFaceOf, so a text box an exchange moved brings its
-- static abilities with it
-- (data/scenarios/projection/cr-612-5-akiri-s-pump-moves-with-her-text-box.json).
staticAbilitiesOf :: ObjectId.ObjectId -> GameState.GameState -> [StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Type.Card)]
staticAbilitiesOf carrier gs = fmap snd (stampedStaticsOf carrier gs)

-- staticAbilitiesOf, each with the timestamp CR 613.7a gives its effects.
stampedStaticsOf :: ObjectId.ObjectId -> GameState.GameState -> [(Timestamp.Timestamp, StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Type.Card))]
stampedStaticsOf carrier gs =
  let isOwn which = case which of
        KeywordInstance.Own _ -> True
        KeywordInstance.Granted {} -> False
      -- CR 607.5: a copy effect that reached it since it entered brought
      -- abilities linked to no payment
      -- (data/scenarios/copy/cr-607-5-*-then-cytoshaped-into-another-loses-haste).
      linked keyword = not (Keyword.linksCastPayment keyword) || Game.acquisitionOf carrier gs == Acquisition.Own
      mints keyword = Maybe.isJust (Keyword.mintedStaticAbilityOf keyword) && linked keyword && mintsPaidStatics isOwn keyword carrier gs
      withMinted held printed = case filter mints (Map.keys held) of
        [] -> printed
        keywords -> printed <> Keyword.mintedStaticAbilitiesOf (Set.fromList keywords)
      -- CR 607.2d: the keyword or card its linked ability chose, read in here so
      -- that it is gathered as any other grant is.
      reading abilities = case (Game.currentChoice Chosen.Keyword carrier gs, chosenCardFace carrier gs) of
        (Nothing, Nothing) -> abilities
        (mKeyword, mFace) ->
          let chosen m = case m of
                Modification.GainChosenKeyword -> pure (maybe m Modification.GainKeyword mKeyword)
                -- The card's every ability likewise, beside this arm, which
                -- grants nothing itself.
                Modification.GainAbilitiesOfChosenCard -> m :| foldMap chosenCardGrants mFace
                _ -> pure m
           in fmap (\sa -> sa {StaticAbility.modifications = StaticAbility.modifications sa >>= chosen}) abilities
      textOf snapshot = withMinted (PC.keywords snapshot) (PC.staticAbilities snapshot)
      -- Its own text box may say what one beside it says again.
      once seen statics = case statics of
        [] -> []
        (ts, sa) : rest
          | hasExiledTextBoxes sa -> if seen then once True rest else (ts, sa) : once True rest
          | otherwise -> (ts, sa) : once seen rest
      beside = Foldable.concatMap (\(ts, box) -> fmap ((,) ts) (reading (textOf (TextBox.text box)))) (addedTextBoxes carrier gs)
      ownStamp = maybe (Timestamp.MkTimestamp 0) (\obj -> staticTimestampOf carrier obj gs) (Game.lookupObject carrier gs)
   in (\own -> if Foldable.null beside then own else once False (own <> beside)) . fmap ((,) ownStamp) . reading $ case ownTextOf carrier gs of
        Right snapshot -> textOf snapshot
        -- The printed read reaches a copied Room too, and has to: Game.faceOf
        -- answers with the copied card's halves subtracted by THIS object's
        -- designations (CR 709.5).
        Left printed -> foldMap (\face -> withMinted (Face.keywords face) (Face.staticAbilities face)) printed

-- CR 702.152b: does this instance of `keyword` on `oid` mint the static
-- abilities conditioned on its cost having been paid? Not where the payment was
-- for an equal instance (Object.castInstance), which mints its own. `isPaid`
-- says whether the instance recorded is this one
-- (cr-702-152b-a-yotian-soldier-blitzed-*).
mintsPaidStatics :: (KeywordInstance.KeywordInstance -> Bool) -> Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> Bool
mintsPaidStatics isPaid keyword oid gs = case Game.lookupObject oid gs of
  Just obj | Object.castUsing obj == Just keyword -> maybe True isPaid (Object.castInstance obj)
  _ -> True

-- CR 613.1f / 113.3d: the static abilities stored layer-6 grants give `oid`,
-- each with the timestamp of the grant, oldest first. PROJECTION-FREE, because
-- every stored effect's set is CR 611.2c's TheseObjects, fixed as it began, so
-- no layer has to decide who holds one.
--
-- An ability sticker's static abilities too (CR 123.7), at the sticker's
-- timestamp (CR 613.7k; data/scenarios/sticker's "Trained Blessed Mind's
-- threshold sticker").
--
-- Read off `oid` itself and never off Game.textBoxOn: a granted ability is not
-- rules text (CR 612.3), so an exchange of text boxes leaves it where it is.
--
-- A stored grant of a KEYWORD whose meaning rule 702 states as a static ability
-- (CR 702.161a's living metal) gives that ability too, at the grant's
-- timestamp. Its effect then applies in its own layer (CR 613.1d), not in the
-- grant's (data/scenarios/projection's "living metal granted by a RESOLUTION").
--
-- A STATIC ability's grant of such a keyword mints here once CR 400.7b has
-- stored it against the permanent (Parun.Engine.Stack.carryGrants), at a mana
-- cost already priced. A perpetual grant stays unpriced, so it is priced here:
-- on a permanent cast for that keyword's family, as the instance paid, which a
-- copy effect repricing the grant leaves it (CR 702.152b); at the copiable mana
-- cost otherwise. Where another instance took the payment the grant mints
-- nothing (mintsPaidStatics; riveteers-provocateur-*).
--
-- A quoted static ability another static ability grants is gathered by
-- Parun.Engine.Projection.withStaticGrants, and so is a keyword's that asks for
-- no payment (Keyword.mintsUnpaidStatic).
grantedStaticAbilitiesOf :: ObjectId.ObjectId -> GameState.GameState -> [(Timestamp.Timestamp, StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Type.Card))]
grantedStaticAbilitiesOf oid gs =
  let grant eff = case (ContinuousEffect.modification eff, ContinuousEffect.affected eff) of
        (Modification.GainAbility (GrantedAbility.Static sa), Affected.TheseObjects held) | Set.member oid held -> [(ContinuousEffect.timestamp eff, sa)]
        (Modification.GainKeyword keyword, Affected.TheseObjects held) | Set.member oid held -> minted eff keyword
        (Modification.GainKeywordAtManaCost keyword, Affected.TheseObjects held) | Set.member oid held -> minted eff (pricedAtManaCost keyword)
        _ -> []
      minted eff keyword
        | mintsPaidStatics (isFrom eff) keyword oid gs = fmap ((,) (ContinuousEffect.timestamp eff)) (Keyword.mintedStaticAbilitiesOf (Set.singleton keyword))
        | otherwise = []
      isFrom eff which = case which of
        KeywordInstance.Own _ -> False
        KeywordInstance.Granted src ts _ -> src == ContinuousEffect.source eff && ts == ContinuousEffect.timestamp eff
      pricedAtManaCost keyword =
        let current = Keyword.withCost keyword (Just (copiableCharacteristics oid gs))
         in case Object.castUsing =<< Game.lookupObject oid gs of
              Just paid | Keyword.familyOf paid == Keyword.familyOf current -> paid
              _ -> current
      stickered = case Game.lookupObject oid gs of
        Just obj
          | not (Seq.null (Object.stickers obj)) ->
              do
                placement <- Foldable.toList (Object.stickers obj)
                Just (StickerContent.Ability sticker) <- [Game.stickerContent (StickerPlacement.sticker placement) gs]
                GrantedAbility.Static sa <- AbilitySticker.abilities sticker
                pure (StickerPlacement.timestamp placement, sa)
        _ -> []
   in case Foldable.concatMap grant (StoredEffects.continuousEffects (GameState.stored gs)) <> stickered of
        [] -> []
        grants -> List.sortOn fst grants

-- CR 116.2 / 707.2a: the special actions this object's copiable rules text
-- grants
-- (data/scenarios/special-action/cr-707-2a-a-copy-of-the-arbiter-*.json).
-- CR 116.2e's discard is asked of this too, of a card in HAND.
copiableSpecialActionsOf :: ObjectId.ObjectId -> GameState.GameState -> [SpecialAction.SpecialAction (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
copiableSpecialActionsOf carrier gs =
  case carriedOrFaceOf carrier gs of
    Right snapshot -> PC.specialActions snapshot
    Left printed -> foldMap Face.specialActions printed

-- CR 613.11 / 707.2a: the rule-affecting ability families this object's
-- copiable rules text gives it.
--
-- THE reader for every gatherer module, through
-- Parun.Engine.Projection.ruleAbilitiesOf. A merged permanent answers with
-- every component's (CR 702.140e, 731.2a), folded into the snapshot; walking
-- the components' printed faces here would get a component that was itself a
-- copy wrong
-- (data/scenarios/mutate/cr-702-140e-a-silent-arbiter-under-a-cubwarden-still-holds-alice-to-one-attacker.json).
--
-- Copiable text only: what a layer-6 grant gave the object is
-- Parun.Engine.Projection.grantedRuleAbilities.
copiableRuleAbilitiesOf :: ObjectId.ObjectId -> GameState.GameState -> RuleAbilities.RuleAbilities
copiableRuleAbilitiesOf carrier gs =
  case carriedOrFaceOf carrier gs of
    Right snapshot -> PC.ruleAbilities snapshot
    Left printed -> foldMap Face.ruleAbilities printed

-- CR 208.2 / 604.3: the card's characteristic-defining P/T, with the printed
-- star resolved to what the CDA counts. Nothing unless the card declares a CDA

-- * and* has a printed power and toughness box (CR 208.1) for the star to sit

-- in.
--
-- PER BOX: CR 709.4c's combined view of a split card can hold one half's
-- ability in each (Parun.Engine.Card.definedBox).
seedCharacteristicPT :: Face.Face Card.Type.Card -> Maybe CharacteristicPT.CharacteristicPT
seedCharacteristicPT face =
  case (Face.characteristicPT face, Face.power face, Face.toughness face) of
    (Just star, Just (Power.MkPower p), Just (Toughness.MkToughness t)) ->
      Just
        CharacteristicPT.MkCharacteristicPT
          { CharacteristicPT.power = Star.substituteStar (CharacteristicPT.power star) p,
            CharacteristicPT.toughness = Star.substituteStar (CharacteristicPT.toughness star) t
          }
    _ -> Nothing

-- CR 406.3a / 613.1: an object with no characteristics at all: an ability on
-- the stack, which has no card behind it, or a card hidesCharacteristics hides.
noCharacteristics :: PC.ProjectedCharacteristics
noCharacteristics =
  PC.MkProjectedCharacteristics
    { PC.names = Set.empty,
      PC.supertypes = Set.empty,
      PC.keywords = Map.empty,
      PC.colors = Set.empty,
      PC.underlyingColors = Set.empty,
      PC.strippedColors = Set.empty,
      PC.damageColors = Nothing,
      PC.manaCost = Nothing,
      -- CR 202.3a all the same: an ability on the stack is an OBJECT
      -- (CR 109.1). CR 603.3's "no other characteristics" does not take it
      -- back: CR 109.3 lists mana COST as a characteristic and not mana value
      -- (Parun.CounterspellSpec's Synthetic Weigh the Trigger group).
      PC.manaValue = Just 0,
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
      PC.cardTypes = Set.empty,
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
      PC.spell = Face.defaultSpell,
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

-- CR 202.3e: on the stack each {X} in the mana cost counts the announced X
-- (CR 107.3a), where baseCharacteristics counted 0, and so does a printed
-- loyalty of X (CR 107.3i). Applied as the layer fold takes the copiable values
-- up (Projection.projectDecidingFrom), so every layer's filter reads X, and
-- never to copiableCharacteristics itself, so a snapshot holds none: a spell
-- copy counts the X in its own bindings (CR 707.10), and a permanent counts
-- none. A spell that announced no X counts 0 (CR 107.3b;
-- keyword-trigger/cr-202-3e-*,
-- cast-permission/cr-601-2e-an-announced-x-that-leaves-the-spell-even-takes-the-cast-back).
--
-- So does a card being cast (Game.beingCast), still in its old zone on a gate's
-- board that binds the X it asks about, since CR 601.2f totals the cost of the
-- spell
-- (spoils-of-war-at-mana-value-5-is-offered-for-spectacle-mage-s-reduced-cost).
--
-- The zone gate is a regression fence: CR 400.7's new incarnation clears the
-- bindings off the stack.
withAnnouncedX :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
withAnnouncedX oid gs pc = case Game.lookupObject oid gs of
  Just object
    | Game.zoneOf oid gs == Just Zone.Stack || Game.beingCast gs oid,
      Just x <- Binding.amountOf Binding.variableX (Object.bindings object) ->
        pc
          { PC.manaValue = fmap (+ toInteger x * maybe 0 Quantity.variablesOf (PC.manaCost pc)) (PC.manaValue pc),
            -- CR 107.3i: a printed loyalty of X is the spell's X.
            PC.loyalty = fmap (\loyalty -> case loyalty of Loyalty.Variable -> Loyalty.Literal x; Loyalty.Literal n -> Loyalty.Literal n; Loyalty.Star -> Loyalty.Star) (PC.loyalty pc)
          }
  _ -> pc

-- CR 702.47c: the rules text of the cards spliced onto a spell, its keywords
-- and its words, is the spell's too. Applied where withAnnouncedX is, ahead of
-- every layer, so a text change and an ability loss reach them; a copy has its
-- own Object.spliced (CR 707.10).
withSplicedText :: ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
withSplicedText oid gs pc = case Game.lookupObject oid gs of
  Just object
    | faces@(_ : _) <- Game.splicedFaces object gs ->
        pc
          { PC.keywords = Map.unionWith (+) (PC.keywords pc) (Game.splicedKeywords object gs),
            PC.oracleText = joinedText (PC.oracleText pc : fmap RulesText.ofFace faces)
          }
  _ -> pc

-- CR 207.1: several rules texts as one, a text to a line.
joinedText :: [Text.Text] -> Text.Text
joinedText = Text.intercalate (Text.singleton '\n') . filter (not . Text.null)

-- CR 406.3a / 121.8: is this a card exiled face down, or one kept face down in
-- the hand it was drawn into, which has no characteristics?
hidesCharacteristics :: ObjectId.ObjectId -> GameState.GameState -> Bool
hidesCharacteristics oid gs = Foldable.any Object.exiledFaceDown (Game.lookupObject oid gs) || Game.keptFaceDown oid gs

-- Printed characteristics before any effect: CR 613.1's starting point.
-- `printed` is Game.faceOf's answer for `oid`.
baseCharacteristics :: Maybe (Face.Face Card.Type.Card) -> ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
baseCharacteristics printed oid gs = case printed of
  Nothing -> noCharacteristics
  -- CR 406.3a: the card behind one exiled face down is read only by the readers
  -- the rules entitle (Parun.Engine.Cast's offer of a permitted play,
  -- Projection.projectShown's look), never this projection. Not Object.facing,
  -- which is CR 708's face-down PERMANENT (CR 110.5d).
  --
  -- CR 121.8: Parun.Engine.Cost's discardCandidates reads this seam, which bars
  -- the card from a cost that asks for characteristics and not from a plain
  -- "discard a card".
  Just _ | hidesCharacteristics oid gs -> noCharacteristics
  Just face ->
    -- CR 719.3b / 719.5: withPrototype rewrites exactly the characteristics the
    -- rule names, outside the record, so everything the seed builds is the
    -- printed value.
    --
    -- The face and its type line forced, so that a field read straight off
    -- either is that field and not a thunk of it.
    seq (Face.typeLine face) . withPrototype oid gs face $
      -- The seed predates every layer, so it can describe no object: every view
      -- is Nothing. That silences the printed box's board-reading shapes only
      -- where they go through this view at all: a Count over a Scope.InHistory
      -- snapshot or a Scope.OverPlayers player would read LIVE state here. What
      -- keeps both out is CR 208.1 / 208.2: a printed box is a number or a star
      -- (Parun.EffectLintSpec's "every printed power and toughness box"). A
      -- MINTED face may print a computed box (CR 111.3), which
      -- Resolve.bakeTokenCharacteristics stamps into a Literal, undeterminable
      -- ones included, so the only quantity that reaches this seed from a token
      -- is CR 208.2's star
      -- (data/scenarios/count/cr-208-2a-with-no-creatures-x-is-0-and-the-anthem-s-1-1-is-what-the-0-0-ooze-sur.json).
      let seedViewOf = const Nothing
          seedContext = SourceContext.sourceContext seedViewOf gs (controllerOf oid gs) oid
          -- Quantity.evaluate, not Quantity.determine: CR 208.2a's "use 0
          -- instead" belongs to a CDA, so a printed star with none behind it is
          -- Nothing. One with a CDA is filled at layer 7a.
          seedPower = case Face.power face of
            Nothing -> Nothing
            Just (Power.MkPower q) -> Quantity.evaluate seedViewOf seedContext gs oid q
          seedToughness = case Face.toughness face of
            Nothing -> Nothing
            Just (Toughness.MkToughness q) -> Quantity.evaluate seedViewOf seedContext gs oid q
       in PC.MkProjectedCharacteristics
            { -- CR 709.4a: Game.namesOf decides which halves show, which `face`
              -- cannot carry.
              PC.names = Game.namesOf oid gs,
              PC.supertypes = TypeLine.supertypes (Face.typeLine face),
              -- CR 702 / 707.2: the printed count is a copiable value. Layer 6
              -- adds to it (Parun.KeywordTriggerSpec's Cascade group).
              PC.keywords = Face.keywords face,
              PC.colors = printedColorsOf face,
              PC.underlyingColors = underlyingColorsWithCost face (Face.manaCost face),
              PC.strippedColors = strippedColorsWithCost (Game.isToken oid gs) face (Face.manaCost face),
              PC.damageColors = Nothing,
              -- CR 202.1. `face` rather than Game.manaCostFacesOf below:
              -- CR 712.6d lends a transformed permanent its front face's mana
              -- VALUE and not its cost, and CR 202.3c's melded sum is a number
              -- no single cost states. None face down (CR 708.2a).
              PC.manaCost = Face.manaCost face,
              -- CR 202.3. Game.manaCostFacesOf rather than `face`: CR 712.6d
              -- reads a transformed permanent's mana value off its FRONT face's
              -- cost, and CR 708.2a's face-down face has no mana cost. SUMMED
              -- for CR 202.3c's melded permanent. An object with no card behind
              -- it never arrives here, so an empty Seq is a printing the game
              -- does not know (Game.frontFaceOfPrinting).
              PC.manaValue = case Game.manaCostFacesOf oid gs of
                faces | Seq.null faces -> Nothing
                faces -> Just (Foldable.sum (fmap Quantity.manaValueOf faces)),
              PC.power = seedPower,
              PC.toughness = seedToughness,
              PC.basePower = seedPower,
              PC.baseToughness = seedToughness,
              PC.printedPower = seedPower,
              PC.printedToughness = seedToughness,
              -- CR 306.5a: a literal number or X, copied through rather than
              -- evaluated.
              PC.loyalty = Face.loyalty face,
              -- CR 310.4a: copied through too.
              PC.defense = Face.defense face,
              -- Alchemy's; Modification.Intensify adds to it before the layers.
              PC.intensity = fmap toInteger (Face.startingIntensity face),
              PC.characteristicPT = seedCharacteristicPT face,
              PC.cardTypes = TypeLine.types (Face.typeLine face),
              PC.subtypes = Set.fromList (TypeLine.subtypes (Face.typeLine face)),
              PC.printedSubtypes = TypeLine.subtypes (Face.typeLine face),
              -- CR 604.1 / 613.10: no layer-6 removal empties these two, whose
              -- readers gate them. In the SEED because rules text is copiable
              -- (CR 707.2), so a copied permanent's static and player abilities
              -- are where staticAbilitiesOf and Parun.Engine.PlayerEffect find
              -- them (CR 707.2a).
              PC.staticAbilities = Face.staticAbilities face,
              PC.playerAbilities = Face.playerAbilities face,
              PC.grantedPlayerAbilities = [],
              PC.grantedStaticAbilities = [],
              PC.grantedRuleAbilities = mempty,
              PC.storedStaticAbilities = [],
              PC.storedRuleAbilities = mempty,
              -- CR 116.2 / 707.2a: likewise.
              PC.specialActions = Face.specialActions face,
              PC.activatedAbilities = Face.activatedAbilities face,
              PC.replacementEffects = Face.replacementEffects face,
              PC.triggeredAbilities = Face.triggeredAbilities face,
              -- CR 707.2: rules text, so copiable, for enchant's reason below.
              PC.delayedAbilities = Face.delayedAbilities face,
              -- CR 702.5a's printed instances. In the SEED rather than folded
              -- in later, so they ride copiableCharacteristics (CR 707.2); a
              -- granted instance is not copiable precisely because
              -- applyModification writes it after the seed. Read off `face`, so
              -- CR 708.2a's face-down substitution leaves a face-down permanent
              -- with none.
              PC.enchant = Face.enchant face,
              -- CR 601.3: in the seed for enchant's reason, so a granted one is
              -- not copiable.
              PC.castingPermissions = Face.castingPermissions face,
              -- CR 613.11: off `face` and copiable for enchant's reason, which
              -- carries them to a copy and, through withMergedAbilities below,
              -- to a merged permanent (CR 702.140e).
              PC.ruleAbilities = Face.ruleAbilities face,
              PC.lostAbilities = Set.empty,
              PC.lostRulesText = False,
              PC.barredKeywords = Set.empty,
              PC.barredAbilities = Set.empty,
              -- CR 707.2: what Vecna's text records, so a copy has it too.
              PC.lentKeywords = Face.lentKeywords face,
              PC.hasFullText = False,
              PC.wordChanges = [],
              PC.textChangedKeywords = Map.empty,
              PC.rewordedKeywords = Map.empty,
              PC.combatDamageAmounts = Set.empty,
              PC.combatDamageOptions = Map.empty,
              PC.controllerGrants = Set.empty,
              -- CR 701.15b: goaded is not a copiable value.
              PC.goadedBy = Set.empty,
              PC.tapCounts = Map.empty,
              PC.loyaltyMeasure = Nothing,
              PC.loyaltyCount = Nothing,
              PC.countersExchanged = False,
              PC.lethalDamage = Set.empty,
              PC.notesExiled = False,
              PC.cantBeGoaded = False,
              -- CR 707.2: copiable, so a card carrying a copy stamp or a
              -- conjured duplicate's values is cast with them
              -- (Game.castingFaceOf).
              PC.castingCosts = Face.castingCosts face,
              PC.castingRestrictions = Face.castingRestrictions face,
              PC.actsBeforeGame = Card.actsBeforeGame face,
              PC.grantedCostReductions = [],
              PC.costIncreases = [],
              PC.setManaCost = Nothing,
              PC.grantedAlternativeCosts = [],
              PC.grantedSpendManaAsThough = [],
              -- CR 709.5 / 709.5b: the halves this object has, which `face`
              -- cannot carry. Game.halvesOf reads the copy snapshot first, so a
              -- copy of a copy of a Room goes on carrying the doors.
              PC.halves = Game.halvesOf oid gs,
              -- A copy effect's exceptions arrive with its stamp, and
              -- copiableCharacteristics re-applies them over this seed.
              PC.exceptions = [],
              -- Likewise for a merge's grafts.
              PC.mergedDonors = [],
              -- CR 723.2b: the prepare spell this object has, which `face`
              -- cannot carry (CR 723.4). Game.prepareSpellOf reads the copy
              -- snapshot first, for halves' reason.
              PC.prepare = Game.prepareSpellOf oid gs,
              -- CR 716.2b / 721.2b: prepare's reason.
              PC.alternativeSpell = Game.alternativeSpellOf oid gs,
              -- CR 719.4: withPrototype overrides it.
              PC.prototyped = False,
              -- CR 707.2: copiable, for enchant's reason.
              PC.spell = Face.spell face,
              -- CR 113.6g / 707.2: copiable, for enchant's reason
              -- (data/scenarios/transcantation).
              PC.counterability = Face.counterability face,
              PC.copyability = Face.copyability face,
              -- CR 207.5: printed rules text (CR 613.1), so copiable for
              -- enchant's reason (data/scenarios/copy's "a Vesuva copying a
              -- Cryptic Spires").
              PC.circled = Game.circledOf oid gs,
              PC.textSymbols = foldMap (Set.fromList . ManaSymbolText.textSymbols) (Face.oracleText face),
              PC.textNumerals = foldMap Numeral.inText (Face.oracleText face),
              PC.boxNumerals = Numeral.inBoxes face,
              -- CR 607.2p: copiable, for enchant's reason.
              PC.characteristicColors = Face.characteristicColors face,
              -- CR 707.2: copiable.
              PC.countsAsNamedFor = Face.countsAsNamedFor face,
              PC.countsAsCreatures = Face.countsAsCreatures face,
              PC.oracleText = RulesText.ofFace face,
              -- CR 707.3: stamped by Parun.Engine.Event.Copy.copiedSnapshot. A
              -- printed flip card's alternative half is its card's, read at
              -- Game.resolveFaceFor.
              PC.flipped = Nothing
            }

-- CR 719.3b: a prototyped object's power, toughness, mana cost and colours,
-- swapped into the seed and nothing else (CR 719.5).
--
-- IN THE SEED, so they are copiable values (CR 719.2a) and a Clone, whose own
-- Object.prototyped is False, reads them frozen (CR 719.3d). A copy of the
-- SPELL carries Object.prototyped instead (CR 719.3c;
-- data/scenarios/prototype's "a copy of the prototyped spell is a white 2/2").
--
-- PC.prototyped is set here too, so a record taken of this object's values (an
-- event snapshot, Count.viewOfSnapshot) says so: a regression fence for
-- snapshots alone, since a copy's answer (CR 719.3d) comes from
-- Parun.Engine.Event.Copy.copiedReading.
--
-- CR 719.4 is not re-asked here: Object.prototyped is stamped only as the card
-- is cast (stampPrototyped below) and survives only the stack-to-battlefield
-- move (Parun.Engine.Event.Core.changeZoneWithCause).
--
-- The FIRST inset frame: CR 719.1 gives a card only one.
withPrototype :: ObjectId.ObjectId -> GameState.GameState -> Face.Face Card.Type.Card -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
withPrototype oid gs face pc = case Game.lookupObject oid gs of
  Just object
    | Object.prototyped object,
      frame : _ <- Keyword.prototypes (Face.keywordSet face) ->
        -- CR 202.2 with rule 719.3b's second sentence. A colour indicator is a
        -- separate characteristic (CR 204.2) that rule 719.3b does not name, so
        -- it survives.
        (inPrototypeFrame frame pc)
          { PC.colors = colorsWithCost face (Just (Prototype.cost frame)),
            PC.underlyingColors = underlyingColorsWithCost face (Just (Prototype.cost frame)),
            PC.strippedColors = strippedColorsWithCost (Game.isToken oid gs) face (Just (Prototype.cost frame))
          }
  _ -> pc

-- CR 719.3b: a record with the inset frame's mana cost, power and toughness,
-- and with that cost's colours in place of its own cost's.
inPrototypeFrame :: Prototype.Prototype -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
inPrototypeFrame frame pc =
  (withManaCost (Prototype.cost frame) pc)
    { PC.power = Just (Prototype.power frame),
      PC.toughness = Just (Prototype.toughness frame),
      PC.basePower = Just (Prototype.power frame),
      PC.baseToughness = Just (Prototype.toughness frame),
      PC.printedPower = Just (Prototype.power frame),
      PC.printedToughness = Just (Prototype.toughness frame),
      PC.boxNumerals = Numeral.inInteger (Prototype.power frame) <> Numeral.inInteger (Prototype.toughness frame),
      PC.prototyped = True
    }

-- CR 202.1 / 202.2 / 202.3: a record with this mana cost in place of its own,
-- and that cost's mana value and colours.
withManaCost :: ManaCost.ManaCost -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
withManaCost cost pc =
  let recolored colors = Set.union (Set.difference colors (manaCostColors (PC.manaCost pc))) (manaCostColors (Just cost))
   in pc
        { PC.manaCost = Just cost,
          PC.manaValue = Just (Quantity.manaCostValue cost),
          PC.colors = recolored (PC.colors pc),
          PC.underlyingColors = recolored (PC.underlyingColors pc),
          PC.strippedColors = recolored (PC.strippedColors pc)
        }

-- Modification.SetManaCost over the accumulator: withManaCost, recorded for
-- statedCost. A land with no mana cost gains none, so only a mana value it takes
-- from another face's cost (CR 202.3b) moves.
withManaCostSet :: ManaCost.ManaCost -> ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
withManaCostSet cost oid gs pc
  | Maybe.isJust (PC.manaCost pc) || Set.notMember CardType.Land (PC.cardTypes pc) = (withManaCost cost pc) {PC.setManaCost = Just cost}
  | Foldable.any (Maybe.isJust . Face.manaCost) (Game.manaCostFacesOf oid gs) = pc {PC.manaValue = Just (Quantity.manaCostValue cost), PC.setManaCost = Just cost}
  | otherwise = pc {PC.setManaCost = Just cost}

-- CR 719.3: record that this card is cast as a prototyped spell, which
-- withPrototype reads. A card that carries copiable values other than its
-- printing's (Game.copyStampOf) has its frame among them (CR 719.2a), so those
-- are restamped in the frame. The restamp is a binding: a later copy effect
-- replaces it (CR 707.2), and leaving the battlefield ends it (CR 719.4),
-- uncovering Object.duplicate
-- (cr-719-2a-a-duplicate-of-a-clone-of-blitz-automaton-is-cast-prototyped).
-- Idempotent, a gate's board and the cast itself each stamping it.
stampPrototyped :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stampPrototyped oid gs =
  let restamped object = case Game.copyStampOf object of
        Just stamp
          | frame : _ <- Keyword.prototypes (Map.keysSet (PC.keywords stamp)) ->
              Binding.setOwnCopy (inPrototypeFrame frame stamp) (Object.bindings object)
        _ -> Object.bindings object
      stamped object = object {Object.prototyped = True, Object.bindings = restamped object}
   in gs {GameState.objects = Map.adjust stamped oid (GameState.objects gs)}

-- CR 702.140e / 731.2a: the copiable values a MERGE leaves. `base` is the
-- topmost side's record and `donor` the other's, whose abilities are folded in;
-- which is which is CR 702.140c's choice, made by
-- Parun.Engine.Event.Merge.merge.
--
-- OVER RECORDS rather than printed faces, each at LAYER 1a, so a component that
-- was itself a copy or merged contributes those values (CR 707.2a). STAMPED at
-- the merge rather than derived, since CR 731.2a fixes its timestamp then: an
-- EARLIER copy effect on the target loses to it, a LATER one wins by
-- re-stamping. The permanent's own TIMESTAMP is untouched (CR 731.2c): a new
-- one would reorder every layer already on it.
--
-- The ability fields and no other, beside the colours a colour-defining one
-- gives and the record of the graft (PC.mergedDonors). PC.characteristicPT is
-- an ability field: CR 604.3 makes a power-and-toughness CDA an ability, and
-- rule 731.2a's topmost box is only the copiable value layer 7a then overrides
-- (CR 613.4a):
-- docs/decisions/whether-an-ability-a-merge-grafts-is-still-characteristic-defining.md
-- (data/scenarios/mutate/cr-702-140e-a-cubwarden-merged-over-or-under-tarmogoyf-keeps-its-power-and-tough.json).
--
-- A face-down component that stays face down under a face-up topmost one
-- (CR 731.2e) contributes its face-down characteristics instead (CR 708.2).
--
-- CR 731.2h's flip component arrives here already read the way that rule asks
-- for: merge folds a SECOND result out of both sides' flipped records.
withMergedAbilities :: PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
withMergedAbilities donor base =
  let characteristicColors = PC.characteristicColors base <> PC.characteristicColors donor
   in base
        { -- A rebuild of the base's halves re-grafts it
          -- (copiableCharacteristics).
          PC.mergedDonors = PC.mergedDonors base <> [donor],
          -- CR 702.1: the map counts instances, so a component carrying a
          -- keyword the topmost one also has contributes a second.
          PC.keywords = Map.unionWith (+) (PC.keywords base) (PC.keywords donor),
          -- (cubwarden-mutated-over-the-book-of-vile-darkness-s-vecna-has-its-lent-prowess)
          PC.lentKeywords = PC.lentKeywords base <> PC.lentKeywords donor,
          PC.staticAbilities = PC.staticAbilities base <> PC.staticAbilities donor,
          PC.playerAbilities = PC.playerAbilities base <> PC.playerAbilities donor,
          PC.specialActions = PC.specialActions base <> PC.specialActions donor,
          PC.activatedAbilities = PC.activatedAbilities base <> PC.activatedAbilities donor,
          PC.replacementEffects = PC.replacementEffects base <> PC.replacementEffects donor,
          PC.triggeredAbilities = PC.triggeredAbilities base <> PC.triggeredAbilities donor,
          -- Left-biased: CR 731.2a's tie-break between two components naming
          -- one.
          PC.delayedAbilities = Map.union (PC.delayedAbilities base) (PC.delayedAbilities donor),
          PC.enchant = PC.enchant base <> PC.enchant donor,
          -- With the abilities they are written in.
          PC.textSymbols = Set.union (PC.textSymbols base) (PC.textSymbols donor),
          PC.textNumerals = Set.union (PC.textNumerals base) (PC.textNumerals donor),
          PC.castingPermissions = PC.castingPermissions base <> PC.castingPermissions donor,
          -- CR 613.11's families, through Parun.Types.RuleAbilities' Semigroup,
          -- so a new family cannot be added and left out here.
          PC.ruleAbilities = PC.ruleAbilities base <> PC.ruleAbilities donor,
          -- One box, so at most one side may carry one: the mutating spell's
          -- never does (MTGJSON of 2026-08-23, cards with mutate and a * in
          -- either box, no hit). Base first is arbitrary.
          PC.characteristicPT = Foldable.asum [PC.characteristicPT base, fmap (definedOver base) (PC.characteristicPT donor)],
          -- CR 604.3 / 607.2p: a component's colour-defining ability, its
          -- choice read off the commander card among them
          -- (Commander.chosenColorOf;
          -- cr-702-140e-a-gemrazer-over-a-transguild-courier-is-all-colors).
          PC.characteristicColors = characteristicColors,
          PC.colors = definedColorsOr Nothing (PC.underlyingColors base) characteristicColors,
          PC.countsAsNamedFor = Set.union (PC.countsAsNamedFor base) (PC.countsAsNamedFor donor),
          -- Base first is arbitrary: one card has such an ability.
          PC.countsAsCreatures = Foldable.asum [PC.countsAsCreatures base, PC.countsAsCreatures donor],
          PC.oracleText = joinedText [PC.oracleText base, PC.oracleText donor],
          -- CR 702.140e / 118.8 / 118.9: a cost line in a component's rules
          -- text is one of its abilities too, so a duplicate of the merged
          -- permanent owes every component's (data/scenarios/conjure's "a
          -- duplicate of a mutated Headless Skaab").
          PC.castingCosts = PC.castingCosts base <> PC.castingCosts donor,
          PC.castingRestrictions = PC.castingRestrictions base <> PC.castingRestrictions donor,
          PC.actsBeforeGame = PC.actsBeforeGame base || PC.actsBeforeGame donor
        }

-- A host's "When this creature enters" abilities, each with its place among its
-- triggered ones.
hostAbilities :: PC.ProjectedCharacteristics -> [(Int, TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
hostAbilities = filter ((== TriggerCondition.Enters EntersTrigger.defaultValue) . TriggeredAbility.condition . snd) . zip [0 ..] . PC.triggeredAbilities

-- withMergedAbilities for augment: `donor` is the host and `base` the card
-- combined with it, which covers the host's supertypes, card types and the
-- first word of its name.
-- docs/decisions/what-a-host-and-its-augment-card-become.md
--
-- The card's half of an ability takes the body of the host's "When this
-- creature enters", which goes. A host with no such ability leaves no ability
-- of the half. `nth` picks among hostAbilities, two hosts combined having one
-- each.
withAugment :: Int -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
withAugment nth donor base =
  let taken = Maybe.listToMaybe (drop nth (hostAbilities donor))
      kept = fmap snd (filter ((/= fmap fst taken) . Just . fst) (zip [0 ..] (PC.triggeredAbilities donor)))
      body = fmap (TriggeredAbility.modal . snd) taken
      completed half = if isHalf half then body else Just half
      summed box = case (box donor, box base) of
        (Just x, Just y) -> Just (x + y)
        (x, y) -> Foldable.asum [x, y]
      colored = Set.union (PC.underlyingColors donor) (PC.underlyingColors base)
      uncovered = Text.drop 1 . Text.dropWhile (/= ' ')
      spaced left right = if Text.null right || Text.isSuffixOf (Text.pack "-") left then left <> right else left <> Text.pack " " <> right
      renamed hostName = Set.map (\name -> CardName.MkCardName (spaced (CardName.unwrap name) (uncovered (CardName.unwrap hostName)))) (PC.names base)
   in withMergedAbilities
        donor {PC.triggeredAbilities = kept}
        base
          { PC.names = if Set.null (PC.names donor) then PC.names base else foldMap renamed (PC.names donor),
            PC.subtypes = Set.union (PC.subtypes base) (PC.subtypes donor),
            PC.printedSubtypes = ListUtils.nubOrd (PC.printedSubtypes base <> PC.printedSubtypes donor),
            PC.underlyingColors = colored,
            PC.strippedColors = Set.union (PC.strippedColors donor) (PC.strippedColors base),
            PC.manaCost = PC.manaCost donor,
            PC.manaValue = PC.manaValue donor,
            PC.power = summed PC.power,
            PC.toughness = summed PC.toughness,
            PC.basePower = summed PC.basePower,
            PC.baseToughness = summed PC.baseToughness,
            PC.printedPower = summed PC.printedPower,
            PC.printedToughness = summed PC.printedToughness,
            PC.boxNumerals = Set.union (PC.boxNumerals base) (PC.boxNumerals donor),
            PC.activatedAbilities = Maybe.mapMaybe (\ability -> fmap (\modal -> ability {ActivatedAbility.modal = modal}) (completed (ActivatedAbility.modal ability))) (PC.activatedAbilities base),
            PC.triggeredAbilities = Maybe.mapMaybe (\ability -> fmap (\modal -> ability {TriggeredAbility.modal = modal}) (completed (TriggeredAbility.modal ability))) (PC.triggeredAbilities base)
          }

-- Combining two cards, or copying several creatures as one: `base` and `donor`
-- as one creature with the sizes, names, types, mana costs and text boxes of
-- both.
-- docs/decisions/what-two-creature-cards-combined-into-one-become.md
--
-- PC.power and its siblings hold the numbers alone and PC.characteristicPT the
-- sum each defined box reads (totalPT), so losing a side's defining ability
-- leaves the other side's number (CR 613.4a).
--
-- Not implemented: two sides' as-enters choices, and the cards two sides
-- exiled, are not kept apart for each side's own abilities (CR 607.2) (#16954).
withTotal :: PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
withTotal donor base =
  let oneOf box = Foldable.asum [box base, box donor]
      summed :: (Num n) => (PC.ProjectedCharacteristics -> Maybe n) -> Maybe n
      summed box = case (box base, box donor) of
        (Just x, Just y) -> Just (x + y)
        _ -> oneOf box
      plain pc = pc {PC.flipped = Nothing}
      flippedOf pc = Maybe.fromMaybe (plain pc) (PC.flipped pc)
      -- CR 731.2h: one status for the whole creature, so a side with nothing to
      -- flip stays as it is.
      bothFlipped = withTotal (flippedOf donor) (flippedOf base) <$ Foldable.asum [PC.flipped base, PC.flipped donor]
      total = totalPT base donor . withMergedAbilities (plain (NamesApart.namesApart base donor))
      added =
        base
          { PC.names = Set.union (PC.names base) (PC.names donor),
            PC.supertypes = Set.union (PC.supertypes base) (PC.supertypes donor),
            PC.cardTypes = Set.union (PC.cardTypes base) (PC.cardTypes donor),
            PC.subtypes = Set.union (PC.subtypes base) (PC.subtypes donor),
            PC.printedSubtypes = ListUtils.nubOrd (PC.printedSubtypes base <> PC.printedSubtypes donor),
            PC.underlyingColors = Set.union (PC.underlyingColors base) (PC.underlyingColors donor),
            PC.strippedColors = Set.union (PC.strippedColors base) (PC.strippedColors donor),
            PC.manaCost = fmap ManaCost.MkManaCost (fmap ManaCost.unwrap (PC.manaCost base) <> fmap ManaCost.unwrap (PC.manaCost donor)),
            PC.manaValue = summed PC.manaValue,
            PC.power = summed PC.power,
            PC.toughness = summed PC.toughness,
            PC.basePower = summed PC.basePower,
            PC.baseToughness = summed PC.baseToughness,
            PC.printedPower = summed PC.printedPower,
            PC.printedToughness = summed PC.printedToughness,
            PC.boxNumerals = Set.union (PC.boxNumerals base) (PC.boxNumerals donor),
            PC.loyalty = oneOf PC.loyalty,
            PC.defense = oneOf PC.defense,
            PC.intensity = summed PC.intensity,
            PC.prepare = oneOf PC.prepare,
            PC.alternativeSpell = oneOf PC.alternativeSpell,
            PC.prototyped = PC.prototyped base || PC.prototyped donor,
            PC.circled = Set.union (PC.circled base) (PC.circled donor)
          }
   in (total added) {PC.flipped = bothFlipped}

-- CR 208.2a: the boxes of withTotal's two sides added up, where either side
-- defines its own: a defined box is its definition and any other its number.
totalPT :: PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
totalPT base donor pc =
  let side number box x = maybe (Quantity.Type.Literal (Maybe.fromMaybe 0 (number x))) box (PC.characteristicPT x)
      added number box = Quantity.Type.Arithmetic (Arithmetic.Plus (Plus.MkPlus (side number box base) (side number box donor)))
   in case (PC.characteristicPT base, PC.characteristicPT donor) of
        (Nothing, Nothing) -> pc
        _ -> pc {PC.characteristicPT = Just (CharacteristicPT.MkCharacteristicPT (added PC.power CharacteristicPT.power) (added PC.toughness CharacteristicPT.toughness))}

-- Two cards combined into one creature: a card with augment and a host as
-- augment combines them (Grusilda, Monster Masher's ruling, 2018-01-19), any
-- other two as withTotal does.
withCombined :: PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
withCombined donor base
  | augments base donor = withAugment 0 donor base
  | augments donor base = withAugment 0 base donor
  | otherwise = withTotal donor base

-- Is the first a card with augment for the second, a host, to take?
augments :: PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> Bool
augments card host = isUncombined card && isHost host

isHost :: PC.ProjectedCharacteristics -> Bool
isHost = Set.member (Supertype.Unlisted UnlistedSupertype.Host) . PC.supertypes

-- Augment: is this an ability's first half alone, "Whenever a nontoken creature
-- you control dies,"? It does nothing until a host gives it the rest.
-- (Parun.CardSpec's "a host and an augment card each have one half")
isHalf :: Modal.Type.Modal card ability -> Bool
isHalf modal = Foldable.all (Seq.null . Mode.clauses) (Modal.Type.modes modal) && Seq.null (Modal.Type.shared modal)

-- Augment: does this permanent have augment with nothing combined with it?
-- Asked of its half ability rather than of Source.OfMerge, so a copy of a
-- combined creature counts as combined.
isUncombined :: PC.ProjectedCharacteristics -> Bool
isUncombined pc =
  Foldable.any (\keyword -> Keyword.familyOf keyword == Just KeywordFamily.Augment) (Map.keys (PC.keywords pc))
    && (Foldable.any (isHalf . TriggeredAbility.modal) (PC.triggeredAbilities pc) || Foldable.any (isHalf . ActivatedAbility.modal) (PC.activatedAbilities pc))

-- CR 202.2 / 204.2 / 202.2b: an object's printed colours. No devoid here:
-- CR 702.114a makes it a CDA, which CR 613.3 puts at the start of layer 5
-- (applyColorDefining).
printedColorsOf :: Face.Face Card.Type.Card -> Set.Set Color.Color
printedColorsOf face = colorsWithCost face (Face.manaCost face)

-- printedColorsOf with `cost` in place of the printed mana cost. A
-- colour-defining ability overrides both (CR 604.3), read here for the readers
-- of the copiable colours; Projection.applyColorDefining reads it again at the
-- start of layer 5 (CR 613.3), and adds the chosen colour (CR 607.2p), which is
-- the object's and not its card's.
colorsWithCost :: Face.Face Card.Type.Card -> Maybe ManaCost.ManaCost -> Set.Set Color.Color
colorsWithCost face cost = maybe (underlyingColorsWithCost face cost) CharacteristicColors.colors (Face.characteristicColors face)

-- CR 202.2 / 204.2: colorsWithCost before any colour-defining ability, which is
-- what an object that loses one before layer 5 is left with.
underlyingColorsWithCost :: Face.Face Card.Type.Card -> Maybe ManaCost.ManaCost -> Set.Set Color.Color
underlyingColorsWithCost face cost = Set.union (Face.colorIndicator face) (manaCostColors cost)

-- | CR 604.3: the colours a colour-defining ability, if any, gives an object
-- whose others are `underlying`, given the colour chosen for it before the game.
-- One naming only a colour nobody chose does nothing (CR 607.5a).
definedColorsOr :: Maybe Color.Color -> Set.Set Color.Color -> Maybe CharacteristicColors.CharacteristicColors -> Set.Set Color.Color
definedColorsOr chosen underlying defined = case defined of
  Just ability | not (CharacteristicColors.chosen ability && Set.null (CharacteristicColors.colors ability) && Maybe.isNothing chosen) -> Commander.definedColors chosen ability
  _ -> underlying

-- CR 707.9d: colorsWithCost less the colour indicator and the colour-defining
-- ability, which a copy exception setting colours does not copy. A token's
-- indicator is kept: it holds the colours its creating effect stated
-- (CR 111.3), which The Jolly Balloon Man's ruling says a copy of the token
-- takes
-- (data/scenarios/the-jolly-balloon-man-copy-of-a-white-token-is-white-and-red.json).
strippedColorsWithCost :: Bool -> Face.Face Card.Type.Card -> Maybe ManaCost.ManaCost -> Set.Set Color.Color
strippedColorsWithCost token face cost
  | token = Set.union (Face.colorIndicator face) (manaCostColors cost)
  | otherwise = manaCostColors cost

-- CR 702.114a: the one place devoid is decided.
definesColorless :: (Keyword.Type.Keyword -> Bool) -> Bool
definesColorless holds = holds Keyword.Type.Devoid

-- CR 702.73a: the one place changeling is decided.
definesEveryCreatureType :: (Keyword.Type.Keyword -> Bool) -> Bool
definesEveryCreatureType holds = holds Keyword.Type.Changeling

-- CR 604.3a(1): the subtypes a characteristic-defining static ability defines;
-- none for any other ability. Parun.CardSpec's "a static ability is
-- characteristic-defining exactly" holds a flagged one to these arms.
definedSubtypes :: StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Type.Card) -> Set.Set Subtype.Type.Subtype
definedSubtypes ability =
  let writes modification = case modification of
        Modification.CreatureSubtype _ subtype -> Set.singleton subtype
        Modification.LandSubtype _ subtype -> Set.singleton subtype
        Modification.Subtype _ subtype -> Set.singleton subtype
        Modification.AddEverySubtype family -> Subtype.everyInFamily family
        _ -> Set.empty
   in if StaticAbility.characteristicDefining ability then foldMap writes (StaticAbility.modifications ability) else Set.empty

-- CR 113.6a / 604.3: a printed face's subtypes with what its own
-- characteristic-defining abilities add, changeling (CR 702.73a) among them,
-- for a card no CR 613 fold reaches.
definedSubtypesOf :: Face.Face Card.Type.Card -> Set.Set Subtype.Type.Subtype
definedSubtypesOf face =
  Set.unions
    [ Set.fromList (TypeLine.subtypes (Face.typeLine face)),
      if definesEveryCreatureType (\keyword -> Map.member keyword (Face.keywords face)) then Subtype.everyCreatureType else Set.empty,
      foldMap definedSubtypes (Face.staticAbilities face)
    ]

-- CR 202.1b: a land normally has no mana cost at all.
manaCostColors :: Maybe ManaCost.ManaCost -> Set.Set Color.Color
manaCostColors mc = case mc of
  Nothing -> Set.empty
  Just (ManaCost.MkManaCost symbols) -> Set.fromList (Foldable.concatMap ManaSymbolText.symbolColors symbols)

-- CR 113.6 / 614.12: the battlefield permanents whose static abilities FUNCTION
-- right now: everything on the battlefield, minus the permanents entering
-- beside the one whose entry loop is running (Scratch.enteringBeside), which
-- this engine has already materialized but the rules have not let in yet.
-- CR 614.12 admits only the entering permanent's own static abilities and
-- "continuous effects that already exist", and a sibling's are neither. Outside
-- an entry loop this is the battlefield.
--
-- Every walk that makes a permanent's own static ability a continuous effect
-- reads this, or a projection that suppressed a sibling's ability in one walk
-- and not the next would disagree with itself. Parun.Engine.Projection's
-- static-ability gather is the proven one (data/scenarios/replacement's
-- cr-614-12-a-wood-elemental-reanimated-beside-ashaya-*); anySetsLandSubtype
-- and controlGrants are regression fences.
--
-- Parun.Engine.Projection.replacementsAffecting does NOT narrow by it, whose
-- siblings Event.loop already drops by SOURCE (channel 2 of
-- applyReplacementsIn's note).
abilitySources :: GameState.GameState -> [ObjectId.ObjectId]
abilitySources gs = Set.toList (Set.difference (GameState.battlefield gs) (Scratch.enteringBeside (GameState.scratch gs)))

-- CR 614.17a / 614.17d: abilitySources without the entering permanents
-- themselves, for an effect on the game or on other objects: a choice made as a
-- permanent enters is made before it does (CR 614.12a), so its own ability is
-- no effect that already exists either. A regression fence: no permanent in
-- data/cards/ forbids players or other permanents what its own entry asks.
establishedSources :: GameState.GameState -> [ObjectId.ObjectId]
establishedSources gs = filter (\oid -> Map.notMember oid (Scratch.enteringSubjects (GameState.scratch gs))) (abilitySources gs)

-- CR 614.17d: is the "can't" effect one of the abilitySources makes over
-- `affected` in force? An entering permanent's own is only where it affects
-- that permanent alone
-- (counter-restriction/cr-614-17d-melira-persisting-enters-with-the-counter-her-own-ability-forbids,
-- counter-restriction/cr-614-17d-melira-s-keepers-persisting-refuse-the-counter-themselves).
prohibitionStands :: GameState.GameState -> ObjectId.ObjectId -> Affected.Affected -> Bool
prohibitionStands gs source affected =
  let confined = case affected of
        Affected.Matching filter_ -> Filter.confinedToSource filter_
        _ -> False
   in Map.notMember source (Scratch.enteringSubjects (GameState.scratch gs)) || confined

-- CR 113.6b: does this static ability function from `zone`? For a walk that HAS
-- a CR 113.6 default to fall back on. The hand and library walks ask
-- Projection.statesZone instead, having no default.
--
-- An EMPTY set is an ability that states no zone, and then CR 113.6's own
-- defaults stand. A stated set is CR 113.6b's "only", so it replaces those
-- defaults rather than adding to them.
--
-- Structural, and deliberately not a Condition: the "as long as" clause
-- (CR 611.3a) is asked of an ability some walk has already kept, so it could
-- narrow a gather but never widen one.
functionsFromZone :: Zone.Zone -> StaticAbility.StaticAbility card -> Bool
functionsFromZone zone sa =
  let zones = StaticAbility.functionsFrom sa
   in Set.null zones || Set.member zone zones

-- Projection.abilitiesGiven with the projection already in hand.
-- Count.abilitiesOf's roster narrowed by each ability's CR 604.2 grant: where
-- the object is, the grant must function (AbilityZone.grantFunctionsIn,
-- CR 113.6 / 113.6p / 702.178b) and its condition hold.
--
-- The gate's board comes in as a parameter: taking fullView here would not
-- terminate for a caller inside the fold, since it re-enters `gather` with no
-- memo and no descending bound.
abilitiesFromCharacteristics :: Count.ViewOf -> PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
abilitiesFromCharacteristics peers pc oid gs =
  let functions ability = maybe True (\zone -> AbilityZone.grantFunctionsIn (Vanguard.homeZoneOf oid gs) (PC.delayedAbilities pc) zone ability) (lastZoneOf oid gs)
      granted ability = functions ability && maybe True (grantHolds peers oid gs) (ActivatedAbility.condition ability)
   in filter granted (ungatedAbilitiesOf pc oid gs)

-- CR 611.3a / 608.2h: the "as long as" clauses among the roster above that do
-- not hold, filed in an object's LastKnown record as it ceases, since no board
-- is left afterwards to ask them against (Count.lastKnownView). Keyed by the
-- clause: the gate reads only the clause, the object and the board, so two
-- abilities sharing a clause share its answer.
lapsedGrantsOf :: Count.ViewOf -> PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Set.Set Condition.Type.Condition
lapsedGrantsOf peers pc oid gs =
  Set.fromList
    ( do
        ability <- ungatedAbilitiesOf pc oid gs
        Just cond <- [ActivatedAbility.condition ability]
        Monad.guard (not (grantHolds peers oid gs cond))
        pure cond
    )

-- The two above's roster before CR 604.2's gate. CR 804.2's for a creature on
-- the battlefield only (CR 109.2), or, for an id that has ceased, one whose
-- CR 608.2h record was filed there.
ungatedAbilitiesOf :: PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)]
ungatedAbilitiesOf pc oid gs = Count.abilitiesOf (Deploy.grants (maybe False (Count.deployIn gs) (lastZoneOf oid gs)) pc) pc

-- CR 611.3a, with the object's controller as CR 109.5's "you".
grantHolds :: Count.ViewOf -> ObjectId.ObjectId -> GameState.GameState -> Condition.Type.Condition -> Bool
grantHolds peers oid gs = Condition.holds peers (SourceContext.staticContext peers gs (controllerOf oid gs) oid) gs oid

-- CR 115.1: what a stack object TARGETS, read live off Object.bindings, so a
-- CR 115.7 change of target is seen at once.
--
-- RESTRICTED to the declared slots, because Parun.Engine.Binding.toRecipients
-- writes a recipient set for CR 115.10a's non-targets too (a paid slot, a drawn
-- pile). The declared slots are the chosen modes' (CR 700.2) under the instance
-- names Parun.Engine.Modal gives them, plus CR 303.4a's enchant slot for a
-- card-backed spell, by its reserved NAME rather than off the projection: a
-- bestowed grant (CR 702.103b) binds under the same name, and reading
-- `enchantOf` here would run a projection inside every view.
--
-- Empty for anything off the stack: a permanent's bindings are its own
-- resolution's.
--
-- Both the restriction and the zone guard are regression fences: no board in
-- the suite asks a target atom of a stack object with a non-target recipient
-- binding, or of a permanent carrying bindings.
targetsOfStackObject :: GameState.GameState -> ObjectId.ObjectId -> Set.Set Recipient.Recipient
targetsOfStackObject gs oid = Set.unions (Map.elems (targetSlotsOfStackObject gs oid))

-- CR 601.2c: how many targets the stack object above has, per slot rather than
-- unioned, so an object chosen by two instances of "target" counts twice.
targetCountOfStackObject :: GameState.GameState -> ObjectId.ObjectId -> Natural.Type.Natural
targetCountOfStackObject gs oid = Foldable.sum (fmap Natural.length (Map.elems (targetSlotsOfStackObject gs oid)))

-- The two above's shared read, by slot.
targetSlotsOfStackObject :: GameState.GameState -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
targetSlotsOfStackObject gs oid =
  let targetsOf obj
        | Object.zone obj /= Zone.Stack = Map.empty
        | otherwise =
            let bindings = Object.bindings obj
                chosen = Binding.modesOf bindings
                ofModal = Map.keysSet . Modal.modesTargetSlots chosen
                -- CR 303.4a's enchant slot and CR 702.140a's mutate slot are
                -- declared unconditionally: both are named by a RULE rather
                -- than by the face, so a face read cannot see them, and the
                -- restriction below drops either where the spell never filled
                -- it. CR 702.47d's spliced slots beside the face's own.
                ofFace face = Set.insert Card.mutateSlot (Set.insert Card.enchantSlot (Map.keysSet (Map.union (Card.modesTargetSlots chosen face) (Game.splicedTargetSlots obj gs))))
                declared = case Object.source obj of
                  Source.OfCard _ -> maybe Set.empty ofFace (spellFaceOf oid gs)
                  Source.OfSpellCopy _ -> maybe Set.empty ofFace (spellFaceOf oid gs)
                  -- Card-backed as the two arms above are: CR 723.3c's interned
                  -- one-faced prepare spell, or the card CR 707.12 copied.
                  Source.OfCardCopy _ -> maybe Set.empty ofFace (spellFaceOf oid gs)
                  Source.OfAbility src -> ofModal (ActivatedAbility.modal (ActivatedAbilitySource.ability src))
                  Source.OfTrigger src -> ofModal (TriggeredAbility.modal (TriggeredAbilitySource.ability src))
                  Source.OfInherentTrigger src -> ofModal (TriggeredAbility.modal (InherentTriggerSource.ability src))
                  Source.OfMeld _ -> Set.empty
                  Source.OfMerge _ -> Set.empty
                  Source.OfToken _ -> Set.empty
                  Source.OfEmblem _ -> Set.empty
                -- A "for each opponent" slot binds per-player copies
                -- (Modal.perPlayerSlot), each a target of its printed slot. A
                -- regression fence: no test asks a target atom of such an
                -- object.
                isDeclared slot _ = Set.member (maybe slot fst (Modal.perPlayerOf slot)) declared
             in Map.filterWithKey isDeclared (Binding.targetsOf bindings)
   in maybe Map.empty targetsOf (Game.lookupObject oid gs)

-- | The modal a stack object carries out: an ability's own, a spell's face's.
stackModal :: GameState.GameState -> ObjectId.ObjectId -> Maybe (Modal.Type.Modal Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
stackModal gs source = case fmap Object.source (Game.lookupObject source gs) of
  Just (Source.OfAbility src) -> Just (ActivatedAbility.modal (ActivatedAbilitySource.ability src))
  Just (Source.OfTrigger src) -> Just (TriggeredAbility.modal (TriggeredAbilitySource.ability src))
  Just (Source.OfInherentTrigger src) -> Just (TriggeredAbility.modal (InherentTriggerSource.ability src))
  _ -> fmap Face.spell (spellFaceOf source gs)

-- | CR 601.2b / 602.2b / 603.3c: the modes chosen for the stack object, sorted
-- as Binding.modes keeps them; empty off the stack and for a payload of one
-- mode, which CR 700.2 does not call modal though its binding holds the index.
-- The zone guard is a regression fence: no test asks this of a permanent.
modesOfStackObject :: GameState.GameState -> ObjectId.ObjectId -> Seq.Seq ModeIndex.ModeIndex
modesOfStackObject gs oid = Maybe.fromMaybe Seq.empty $ do
  obj <- Game.lookupObject oid gs
  modal <- stackModal gs oid
  Monad.guard (Object.zone obj == Zone.Stack && Modal.isModal modal)
  pure (Binding.modesOf (Object.bindings obj))

-- | CR 601.2b / 602.2b: the X announced for a spell or activated ability on the
-- stack, or defined for it (CR 107.3c), as it stands now; Nothing for one
-- without an X. A triggered ability announces none (CR 603.3d), and the X it
-- reads off its source (CR 107.3m) is bound as 0 where there is none.
announcedXOfStackObject :: GameState.GameState -> ObjectId.ObjectId -> Maybe Natural.Type.Natural
announcedXOfStackObject gs oid = do
  obj <- Game.lookupObject oid gs
  let announces = case Object.source obj of
        Source.OfTrigger _ -> False
        Source.OfInherentTrigger _ -> False
        _ -> True
  Monad.guard (Object.zone obj == Zone.Stack && announces)
  Binding.amountOf Binding.variableX (Object.bindings obj)

-- | CR 601.2d / 602.2b / 603.3d: the division announced among each divided
-- target slot's targets, a slot apiece.
divisionsOfStackObject :: GameState.GameState -> ObjectId.ObjectId -> Seq.Seq (Map.Map Recipient.Recipient Natural.Type.Natural)
divisionsOfStackObject gs oid =
  let bindings = foldMap Object.bindings (Game.lookupObject oid gs)
   in Seq.fromList (Maybe.mapMaybe Binding.Type.division (Map.elems (Map.restrictKeys bindings (Map.keysSet (targetSlotsOfStackObject gs oid)))))

-- CR 115.1: a VIEW of each thing the stack object above targets. Through
-- `peers` for an object target: a full projection here would re-enter the fold
-- viewOfCharacteristics stands in.
--
-- A recipient whose object is gone, or whose player has left the game, is
-- DROPPED rather than mapped to a blank view: CR 115.9b ignores it, and
-- Parun.Engine.Filter answers the atom False for a missing key.
targetViewsOfStackObject :: Count.ViewOf -> GameState.GameState -> ObjectId.ObjectId -> Map.Map Recipient.Recipient Filter.View
targetViewsOfStackObject peers gs oid = Count.targetViewsOf peers gs (targetsOfStackObject gs oid)

-- One control-granting static ability, flattened. cgCondition is its "as long
-- as" clause (CR 611.3a), which layerTwo asks against its running table.
data ControlGrant = MkControlGrant
  { cgSource :: ObjectId.ObjectId,
    cgAffected :: Affected.Affected,
    cgTimestamp :: Timestamp.Timestamp,
    cgCondition :: Maybe Condition.Type.Condition,
    -- CR 726.5: the designation whose holder gains control, or Nothing for the
    -- source's controller.
    cgHolder :: Maybe SoleDesignation.SoleDesignation
  }
  deriving (Eq, Ord, Show)

-- Every layer-2 control-granting STATIC ability on the battlefield, gathered
-- once, since controllerOf is asked per battlefield object. PROJECTION-FREE
-- throughout: affects reads controllerOf to supply CR 109.5's "you", so a
-- controlGrants that consulted the layers would be mutually recursive with it.
-- That is why controlNames below reads copiable values, and why no CR 305.7
-- gate is applied here.
--
-- The ability list is staticAbilitiesOf, so a copy's control-granting text is
-- read (CR 707.2a). A regression fence: no case observes that.
--
-- The "as long as" clause (CR 611.3a) is carried rather than asked: it is
-- judged inside layerTwo, where the controllers it reads are the fold's own.
controlGrants :: GameState.GameState -> [ControlGrant]
controlGrants gs =
  let grantsOf permId = case Game.lookupObject permId gs of
        Nothing -> []
        Just permObj ->
          let grantsControl modification = case modification of
                Modification.SetControllerToSource _ -> True
                _ -> False
              toGrants ts sa = do
                Modification.SetControllerToSource holder <- Foldable.toList (StaticAbility.modifications sa)
                pure
                  MkControlGrant
                    { cgSource = permId,
                      cgAffected = StaticAbility.affected sa,
                      cgTimestamp = ts,
                      cgCondition = StaticAbility.condition sa,
                      cgHolder = holder
                    }
              keeps sa = Foldable.any grantsControl (StaticAbility.modifications sa) && functionsFromZone Zone.Battlefield sa
           in -- A granted ability too, at CR 613.7a's later of the two
              -- timestamps.
              Foldable.concatMap (uncurry toGrants) (filter (keeps . snd) (stampedStaticsOf permId gs))
                <> Foldable.concatMap (\(ts, sa) -> toGrants (max (Object.timestamp permObj) ts) sa) (filter (keeps . snd) (grantedStaticAbilitiesOf permId gs))
   in Foldable.concatMap grantsOf (abilitySources gs)

-- CR 110.2 / 108.4a / 613.1b: an object's default controller, or its owner
-- where it has none, overridden by layer-2 control effects. A lean fold rather
-- than the full projection.
controllerOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
controllerOf oid gs = controllerOfGiven (controlGrants gs) oid gs

controllerOfGiven :: [ControlGrant] -> ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
controllerOfGiven grants oid gs = case Game.lookupObject oid gs of
  Nothing -> Nothing
  Just obj
    -- CR 901.6.
    | Object.zone obj == Zone.Command && Plane.isPlanarCard oid gs -> Just (Plane.commandControllerOf oid obj gs)
    -- CR 901.10b: so is an ability from a phenomenon whose owner has left the
    -- game.
    --
    -- Implementation-defined: in Grand Melee, the worked turn's planar
    -- controller, CR 901.10b naming one "new planar controller" of several.
    | Object.zone obj == Zone.Stack && Plane.isOrphanedPhenomenonAbility oid gs -> Just (Plane.planarController gs)
    | otherwise ->
        let folded = Maybe.fromMaybe (defaultControllerOf obj) (Map.lookup oid (layerTwo grants gs))
            snapshots = GameState.snapshots gs
         in -- CR 101.2 / 110.2: a change of controller the last sample's board
            -- forbade (Guardian Beast) leaves the sampled controller in place,
            -- a control effect ending included
            -- (docs/decisions/whether-a-control-effect-ending-is-gaining-control.md).
            -- The next sample stores the held answer, so the hold lasts while
            -- the prohibition does. CR 800.4a: never for a player who has left,
            -- since the effects giving them control end with them
            -- (guardian-beast-holds-nothing-for-a-player-who-concedes).
            Just $ case Map.lookup oid (Snapshots.controlSample snapshots) of
              Just held
                | held /= folded,
                  Foldable.any (Set.member folded) (Map.lookup oid (Snapshots.controlBarred snapshots)),
                  Foldable.elem held (Game.stillPlaying gs) ->
                    held
              _ -> folded

-- One layer-2 control effect as the fold applies it: who it hands each object
-- to, read against the running table's controllers.
data ControlEffect = MkControlEffect
  { ceIndex :: Int,
    ceTimestamp :: Timestamp.Timestamp,
    -- Whether `ceMoves` ignores the table, so nothing can change what it does:
    -- a stored effect's set is fixed at creation (CR 611.2c), its player named.
    ceFixed :: Bool,
    ceMoves :: (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> Map.Map ObjectId.ObjectId PlayerId.PlayerId
  }

-- CR 613.1b's layer 2 as one fold: every control effect, applied one at a time
-- to a running table of controllers, which answers only the objects some effect
-- moved. In timestamp order (CR 613.7), but an effect waits for another whose
-- application would change what it names or who it hands them to (CR 613.8a),
-- judged by applying that other effect and asking again, after every
-- application (CR 613.8c). When every remaining effect waits, the ones on a
-- dependency loop apply in timestamp order (CR 613.8b; data/scenarios/aura's
-- "two Confiscates enchanting each other"). Every read inside a step is the
-- running table's, so nothing re-enters this fold.
layerTwo :: [ControlGrant] -> GameState.GameState -> Map.Map ObjectId.ObjectId PlayerId.PlayerId
layerTwo grants gs =
  let stored = do
        eff <- StoredEffects.continuousEffects (GameState.stored gs)
        Modification.SetController pid <- [ContinuousEffect.modification eff]
        pure (eff, pid)
      -- CR 608.2f / 613.7b: the fixed rows at one timestamp are one effect
      -- (Resolve.Common.asOneControlEffect, an exchange's two sides), so an
      -- effect waiting on one of them waits for all
      -- (the-fall-of-lord-konda-returns-control-magic-before-the-creature-it-enchants).
      -- Rows are stored newest first, and the newest wins, though no card's
      -- action moves one object twice.
      fixedRow (eff, pid) = case ContinuousEffect.affected eff of
        Affected.TheseObjects oids -> Just (ContinuousEffect.timestamp eff, Map.fromSet (const pid) oids)
        _ -> Nothing
      fixedRows = Map.toAscList (Map.fromListWith (flip Map.union) (Maybe.mapMaybe fixedRow stored))
      fixed (ts, moves) i = MkControlEffect i ts True (const moves)
      loose (eff, pid) i = MkControlEffect i (ContinuousEffect.timestamp eff) False (\ctrl -> Map.fromSet (const pid) (controlNames ctrl gs (ContinuousEffect.source eff) (ContinuousEffect.affected eff)))
      granted g i = MkControlEffect i (cgTimestamp g) False (grantMoves g)
      effects = zipWith (\i build -> build i) [0 ..] (fmap fixed fixedRows <> fmap loose (filter (Maybe.isNothing . fixedRow) stored) <> fmap granted grants)
      grantMoves g ctrl
        | holdsIn ctrl g, Just pid <- recipientOf ctrl g = Map.fromSet (const pid) (controlNames ctrl gs (cgSource g) (cgAffected g))
        | otherwise = Map.empty
      -- CR 726.5: a designation is read off the board, never the table, so the
      -- grant hands over nothing while no one has it. CR 801.10 / 801.11: nor
      -- while its holder is outside the range of the source's controller.
      recipientOf ctrl g = case cgHolder g of
        Nothing -> ctrl (cgSource g)
        Just designation -> do
          pid <- Turn.holderOf designation gs
          Monad.guard (Plane.exemptFromRange (cgSource g) gs || Foldable.all (\you -> Game.inRangeOf you pid gs) (ctrl (cgSource g)))
          pure pid
      controllerIn table o = case Map.lookup o table of
        Just pid -> Just pid
        Nothing -> fmap defaultControllerOf (Game.lookupObject o gs)
      -- CR 611.3a: a grant whose "as long as" clause is false names nothing.
      -- The clause is judged in its own layer (CR 613.6), so the view is
      -- copiable values and the table's controllers, and a steal that flips the
      -- clause is one this effect waits on (CR 613.8a; Parun.AuraSpec's "a
      -- control grant applies only while").
      holdsIn ctrl g = case cgCondition g of
        Nothing -> True
        Just cond ->
          let src = cgSource g
              lean = Just . leanViewOf ctrl gs
           in Condition.holds lean (SourceContext.staticContext lean gs (ctrl src) src) gs src cond
      outcome table e = ceMoves e (controllerIn table)
      apply table e = Map.union (outcome table e) table
      go table pending = case pending of
        [] -> table
        _ ->
          let -- Each effect's outcome now, and the table each would leave.
              now = Map.fromList (fmap (\e -> (ceIndex e, outcome table e)) pending)
              afterOf = Map.fromList (fmap (\f -> (ceIndex f, apply table f)) pending)
              dependsOn e f =
                ceIndex f /= ceIndex e
                  && not (ceFixed e)
                  && case Map.lookup (ceIndex f) afterOf of
                    Just after -> after /= table && Just (outcome after e) /= Map.lookup (ceIndex e) now
                    Nothing -> False
              waits e = Foldable.any (dependsOn e) pending
              ready = filter (not . waits) pending
              edges = Map.fromList (fmap (\e -> (ceIndex e, fmap ceIndex (filter (dependsOn e) pending))) pending)
              reach seen queue = case queue of
                [] -> seen
                x : xs ->
                  if Set.member x seen
                    then reach seen xs
                    else reach (Set.insert x seen) (Map.findWithDefault [] x edges <> xs)
              onCycle e = Set.member (ceIndex e) (reach Set.empty (Map.findWithDefault [] (ceIndex e) edges))
              batch = case ready of
                _ : _ -> ready
                -- Some of the waiting effects are on a loop; the fallback keeps
                -- minimumBy total.
                [] -> case filter onCycle pending of
                  [] -> pending
                  cyclic -> cyclic
              next = Foldable.minimumBy (Ord.comparing (\e -> (ceTimestamp e, ceIndex e))) batch
           in go (apply table next) (filter ((/= ceIndex next) . ceIndex) pending)
      byTimestamp = List.sortOn (\e -> (ceTimestamp e, ceIndex e))
   in -- Nothing waits when every effect is fixed, so CR 613.7 alone orders
      -- them.
      if Foldable.null effects
        then Map.empty
        else
          if Foldable.all ceFixed effects
            then Foldable.foldl' apply Map.empty (byTimestamp effects)
            else go Map.empty effects

-- CR 801.2d: is this object within @you@'s range of influence -- controlled by
-- a player within range, or a battle protected by one? Nothing is asked under
-- an unlimited range, so a game without CR 801's option never takes the control
-- fold. An object's controller is CR 108.4a's owner off the battlefield and the
-- stack.
objectInRangeGiven :: [ControlGrant] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
objectInRangeGiven grants you oid gs = objectInRangeUnder (\o -> controllerOfGiven grants o gs) (\o -> Battle.protectorOf o gs) you oid gs

-- objectInRangeGiven with the controllers and protectors supplied: layer 2's
-- running table inside the fold, the finished fold outside it.
objectInRangeUnder :: (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
objectInRangeUnder = Game.objectInRangeBy Game.inRangeOf

-- CR 801.2c: objectInRangeGiven with the seats fixed as this turn began
-- (Game.wasInRangeOf), so an object whose controller left the game this turn is
-- judged by the seat they held (CR 800.4a's fourth clause, CR 800.4c's exile).
objectWasInRangeGiven :: [ControlGrant] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
objectWasInRangeGiven grants you oid gs = Game.objectInRangeBy Game.wasInRangeOf (\o -> controllerOfGiven grants o gs) (\o -> Battle.protectorOf o gs) you oid gs

-- CR 801.10: is @oid@ within the range of influence of @source@'s controller?
-- Asked of the limited-range option first, so a game without it takes no
-- control fold; a source with no controller cuts nothing, and nor does a planar
-- card (CR 801.18, Plane.exemptFromRange).
inSourceRangeGiven :: [ControlGrant] -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
inSourceRangeGiven grants source oid gs = inSourceRangeUnder (\o -> controllerOfGiven grants o gs) (\o -> Battle.protectorOf o gs) source oid gs

-- inSourceRangeGiven with the controllers and protectors supplied: a departed
-- candidate's are its record's.
inSourceRangeUnder :: (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Bool
inSourceRangeUnder ctrl protector source oid gs =
  Map.null (RangeOfInfluence.unwrap (GameSettings.rangeOfInfluence (MatchScope.settings (GameState.match gs))))
    || Plane.exemptFromRange source gs
    || Foldable.all (\you -> objectInRangeUnder ctrl protector you oid gs) (ctrl source)

-- Which objects an affected set NAMES, for the CR 613.1b layer-2 control fold,
-- with every controller it needs read off `ctrl` -- the fold's running table.
--
-- MatchingAnywhere and MatchingOffBattlefield stay empty, which is what the
-- rule asks rather than an elision: CR 109.4 gives a controller only to an
-- object on the battlefield or the stack.
controlNames :: (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> GameState.GameState -> ObjectId.ObjectId -> Affected.Affected -> Set.Set ObjectId.ObjectId
controlNames ctrl gs source a = case a of
  Affected.TheseObjects s -> s
  -- CR 303.4m.
  Affected.Attached -> maybe Set.empty Set.singleton (Game.hostOf source gs)
  -- CR 611.3a: not locked in, so the set is re-derived from the battlefield at
  -- every projection. CR 613.1a / 613.2c: layer 2 reads an object's COPIABLE
  -- values, and CR 613.8a confines dependency to one layer, so no layer-4 type
  -- change feeds this test, which is what lets it run without projecting.
  --
  -- Unprinted: a control-changing static comparing against other candidates
  -- (Operand.OfEachOtherCandidate) would need a pool here;
  -- Parun.FilterPositionLintSpec's otherCandidateCounts keeps it out of card
  -- data.
  Affected.Matching f -> Set.filter (\oid -> matchesLeanly ctrl gs source f oid && controlReaches ctrl gs source oid) (GameState.battlefield gs)
  Affected.MatchingAnywhere _ -> Set.empty
  Affected.MatchingOffBattlefield {} -> Set.empty
  -- A rider is stored against the object it names (Event.permissionRiders), and
  -- the template names nothing.
  Affected.PlayedThisWay _ -> Set.empty
  -- Written by the gather, never here. Unprinted: an Equipment that changes who
  -- controls the equipped creature.
  Affected.SharedByHost {} -> Set.empty
  -- CR 303.4b / 303.4m through a PLAYER: what the enchanted player controls in
  -- the running table. Another control effect that moves a candidate applies
  -- first (CR 613.8a; data/scenarios/aura's "already stolen from the enchanted
  -- player").
  --
  -- The battlefield bound answers CR 702.26b for a phased-out permanent, which
  -- Parun.Engine.Phasing.phaseOut removes from that set (Parun.PhasingSpec's
  -- "leaves a control grant reached through its controller").
  Affected.AttachedPlayerControls f -> case Game.enchantedPlayerOf source gs of
    Nothing -> Set.empty
    Just pid ->
      Set.filter
        (\oid -> ctrl oid == Just pid && matchesLeanly ctrl gs source f oid)
        (GameState.battlefield gs)

-- CR 801.10 for a layer-2 grant: is `oid` within the range of influence of
-- `source`'s controller, both read off the running table
-- (Parun.RangeOfInfluenceSpec's "a control grant does not take a permanent")?
-- Asked of the limited-range option first, so a game without it takes no
-- control fold. A planar card's grant cuts nothing (CR 801.18,
-- Plane.exemptFromRange): a regression fence, since no plane in `data/cards/`
-- grants control by a static ability.
controlReaches :: (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId -> Bool
controlReaches ctrl gs source oid =
  Map.null (RangeOfInfluence.unwrap (GameSettings.rangeOfInfluence (MatchScope.settings (GameState.match gs))))
    || Plane.exemptFromRange source gs
    || Foldable.all (\you -> objectInRangeUnder ctrl (\o -> Battle.protectorOf o gs) you oid gs) (ctrl source)

-- Does `oid` match a layer-2 affected set's Filter, read at the copiable values
-- controlNames explains and with CR 109.5's "you" bound to the SOURCE's
-- controller? Projection-free throughout, every controller read off `ctrl`.
--
-- Both of those controller reads are regression fences: neither of
-- `data/cards/`'s two predicate control grants asks about control.
matchesLeanly :: (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> GameState.GameState -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> Bool
matchesLeanly ctrl gs source f oid =
  Filter.matches
    (SourceContext.sourceContext (Just . leanViewOf ctrl gs) gs (ctrl source) source)
    (leanViewOf ctrl gs oid)
    f

-- The Filter.View a layer-2 affected set reads: copiable characteristics
-- (CR 613.2c) and a controller from the running table. For a caller that must
-- not project at all; a host is read the same way, which is finite for the
-- reason viewOfObjectGiven gives.
leanViewOf :: (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> GameState.GameState -> ObjectId.ObjectId -> Filter.View
leanViewOf ctrl gs oid =
  viewOfCharacteristics
    (Just . leanViewOf ctrl gs)
    oid
    (copiableCharacteristics oid gs)
    (ctrl oid)
    (countersOf oid gs)
    gs

-- CR 110.2 / 108.4a: the controller a CR 613.1b layer-2 effect OVERRIDES.
-- Object.enteredUnder is Nothing outside the two zones CR 109.4 gives a
-- controller, leaving CR 108.4a's owner.
defaultControllerOf :: Object.Object -> PlayerId.PlayerId
defaultControllerOf obj = Maybe.fromMaybe (Object.owner obj) (Object.enteredUnder obj)

-- CR 400.1 / 608.2h: the zone an object is in, or for an id that has ceased the
-- zone its last-known record was filed from.
lastZoneOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Zone.Zone
lastZoneOf = Game.liveOrLastKnown Object.zone LastKnown.zone

-- CR 205.3d: an object can't gain a subtype that doesn't correspond to one of
-- its types. CR 205.1a's removal clause is the same question in the other
-- direction: one predicate, so a subtype a card-type set would strip is one a
-- later grant cannot put back.
--
-- For a modification the card types are the ones the WHOLE effect gives
-- (Parun.Engine.Projection.cardTypesAfter, threaded through
-- Parun.Engine.Projection.applyModification's unitTypes), not the ones the fold
-- has reached: CR 613.7 orders EFFECTS within a layer and nothing orders one
-- effect's own parts against each other, CR 613.6 those parts being the parts
-- of one effect wherever they land. So an effect may grant the card type and
-- the subtype in either written order (data/scenarios/projection's "Song of the
-- Dryads makes the enchanted creature", on each of
-- Parun.Engine.Projection.projectDeciding's two roads).
correspondsTo :: Set.Set CardType.CardType -> Subtype.Type.Subtype -> Bool
correspondsTo types subtype =
  let family = Subtype.correlatedCardTypes subtype
   in Set.null family || not (Set.disjoint family types)

-- CR 205.1a's named exception to its own set.
retainedThroughCardTypeSet :: CardType.CardType -> Bool
retainedThroughCardTypeSet t = t == CardType.Instant || t == CardType.Sorcery
