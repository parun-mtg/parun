{-# LANGUAGE Safe #-}

module Parun.Codec.EffectSpec where

import qualified Data.Either as Either
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CastOffer as CastOffer
import qualified Parun.Codec.Effect as Effect
import qualified Parun.Codec.RemoveCountersAmong as RemoveCountersAmong.Codec
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivateManaAbilities as ActivateManaAbilities
import qualified Parun.Types.ActivateWithoutPaying as ActivateWithoutPaying
import qualified Parun.Types.AddPhases as AddPhases
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.Again as Again
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Amass as Amass
import qualified Parun.Types.AmassKind as AmassKind
import qualified Parun.Types.AnotherCounter as AnotherCounter
import qualified Parun.Types.Ante as Ante
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.Arrange as Arrange
import qualified Parun.Types.AttachAll as AttachAll
import qualified Parun.Types.AttachBound as AttachBound
import qualified Parun.Types.AttachTarget as AttachTarget
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.BecomeCopy as BecomeCopy
import qualified Parun.Types.BecomesBlocked as BecomesBlocked
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Bid as Bid
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.BindLeaders as BindLeaders
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.BindPlayers as BindPlayers
import qualified Parun.Types.Blight as Blight
import qualified Parun.Types.Bolster as Bolster
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer.Type
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.ChangeCommander as ChangeCommander
import qualified Parun.Types.ChangeCount as ChangeCount
import qualified Parun.Types.ChangeTargets as ChangeTargets
import qualified Parun.Types.ChangeText as ChangeText
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChooseCardName as ChooseCardName
import qualified Parun.Types.ChooseCastSpell as ChooseCastSpell
import qualified Parun.Types.ChooseCounterKind as ChooseCounterKind
import qualified Parun.Types.ChooseDamageSource as ChooseDamageSource
import qualified Parun.Types.ChooseGroup as ChooseGroup
import qualified Parun.Types.ChooseNewTargets as ChooseNewTargets
import qualified Parun.Types.ChooseNumber as ChooseNumber
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChoosePlayer as ChoosePlayer
import qualified Parun.Types.ChoosePlayerAtRandom as ChoosePlayerAtRandom
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Clash as Clash
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.Cloak as Cloak
import qualified Parun.Types.CoinReading as CoinReading
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.ColorlessOption as ColorlessOption
import qualified Parun.Types.Combine as Combine
import qualified Parun.Types.CombineAs as CombineAs
import qualified Parun.Types.CommanderChange as CommanderChange
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Conjure as Conjure
import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.ConjureDestination as ConjureDestination
import qualified Parun.Types.Connive as Connive
import qualified Parun.Types.ControlPlayer as ControlPlayer
import qualified Parun.Types.ControlPlayerNext as ControlPlayerNext
import qualified Parun.Types.ControlSides as ControlSides
import qualified Parun.Types.ControlSpan as ControlSpan
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyChoice as CopyChoice
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.CopyTargets as CopyTargets
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Count as Count
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterKindsFrom as CounterKindsFrom
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.CreateEmblem as CreateEmblem
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Designate as Designate
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.DiceReading as DiceReading
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Discover as Discover
import qualified Parun.Types.Divide as Divide
import qualified Parun.Types.DoesNotUntapNext as DoesNotUntapNext
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.EarlierChoices as EarlierChoices
import qualified Parun.Types.Earthbend as Earthbend
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryAttack as EntryAttack
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ExchangeBlocks as ExchangeBlocks
import qualified Parun.Types.ExchangeCardZones as ExchangeCardZones
import qualified Parun.Types.ExchangeOwnership as ExchangeOwnership
import qualified Parun.Types.ExchangeSides as ExchangeSides
import qualified Parun.Types.ExchangeValues as ExchangeValues
import qualified Parun.Types.ExchangeZones as ExchangeZones
import qualified Parun.Types.ExchangedValue as ExchangedValue
import qualified Parun.Types.ExchangedZones as ExchangedZones
import qualified Parun.Types.ExileHaunting as ExileHaunting
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.ExtraPhase as ExtraPhase
import qualified Parun.Types.ExtraTurnPlacement as ExtraTurnPlacement
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.Fight as Fight
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FlipCoin as FlipCoin
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.ForbidAttack as ForbidAttack
import qualified Parun.Types.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.Types.FromAnywhere as FromAnywhere
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GiveFromOutsideTheGame as GiveFromOutsideTheGame
import qualified Parun.Types.GrantCopyCast as GrantCopyCast
import qualified Parun.Types.GrantLookAtExiled as GrantLookAtExiled
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantZone as GrantZone
import qualified Parun.Types.Grouping as Grouping
import qualified Parun.Types.Guess as Guess
import qualified Parun.Types.GuessSubject as GuessSubject
import qualified Parun.Types.HeldShare as HeldShare
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.InitiativeTarget as InitiativeTarget
import qualified Parun.Types.JoinAttack as JoinAttack
import qualified Parun.Types.JoinedAttack as JoinedAttack
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KindStep as KindStep
import qualified Parun.Types.KindsPut as KindsPut
import qualified Parun.Types.LaterPayment as LaterPayment
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeExchange as LifeExchange
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.LookAt as LookAt
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.LosableDesignation as LosableDesignation
import qualified Parun.Types.MakeForetold as MakeForetold
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManifestDread as ManifestDread
import qualified Parun.Types.MarkTracker as MarkTracker
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Meld as Meld
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.MillTally as MillTally
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MonarchTarget as MonarchTarget
import qualified Parun.Types.MoveCounters as MoveCounters
import qualified Parun.Types.MoveDuration as MoveDuration
import qualified Parun.Types.MoveMana as MoveMana
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.MovedKinds as MovedKinds
import qualified Parun.Types.NameLikeness as NameLikeness
import qualified Parun.Types.NamedCopySource as NamedCopySource
import qualified Parun.Types.NewWord as NewWord
import qualified Parun.Types.NewX as NewX
import qualified Parun.Types.NextDamageInstance as NextDamageInstance
import qualified Parun.Types.NextDamageOutcome as NextDamageOutcome
import qualified Parun.Types.NoteKind as NoteKind
import qualified Parun.Types.NumberGuess as NumberGuess
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.OfferNamedCopy as OfferNamedCopy
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.OutsideDestination as OutsideDestination
import qualified Parun.Types.PaidResource as PaidResource
import qualified Parun.Types.Pair as Pair
import qualified Parun.Types.PayAny as PayAny
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseAnchor as PhaseAnchor
import qualified Parun.Types.PhaseGrant as PhaseGrant
import qualified Parun.Types.PhaseOut as PhaseOut
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.Planeswalk as Planeswalk
import qualified Parun.Types.PlaneswalkAway as PlaneswalkAway
import qualified Parun.Types.PlayPermissionOrigin as PlayPermissionOrigin
import qualified Parun.Types.PlaySubgame as PlaySubgame
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCounters as PlayerCounters
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.PreventAllDamage as PreventAllDamage
import qualified Parun.Types.PreventNextDamage as PreventNextDamage
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.PutCounterOfEachKind as PutCounterOfEachKind
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersFrom as PutCountersFrom
import qualified Parun.Types.PutSticker as PutSticker
import qualified Parun.Types.QualitiesHeld as QualitiesHeld
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Reach as Reach
import qualified Parun.Types.RecipientRef as RecipientRef
import qualified Parun.Types.RedirectDamage as RedirectDamage
import qualified Parun.Types.RedirectDestination as RedirectDestination
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.RemovalCount as RemovalCount
import qualified Parun.Types.RemoveCommanderDamage as RemoveCommanderDamage
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
import qualified Parun.Types.RemoveFromCombat as RemoveFromCombat
import qualified Parun.Types.RemoveFromGame as RemoveFromGame
import qualified Parun.Types.RemovePlayerCounters as RemovePlayerCounters
import qualified Parun.Types.Repeat as Repeat
import qualified Parun.Types.RepeatIf as RepeatIf
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.RequireAttack as RequireAttack
import qualified Parun.Types.RequireBlock as RequireBlock
import qualified Parun.Types.RequirementArity as RequirementArity
import qualified Parun.Types.ReselectAttack as ReselectAttack
import qualified Parun.Types.ReselectedAttack as ReselectedAttack
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.RiderObligation as RiderObligation
import qualified Parun.Types.RollDie as RollDie
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.Scaling as Scaling
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SetClassLevel as SetClassLevel
import qualified Parun.Types.SetHalfLocked as SetHalfLocked
import qualified Parun.Types.SetOwner as SetOwner
import qualified Parun.Types.SetX as SetX
import qualified Parun.Types.ShuffleIntoLibrary as ShuffleIntoLibrary
import qualified Parun.Types.SkipPhase as SkipPhase
import qualified Parun.Types.SkipWindow as SkipWindow
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SlotStep as SlotStep
import qualified Parun.Types.SpecializeInto as SpecializeInto
import qualified Parun.Types.SpeedDecrease as SpeedDecrease
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeChoice as SubtypeChoice
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.Surveil as Surveil
import qualified Parun.Types.TakeExtraTurn as TakeExtraTurn
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.TrackerPlace as TrackerPlace
import qualified Parun.Types.Transform as Transform
import qualified Parun.Types.TriggerAbilityOf as TriggerAbilityOf
import qualified Parun.Types.TriggerChoice as TriggerChoice
import qualified Parun.Types.TurnFaceDown as TurnFaceDown
import qualified Parun.Types.Unblocking as Unblocking
import qualified Parun.Types.Undesignate as Undesignate
import qualified Parun.Types.Untap as Untap
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Vote as Vote
import qualified Parun.Types.VoteChoices as VoteChoices
import qualified Parun.Types.VoteObjects as VoteObjects
import qualified Parun.Types.WaiveRule as WaiveRule
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.WordFamily as WordFamily
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZonePair as ZonePair

-- | The `card` parameter is instantiated at 'Text.Text' throughout (and at
-- 'Int' in the parametricity case). 'Effect.codec' reaches it only through the
-- supplied codec, so any type proves the shape.
cardCodec :: Codec.Codec Text.Text
cardCodec = Common.text

-- | And the `ability` parameter likewise: it too is reached only through the
-- codec supplied here, so any type proves the shape.
abilityCodec :: Codec.Codec Text.Text
abilityCodec = Common.text

codec :: Codec.Codec (Effect.Effect Text.Text Text.Text)
codec = Effect.codec cardCodec abilityCodec

toJson :: Effect.Effect Text.Text Text.Text -> Value.Value
toJson = Codec.encode codec

fromJson :: Value.Value -> Either Text.Text (Effect.Effect Text.Text Text.Text)
fromJson = Codec.decode codec

-- | A card codec that ignores its argument, at whatever type the use site
-- demands. Only its encoder is exercised: the parametricity case below asks
-- whether the payload comes from THIS codec rather than from the constructor.
constCodec :: Value.Value -> Codec.Codec a
constCodec v =
  Codec.MkCodec
    { Codec.encode = const v,
      Codec.decode = const (Left (Text.pack "constCodec does not decode")),
      -- Borrowed rather than built: naming a Schema here would make this spec
      -- import the json-schema layer, which nothing else under Parun.Codec
      -- does.
      Codec.schema = Codec.schema Common.text
    }

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Effect" $ do
  -- Every ObjectRef arm has to survive the trip through the payload.
  Spec.it s "DealDamage round-trips all three ObjectRef arms" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.DealDamage (DealDamage.MkDealDamage (Seq.singleton (DamagePart.MkDamagePart (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (Quantity.Literal 3))) Nothing Nothing Nothing Nothing Nothing Nothing False False))
      " {\"type\":\"DealDamage\",\"value\":{\"parts\":[{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"quantity\":{\"type\":\"Literal\",\"value\":3}}]}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.DealDamage (DealDamage.MkDealDamage (Seq.singleton (DamagePart.MkDamagePart (ObjectRef.EachMatching (Filter.HasKeyword Keyword.Flying)) (Quantity.Literal 1))) Nothing Nothing Nothing Nothing Nothing Nothing False False))
      " {\"type\":\"DealDamage\",\"value\":{\"parts\":[{\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasKeyword\",\"value\":{\"type\":\"Flying\"}}},\"quantity\":{\"type\":\"Literal\",\"value\":1}}]}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.DealDamage (DealDamage.MkDealDamage (Seq.singleton (DamagePart.MkDamagePart (ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.AnyPlayer) Nothing Nothing)) (Quantity.Literal 2))) Nothing Nothing Nothing Nothing Nothing Nothing False False))
      " {\"type\":\"DealDamage\",\"value\":{\"parts\":[{\"ref\":{\"type\":\"Players\",\"value\":{\"players\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}}},\"quantity\":{\"type\":\"Literal\",\"value\":2}}]}} "
  -- Both ObjectRef arms have to survive the trip through the payload.
  Spec.it s "ModifyTarget round-trips both ObjectRef arms" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ModifyTarget (ModifyTarget.MkModifyTarget Duration.UntilEndOfTurn (Modification.GainKeyword Keyword.Trample) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "t"))) Nothing))
      " {\"type\":\"ModifyTarget\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"modification\":{\"type\":\"GainKeyword\",\"value\":{\"type\":\"Trample\"}},\"ref\":{\"type\":\"InSlot\",\"value\":\"t\"}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ModifyTarget (ModifyTarget.MkModifyTarget Duration.UntilEndOfTurn (Modification.GainKeyword Keyword.Trample) (ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, Filter.IsAttacking Nothing])) Nothing))
      " {\"type\":\"ModifyTarget\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"modification\":{\"type\":\"GainKeyword\",\"value\":{\"type\":\"Trample\"}},\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"And\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Creature\"},{\"type\":\"IsAttacking\"}]}}}} "
  Spec.it s "ChangeText, a basic land type swap that forbids nothing" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChangeText (ChangeText.MkChangeText (Set.singleton WordFamily.BasicLandType) (NewWord.Another Set.empty) (SlotName.MkSlotName (Text.pack "target")) Duration.Indefinite))
      " {\"type\":\"ChangeText\",\"value\":{\"families\":[\"BasicLandType\"],\"newWord\":{\"type\":\"Another\",\"value\":[]},\"slot\":\"target\"}} "
  Spec.it s "ChangeText, a creature type swap whose new word can't be Wall" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChangeText (ChangeText.MkChangeText (Set.singleton WordFamily.CreatureType) (NewWord.Another (Set.singleton (TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Wall)))) (SlotName.MkSlotName (Text.pack "target")) Duration.Indefinite))
      " {\"type\":\"ChangeText\",\"value\":{\"families\":[\"CreatureType\"],\"newWord\":{\"type\":\"Another\",\"value\":[{\"type\":\"Wall\"}]},\"slot\":\"target\"}} "
  Spec.it s "AddMana, a fixed type and any color" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.AddMana (ManaAddition.MkManaAddition (PlayerRef.Relative PlayerRelation.You) (ManaProduction.OfType (ManaType.Colored Color.Green)) (Quantity.Literal 1) ManaRetention.Ordinary Nothing Nothing Nothing False))
      " {\"type\":\"AddMana\",\"value\":{\"production\":{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Green\"}}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.AddMana (ManaAddition.MkManaAddition (PlayerRef.Relative PlayerRelation.You) (ManaProduction.AnyColor ColorSpread.OneColor) (Quantity.Literal 1) ManaRetention.Ordinary Nothing Nothing Nothing False))
      " {\"type\":\"AddMana\",\"value\":{\"production\":{\"type\":\"AnyColor\"}}} "
  -- CR 106.4's other half: Shizuko, Caller of Autumn's "that player adds", where
  -- the recipient is written because CR 109.5's "you" is somebody else.
  Spec.it s "AddMana, a recipient the card names" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.AddMana (ManaAddition.MkManaAddition (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer"))) (ManaProduction.OfType (ManaType.Colored Color.Green)) (Quantity.Literal 1) ManaRetention.Ordinary Nothing Nothing Nothing False))
      " {\"type\":\"AddMana\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"},\"production\":{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Green\"}}}} "
  -- CR 602.2: The Kinnan Hirer's "activate the ability".
  Spec.it s "ActivateWithoutPaying" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ActivateWithoutPaying (ActivateWithoutPaying.MkActivateWithoutPaying (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 5])) []) (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"ActivateWithoutPaying\",\"value\":{\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":5}]},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- CR 605.3 / CR 106.13: Drain Power's two clauses.
  Spec.it s "ActivateManaAbilities" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ActivateManaAbilities (ActivateManaAbilities.MkActivateManaAbilities (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (Filter.HasCardType CardType.Land) Nothing))
      " {\"type\":\"ActivateManaAbilities\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"player\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
  Spec.it s "MoveMana" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.MoveMana (MoveMana.MkMoveMana (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (Just (PlayerRef.Relative PlayerRelation.You)) Nothing))
      " {\"type\":\"MoveMana\",\"value\":{\"from\":{\"type\":\"InSlot\",\"value\":\"target\"},\"to\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  Spec.it s "Search" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.Search
          Search.MkSearch
            { Search.searcher = PlayerRef.Relative PlayerRelation.You,
              Search.owner = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
              Search.zones = Set.singleton Zone.Library,
              Search.outsideTheGame = False,
              Search.quantity = Just (Quantity.Literal 2),
              Search.filter = Filter.HasCardType CardType.Land,
              Search.descriptions = Seq.empty,
              Search.upTo = False,
              Search.destination = SearchDestination.BattlefieldTapped,
              Search.counters = Map.empty,
              Search.under = Nothing,
              Search.subject = Nothing,
              Search.slot = Nothing,
              Search.handSlot = Nothing,
              Search.librarySlot = Nothing,
              Search.differentIn = Set.empty,
              Search.exactly = False,
              Search.andOr = False,
              Search.portion = Nothing,
              Search.selection = CardSelection.ByChoice,
              Search.total = Nothing,
              Search.sharing = Nothing
            }
      )
      " {\"type\":\"Search\",\"value\":{\"searcher\":{\"type\":\"Relative\",\"value\":\"You\"},\"owner\":{\"type\":\"InSlot\",\"value\":\"target\"},\"quantity\":{\"type\":\"Literal\",\"value\":2},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"destination\":\"BattlefieldTapped\"}} "
  Spec.it s "ExileAllGraveyards" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.ExileAllGraveyards
      " {\"type\":\"ExileAllGraveyards\"} "
  Spec.it s "RestartGame" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.RestartGame Nothing)
      " {\"type\":\"RestartGame\"} "
  -- CR 728.5's exemption, the shape Karn Liberated writes.
  Spec.it s "RestartGame exempting cards" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.RestartGame (Just (ObjectRef.EachCardInExiledPile (EachCardInExiledPile.MkEachCardInExiledPile ExiledPile.OwnAbilities Nothing False False))))
      " {\"type\":\"RestartGame\",\"value\":{\"type\":\"EachCardInExiledPile\",\"value\":{\"pile\":{\"type\":\"OwnAbilities\"}}}} "
  Spec.it s "ControlPlayerNext" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ControlPlayerNext (ControlPlayerNext.MkControlPlayerNext (SlotName.MkSlotName (Text.pack "target")) ControlSpan.NextTurn (PlayerRef.Relative PlayerRelation.You)))
      " {\"type\":\"ControlPlayerNext\",\"value\":{\"slot\":\"target\",\"during\":\"NextTurn\"}} "
  -- CR 724.2's arm, with rule 724.7's restriction written: Word of Command's.
  Spec.it s "ControlPlayerThisResolution" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ControlPlayerThisResolution (ControlPlayer.MkControlPlayer (SlotName.MkSlotName (Text.pack "opponent")) True))
      " {\"type\":\"ControlPlayerThisResolution\",\"value\":{\"slot\":\"opponent\",\"manaFromLandsOnly\":true}} "
  -- Both ObjectRef arms, plus the two shapes CR 701.19c's regeneration rider
  -- takes. An absent bound-count slot writes no key.
  Spec.it s "Destroy carries its CR 701.19c rider both ways" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Destroy (Destroy.MkDestroy (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "t"))) Regenerability.Regenerable Nothing Nothing Nothing))
      " {\"type\":\"Destroy\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"t\"},\"regenerability\":\"Regenerable\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Destroy (Destroy.MkDestroy (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "t"))) Regenerability.CantBeRegenerated Nothing Nothing Nothing))
      " {\"type\":\"Destroy\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"t\"},\"regenerability\":\"CantBeRegenerated\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Destroy (Destroy.MkDestroy (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)) Regenerability.Regenerable Nothing Nothing Nothing))
      " {\"type\":\"Destroy\",\"value\":{\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"regenerability\":\"Regenerable\"}} "
  -- The slot the sweep binds its count into, elided in the case above.
  Spec.it s "Destroy's bound-count slot round-trips and is written only when present" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Destroy (Destroy.MkDestroy (ObjectRef.EachMatching (Filter.HasCardType CardType.Artifact)) Regenerability.Regenerable (Just (SlotName.MkSlotName (Text.pack "destroyed"))) Nothing Nothing))
      " {\"type\":\"Destroy\",\"value\":{\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}},\"regenerability\":\"Regenerable\",\"slot\":\"destroyed\"}} "
  Spec.it s "PayAny" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PayAny (PayAny.MkPayAny PaidResource.Energy (SlotName.MkSlotName (Text.pack "paid")) False (PlayerRef.Relative PlayerRelation.You) Nothing))
      " {\"type\":\"PayAny\",\"value\":{\"resource\":{\"type\":\"Energy\"},\"slot\":\"paid\"}} "
  Spec.it s "PayAny linked" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PayAny (PayAny.MkPayAny PaidResource.Life (SlotName.MkSlotName (Text.pack "paid")) True (PlayerRef.Relative PlayerRelation.You) Nothing))
      " {\"type\":\"PayAny\",\"value\":{\"resource\":{\"type\":\"Life\"},\"slot\":\"paid\",\"linked\":true}} "
  Spec.it s "PayAny payer" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PayAny (PayAny.MkPayAny PaidResource.Life (SlotName.MkSlotName (Text.pack "paid")) False (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "payer"))) Nothing))
      " {\"type\":\"PayAny\",\"value\":{\"resource\":{\"type\":\"Life\"},\"slot\":\"paid\",\"payer\":{\"type\":\"InSlot\",\"value\":\"payer\"}}} "
  Spec.it s "PayAny mana, a cost per unit, up to a cap" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PayAny (PayAny.MkPayAny (PaidResource.Mana (ManaCost.MkManaCost [ManaSymbol.Generic 1, ManaSymbol.OfType (ManaType.Colored Color.White)])) (SlotName.MkSlotName (Text.pack "times")) False (PlayerRef.Relative PlayerRelation.You) (Just (Quantity.Literal 3))))
      " {\"type\":\"PayAny\",\"value\":{\"resource\":{\"type\":\"Mana\",\"value\":[{\"type\":\"Generic\",\"value\":1},{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"White\"}}]},\"slot\":\"times\",\"upTo\":{\"type\":\"Literal\",\"value\":3}}} "
  Spec.it s "ChooseNumber" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseNumber (ChooseNumber.MkChooseNumber (SlotName.MkSlotName (Text.pack "number")) 0 Nothing (PlayerRef.Relative PlayerRelation.You) CardSelection.ByChoice))
      " {\"type\":\"ChooseNumber\",\"value\":{\"slot\":\"number\"}} "
  Spec.it s "ChooseCounterKind" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseCounterKind (ChooseCounterKind.MkChooseCounterKind (SlotName.MkSlotName (Text.pack "kind")) (Just (CounterKind.Shield :| [])) (PlayerRef.Relative PlayerRelation.You)))
      " {\"type\":\"ChooseCounterKind\",\"value\":{\"slot\":\"kind\",\"among\":[{\"type\":\"Shield\"}]}} "
  Spec.it s "BindAmount" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.BindAmount (BindAmount.MkBindAmount (Quantity.ObjectCounters CounterKind.PlusOnePlusOne) (SlotName.MkSlotName (Text.pack "counted"))))
      " {\"type\":\"BindAmount\",\"value\":{\"quantity\":{\"type\":\"ObjectCounters\",\"value\":{\"type\":\"PlusOnePlusOne\"}},\"slot\":\"counted\"}} "
  Spec.it s "BindPlayers" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.BindPlayers BindPlayers.MkBindPlayers {BindPlayers.players = PlayerRef.EachInSlot (SlotName.MkSlotName (Text.pack "leaders")), BindPlayers.slot = SlotName.MkSlotName (Text.pack "contenders")})
      " {\"type\":\"BindPlayers\",\"value\":{\"players\":{\"type\":\"EachInSlot\",\"value\":\"leaders\"},\"slot\":\"contenders\"}} "
  Spec.it s "BindObjects" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "revealed")), BindObjects.slot = SlotName.MkSlotName (Text.pack "chosenPile"), BindObjects.act = Nothing})
      " {\"type\":\"BindObjects\",\"value\":{\"objects\":{\"type\":\"InSlot\",\"value\":\"revealed\"},\"slot\":\"chosenPile\"}} "
  Spec.it s "BindLeaders" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.BindLeaders BindLeaders.MkBindLeaders {BindLeaders.among = SlotName.MkSlotName (Text.pack "exiled"), BindLeaders.measure = Measure.ManaValue, BindLeaders.slot = SlotName.MkSlotName (Text.pack "leaders")})
      " {\"type\":\"BindLeaders\",\"value\":{\"among\":\"exiled\",\"measure\":\"ManaValue\",\"slot\":\"leaders\"}} "
  Spec.it s "Bid" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Bid (Bid.MkBid (Quantity.Literal 0) (PlayerRef.Relative PlayerRelation.AnyPlayer) (SlotName.MkSlotName (Text.pack "bid")) (SlotName.MkSlotName (Text.pack "bidder"))))
      " {\"type\":\"Bid\",\"value\":{\"opening\":{\"type\":\"Literal\",\"value\":0},\"bidders\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"},\"highBid\":\"bid\",\"highBidder\":\"bidder\"}} "
  Spec.it s "Sacrifice" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Sacrifice SacrificeEffect.MkSacrificeEffect {SacrificeEffect.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self")), SacrificeEffect.sacrificer = Sacrificer.EffectController, SacrificeEffect.sacrificed = Nothing, SacrificeEffect.permanents = Nothing})
      " {\"type\":\"Sacrifice\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"self\"}}} "
  Spec.it s "Attach" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Attach (SlotName.MkSlotName (Text.pack "target")))
      " {\"type\":\"Attach\",\"value\":\"target\"} "
  Spec.it s "AttachAsThoughCreature" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.AttachAsThoughCreature (SlotName.MkSlotName (Text.pack "target")))
      " {\"type\":\"AttachAsThoughCreature\",\"value\":\"target\"} "
  -- CR 701.3: the destination Filter travels in the payload, distinguishing
  -- this arm's wire format from Attach's bare slot above.
  Spec.it s "AttachTarget" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.AttachTarget (AttachTarget.MkAttachTarget (SlotName.MkSlotName (Text.pack "target")) (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"AttachTarget\",\"value\":{\"slot\":\"target\",\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- CR 303.4d / CR 301.5c: the same payload as AttachTarget above, so only the
  -- tag tells the two opcodes apart on the wire.
  Spec.it s "AttachTargetToEach" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.AttachTargetToEach (AttachTarget.MkAttachTarget (SlotName.MkSlotName (Text.pack "target")) (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"AttachTargetToEach\",\"value\":{\"slot\":\"target\",\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- CR 701.3a's third arrangement: two slot names and no Filter, since the
  -- destination is targeted rather than found as the effect resolves.
  Spec.it s "AttachBound" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.AttachBound (AttachBound.MkAttachBound (SlotName.MkSlotName (Text.pack "became")) (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"AttachBound\",\"value\":{\"subject\":\"became\",\"destination\":\"target\"}} "
  -- CR 701.3a with the mover a GROUP: an ObjectRef and one destination Filter.
  Spec.it s "AttachAll" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.AttachAll (AttachAll.MkAttachAll (ObjectRef.EachMatching (Filter.HasCardType CardType.Artifact)) Filter.IsSource))
      " {\"type\":\"AttachAll\",\"value\":{\"subjects\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}},\"destination\":{\"type\":\"IsSource\"}}} "
  -- CR 701.3d: the ObjectRef alone.
  Spec.it s "Unattach" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Unattach (ObjectRef.EachMatching Filter.IsSource))
      " {\"type\":\"Unattach\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"IsSource\"}}} "
  Spec.it s "Host" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Host (ObjectRef.EachMatching Filter.IsSource))
      " {\"type\":\"Host\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"IsSource\"}}} "
  -- The ref and the zone are required; every other key is elided at its
  -- default.
  Spec.it s "MoveToZone round-trips every shape, and elides the defaults" $ do
    let slot = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))
        bound = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled"))
        boundSlot = SlotName.MkSlotName (Text.pack "exiled")
        attacking = EntryRiders.MkEntryRiders {EntryRiders.tapped = TapState.Tapped, EntryRiders.attacking = Just EntryAttack.Chosen, EntryRiders.blocking = Nothing, EntryRiders.transformed = False, EntryRiders.counters = Map.empty, EntryRiders.under = EntryController.Instructed (PlayerRef.Relative PlayerRelation.You), EntryRiders.exiledFaceDown = False, EntryRiders.attachedTo = Nothing, EntryRiders.faceDown = Nothing, EntryRiders.flipped = False, EntryRiders.noted = False, EntryRiders.characteristics = Seq.empty, EntryRiders.admitsInstantOrSorcery = False, EntryRiders.countersOf = Nothing, EntryRiders.tappedIf = Nothing, EntryRiders.stickers = []}
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.MoveToZone (MoveToZone.MkMoveToZone slot Zone.Hand EntryRiders.defaultValue Nothing Nothing LibraryPlacement.defaultValue Nothing Piling.Unpiled))
      " {\"type\":\"MoveToZone\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"zone\":\"Hand\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.MoveToZone (MoveToZone.MkMoveToZone slot Zone.Exile EntryRiders.defaultValue (Just boundSlot) Nothing LibraryPlacement.defaultValue Nothing Piling.Unpiled))
      " {\"type\":\"MoveToZone\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"zone\":\"Exile\",\"slot\":\"exiled\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.MoveToZone (MoveToZone.MkMoveToZone bound Zone.Battlefield attacking Nothing Nothing LibraryPlacement.defaultValue Nothing Piling.Unpiled))
      " {\"type\":\"MoveToZone\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"exiled\"},\"zone\":\"Battlefield\",\"riders\":{\"tapped\":\"Tapped\",\"attacking\":{\"type\":\"Chosen\"}}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.MoveToZone (MoveToZone.MkMoveToZone bound Zone.Battlefield attacking (Just boundSlot) Nothing LibraryPlacement.defaultValue Nothing Piling.Unpiled))
      " {\"type\":\"MoveToZone\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"exiled\"},\"zone\":\"Battlefield\",\"riders\":{\"tapped\":\"Tapped\",\"attacking\":{\"type\":\"Chosen\"}},\"slot\":\"exiled\"}} "
    -- CR 113.6m's origin zone alone, the shape a card states when its effect
    -- moves its own source out of a named zone with nothing else to say.
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.MoveToZone (MoveToZone.MkMoveToZone slot Zone.Hand EntryRiders.defaultValue Nothing (Just Zone.Graveyard) LibraryPlacement.defaultValue Nothing Piling.Unpiled))
      " {\"type\":\"MoveToZone\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"zone\":\"Hand\",\"origin\":\"Graveyard\"}} "
    -- Reassembling Skeleton's own shape: riders AND an origin.
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.MoveToZone (MoveToZone.MkMoveToZone slot Zone.Battlefield attacking Nothing (Just Zone.Graveyard) LibraryPlacement.defaultValue Nothing Piling.Unpiled))
      " {\"type\":\"MoveToZone\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"zone\":\"Battlefield\",\"riders\":{\"tapped\":\"Tapped\",\"attacking\":{\"type\":\"Chosen\"}},\"origin\":\"Graveyard\"}} "
    -- The origin zone and the library position, beside the riders and the slot.
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.MoveToZone (MoveToZone.MkMoveToZone slot Zone.Battlefield attacking (Just boundSlot) (Just Zone.Exile) (LibraryPlacement.Stated LibraryPosition.Top) Nothing Piling.Unpiled))
      " {\"type\":\"MoveToZone\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"zone\":\"Battlefield\",\"riders\":{\"tapped\":\"Tapped\",\"attacking\":{\"type\":\"Chosen\"}},\"slot\":\"exiled\",\"origin\":\"Exile\",\"placement\":{\"type\":\"Stated\",\"value\":\"Top\"}}} "
    -- Griptide's shape: a library destination with the end it arrives at, and
    -- nothing else.
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.MoveToZone (MoveToZone.MkMoveToZone slot Zone.Library EntryRiders.defaultValue Nothing Nothing (LibraryPlacement.Stated LibraryPosition.Top) Nothing Piling.Unpiled))
      " {\"type\":\"MoveToZone\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"zone\":\"Library\",\"placement\":{\"type\":\"Stated\",\"value\":\"Top\"}}} "
    -- The default end is ELIDED (Unsummon), and decoding fills it back in.
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.MoveToZone (MoveToZone.MkMoveToZone slot Zone.Library EntryRiders.defaultValue Nothing Nothing (LibraryPlacement.Stated LibraryPosition.Bottom) Nothing Piling.Unpiled))
      " {\"type\":\"MoveToZone\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"zone\":\"Library\"}} "
    -- Evacuation's shape: an EachMatching ref.
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.MoveToZone (MoveToZone.MkMoveToZone (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)) Zone.Hand EntryRiders.defaultValue Nothing Nothing LibraryPlacement.defaultValue Nothing Piling.Unpiled))
      " {\"type\":\"MoveToZone\",\"value\":{\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"zone\":\"Hand\"}} "
  -- Both of Draw's PlayerRef shapes: a controller draw and a targeted one.
  Spec.it s "Draw" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 2) Nothing Nothing Nothing Nothing False))
      " {\"type\":\"Draw\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":2}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Draw (Draw.MkDraw (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (Quantity.Literal 3) Nothing Nothing Nothing Nothing False))
      " {\"type\":\"Draw\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"target\"},\"quantity\":{\"type\":\"Literal\",\"value\":3}}} "
  -- No-Regrets Egret's "you may reveal No-Regrets Egret", which names itself
  -- through CR 113.7's reserved self slot.
  Spec.it s "Reveal" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Reveal (Reveal.MkReveal (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))) Nothing Nothing))
      " {\"type\":\"Reveal\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"self\"}}} "
  -- Into the Wilds' "look at the top card of your library", whose slot the next
  -- clause reads back.
  Spec.it s "LookAt" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.LookAt
          ( LookAt.MkLookAt
              (ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1) Nothing LibraryPosition.Top (Filter.And [])))
              (SlotName.MkSlotName (Text.pack "looked"))
              (PlayerRef.Relative PlayerRelation.You)
          )
      )
      " {\"type\":\"LookAt\",\"value\":{\"ref\":{\"type\":\"TopOfLibrary\",\"value\":{\"count\":{\"type\":\"Literal\",\"value\":1},\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}},\"slot\":\"looked\"}} "
  -- Both of Scry's PlayerRef shapes: Crystal Ball's controller scry and
  -- Kozilek's Command's "target player scries 2".
  Spec.it s "Scry" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Scry (PlayerQuantity.MkPlayerQuantity (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 2)))
      " {\"type\":\"Scry\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":2}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Scry (PlayerQuantity.MkPlayerQuantity (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (Quantity.Literal 2)))
      " {\"type\":\"Scry\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"target\"},\"quantity\":{\"type\":\"Literal\",\"value\":2}}} "
  -- Curate's "Surveil 2", and a distinct tag from Scry's above: the two carry the
  -- same payload and differ only in where the unwanted cards go, so a shared tag
  -- would decode one card's text as the other's.
  Spec.it s "Surveil" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Surveil (Surveil.MkSurveil (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 2) Nothing))
      " {\"type\":\"Surveil\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":2}}} "
  -- Chandra, Chill of Compliance's "Surveil 1. If you put ... this way", the
  -- slot written beside the two shared fields.
  Spec.it s "Surveil, binding a slot" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Surveil (Surveil.MkSurveil (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1) (Just (SlotName.MkSlotName (Text.pack "surveilled")))))
      " {\"type\":\"Surveil\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"slot\":\"surveilled\"}} "
  -- Spin into Myth's "then fateseal 2". The PlayerRef is the FATESEALER, so the
  -- controller spelling is the one a card writes; the opponent whose library is
  -- looked at is chosen as the effect applies and appears nowhere in the data.
  Spec.it s "Fateseal" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Fateseal (PlayerQuantity.MkPlayerQuantity (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 2)))
      " {\"type\":\"Fateseal\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":2}}} "
  -- A guess at a secret number, its payload Parun.Codec.GuessSpec's.
  Spec.it s "Guess" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.Guess
          Guess.MkGuess
            { Guess.subject = GuessSubject.SecretNumber (NumberGuess.MkNumberGuess 1 5 (SlotName.MkSlotName (Text.pack "guessed"))),
              Guess.guesser = PlayerRef.Relative PlayerRelation.You,
              Guess.right = SlotName.MkSlotName (Text.pack "right")
            }
      )
      " {\"type\":\"Guess\",\"value\":{\"subject\":{\"type\":\"SecretNumber\",\"value\":{\"least\":1,\"most\":5,\"slot\":\"guessed\"}},\"guesser\":{\"type\":\"Relative\",\"value\":\"You\"},\"right\":\"right\"}} "
  -- Pulling Teeth's "Clash with an opponent". The payload is the slot the outcome
  -- is bound at and nothing else: the opponent is chosen as the effect applies
  -- (CR 701.30b).
  Spec.it s "Clash" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Clash Clash.MkClash {Clash.slot = SlotName.MkSlotName (Text.pack "won"), Clash.opponent = Nothing, Clash.winner = Nothing, Clash.winningCard = Nothing, Clash.with = Nothing})
      " {\"type\":\"Clash\",\"value\":{\"slot\":\"won\"}} "
  -- CR 702.85b's window over the slot cascade's walk binds; only
  -- Parun.Engine.Keyword.cascade mints it.
  Spec.it s "AsYouCascade" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.AsYouCascade (SlotName.MkSlotName (Text.pack "cascaded")))
      " {\"type\":\"AsYouCascade\",\"value\":\"cascaded\"} "
  -- Merfolk Branchwalker's "it explores", against the trigger-source slot, and
  -- the swept-set shape the ObjectRef also admits.
  Spec.it s "Explore" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Explore (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))))
      " {\"type\":\"Explore\",\"value\":{\"type\":\"InSlot\",\"value\":\"self\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Explore (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"Explore\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- Ponder's "then put them back in any order", against the slot its look bound.
  Spec.it s "Arrange" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Arrange (Arrange.MkArrange (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "looked"))) (PlayerRef.Relative PlayerRelation.You) Nothing Nothing CardSelection.ByChoice Nothing))
      " {\"type\":\"Arrange\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"looked\"}}} "
  -- Raffine's Informant's "it connives", against the trigger-source slot.
  Spec.it s "Connive" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Connive (Connive.MkConnive (Quantity.Literal 1) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self")))))
      " {\"type\":\"Connive\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":1},\"ref\":{\"type\":\"InSlot\",\"value\":\"self\"}}} "
  -- Unbound Flourishing's "double the value of X".
  Spec.it s "SetX Multiplied" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.SetX (SetX.MkSetX (NewX.Multiplied 2) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "thatSpell")))))
      " {\"type\":\"SetX\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"thatSpell\"},\"value\":{\"type\":\"Multiplied\",\"value\":2}}} "
  -- Glava, Five-Advents Mage's "the value of X become 5".
  Spec.it s "SetX" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.SetX (SetX.MkSetX (NewX.Becomes (Quantity.Literal 5)) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "thatSpell")))))
      " {\"type\":\"SetX\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"thatSpell\"},\"value\":{\"type\":\"Becomes\",\"value\":{\"type\":\"Literal\",\"value\":5}}}} "
  Spec.it s "Mill" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Mill (Mill.MkMill (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (Quantity.Literal 2) Nothing Nothing))
      " {\"type\":\"Mill\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"target\"},\"quantity\":{\"type\":\"Literal\",\"value\":2}}} "
  -- CR 729.1's mill, which counts the nonland cards it put in the graveyard.
  Spec.it s "Mill, with a tally" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.Mill
          ( Mill.MkMill
              (PlayerRef.Relative PlayerRelation.You)
              (Quantity.Literal 2)
              ( Just
                  MillTally.MkMillTally
                    { MillTally.slot = SlotName.MkSlotName (Text.pack "milled"),
                      MillTally.filter = Filter.Not (Filter.HasCardType CardType.Land)
                    }
              )
              Nothing
          )
      )
      " {\"type\":\"Mill\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":2},\"tally\":{\"slot\":\"milled\",\"filter\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}}}} "
  Spec.it s "Discard" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Discard (Discard.Counted (CountedDiscard.MkCountedDiscard (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (Quantity.Literal 1) Nothing False)))
      " {\"type\":\"Discard\",\"value\":{\"type\":\"Counted\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"target\"},\"quantity\":{\"type\":\"Literal\",\"value\":1}}}} "
  Spec.it s "LoseLife" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.LoseLife (LifeLoss.MkLifeLoss (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (Quantity.Literal 2) LifeLossCause.ByEffect Nothing))
      " {\"type\":\"LoseLife\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"target\"},\"quantity\":{\"type\":\"Literal\",\"value\":2}}} "
  Spec.it s "GainLife" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.GainLife (PlayerQuantity.MkPlayerQuantity (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1)))
      " {\"type\":\"GainLife\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":1}}} "
  Spec.it s "ExchangeLifeTotals" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ExchangeLifeTotals (LifeExchange.MkLifeExchange (ExchangeSides.WithController (SlotName.MkSlotName (Text.pack "target"))) Nothing))
      " {\"type\":\"ExchangeLifeTotals\",\"value\":{\"sides\":{\"type\":\"WithController\",\"value\":\"target\"}}} "
  Spec.it s "ExchangeLifeTotals between two targets" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ExchangeLifeTotals (LifeExchange.MkLifeExchange (ExchangeSides.BetweenTargets (SlotName.MkSlotName (Text.pack "players"))) Nothing))
      " {\"type\":\"ExchangeLifeTotals\",\"value\":{\"sides\":{\"type\":\"BetweenTargets\",\"value\":\"players\"}}} "
  Spec.it s "ExchangeValues" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ExchangeValues (ExchangeValues.MkExchangeValues (ExchangedValue.LifeTotal (PlayerRef.Relative PlayerRelation.You)) (ExchangedValue.Power (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self")))) Duration.Indefinite))
      " {\"type\":\"ExchangeValues\",\"value\":{\"one\":{\"type\":\"LifeTotal\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"other\":{\"type\":\"Power\",\"value\":{\"type\":\"InSlot\",\"value\":\"self\"}}}} "
  Spec.it s "ExchangeZones" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ExchangeZones (ExchangeZones.MkExchangeZones (PlayerRef.Relative PlayerRelation.You) (ExchangedZones.Own ZonePair.HandAndGraveyard)))
      " {\"type\":\"ExchangeZones\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"zones\":{\"type\":\"Own\",\"value\":\"HandAndGraveyard\"}}} "
  Spec.it s "SetLifeTotal" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.SetLifeTotal (PlayerQuantity.MkPlayerQuantity (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (Quantity.Literal 10)))
      " {\"type\":\"SetLifeTotal\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"target\"},\"quantity\":{\"type\":\"Literal\",\"value\":1e1}}} "
  -- Nullary: the whole choice is the resolving controller's, so there is nothing
  -- for card data to carry.
  Spec.it s "RedistributeLifeTotals" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.RedistributeLifeTotals
      " {\"type\":\"RedistributeLifeTotals\"} "
  Spec.it s "SetCoolness" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.SetCoolness (PlayerQuantity.MkPlayerQuantity (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 0)))
      " {\"type\":\"SetCoolness\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":0}}} "
  -- CR 702.179's speed, up and down. Synthetic Speed Boost's own value.
  Spec.it s "IncreaseSpeed" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.IncreaseSpeed (PlayerQuantity.MkPlayerQuantity (PlayerRef.Relative PlayerRelation.AnyPlayer) (Quantity.Literal 2)))
      " {\"type\":\"IncreaseSpeed\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"},\"quantity\":{\"type\":\"Literal\",\"value\":2}}} "
  -- Its own payload rather than the PlayerQuantity above, over the floor
  -- Spikeshell Harrier prints; see Parun.Types.SpeedDecrease.
  Spec.it s "DecreaseSpeed" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.DecreaseSpeed (SpeedDecrease.MkSpeedDecrease (PlayerRef.HolderOfBound Holder.Controller Hop.Itself (SlotName.MkSlotName (Text.pack "permanent"))) (Quantity.Literal 1) 1))
      " {\"type\":\"DecreaseSpeed\",\"value\":{\"player\":{\"type\":\"HolderOfBound\",\"value\":{\"holder\":\"Controller\",\"hop\":\"Itself\",\"slot\":\"permanent\"}},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"floor\":1}} "
  -- Create's EntryRiders, bound slot and CR 111.2 creator are each ELIDED when
  -- they are the default, exactly like MoveToZone above; the riders and the slot
  -- were once the middle two of four emitted forms, told apart at decode by JSON
  -- TYPE.
  Spec.it s "Create round-trips every combination of its three elided keys" $ do
    let attacking = EntryRiders.MkEntryRiders {EntryRiders.tapped = TapState.Tapped, EntryRiders.attacking = Just EntryAttack.Chosen, EntryRiders.blocking = Nothing, EntryRiders.transformed = False, EntryRiders.counters = Map.empty, EntryRiders.under = EntryController.Instructed (PlayerRef.Relative PlayerRelation.You), EntryRiders.exiledFaceDown = False, EntryRiders.attachedTo = Nothing, EntryRiders.faceDown = Nothing, EntryRiders.flipped = False, EntryRiders.noted = False, EntryRiders.characteristics = Seq.empty, EntryRiders.admitsInstantOrSorcery = False, EntryRiders.countersOf = Nothing, EntryRiders.tappedIf = Nothing, EntryRiders.stickers = []}
        plain = EntryRiders.defaultValue
        slot = SlotName.MkSlotName (Text.pack "token")
        card = Text.pack "Goblin Piker"
        you = PlayerRef.Relative PlayerRelation.You
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Create (Create.MkCreate (Quantity.Literal 2) card plain Nothing you False False Nothing Nothing False [] False False))
      " {\"type\":\"Create\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":2},\"card\":\"Goblin Piker\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Create (Create.MkCreate (Quantity.Literal 1) card plain (Just slot) you False False Nothing Nothing False [] False False))
      " {\"type\":\"Create\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":1},\"card\":\"Goblin Piker\",\"slot\":\"token\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Create (Create.MkCreate (Quantity.Literal 2) card attacking Nothing you False False Nothing Nothing False [] False False))
      " {\"type\":\"Create\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":2},\"card\":\"Goblin Piker\",\"riders\":{\"tapped\":\"Tapped\",\"attacking\":{\"type\":\"Chosen\"}}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Create (Create.MkCreate (Quantity.Literal 1) card attacking (Just slot) you False False Nothing Nothing False [] False False))
      " {\"type\":\"Create\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":1},\"card\":\"Goblin Piker\",\"riders\":{\"tapped\":\"Tapped\",\"attacking\":{\"type\":\"Chosen\"}},\"slot\":\"token\"}} "
    -- CR 111.2's creator, the one key of the three that is not a card's own
    -- name: Rampage of the Clans writes the controller of the permanent the
    -- loop around it bound.
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Create (Create.MkCreate (Quantity.Literal 1) card plain Nothing (PlayerRef.HolderOfBound Holder.Controller Hop.Itself (SlotName.MkSlotName (Text.pack "victim"))) False False Nothing Nothing False [] False False))
      " {\"type\":\"Create\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":1},\"card\":\"Goblin Piker\",\"creator\":{\"type\":\"HolderOfBound\",\"value\":{\"holder\":\"Controller\",\"hop\":\"Itself\",\"slot\":\"victim\"}}}} "
  -- The count elided at one and the destination stated, which is what "conjure a
  -- card named Ornithopter into your hand" prints.
  Spec.it s "Conjure" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Conjure (Conjure.MkConjure Conjure.defaultQuantity (ConjureCards.Written (Text.pack "Ornithopter" :| [])) Conjure.defaultSelection False ConjureDestination.Hand Nothing (PlayerRef.Relative PlayerRelation.You) Nothing []))
      " {\"type\":\"Conjure\",\"value\":{\"cards\":{\"type\":\"Written\",\"value\":[\"Ornithopter\"]},\"destination\":{\"type\":\"Hand\"}}} "
  -- Toralf's Disciple's form: a stated count and a library.
  Spec.it s "Conjure with a stated count" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Conjure (Conjure.MkConjure (Quantity.Literal 4) (ConjureCards.Written (Text.pack "Lightning Bolt" :| [])) Conjure.defaultSelection False (ConjureDestination.Library Nothing) Nothing (PlayerRef.Relative PlayerRelation.You) Nothing []))
      " {\"type\":\"Conjure\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":4},\"cards\":{\"type\":\"Written\",\"value\":[\"Lightning Bolt\"]},\"destination\":{\"type\":\"Library\"}}} "
  -- Both ObjectRef arms have to survive. A count of one is elided, so both of
  -- these write the ref alone.
  Spec.it s "CreateCopy round-trips both ObjectRef arms" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.CreateCopy (CreateCopy.MkCreateCopy (Quantity.Literal 1) (CopyOriginal.OfObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))) EntryRiders.defaultValue Nothing [] (PlayerRef.Relative PlayerRelation.You) False Nothing Zone.Battlefield))
      " {\"type\":\"CreateCopy\",\"value\":{\"original\":{\"type\":\"OfObject\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.CreateCopy (CreateCopy.MkCreateCopy (Quantity.Literal 1) (CopyOriginal.OfObject (ObjectRef.EachMatching (Filter.HasKeyword Keyword.Flying))) EntryRiders.defaultValue Nothing [] (PlayerRef.Relative PlayerRelation.You) False Nothing Zone.Battlefield))
      " {\"type\":\"CreateCopy\",\"value\":{\"original\":{\"type\":\"OfObject\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasKeyword\",\"value\":{\"type\":\"Flying\"}}}}}} "
  -- Kicked Rite of Replication's five.
  Spec.it s "CreateCopy round-trips a count above one" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.CreateCopy (CreateCopy.MkCreateCopy (Quantity.Literal 5) (CopyOriginal.OfObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))) EntryRiders.defaultValue Nothing [] (PlayerRef.Relative PlayerRelation.You) False Nothing Zone.Battlefield))
      " {\"type\":\"CreateCopy\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":5},\"original\":{\"type\":\"OfObject\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}}}} "
  -- Twincast's second sentence and Zada, Hedron Grinder's, against CR 707.10
  -- alone. The three fixtures differ in exactly the key that carries the
  -- answer, which is elided when the card prints none.
  Spec.it s "CopyStackObject round-trips each of CR 707.10's answers" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.CopyStackObject (CopyStackObject.MkCopyStackObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) CopyTargets.ChosenByController CopyStackObject.defaultQuantity CopyStackObject.defaultCopier [] Nothing Nothing Nothing))
      " {\"type\":\"CopyStackObject\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"spell\"},\"targets\":{\"type\":\"ChosenByController\"}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.CopyStackObject (CopyStackObject.MkCopyStackObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) (CopyTargets.ForEach (ObjectRef.EachMatching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)))) CopyStackObject.defaultQuantity CopyStackObject.defaultCopier [] Nothing Nothing Nothing))
      " {\"type\":\"CopyStackObject\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"spell\"},\"targets\":{\"type\":\"ForEach\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}}}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.CopyStackObject (CopyStackObject.MkCopyStackObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) CopyTargets.Copied CopyStackObject.defaultQuantity CopyStackObject.defaultCopier [] Nothing Nothing Nothing))
      " {\"type\":\"CopyStackObject\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"spell\"}}} "
  -- Unstable Shapeshifter's own pair. The two refs take DIFFERENT shapes on
  -- purpose: they are not interchangeable, and a codec that swapped them would
  -- round-trip a symmetric fixture unnoticed.
  Spec.it s "BecomeCopy" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.BecomeCopy (BecomeCopy.MkBecomeCopy (CopyOriginal.OfObject (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "became")))) (ObjectRef.EachMatching Filter.IsSource) Nothing [] False False))
      " {\"type\":\"BecomeCopy\",\"value\":{\"original\":{\"type\":\"OfObject\",\"value\":{\"type\":\"InSlot\",\"value\":\"became\"}},\"subject\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"IsSource\"}}}} "
  Spec.it s "Replace" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.Replace
          Replace.MkReplace
            { Replace.duration = Duration.UntilEndOfTurn,
              Replace.uses = Uses.Once,
              Replace.origin = ReplacementOrigin.Other,
              Replace.condition = Nothing,
              Replace.effect = ReplacementEffect.DestructionR (DestructionR.MkDestructionR Nothing (DestructionRewrite.Regenerate Seq.Empty))
            }
      )
      " {\"type\":\"Replace\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"uses\":\"Once\",\"origin\":\"Other\",\"effect\":{\"type\":\"DestructionR\",\"value\":{\"rewrite\":{\"type\":\"Regenerate\"}}}}} "
  -- CR 614.15 / 616.1a: a self-replacement gated on a nonzero threshold.
  -- CR 207.2c's ability words have no rules meaning, so "Metalcraft" itself
  -- encodes nothing.
  Spec.it s "Replace (a conditional self-replacement)" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.Replace
          Replace.MkReplace
            { Replace.duration = Duration.UntilEndOfTurn,
              Replace.uses = Uses.Once,
              Replace.origin = ReplacementOrigin.SelfReplacement,
              Replace.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.Count threeArtifacts) Comparison.AtLeast (Quantity.Literal 3))),
              Replace.effect = ReplacementEffect.DamageR (DamageR.MkDamageR (DamagePattern.MkDamagePattern Nothing Filter.IsSource Nothing Nothing Nothing Nothing Nothing Nothing) (DamageRewrite.Scale (Scaling.Exactly (Quantity.Literal 4))) Seq.empty False False)
            }
      )
      " {\"type\":\"Replace\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"uses\":\"Once\",\"origin\":\"SelfReplacement\",\"condition\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"Count\",\"value\":{\"scope\":{\"type\":\"InZone\",\"value\":{\"zone\":\"Battlefield\",\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}}},\"filter\":{\"type\":\"And\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Artifact\"},{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}]},\"aggregation\":{\"type\":\"Members\"}}},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":3}}},\"effect\":{\"type\":\"DamageR\",\"value\":{\"matching\":{\"whatSource\":{\"type\":\"IsSource\"}},\"rewrite\":{\"type\":\"Scale\",\"value\":{\"type\":\"Exactly\",\"value\":{\"type\":\"Literal\",\"value\":4}}}}}}} "
  -- CR 614.10a: a slot read, plus the whole-phase selector -- the arm a Phase
  -- alone cannot spell (CR 500.1).
  Spec.it s "SkipPhase" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.SkipPhase (SkipPhase.MkSkipPhase (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (SkipWindow.PartOfTurn (PhaseSelector.Step (Phase.Beginning BeginningStep.DrawStep))) Uses.Once Duration.Indefinite SkipPhase.defaultCount))
      " {\"type\":\"SkipPhase\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"target\"},\"selector\":{\"type\":\"Step\",\"value\":{\"type\":\"Beginning\",\"value\":\"DrawStep\"}}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.SkipPhase (SkipPhase.MkSkipPhase (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (SkipWindow.PartOfTurn PhaseSelector.CombatPhase) Uses.Once Duration.Indefinite SkipPhase.defaultCount))
      " {\"type\":\"SkipPhase\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"target\"},\"selector\":{\"type\":\"CombatPhase\"}}} "
  -- CR 116.2c.
  Spec.it s "LaterPayment" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.LaterPayment (LaterPayment.MkLaterPayment Duration.UntilEndOfTurn (Cost.MkCost Nothing []) (PlayerRef.Relative PlayerRelation.You) (Seq.singleton (Effect.Proliferate Nothing)) Uses.Unlimited))
      " {\"type\":\"LaterPayment\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"cost\":{\"mana\":null},\"effects\":[{\"type\":\"Proliferate\"}]}} "
  -- CR 615.7.
  Spec.it s "PreventNextDamage" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PreventNextDamage (PreventNextDamage.MkPreventNextDamage Duration.UntilEndOfTurn Nothing (Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))) Nothing Nothing Nothing (Filter.And []) (Quantity.Literal 4) Seq.empty))
      " {\"type\":\"PreventNextDamage\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"quantity\":{\"type\":\"Literal\",\"value\":4}}} "
  -- CR 615.5's additional effect (Test of Faith) and CR 510.2's kind (Decorated
  -- Griffin's "the next 1 COMBAT damage"). Both elided above; written here, so
  -- the defaulted keys are proven to DECODE and the recursion into an effect
  -- inside an effect is round-tripped.
  Spec.it s "PreventNextDamage with a kind and a CR 615.5 rider" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.PreventNextDamage
          PreventNextDamage.MkPreventNextDamage
            { PreventNextDamage.duration = Duration.UntilEndOfTurn,
              PreventNextDamage.kind = Just DamageKind.Combat,
              PreventNextDamage.ref = Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))),
              PreventNextDamage.whatRecipient = Nothing,
              PreventNextDamage.whoRecipient = Nothing,
              PreventNextDamage.chosenSource = Nothing,
              PreventNextDamage.whatSource = Filter.And [],
              PreventNextDamage.quantity = Quantity.Literal 3,
              PreventNextDamage.riders =
                Seq.singleton (Effect.PutCounters (PutCounters.MkPutCounters CounterKind.PlusOnePlusOne [] (Quantity.InSlot (SlotName.MkSlotName (Text.pack "thatMuch"))) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) Nothing Nothing Nothing []))
            }
      )
      " {\"type\":\"PreventNextDamage\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"kind\":\"Combat\",\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"quantity\":{\"type\":\"Literal\",\"value\":3},\"riders\":[{\"type\":\"PutCounters\",\"value\":{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"quantity\":{\"type\":\"InSlot\",\"value\":\"thatMuch\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}}}]}} "
  -- CR 615.8: the third shield, Deflecting Palm's "a source of your choice",
  -- written as the trivial predicate since only an absent key asks no one.
  Spec.it s "NextDamageInstance" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance Duration.UntilEndOfTurn Nothing (Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "you")))) Nothing Nothing DamageDirection.DealtTo (Just (Filter.And [])) (Filter.And []) Seq.empty NextDamageOutcome.Prevented))
      " {\"type\":\"NextDamageInstance\",\"value\":{\"chosenSource\":{\"type\":\"And\",\"value\":[]},\"duration\":{\"type\":\"UntilEndOfTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"you\"}}} "
  -- The same shield with a NARROWED chosen source: CR 609.7a's choice held to
  -- a property.
  Spec.it s "NextDamageInstance with a narrowed chosen source" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance Duration.UntilEndOfTurn Nothing (Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))) Nothing Nothing DamageDirection.DealtTo (Just (Filter.HasCardType CardType.Creature)) (Filter.And []) Seq.empty NextDamageOutcome.Prevented))
      " {\"type\":\"NextDamageInstance\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"chosenSource\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- Forcefield's shield: CR 615.8's instance held to combat damage, with all but
  -- 1 of it prevented.
  Spec.it s "NextDamageInstance with a kind and a floor" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance Duration.UntilEndOfTurn (Just DamageKind.Combat) (Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "you")))) Nothing Nothing DamageDirection.DealtTo (Just (Filter.And [])) (Filter.And []) Seq.empty (NextDamageOutcome.PreventedAllBut 1)))
      " {\"type\":\"NextDamageInstance\",\"value\":{\"chosenSource\":{\"type\":\"And\",\"value\":[]},\"duration\":{\"type\":\"UntilEndOfTurn\"},\"kind\":\"Combat\",\"ref\":{\"type\":\"InSlot\",\"value\":\"you\"},\"outcome\":{\"type\":\"PreventedAllBut\",\"value\":1}}} "
  -- CR 615.5's additional effect on the same shield: Reverse Damage's "you gain
  -- life equal to the damage prevented this way".
  Spec.it s "NextDamageInstance with a rider" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance Duration.UntilEndOfTurn Nothing (Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "you")))) Nothing Nothing DamageDirection.DealtTo (Just (Filter.And [])) (Filter.And []) (Seq.singleton (Effect.GainLife (PlayerQuantity.MkPlayerQuantity (PlayerRef.Relative PlayerRelation.You) (Quantity.InSlot (SlotName.MkSlotName (Text.pack "thatMuch")))))) NextDamageOutcome.Prevented))
      " {\"type\":\"NextDamageInstance\",\"value\":{\"chosenSource\":{\"type\":\"And\",\"value\":[]},\"duration\":{\"type\":\"UntilEndOfTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"you\"},\"riders\":[{\"type\":\"GainLife\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"InSlot\",\"value\":\"thatMuch\"}}}]}} "
  -- Shadowbane's shield: no ref, its recipients described instead.
  Spec.it s "NextDamageInstance with described recipients" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance Duration.UntilEndOfTurn Nothing Nothing (Just (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You))) (Just PlayerRelation.You) DamageDirection.DealtTo (Just (Filter.And [])) (Filter.And []) Seq.empty NextDamageOutcome.Prevented))
      " {\"type\":\"NextDamageInstance\",\"value\":{\"chosenSource\":{\"type\":\"And\",\"value\":[]},\"duration\":{\"type\":\"UntilEndOfTurn\"},\"whatRecipient\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}},\"whoRecipient\":\"You\"}} "
  -- Awe Strike's shield: the ref names the SOURCE, so the key is written.
  Spec.it s "NextDamageInstance dealt by its ref" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance Duration.UntilEndOfTurn Nothing (Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))) Nothing Nothing DamageDirection.DealtBy Nothing (Filter.And []) Seq.empty NextDamageOutcome.Prevented))
      " {\"type\":\"NextDamageInstance\",\"value\":{\"direction\":\"DealtBy\",\"duration\":{\"type\":\"UntilEndOfTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
  -- Circle of Solace's shield: CR 609.7b's described source, nobody choosing.
  Spec.it s "NextDamageInstance with a described source" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.NextDamageInstance (NextDamageInstance.MkNextDamageInstance Duration.UntilEndOfTurn Nothing (Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "you")))) Nothing Nothing DamageDirection.DealtTo Nothing (Filter.HasCardType CardType.Creature) Seq.empty NextDamageOutcome.Prevented))
      " {\"type\":\"NextDamageInstance\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"you\"},\"whatSource\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- CR 608.2f: Soulfire Eruption's per-object body, the other nesting of an
  -- effect inside an effect -- a DealDamage reading the mana value of the card
  -- an earlier body instruction exiled for THIS member.
  Spec.it s "ForEach" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.ForEach
          ForEach.MkForEach
            { ForEach.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "victims")),
              ForEach.members = LoopMembers.Every,
              ForEach.slot = SlotName.MkSlotName (Text.pack "victim"),
              ForEach.body =
                Seq.singleton (Effect.DealDamage (DealDamage.MkDealDamage (Seq.singleton (DamagePart.MkDamagePart (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "victim"))) (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot (SlotName.MkSlotName (Text.pack "exiled")) (Quantity.Measure Measure.ManaValue))))) Nothing Nothing Nothing Nothing Nothing Nothing False False)),
              -- CR 608.2f's third sentence, which that rule's own Soulfire
              -- Eruption example states: the library cannot be exiled from twice
              -- at the same time.
              ForEach.individually = True,
              ForEach.payGate = Nothing,
              ForEach.outcomes = Map.empty,
              ForEach.order = LoopOrder.Apnap
            }
      )
      " {\"type\":\"ForEach\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"victims\"},\"slot\":\"victim\",\"body\":[{\"type\":\"DealDamage\",\"value\":{\"parts\":[{\"ref\":{\"type\":\"InSlot\",\"value\":\"victim\"},\"quantity\":{\"type\":\"AgainstSlot\",\"value\":{\"slot\":\"exiled\",\"quantity\":{\"type\":\"Measure\",\"value\":\"ManaValue\"}}}}]}}],\"individually\":true}} "
  -- The number loop, its body reading the number it binds.
  Spec.it s "ForEachNumber" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.ForEachNumber
          ForEachNumber.MkForEachNumber
            { ForEachNumber.upTo = Quantity.InSlot (SlotName.MkSlotName (Text.pack "X")),
              ForEachNumber.slot = SlotName.MkSlotName (Text.pack "number"),
              ForEachNumber.body = Seq.singleton (Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.InSlot (SlotName.MkSlotName (Text.pack "number"))) Nothing Nothing Nothing Nothing False)),
              ForEachNumber.payGate = Nothing,
              ForEachNumber.individually = False
            }
      )
      " {\"type\":\"ForEachNumber\",\"value\":{\"upTo\":{\"type\":\"InSlot\",\"value\":\"X\"},\"slot\":\"number\",\"body\":[{\"type\":\"Draw\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"InSlot\",\"value\":\"number\"}}}]}} "
  Spec.it s "Repeat" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Repeat (Repeat.MkRepeat (Again.AskPlayer (PlayerRef.Relative PlayerRelation.You)) (Seq.singleton (Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1) Nothing Nothing Nothing Nothing False))) Seq.empty Nothing Nothing Seq.empty Nothing Set.empty))
      " {\"type\":\"Repeat\",\"value\":{\"again\":{\"type\":\"AskPlayer\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"body\":[{\"type\":\"Draw\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":1}}}]}} "
  -- Grist, the Hunger Tide's +1: go again only while the process's tally says so.
  Spec.it s "RepeatIf" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.RepeatIf
          RepeatIf.MkRepeatIf
            { RepeatIf.process = Seq.singleton (Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1) Nothing Nothing Nothing Nothing False)),
              RepeatIf.condition = Condition.Compares (Compares.MkCompares (Quantity.InSlot (SlotName.MkSlotName (Text.pack "milled"))) Comparison.AtLeast (Quantity.Literal 1)),
              RepeatIf.ifHolds = Seq.empty,
              RepeatIf.across = Set.empty
            }
      )
      " {\"type\":\"RepeatIf\",\"value\":{\"process\":[{\"type\":\"Draw\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":1}}}],\"condition\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"InSlot\",\"value\":\"milled\"},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":1}}},\"ifHolds\":[]}} "
  -- CR 615.1: the same shield with no amount to spend (Selfless Squire).
  Spec.it s "PreventAllDamage" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PreventAllDamage (PreventAllDamage.MkPreventAllDamage Duration.UntilEndOfTurn Nothing (Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "you")))) Nothing Nothing DamageDirection.DealtTo Nothing (Filter.And []) Seq.empty RiderObligation.Mandatory))
      " {\"type\":\"PreventAllDamage\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"you\"}}} "
  -- The same shield with both defaulted keys written: CR 510.2's kind
  -- (Inkshield's "all COMBAT damage") and CR 615.5's rider (Brace for Impact's
  -- +1/+1 counter). Elided above, so this is what proves they decode.
  Spec.it s "PreventAllDamage with a kind and a CR 615.5 rider" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.PreventAllDamage
          PreventAllDamage.MkPreventAllDamage
            { PreventAllDamage.duration = Duration.UntilEndOfTurn,
              PreventAllDamage.kind = Just DamageKind.Combat,
              PreventAllDamage.ref = Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))),
              PreventAllDamage.whatRecipient = Nothing,
              PreventAllDamage.whoRecipient = Nothing,
              PreventAllDamage.direction = DamageDirection.DealtTo,
              PreventAllDamage.chosenSource = Nothing,
              PreventAllDamage.whatSource = Filter.And [],
              PreventAllDamage.riders =
                Seq.singleton (Effect.PutCounters (PutCounters.MkPutCounters CounterKind.PlusOnePlusOne [] (Quantity.InSlot (SlotName.MkSlotName (Text.pack "thatMuch"))) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) Nothing Nothing Nothing [])),
              PreventAllDamage.riderObligation = RiderObligation.Mandatory
            }
      )
      " {\"type\":\"PreventAllDamage\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"kind\":\"Combat\",\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"riders\":[{\"type\":\"PutCounters\",\"value\":{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"quantity\":{\"type\":\"InSlot\",\"value\":\"thatMuch\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}}}]}} "
  -- CR 614.9: Turn the Tables, whose kind field is PRINTED ("all combat
  -- damage") and whose two refs are the source side then the destination.
  Spec.it s "RedirectDamage" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.RedirectDamage
          RedirectDamage.MkRedirectDamage
            { RedirectDamage.duration = Duration.UntilEndOfTurn,
              RedirectDamage.kind = Just DamageKind.Combat,
              RedirectDamage.amount = Nothing,
              RedirectDamage.from = Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "you"))),
              RedirectDamage.whatRecipient = Nothing,
              RedirectDamage.whoRecipient = Nothing,
              RedirectDamage.to = RedirectDestination.Fixed (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))),
              RedirectDamage.chosenSource = Nothing,
              RedirectDamage.uses = Uses.Unlimited,
              RedirectDamage.whatSource = Filter.And [],
              RedirectDamage.direction = DamageDirection.DealtTo,
              RedirectDamage.optional = False
            }
      )
      " {\"type\":\"RedirectDamage\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"kind\":\"Combat\",\"from\":{\"type\":\"InSlot\",\"value\":\"you\"},\"to\":{\"type\":\"Fixed\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}}}} "
  -- CR 113.9: this opcode counters an ability as well as a spell, with the type
  -- unchanged, so the wire shape is too.
  Spec.it s "Counter" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Counter (Counter.MkCounter (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) Nothing Nothing Nothing))
      " {\"type\":\"Counter\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"spell\"}}} "
  -- Swift Silence's "counter all other spells. Draw a card for each spell
  -- countered this way": the swept set and the slot the count is bound at, which
  -- is the pair a targeted counterspell writes neither of.
  Spec.it s "Counter over a swept set, binding what it countered" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Counter (Counter.MkCounter (ObjectRef.EachSpell (Filter.Not Filter.IsSource)) (Just (SlotName.MkSlotName (Text.pack "countered"))) Nothing Nothing))
      " {\"type\":\"Counter\",\"value\":{\"ref\":{\"type\":\"EachSpell\",\"value\":{\"type\":\"Not\",\"value\":{\"type\":\"IsSource\"}}},\"slot\":\"countered\"}} "
  -- CR 701.24: an ObjectRef, tagged InSlot around the slot name.
  -- Riftsweeper's shape -- the library is derived from the objects it names (CR
  -- 400.3), so there is no second field to write.
  Spec.it s "ShuffleIntoLibrary" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.ShuffleIntoLibrary
          ShuffleIntoLibrary.MkShuffleIntoLibrary
            { ShuffleIntoLibrary.library = Nothing,
              ShuffleIntoLibrary.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
              ShuffleIntoLibrary.slot = Nothing
            }
      )
      " {\"type\":\"ShuffleIntoLibrary\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
  -- CR 701.24c's named library (Dwell on the Past's "their library"): the pair
  -- form: both keys written, where the case above elides the absent one.
  Spec.it s "ShuffleIntoLibrary naming the library" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.ShuffleIntoLibrary
          ShuffleIntoLibrary.MkShuffleIntoLibrary
            { ShuffleIntoLibrary.library = Just (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "player"))),
              ShuffleIntoLibrary.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "cards")),
              ShuffleIntoLibrary.slot = Nothing
            }
      )
      " {\"type\":\"ShuffleIntoLibrary\",\"value\":{\"library\":{\"type\":\"InSlot\",\"value\":\"player\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"cards\"}}} "
  -- CR 123.3: who places, onto what, and which kinds.
  Spec.it s "PutSticker" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PutSticker (PutSticker.MkPutSticker (PlayerRef.Relative PlayerRelation.You) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))) (Set.singleton StickerKind.Art) Nothing False (Just (SlotName.MkSlotName (Text.pack "placed"))) False Nothing))
      " {\"type\":\"PutSticker\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"self\"},\"kinds\":[\"Art\"],\"bound\":\"placed\"}} "
  -- CR 123.3c: Pin Collection's cap and waiver.
  Spec.it s "PutSticker with a ticket cap, free" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PutSticker (PutSticker.MkPutSticker (PlayerRef.Relative PlayerRelation.You) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))) (Set.singleton StickerKind.Ability) (Just (Quantity.InSlot (SlotName.MkSlotName (Text.pack "X")))) True Nothing False Nothing))
      " {\"type\":\"PutSticker\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"self\"},\"kinds\":[\"Ability\"],\"ticketCap\":{\"type\":\"InSlot\",\"value\":\"X\"},\"free\":true}} "
  -- CR 123.3: Knight in _____ Armor's "you may put".
  Spec.it s "PutSticker, optional" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PutSticker (PutSticker.MkPutSticker (PlayerRef.Relative PlayerRelation.You) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))) (Set.singleton StickerKind.Name) Nothing False Nothing True Nothing))
      " {\"type\":\"PutSticker\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"self\"},\"kinds\":[\"Name\"],\"optional\":true}} "
  -- CR 123.3d: a sticker moved off another object.
  Spec.it s "PutSticker, moved" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PutSticker (PutSticker.MkPutSticker (PlayerRef.Relative PlayerRelation.You) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))) (Set.singleton StickerKind.Art) Nothing False Nothing False (Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "source"))))))
      " {\"type\":\"PutSticker\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"self\"},\"kinds\":[\"Art\"],\"from\":{\"type\":\"InSlot\",\"value\":\"source\"}}} "
  -- CR 407.4: the anteing player, the objects, and the slot binding them.
  Spec.it s "Ante" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Ante (Ante.MkAnte (PlayerRef.Relative PlayerRelation.You) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))) (Just (SlotName.MkSlotName (Text.pack "bird")))))
      " {\"type\":\"Ante\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"self\"},\"slot\":\"bird\"}} "
  -- CR 407.3: the new owner and what changes owner.
  Spec.it s "SetOwner" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.SetOwner (SetOwner.MkSetOwner (PlayerRef.Relative PlayerRelation.You) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "card")))))
      " {\"type\":\"SetOwner\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"card\"}}} "
  -- CR 701.12a: the two refs whose objects trade owners.
  Spec.it s "ExchangeOwnership" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ExchangeOwnership (ExchangeOwnership.MkExchangeOwnership (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (ObjectRef.FromAnywhere (FromAnywhere.MkFromAnywhere {FromAnywhere.slot = SlotName.MkSlotName (Text.pack "self"), FromAnywhere.among = Nothing, FromAnywhere.reach = Reach.PublicZone}))))
      " {\"type\":\"ExchangeOwnership\",\"value\":{\"one\":{\"type\":\"InSlot\",\"value\":\"target\"},\"other\":{\"type\":\"FromAnywhere\",\"value\":{\"slot\":\"self\"}}}} "
  -- CR 701.12d: the card and the top card of a library trade zones.
  Spec.it s "ExchangeCardZones" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ExchangeCardZones (ExchangeCardZones.MkExchangeCardZones (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "card"))) (ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1) Nothing LibraryPosition.Top (Filter.And []))) False))
      " {\"type\":\"ExchangeCardZones\",\"value\":{\"one\":{\"type\":\"InSlot\",\"value\":\"card\"},\"other\":{\"type\":\"TopOfLibrary\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"count\":{\"type\":\"Literal\",\"value\":1}}}}} "
  -- CR 701.24a on its own: the arm above with no ref at all, so the payload is a
  -- bare PlayerRef. Undercity's "then shuffle" is what writes it.
  Spec.it s "Shuffle" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Shuffle (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"Shuffle\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  -- CR 707.13: the names Garth One-Eye lists, in printed order.
  Spec.it s "OfferNamedCopy" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.OfferNamedCopy (OfferNamedCopy.MkOfferNamedCopy (NamedCopySource.Unchosen (CardName.MkCardName (Text.pack "Disenchant") :| [CardName.MkCardName (Text.pack "Black Lotus")])) 1 CastOffer.defaultValue Nothing CopyChoice.CastOne CastObligation.Optional))
      " {\"type\":\"OfferNamedCopy\",\"value\":{\"names\":{\"type\":\"Unchosen\",\"value\":[\"Disenchant\",\"Black Lotus\"]}}} "
  -- CR 104.3e, a bare PlayerRef too. Door to Nothingness writes the targeted
  -- spelling; Final Fortune and the Pacts write this self one.
  Spec.it s "LoseGame" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.LoseGame (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"LoseGame\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "WinGame" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.WinGame (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"WinGame\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "DrawGame" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.DrawGame
      " {\"type\":\"DrawGame\"} "
  Spec.it s "WinnerWinsMatch" $
    CommonSpec.assertCodec
      s
      codec
      Effect.WinnerWinsMatch
      " {\"type\":\"WinnerWinsMatch\"} "
  Spec.it s "ReverseTurnOrder" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.ReverseTurnOrder
      " {\"type\":\"ReverseTurnOrder\"} "
  -- CR 608.2g, in the shape rule 310.12b's battles and rule 702's keywords mint
  -- in the engine (Parun.Engine.Battle, Parun.Engine.Keyword): both defaulted keys
  -- elided. Wild Evocation is the one card that writes them, and
  -- Parun.Codec.OfferCastSpec covers that spelling.
  Spec.it s "OfferCast" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.OfferCast
          OfferCast.MkOfferCast
            { OfferCast.ref = Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled"))),
              OfferCast.outsideTheGame = Nothing,
              OfferCast.caster = PlayerRef.Relative PlayerRelation.You,
              OfferCast.optionality = CastObligation.Optional,
              OfferCast.offer = CastOffer.defaultValue,
              OfferCast.repetition = CastRepetition.Once,
              OfferCast.copied = False,
              OfferCast.verb = PermissionVerb.Cast,
              OfferCast.controlWhileResolving = False,
              OfferCast.handingChoices = False,
              OfferCast.targeting = Nothing,
              OfferCast.slot = Nothing
            }
      )
      " {\"type\":\"OfferCast\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"exiled\"}}} "
    -- CR 310.12b's two riders, which is what stops the offer being elided.
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.OfferCast
          OfferCast.MkOfferCast
            { OfferCast.ref = Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled"))),
              OfferCast.outsideTheGame = Nothing,
              OfferCast.caster = PlayerRef.Relative PlayerRelation.You,
              OfferCast.optionality = CastObligation.Optional,
              OfferCast.offer =
                CastOffer.Type.MkCastOffer
                  { CastOffer.Type.transformed = True,
                    CastOffer.Type.withoutPayingManaCost = True,
                    CastOffer.Type.payingManaValue = Nothing,
                    CastOffer.Type.payingInstead = Nothing,
                    CastOffer.Type.spending = ManaSpending.AsProduced,
                    CastOffer.Type.restriction = Nothing,
                    CastOffer.Type.offeredBy = Nothing,
                    CastOffer.Type.faceDown = Nothing,
                    CastOffer.Type.payableFromSpent = False,
                    CastOffer.Type.reduction = 0,
                    CastOffer.Type.additionalMana = Nothing,
                    CastOffer.Type.x = Nothing,
                    CastOffer.Type.additionalModes = 0,
                    CastOffer.Type.withoutExtraTurns = False
                  },
              OfferCast.repetition = CastRepetition.Once,
              OfferCast.copied = False,
              OfferCast.verb = PermissionVerb.Cast,
              OfferCast.controlWhileResolving = False,
              OfferCast.handingChoices = False,
              OfferCast.targeting = Nothing,
              OfferCast.slot = Nothing
            }
      )
      " {\"type\":\"OfferCast\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"exiled\"},\"offer\":{\"transformed\":true,\"withoutPayingManaCost\":true}}} "
  Spec.it s "PutCounters" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PutCounters (PutCounters.MkPutCounters CounterKind.PlusOnePlusOne [] (Quantity.Literal 1) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "creature"))) Nothing Nothing Nothing []))
      " {\"type\":\"PutCounters\",\"value\":{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"ref\":{\"type\":\"InSlot\",\"value\":\"creature\"}}} "
  -- The ObjectRef's other arm: a Filter is an object where a slot is a string, so
  -- the widening left every card's spelling alone (Parun.Codec.ObjectRef).
  Spec.it s "PutCounters over a swept set" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PutCounters (PutCounters.MkPutCounters CounterKind.PlusOnePlusOne [] (Quantity.Literal 1) (ObjectRef.EachMatching (Filter.HasDesignation Designation.Renowned)) Nothing Nothing Nothing []))
      " {\"type\":\"PutCounters\",\"value\":{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasDesignation\",\"value\":\"Renowned\"}}}} "
  -- CR 608.2d: a division bound for a later instruction, under its own tag.
  Spec.it s "Divide" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Divide (Divide.MkDivide (Quantity.Literal 3) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "wolves"))) (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 0) (SlotName.MkSlotName (Text.pack "split"))))
      " {\"type\":\"Divide\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":3},\"among\":{\"type\":\"InSlot\",\"value\":\"wolves\"},\"slot\":\"split\"}} "
  -- CR 122.5: a third tag, not the other two in sequence -- the move is atomic
  -- where the pair is not, so a card file must be able to say which it printed.
  Spec.it s "MoveCounters" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.MoveCounters (MoveCounters.MkMoveCounters (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))) (MovedKinds.Chosen (Quantity.Literal 1)) Nothing Nothing (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "became")))))
      " {\"type\":\"MoveCounters\",\"value\":{\"from\":{\"type\":\"InSlot\",\"value\":\"self\"},\"to\":{\"type\":\"InSlot\",\"value\":\"became\"}}} "
  -- CR 122.8: a fourth tag, and the only counter opcode whose payload names
  -- neither a kind nor a count -- the whole tally the read object had is what
  -- crosses.
  Spec.it s "PutCountersFrom" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PutCountersFrom (PutCountersFrom.MkPutCountersFrom (SlotName.MkSlotName (Text.pack "self")) Nothing (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "creature"))) Nothing))
      " {\"type\":\"PutCountersFrom\",\"value\":{\"from\":\"self\",\"ref\":{\"type\":\"InSlot\",\"value\":\"creature\"}}} "
  Spec.it s "PutCounterOfEachKind" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PutCounterOfEachKind (PutCounterOfEachKind.MkPutCounterOfEachKind (CounterKindsFrom.KindsOn (ObjectRef.EachMatching (Filter.And []))) KindsPut.Every False (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "fish"))) Nothing))
      " {\"type\":\"PutCounterOfEachKind\",\"value\":{\"among\":{\"type\":\"KindsOn\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"And\",\"value\":[]}}},\"ref\":{\"type\":\"InSlot\",\"value\":\"fish\"}}} "
  -- CR 122: PutCounters' mirror, and a distinct tag -- a signed amount under one
  -- tag would make the two indistinguishable in a card file.
  Spec.it s "RemoveCounters" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.RemoveCounters (RemoveCounters.MkRemoveCounters CounterKind.MinusOneMinusOne (Quantity.Literal 1) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) Nothing))
      " {\"type\":\"RemoveCounters\",\"value\":{\"kind\":{\"type\":\"MinusOneMinusOne\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
  -- Each RemovalCount arm, and the tally written only where it is bound.
  Spec.it s "RemoveCountersAmong" $ do
    let among count tally = Effect.RemoveCountersAmong (RemoveCountersAmong.MkRemoveCountersAmong count (ObjectRef.EachMatching Filter.IsSource) (WhichCounters.OfKind CounterKind.Stun) tally Nothing)
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (among (RemovalCount.Exactly (Quantity.Literal 3)) Nothing)
      " {\"type\":\"RemoveCountersAmong\",\"value\":{\"count\":{\"type\":\"Exactly\",\"value\":{\"type\":\"Literal\",\"value\":3}},\"from\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"IsSource\"}},\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"Stun\"}}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (among (RemovalCount.UpTo (Quantity.Literal 3)) (Just (SlotName.MkSlotName (Text.pack "removed"))))
      " {\"type\":\"RemoveCountersAmong\",\"value\":{\"count\":{\"type\":\"UpTo\",\"value\":{\"type\":\"Literal\",\"value\":3}},\"from\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"IsSource\"}},\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"Stun\"}},\"tally\":\"removed\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (among RemovalCount.AnyNumber Nothing)
      " {\"type\":\"RemoveCountersAmong\",\"value\":{\"count\":{\"type\":\"AnyNumber\"},\"from\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"IsSource\"}},\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"Stun\"}}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (among RemovalCount.All Nothing)
      " {\"type\":\"RemoveCountersAmong\",\"value\":{\"count\":{\"type\":\"All\"},\"from\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"IsSource\"}},\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"Stun\"}}}} "
  -- Counters of any kind at an exact count, in any number, up to a count or
  -- all: Spinal Parasite's, Eventide's Shadow's, Mabel, Bitter Recluse's and
  -- Suncleanser's forms are accepted, as is all of one kind (Oblivion Stone).
  Spec.it s "RemoveCountersAmong of any kind" $ do
    let decoded json = Codec.decode RemoveCountersAmong.Codec.codec =<< Common.parse (Text.pack json)
    Spec.assertBool s (Either.isRight (decoded "{\"count\":{\"type\":\"AnyNumber\"},\"from\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"IsSource\"}},\"kind\":{\"type\":\"OfAnyKind\"}}")) "expected any number of any kind to decode"
    Spec.assertBool s (Either.isRight (decoded "{\"count\":{\"type\":\"All\"},\"from\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"IsSource\"}},\"kind\":{\"type\":\"OfAnyKind\"}}")) "expected all of any kind to decode"
    Spec.assertBool s (Either.isRight (decoded "{\"count\":{\"type\":\"All\"},\"from\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"IsSource\"}},\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"Stun\"}}}")) "expected all of one kind to decode"
    Spec.assertBool s (Either.isRight (decoded "{\"count\":{\"type\":\"UpTo\",\"value\":{\"type\":\"Literal\",\"value\":3}},\"from\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"IsSource\"}},\"kind\":{\"type\":\"OfAnyKind\"}}")) "expected up to three of any kind to decode"
    Spec.assertBool s (Either.isRight (decoded "{\"count\":{\"type\":\"Exactly\",\"value\":{\"type\":\"Literal\",\"value\":1}},\"from\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"IsSource\"}},\"kind\":{\"type\":\"OfAnyKind\"}}")) "expected exactly one of any kind to decode"
  -- Every PlayerRef shape the opcode accepts: the self-scoped one, and the slot
  -- read CR 702.70a needs.
  Spec.it s "GainPlayerCounters" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.GainPlayerCounters (PlayerCounters.MkPlayerCounters (PlayerRef.Relative PlayerRelation.You) PlayerCounterKind.Energy (Quantity.Literal 2) []))
      " {\"type\":\"GainPlayerCounters\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"kind\":\"Energy\",\"quantity\":{\"type\":\"Literal\",\"value\":2}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.GainPlayerCounters (PlayerCounters.MkPlayerCounters (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer"))) PlayerCounterKind.Poison (Quantity.Literal 3) []))
      " {\"type\":\"GainPlayerCounters\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"},\"kind\":\"Poison\",\"quantity\":{\"type\":\"Literal\",\"value\":3}}} "
  -- The mirror opcode, on the same wire shape and a DIFFERENT tag: CR 729.1's
  -- removal must never decode as a gain.
  Spec.it s "RemovePlayerCounters" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.RemovePlayerCounters (RemovePlayerCounters.MkRemovePlayerCounters (PlayerRef.Relative PlayerRelation.You) PlayerCounterKind.Rad (Quantity.InSlot (SlotName.MkSlotName (Text.pack "milled"))) Nothing))
      " {\"type\":\"RemovePlayerCounters\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"kind\":\"Rad\",\"quantity\":{\"type\":\"InSlot\",\"value\":\"milled\"}}} "
  -- CR 701.26a's Tap is Untap's mirror and shares its wire shape, so the two
  -- must not collapse into one tag.
  Spec.it s "Tap round-trips, and is not Untap" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Tap (Tap.plain (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))))
      " {\"type\":\"Tap\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
    Spec.assertBool
      s
      ( toJson (Effect.Tap (Tap.plain (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))))
          /= toJson (Effect.Untap (Untap.plain (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))))
      )
      "Tap and Untap of the same slot encode differently"
  Spec.it s "Untap round-trips both ObjectRef arms" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Untap (Untap.plain (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))))
      " {\"type\":\"Untap\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Untap (Untap.plain (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature))))
      " {\"type\":\"Untap\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- Hokori, Dust Drinker's "that player untaps".
  Spec.it s "Untap naming who untaps round-trips" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Untap (Untap.MkUntap (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (Just (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer"))))))
      " {\"type\":\"UntapBy\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"untapper\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"}}} "
  -- CR 701.35a. Both ObjectRef arms, since the pool prints one of each: Azorius
  -- Arrester's "detain target creature an opponent controls" is the slot, and
  -- Lavinia of the Tenth's "detain each nonland permanent your opponents control"
  -- is the filter. It shares Tap's and Untap's wire shape, so it must not collapse
  -- into either tag.
  Spec.it s "Detain round-trips both ObjectRef arms, and is not Tap" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Detain (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"Detain\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Detain (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"Detain\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
    Spec.assertBool
      s
      ( toJson (Effect.Detain (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
          /= toJson (Effect.Tap (Tap.plain (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))))
      )
      "Detain and Tap of the same slot encode differently"
  -- CR 701.66a, a rule 701 arm carrying an ObjectRef: the count rides
  -- beside it, so a codec that dropped either field would leave an earthbend with
  -- no land or with no counters. Both ObjectRef arms, Detain's reason -- rule
  -- 701.66a's own wording is the slot, and the filter arm costs nothing.
  Spec.it s "Earthbend round-trips its count and both ObjectRef arms" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Earthbend (Earthbend.MkEarthbend (Quantity.Literal 4) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))))
      " {\"type\":\"Earthbend\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":4},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Earthbend (Earthbend.MkEarthbend (Quantity.Literal 2) (ObjectRef.EachMatching (Filter.HasCardType CardType.Land))))
      " {\"type\":\"Earthbend\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":2},\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}}} "
  -- CR 701.65a, a BARE ObjectRef where rule 701.66a's arm above carries a count
  -- beside it: the exile and the {2} are the rulebook's, so the ref is the only
  -- thing a card states. Compared against MakePlotted, the nearest bare-ref arm,
  -- so the tag is proved load-bearing.
  Spec.it s "Airbend round-trips both ObjectRef arms, and is not MakePlotted" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Airbend (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"Airbend\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Airbend (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"Airbend\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
    Spec.assertBool
      s
      ( toJson (Effect.Airbend (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
          /= toJson (Effect.MakePlotted (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      )
      "Airbend and MakePlotted of the same slot encode differently"
  -- CR 701.72a / 701.72b, Airbend's bare-ObjectRef shape: control, counter
  -- and type change are the rulebook's. Compared against Airbend, so the tag is
  -- proved load-bearing.
  Spec.it s "Assimilate round-trips a slot, and is not Airbend" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Assimilate (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"Assimilate\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
    Spec.assertBool
      s
      ( toJson (Effect.Assimilate (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
          /= toJson (Effect.Airbend (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      )
      "Assimilate and Airbend of the same slot encode differently"
  Spec.it s "ResolveSpell" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ResolveSpell (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))))
      " {\"type\":\"ResolveSpell\",\"value\":{\"type\":\"InSlot\",\"value\":\"spell\"}} "
  Spec.it s "HoldTurnEffect" $
    CommonSpec.assertJsonCodec s toJson fromJson Effect.HoldTurnEffect " {\"type\":\"HoldTurnEffect\"} "
  Spec.it s "TriggerAbilityOf" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.TriggerAbilityOf (TriggerAbilityOf.MkTriggerAbilityOf (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) TriggerChoice.Chosen))
      " {\"type\":\"TriggerAbilityOf\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
  -- CR 701.15a, which shares Detain's wire shape down to the field: both are a
  -- bare ObjectRef whose duration and whose actor the rulebook fixes, so the tag
  -- is the only thing telling them apart. data/cards prints the slot arm (Jeering
  -- Homunculus); the filter arm costs nothing.
  Spec.it s "Goad round-trips both ObjectRef arms, and is not Detain" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Goad (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) Nothing)
      " {\"type\":\"Goad\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Goad (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)) (Just (SlotName.MkSlotName (Text.pack "goaded"))))
      " {\"type\":\"Goad\",\"value\":{\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"goaded\":\"goaded\"}} "
    Spec.assertBool
      s
      ( toJson (Effect.Goad (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) Nothing)
          /= toJson (Effect.Detain (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      )
      "Goad and Detain of the same slot encode differently"
  Spec.it s "ChooseSides (Problematic Volcano)" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseSides (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"ChooseSides\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- CR 702.95a's second ability, over the entrant's slot.
  Spec.it s "Pair" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Pair (Pair.MkPair (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "became"))) CardType.Creature))
      " {\"type\":\"Pair\",\"value\":{\"partner\":{\"type\":\"InSlot\",\"value\":\"became\"},\"partnerType\":\"Creature\"}} "
  -- CR 502.3's one-shot prohibition, which must not collapse into Tap or
  -- Untap: a card printing "tap target creature. That creature doesn't untap
  -- ..." writes two effects over the same slot.
  Spec.it s "DoesNotUntapNext round-trips, and is neither Tap nor Untap" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.DoesNotUntapNext (DoesNotUntapNext.MkDoesNotUntapNext (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) 1))
      " {\"type\":\"DoesNotUntapNext\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
    Spec.assertBool
      s
      ( toJson (Effect.DoesNotUntapNext (DoesNotUntapNext.MkDoesNotUntapNext (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) 1))
          /= toJson (Effect.Untap (Untap.plain (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))))
      )
      "DoesNotUntapNext and Untap of the same slot encode differently"
    Spec.assertBool
      s
      ( toJson (Effect.DoesNotUntapNext (DoesNotUntapNext.MkDoesNotUntapNext (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) 1))
          /= toJson (Effect.Tap (Tap.plain (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))))
      )
      "DoesNotUntapNext and Tap of the same slot encode differently"
  Spec.it s "ReturnDuringNextUntap round-trips" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ReturnDuringNextUntap (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))))
      " {\"type\":\"ReturnDuringNextUntap\",\"value\":{\"type\":\"InSlot\",\"value\":\"self\"}} "
  -- CR 701.27a. Both ObjectRef arms, since the pool prints one of each shape's
  -- twin: Thraben Gargoyle's "transform this creature" is the slot, and a
  -- "transform all X" sweep is the filter.
  Spec.it s "Transform round-trips both ObjectRef arms" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Transform (Transform.plain (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self")))))
      " {\"type\":\"Transform\",\"value\":{\"type\":\"InSlot\",\"value\":\"self\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Transform (Transform.plain (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature))))
      " {\"type\":\"Transform\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- Untap's split: a third side takes a tag of its own.
  Spec.it s "Transform with a third side is a TransformInto" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Transform (Transform.MkTransform (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (Just (Text.pack "Horror"))))
      " {\"type\":\"TransformInto\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"into\":\"Horror\"}} "
  -- CR 701.28a. Transform's wire shape exactly, and the assertion that matters is
  -- that the two do not share a TAG: they resolve through one code path, so a
  -- collapsed encoding would be invisible everywhere else.
  Spec.it s "Convert round-trips both ObjectRef arms, and is not Transform" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Convert (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))))
      " {\"type\":\"Convert\",\"value\":{\"type\":\"InSlot\",\"value\":\"self\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Convert (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"Convert\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
    Spec.assertBool
      s
      ( toJson (Effect.Convert (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))))
          /= toJson (Effect.Transform (Transform.plain (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self")))))
      )
      "Convert and Transform of the same slot encode differently"
  -- CR 710.2. Arm.tagged forces the TAG of a new constructor and not its arm,
  -- so without this a missing arm has no round-trip test at all, and a tag
  -- collapsed onto Transform's would make a flip card transform instead.
  Spec.it s "Flip round-trips both ObjectRef arms, and is not Transform" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Flip (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))))
      " {\"type\":\"Flip\",\"value\":{\"type\":\"InSlot\",\"value\":\"self\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Flip (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"Flip\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
    Spec.assertBool
      s
      ( toJson (Effect.Flip (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))))
          /= toJson (Effect.Transform (Transform.plain (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self")))))
      )
      "Flip and Transform of the same slot encode differently"
  -- CR 701.42a. The slot Hanweir Battlements' own exile bound, plus the combined
  -- back face inline -- through the card codec, which here writes a bare name.
  -- Arm.tagged forces the TAG of a new constructor and not its arm, so a missing
  -- arm has no round-trip test at all: this case is what catches one.
  Spec.it s "Meld" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Meld (Meld.MkMeld (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "melding"))) (Just (Text.pack "Hanweir, the Writhing Township")) EntryRiders.defaultValue))
      " {\"type\":\"Meld\",\"value\":{\"objects\":{\"type\":\"InSlot\",\"value\":\"melding\"},\"result\":\"Hanweir, the Writhing Township\"}} "
    -- The combined face reaches the wire only through the SUPPLIED card codec,
    -- CreateEmblem's case one payload over: two different `card` types encode
    -- alike through a constant codec, which a leak straight to the constructor
    -- would fail.
    Spec.assertEqWith
      s
      "the result payload comes from the argument, not the card"
      (Codec.encode (Effect.codec (constCodec sentinel) abilityCodec) (Effect.Meld (Meld.MkMeld (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "melding"))) (Just (Text.pack "a wholly different card type")) EntryRiders.defaultValue)))
      (Codec.encode (Effect.codec (constCodec sentinel) abilityCodec) (Effect.Meld (Meld.MkMeld (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "melding"))) (Just (0 :: Int)) EntryRiders.defaultValue)))
  -- CR 702.26b. Both ObjectRef arms, since the pool prints one of each: Reality
  -- Ripple's "target artifact, creature, or land phases out" is the slot, and
  -- Teferi's Protection's "all permanents you control phase out" is the filter,
  -- and Unyaro's "until a player planeswalks" the duration (CR 610.4), an absent
  -- key for CR 702.26a's untap step.
  Spec.it s "PhaseOut round-trips both ObjectRef arms, a duration and a phase-in filter" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PhaseOut (PhaseOut.MkPhaseOut (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) Nothing Nothing Nothing Nothing))
      " {\"type\":\"PhaseOut\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PhaseOut (PhaseOut.MkPhaseOut (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)) (Just (MoveDuration.UntilAPlayerPlaneswalks False)) Nothing Nothing Nothing))
      " {\"type\":\"PhaseOut\",\"value\":{\"duration\":{\"type\":\"UntilAPlayerPlaneswalks\"},\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}}} "
    -- Out of Time's count slot and Oubliette's phase-in status.
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PhaseOut (PhaseOut.MkPhaseOut (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (Just (MoveDuration.UntilLeavesTheBattlefield Nothing)) (Just (SlotName.MkSlotName (Text.pack "phased"))) (Just TapState.Tapped) Nothing))
      " {\"type\":\"PhaseOut\",\"value\":{\"duration\":{\"type\":\"UntilLeavesTheBattlefield\"},\"phasesIn\":\"Tapped\",\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"slot\":\"phased\"}} "
    -- Time and Tide's simultaneous phase-in filter.
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PhaseOut (PhaseOut.MkPhaseOut (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)) Nothing Nothing Nothing (Just (Filter.HasCardType CardType.Creature))))
      " {\"type\":\"PhaseOut\",\"value\":{\"phasingIn\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}}} "
  -- CR 708.2. The listed characteristics are CR 708.2a's here, so that key is
  -- absent.
  Spec.it s "TurnFaceDown" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.TurnFaceDown (TurnFaceDown.MkTurnFaceDown (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) FaceDownCharacteristics.defaultValue))
      " {\"type\":\"TurnFaceDown\",\"value\":{\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
  -- CR 708, and no payload beyond the ref: the permanent regains its own
  -- copiable values (CR 708.8), so there is nothing to list.
  Spec.it s "TurnFaceUp" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.TurnFaceUp (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"TurnFaceUp\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  -- CR 701.14a's pair, Prey Upon's two slots.
  Spec.it s "Fight" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Fight (Fight.MkFight (SlotName.MkSlotName (Text.pack "mine")) (SlotName.MkSlotName (Text.pack "theirs")) Hop.Itself Nothing False))
      " {\"type\":\"Fight\",\"value\":{\"first\":\"mine\",\"second\":\"theirs\"}} "
  -- CR 506.4. Both ObjectRef arms, since the pool prints one of each: Labyrinth
  -- of Skophos' "remove target creature from combat" is the slot, and Save
  -- Point's "remove each creature from combat" the CR 109.2 sweep.
  Spec.it s "RemoveFromCombat round-trips both ObjectRef arms" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.RemoveFromCombat (RemoveFromCombat.MkRemoveFromCombat (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) Unblocking.StayBlocked))
      " {\"type\":\"RemoveFromCombat\",\"value\":{\"removed\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.RemoveFromCombat (RemoveFromCombat.MkRemoveFromCombat (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)) Unblocking.StayBlocked))
      " {\"type\":\"RemoveFromCombat\",\"value\":{\"removed\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}}} "
  -- CR 509.1h: False Orders' unblocking.
  Spec.it s "RemoveFromCombat unblocking the sole-blocked" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.RemoveFromCombat (RemoveFromCombat.MkRemoveFromCombat (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) Unblocking.SoleBlockedUnblocked))
      " {\"type\":\"RemoveFromCombat\",\"value\":{\"removed\":{\"type\":\"InSlot\",\"value\":\"target\"},\"unblocking\":\"SoleBlockedUnblocked\"}} "
  Spec.it s "BlockAttacker" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.BlockAttacker (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"BlockAttacker\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  Spec.it s "ReselectAttack" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ReselectAttack (ReselectAttack.MkReselectAttack (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))) (ReselectedAttack.Among (Set.singleton AttackTargetKind.OfPlayer))))
      " {\"type\":\"ReselectAttack\",\"value\":{\"attacked\":{\"type\":\"Among\",\"value\":[\"OfPlayer\"]},\"creature\":{\"type\":\"InSlot\",\"value\":\"self\"}}} "
  Spec.it s "JoinAttack" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.JoinAttack (JoinAttack.MkJoinAttack (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))) (JoinedAttack.Alongside (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatAttackingPlayer"))))))
      " {\"type\":\"JoinAttack\",\"value\":{\"attacked\":{\"type\":\"Alongside\",\"value\":{\"type\":\"InSlot\",\"value\":\"thatAttackingPlayer\"}},\"creature\":{\"type\":\"InSlot\",\"value\":\"self\"}}} "
  Spec.it s "BecomesBlocked" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.BecomesBlocked (BecomesBlocked.MkBecomesBlocked (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) Nothing))
      " {\"type\":\"BecomesBlocked\",\"value\":{\"attackers\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
  Spec.it s "SwitchBlockers" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.SwitchBlockers (SlotName.MkSlotName (Text.pack "attackers")))
      " {\"type\":\"SwitchBlockers\",\"value\":\"attackers\"} "
  Spec.it s "ExchangeBlocks" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ExchangeBlocks (ExchangeBlocks.MkExchangeBlocks (SlotName.MkSlotName (Text.pack "first")) (SlotName.MkSlotName (Text.pack "second"))))
      " {\"type\":\"ExchangeBlocks\",\"value\":{\"first\":\"first\",\"second\":\"second\"}} "
  -- Every shape in the pool: a pair, a repeated phase, an anchor, and a grant.
  Spec.it s "AddPhases round-trips the pair, a repeated phase, an anchor and a grant" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.AddPhases (AddPhases.MkAddPhases PhaseAnchor.ThisPhase [ExtraPhase.ExtraCombat, ExtraPhase.ExtraMain] PhaseGrant.ThereIs))
      " {\"type\":\"AddPhases\",\"value\":{\"phases\":[\"ExtraCombat\",\"ExtraMain\"]}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.AddPhases (AddPhases.MkAddPhases PhaseAnchor.ThisPhase [ExtraPhase.ExtraCombat, ExtraPhase.ExtraCombat] PhaseGrant.ThereIs))
      " {\"type\":\"AddPhases\",\"value\":{\"phases\":[\"ExtraCombat\",\"ExtraCombat\"]}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.AddPhases (AddPhases.MkAddPhases PhaseAnchor.SecondMainPhase [ExtraPhase.ExtraCombat, ExtraPhase.ExtraMain] PhaseGrant.ThereIs))
      " {\"type\":\"AddPhases\",\"value\":{\"after\":\"SecondMainPhase\",\"phases\":[\"ExtraCombat\",\"ExtraMain\"]}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.AddPhases (AddPhases.MkAddPhases PhaseAnchor.ThisPhase [ExtraPhase.ExtraUpkeep] PhaseGrant.YouGet))
      " {\"type\":\"AddPhases\",\"value\":{\"grant\":\"YouGet\",\"phases\":[\"ExtraUpkeep\"]}} "
  Spec.it s "AddStep" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.AddStep (Phase.Beginning BeginningStep.Upkeep))
      " {\"type\":\"AddStep\",\"value\":{\"type\":\"Beginning\",\"value\":\"Upkeep\"}} "
  -- CR 725.1: nullary for TemptWithTheRing's reason -- rule 725.1's six steps
  -- fix the whole procedure, leaving an author nothing to write.
  Spec.it s "EndTurn" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.EndTurn
      " {\"type\":\"EndTurn\"} "
  -- CR 725.2: nullary for the same reason, and hand-written for the reason every
  -- arm here is -- Arm.tagged forces the TAG of a new constructor and not its
  -- arm, so a constructor with no arm encodes as {} and decodes from nothing
  -- without a warning.
  Spec.it s "EndCombatPhase" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.EndCombatPhase
      " {\"type\":\"EndCombatPhase\"} "
  Spec.it s "GainControl round-trips both ObjectRef arms" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.GainControl (GainControl.MkGainControl Duration.UntilEndOfTurn (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) Nothing (PlayerRef.Relative PlayerRelation.You)))
      " {\"type\":\"GainControl\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.GainControl (GainControl.MkGainControl Duration.Indefinite (ObjectRef.EachMatching (Filter.HasCardType CardType.Enchantment)) Nothing (PlayerRef.Relative PlayerRelation.You)))
      " {\"type\":\"GainControl\",\"value\":{\"duration\":{\"type\":\"Indefinite\"},\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Enchantment\"}}}} "
  Spec.it s "GainControl to a named player" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.GainControl (GainControl.MkGainControl Duration.Indefinite (ObjectRef.EachMatching Filter.IsSource) Nothing (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "teammate")))))
      " {\"type\":\"GainControl\",\"value\":{\"duration\":{\"type\":\"Indefinite\"},\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"IsSource\"}},\"to\":{\"type\":\"InSlot\",\"value\":\"teammate\"}}} "
  Spec.it s "ExchangeControl round-trips both ControlSides arms" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ExchangeControl (ControlSides.WithinSlot (SlotName.MkSlotName (Text.pack "creatures"))))
      " {\"type\":\"ExchangeControl\",\"value\":{\"type\":\"WithinSlot\",\"value\":\"creatures\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ExchangeControl (ControlSides.WithSource (SlotName.MkSlotName (Text.pack "permanent"))))
      " {\"type\":\"ExchangeControl\",\"value\":{\"type\":\"WithSource\",\"value\":\"permanent\"}} "
  -- Discord, Lord of Disharmony: CR 118.14's rider and the recopy's condition
  -- written, the holder elided at CR 109.5's "you".
  Spec.it s "GrantCopyCast" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.GrantCopyCast (GrantCopyCast.MkGrantCopyCast Duration.UntilEndOfTurn (PlayerRef.Relative PlayerRelation.You) ManaSpending.AnyType (Just (Condition.All []))))
      " {\"type\":\"GrantCopyCast\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"spending\":\"AnyType\",\"recopy\":{\"type\":\"All\",\"value\":[]}}} "
  Spec.it s "GrantPlayFromExile round-trips both ObjectRef arms" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.GrantPlayFromExile (GrantPlayFromExile.MkGrantPlayFromExile Duration.UntilEndOfTurn (PlayerRef.Relative PlayerRelation.You) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled"))) ManaSpending.AsProduced Nothing Nothing PermissionVerb.Play 0 Nothing TapState.Untapped TapState.Untapped Nothing [] GrantZone.Exile (Filter.And []) PlayPermissionOrigin.Granted))
      " {\"type\":\"GrantPlayFromExile\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"exiled\"}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.GrantPlayFromExile (GrantPlayFromExile.MkGrantPlayFromExile Duration.Indefinite (PlayerRef.Relative PlayerRelation.You) (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)) ManaSpending.AsProduced Nothing Nothing PermissionVerb.Play 0 Nothing TapState.Untapped TapState.Untapped Nothing [] GrantZone.Exile (Filter.And []) PlayPermissionOrigin.Granted))
      " {\"type\":\"GrantPlayFromExile\",\"value\":{\"duration\":{\"type\":\"Indefinite\"},\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}}} "
  -- CR 118.14's rider, through the ARM rather than through the payload codec
  -- alone: the Effect layer is what a card's JSON actually goes through, and
  -- Dire Fleet Daredevil's clause has to survive it.
  Spec.it s "GrantPlayFromExile round-trips CR 118.14's spending rider" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.GrantPlayFromExile (GrantPlayFromExile.MkGrantPlayFromExile Duration.UntilEndOfTurn (PlayerRef.Relative PlayerRelation.You) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled"))) ManaSpending.AnyType Nothing Nothing PermissionVerb.Play 0 Nothing TapState.Untapped TapState.Untapped Nothing [] GrantZone.Exile (Filter.And []) PlayPermissionOrigin.Granted))
      " {\"type\":\"GrantPlayFromExile\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"exiled\"},\"spending\":\"AnyType\"}} "
  -- CR 601.3's "that player", through the ARM for the rider above's reason:
  -- Elkin Lair's clause names the upkeep player a slot holds, and the key has to
  -- survive the Effect layer a card's JSON goes through.
  Spec.it s "GrantPlayFromExile round-trips a grantee other than the resolving controller" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.GrantPlayFromExile (GrantPlayFromExile.MkGrantPlayFromExile Duration.UntilEndOfTurn (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer"))) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled"))) ManaSpending.AsProduced Nothing Nothing PermissionVerb.Play 0 Nothing TapState.Untapped TapState.Untapped Nothing [] GrantZone.Exile (Filter.And []) PlayPermissionOrigin.Granted))
      " {\"type\":\"GrantPlayFromExile\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"player\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"},\"ref\":{\"type\":\"InSlot\",\"value\":\"exiled\"}}} "
  -- CR 406.3's look permission, whose record carries CR 702.75a's rider besides.
  -- It must not collapse into MakePlotted below on the wire: the two write
  -- different fields of the same exiled object.
  Spec.it s "GrantLookAtExiled round-trips, and is not MakePlotted" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.GrantLookAtExiled (GrantLookAtExiled.MkGrantLookAtExiled (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled"))) (PlayerRef.Relative PlayerRelation.You) False))
      " {\"type\":\"GrantLookAtExiled\",\"value\":{\"cards\":{\"type\":\"InSlot\",\"value\":\"exiled\"}}} "
    Spec.assertBool
      s
      ( toJson (Effect.GrantLookAtExiled (GrantLookAtExiled.MkGrantLookAtExiled (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled"))) (PlayerRef.Relative PlayerRelation.You) False))
          /= toJson (Effect.MakePlotted (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled"))))
      )
      "GrantLookAtExiled and MakePlotted of the same slot encode differently"
  -- CR 702.170c, a BARE ObjectRef where its neighbour above carries a record: rule
  -- 702.170d fixes the beneficiary and the duration this one would otherwise
  -- state. The two must not collapse into each other on the wire, since they
  -- write different fields of the same exiled object. data/cards prints the slot
  -- arm (Kellan Joins Up); the filter arm costs nothing.
  Spec.it s "MakePlotted round-trips both ObjectRef arms, and is not GrantPlayFromExile" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.MakePlotted (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "plotted"))))
      " {\"type\":\"MakePlotted\",\"value\":{\"type\":\"InSlot\",\"value\":\"plotted\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.MakePlotted (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"MakePlotted\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
    Spec.assertBool
      s
      ( toJson (Effect.MakePlotted (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "plotted"))))
          /= toJson (Effect.GrantPlayFromExile (GrantPlayFromExile.MkGrantPlayFromExile Duration.Indefinite (PlayerRef.Relative PlayerRelation.You) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "plotted"))) ManaSpending.AsProduced Nothing Nothing PermissionVerb.Play 0 Nothing TapState.Untapped TapState.Untapped Nothing [] GrantZone.Exile (Filter.And []) PlayPermissionOrigin.Granted))
      )
      "MakePlotted and GrantPlayFromExile of the same slot encode differently"
  -- CR 702.143d's designation, MakePlotted's sibling with a cost. The two write
  -- different fields of the same exiled object -- one permits a free cast (CR
  -- 702.170d) and the other a cast for a foretell cost -- so a shared tag would
  -- make a foretold card free. Ethereal Valkyrie is the producer of the arm that
  -- states a cost.
  Spec.it s "MakeForetold round-trips with and without CR 702.143d's cost, and is not MakePlotted" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.MakeForetold
          MakeForetold.MkMakeForetold
            { MakeForetold.cards = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "foretold")),
              MakeForetold.manaCostReducedBy = Nothing
            }
      )
      " {\"type\":\"MakeForetold\",\"value\":{\"cards\":{\"type\":\"InSlot\",\"value\":\"foretold\"}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.MakeForetold
          MakeForetold.MkMakeForetold
            { MakeForetold.cards = ObjectRef.EachMatching (Filter.HasCardType CardType.Creature),
              MakeForetold.manaCostReducedBy = Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])
            }
      )
      " {\"type\":\"MakeForetold\",\"value\":{\"cards\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"manaCostReducedBy\":[{\"type\":\"Generic\",\"value\":2}]}} "
    Spec.assertBool
      s
      ( toJson
          ( Effect.MakeForetold
              MakeForetold.MkMakeForetold
                { MakeForetold.cards = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "foretold")),
                  MakeForetold.manaCostReducedBy = Nothing
                }
          )
          /= toJson (Effect.MakePlotted (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "foretold"))))
      )
      "MakeForetold and MakePlotted of the same slot encode differently"
  Spec.it s "ChangeCommander" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChangeCommander (ChangeCommander.MkChangeCommander (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "chosen"))) CommanderChange.Ends))
      " {\"type\":\"ChangeCommander\",\"value\":{\"objects\":{\"type\":\"InSlot\",\"value\":\"chosen\"},\"change\":\"Ends\"}} "
  Spec.it s "GiveFromOutsideTheGame" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.GiveFromOutsideTheGame (GiveFromOutsideTheGame.MkGiveFromOutsideTheGame (Filter.And []) (SlotName.MkSlotName (Text.pack "recipient")) (SlotName.MkSlotName (Text.pack "gift"))))
      " {\"type\":\"GiveFromOutsideTheGame\",\"value\":{\"filter\":{\"type\":\"And\",\"value\":[]},\"player\":\"recipient\",\"slot\":\"gift\"}} "
  Spec.it s "AddCompanions" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.AddCompanions (CardName.MkCardName (Text.pack "Helm of Kaldra") NonEmpty.:| []))
      " {\"type\":\"AddCompanions\",\"value\":[\"Helm of Kaldra\"]} "
  Spec.it s "ResetCommanderTax" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ResetCommanderTax (PlayerRef.Relative PlayerRelation.AnyPlayer))
      " {\"type\":\"ResetCommanderTax\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}} "
  Spec.it s "BecomeStartingPlayer" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.BecomeStartingPlayer (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"BecomeStartingPlayer\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "RemoveCommanderDamage" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.RemoveCommanderDamage (RemoveCommanderDamage.MkRemoveCommanderDamage (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) (PlayerRef.Relative PlayerRelation.You)))
      " {\"type\":\"RemoveCommanderDamage\",\"value\":{\"commanders\":{\"type\":\"InSlot\",\"value\":\"target\"},\"from\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  Spec.it s "RemoveFromGame" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.RemoveFromGame RemoveFromGame.ChosenName)
      " {\"type\":\"RemoveFromGame\",\"value\":{\"type\":\"ChosenName\"}} "
  -- CR 702.185b's designation, MakePlotted's sibling. The two write different
  -- fields of the same exiled object -- one permits a free cast (CR 702.170d) and
  -- the other a cast for the printed cost -- so a shared tag would make a warped
  -- card free. No card in data/cards/ prints either arm of this opcode: rule
  -- 702.185a's own delayed ability is the only producer, and it takes the slot
  -- arm.
  Spec.it s "MakeWarped round-trips both ObjectRef arms, and is not MakePlotted" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.MakeWarped (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "warped card"))))
      " {\"type\":\"MakeWarped\",\"value\":{\"type\":\"InSlot\",\"value\":\"warped card\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.MakeWarped (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"MakeWarped\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
    Spec.assertBool
      s
      ( toJson (Effect.MakeWarped (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "warped card"))))
          /= toJson (Effect.MakePlotted (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "warped card"))))
      )
      "MakeWarped and MakePlotted of the same slot encode differently"
  -- The default onset is elided (CR 603.7a), as an absent duration is.
  Spec.it s "ArmDelayedTrigger round-trips all three shapes, and elides the default onset" $ do
    let sacrificeIt = AbilityName.MkAbilityName (Text.pack "sacrifice it")
        eachCombat = AbilityName.MkAbilityName (Text.pack "each combat")
        returnIt = AbilityName.MkAbilityName (Text.pack "return it")
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.ArmDelayedTrigger
          ArmDelayedTrigger.MkArmDelayedTrigger
            { ArmDelayedTrigger.name = sacrificeIt,
              ArmDelayedTrigger.onset = Onset.Immediately,
              ArmDelayedTrigger.duration = Nothing,
              ArmDelayedTrigger.ability = Nothing,
              ArmDelayedTrigger.boon = Nothing
            }
      )
      " {\"type\":\"ArmDelayedTrigger\",\"value\":{\"name\":\"sacrifice it\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.ArmDelayedTrigger
          ArmDelayedTrigger.MkArmDelayedTrigger
            { ArmDelayedTrigger.name = eachCombat,
              ArmDelayedTrigger.onset = Onset.Immediately,
              ArmDelayedTrigger.duration = Just Duration.UntilEndOfTurn,
              ArmDelayedTrigger.ability = Nothing,
              ArmDelayedTrigger.boon = Nothing
            }
      )
      " {\"type\":\"ArmDelayedTrigger\",\"value\":{\"name\":\"each combat\",\"duration\":{\"type\":\"UntilEndOfTurn\"}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.ArmDelayedTrigger
          ArmDelayedTrigger.MkArmDelayedTrigger
            { ArmDelayedTrigger.name = returnIt,
              ArmDelayedTrigger.onset = Onset.FromNextTurnOf (Just (PlayerRef.Relative PlayerRelation.You)),
              ArmDelayedTrigger.duration = Nothing,
              ArmDelayedTrigger.ability = Nothing,
              ArmDelayedTrigger.boon = Nothing
            }
      )
      " {\"type\":\"ArmDelayedTrigger\",\"value\":{\"name\":\"return it\",\"onset\":{\"type\":\"FromNextTurnOf\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      ( Effect.ArmDelayedTrigger
          ArmDelayedTrigger.MkArmDelayedTrigger
            { ArmDelayedTrigger.name = returnIt,
              ArmDelayedTrigger.onset = Onset.FromNextTurnOf (Just (PlayerRef.Relative PlayerRelation.You)),
              ArmDelayedTrigger.duration = Just Duration.UntilEndOfTurn,
              ArmDelayedTrigger.ability = Nothing,
              ArmDelayedTrigger.boon = Nothing
            }
      )
      " {\"type\":\"ArmDelayedTrigger\",\"value\":{\"name\":\"return it\",\"onset\":{\"type\":\"FromNextTurnOf\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"duration\":{\"type\":\"UntilEndOfTurn\"}}} "
  Spec.it s "AffectPlayers" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.AffectPlayers (AffectPlayers.MkAffectPlayers Duration.UntilEndOfTurn (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.Opponent)) PlayerEffect.CantCastSpells))
      " {\"type\":\"AffectPlayers\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"players\":{\"type\":\"Scoped\",\"value\":{\"type\":\"Opponent\"}},\"effect\":{\"type\":\"CantCastSpells\"}}} "
  -- The targeted seat, which is the arm no scope can say (Cease-Fire).
  Spec.it s "AffectPlayers at a named slot" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.AffectPlayers (AffectPlayers.MkAffectPlayers Duration.UntilEndOfTurn (AffectedPlayers.Named (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")))) PlayerEffect.CantCastSpells))
      " {\"type\":\"AffectPlayers\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"players\":{\"type\":\"Named\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}},\"effect\":{\"type\":\"CantCastSpells\"}}} "
  Spec.it s "RequireBlock" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.RequireBlock (RequireBlock.MkRequireBlock Duration.UntilEndOfCombat (RestrictedCreatures.Matching (Filter.HasCardType CardType.Creature)) (Just (RestrictedCreatures.Named (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))) RequirementArity.EachSubject))
      " {\"type\":\"RequireBlock\",\"value\":{\"duration\":{\"type\":\"UntilEndOfCombat\"},\"blocker\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"attacker\":{\"type\":\"Named\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}}}} "
  Spec.it s "Prohibit" $
    CommonSpec.assertCodec
      s
      codec
      (Effect.Prohibit (Prohibit.MkProhibit Prohibition.Regenerate Duration.UntilEndOfTurn (RestrictedCreatures.Named (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))))
      " {\"type\":\"Prohibit\",\"value\":{\"what\":{\"type\":\"Regenerate\"},\"duration\":{\"type\":\"UntilEndOfTurn\"},\"affected\":{\"type\":\"Named\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}}}} "
  Spec.it s "RequireAttack" $
    CommonSpec.assertCodec
      s
      codec
      (Effect.RequireAttack (RequireAttack.MkRequireAttack Duration.UntilEndOfTurn (RestrictedCreatures.Named (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))) (Just (RecipientRef.Players (PlayerRef.Relative PlayerRelation.You)))))
      " {\"type\":\"RequireAttack\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"attacker\":{\"type\":\"Named\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}},\"defender\":{\"type\":\"Players\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}}}} "
  Spec.it s "ForbidAttack" $
    CommonSpec.assertCodec
      s
      codec
      (Effect.ForbidAttack (ForbidAttack.MkForbidAttack Duration.UntilEndOfTurn (RestrictedCreatures.Named (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))) Nothing))
      " {\"type\":\"ForbidAttack\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"affected\":{\"type\":\"Named\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}}}} "
  Spec.it s "ForbidBeingBlocked" $
    CommonSpec.assertCodec
      s
      codec
      (Effect.ForbidBeingBlocked (ForbidBeingBlocked.MkForbidBeingBlocked Duration.UntilEndOfTurn (Filter.HasCardType CardType.Creature) (Filter.HasCardType CardType.Creature) 0))
      " {\"type\":\"ForbidBeingBlocked\",\"value\":{\"duration\":{\"type\":\"UntilEndOfTurn\"},\"affected\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"blockers\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  Spec.it s "WaiveRule" $
    CommonSpec.assertCodec
      s
      codec
      (Effect.WaiveRule (WaiveRule.MkWaiveRule Duration.UntilEndOfCombat (Filter.HasCardType CardType.Creature) RuleWaiver.AttackTap Nothing))
      " {\"type\":\"WaiveRule\",\"value\":{\"duration\":{\"type\":\"UntilEndOfCombat\"},\"affected\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"waives\":\"AttackTap\"}} "
  Spec.it s "CreateEmblem" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.CreateEmblem (CreateEmblem.MkCreateEmblem (Text.pack "Goblin Piker") (PlayerRef.Relative PlayerRelation.You)))
      " {\"type\":\"CreateEmblem\",\"value\":{\"card\":\"Goblin Piker\"}} "
  -- Two different `card` values through the SAME constant codec, so a leak
  -- straight to the constructor (bypassing the codec argument) fails this
  -- rather than merely coincides.
  Spec.it s "CreateEmblem reaches its card only through the supplied codec" $
    Spec.assertEqWith
      s
      "the emblem payload comes from the argument, not the card"
      (Codec.encode (Effect.codec (constCodec sentinel) abilityCodec) (Effect.CreateEmblem (CreateEmblem.MkCreateEmblem (Text.pack "a wholly different card type") (PlayerRef.Relative PlayerRelation.You))))
      (Codec.encode (Effect.codec (constCodec sentinel) abilityCodec) (Effect.CreateEmblem (CreateEmblem.MkCreateEmblem (0 :: Int) (PlayerRef.Relative PlayerRelation.You))))
  Spec.it s "BecomeMonarch" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.BecomeMonarch (Crowned.MkCrowned Crown.Monarch MonarchTarget.TheController))
      " {\"type\":\"BecomeMonarch\",\"value\":{\"player\":{\"type\":\"TheController\"}}} "
  Spec.it s "TakeTheInitiative" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.TakeTheInitiative InitiativeTarget.ControllerOfSource)
      " {\"type\":\"TakeTheInitiative\",\"value\":{\"type\":\"ControllerOfSource\"}} "
  Spec.it s "Designate Renowned" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Designate (Designate.MkDesignate Designation.Renowned (SlotName.MkSlotName (Text.pack "self")) Nothing))
      " {\"type\":\"Designate\",\"value\":{\"designation\":\"Renowned\",\"slot\":\"self\"}} "
  Spec.it s "Designate Monstrous" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Designate (Designate.MkDesignate Designation.Monstrous (SlotName.MkSlotName (Text.pack "self")) Nothing))
      " {\"type\":\"Designate\",\"value\":{\"designation\":\"Monstrous\",\"slot\":\"self\"}} "
  Spec.it s "Designate Suspected" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Designate (Designate.MkDesignate Designation.Suspected (SlotName.MkSlotName (Text.pack "self")) Nothing))
      " {\"type\":\"Designate\",\"value\":{\"designation\":\"Suspected\",\"slot\":\"self\"}} "
  -- CR 717.2a's first half. Designate's shape with a number where that has a
  -- designation tag.
  Spec.it s "MarkTracker" $
    CommonSpec.assertCodec
      s
      codec
      (Effect.MarkTracker (MarkTracker.MkMarkTracker (TrackerPlace.Worded (Text.pack "instant")) (Quantity.Literal 1)))
      " {\"type\":\"MarkTracker\",\"value\":{\"place\":{\"type\":\"Worded\",\"value\":\"instant\"},\"value\":{\"type\":\"Literal\",\"value\":1}}} "
  Spec.it s "SetClassLevel" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.SetClassLevel (SetClassLevel.MkSetClassLevel (ClassLevel.MkClassLevel 2) (SlotName.MkSlotName (Text.pack "self"))))
      " {\"type\":\"SetClassLevel\",\"value\":{\"level\":2,\"slot\":\"self\"}} "
  -- CR 701.60a and CR 723.3b, with an ObjectRef on the wire where Designate above
  -- writes a slot name directly: Eliminate the Impossible names a set rather
  -- than one permanent.
  Spec.it s "Undesignate" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Undesignate (Undesignate.MkUndesignate (LosableDesignation.Mark Designation.Suspected) (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature))))
      " {\"type\":\"Undesignate\",\"value\":{\"designation\":{\"type\":\"Mark\",\"value\":\"Suspected\"},\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}}} "
  -- CR 709.5g's lock. Keys to the House prints both settings, so the one wire
  -- key that tells them apart is what a round trip has to carry.
  Spec.it s "SetHalfLocked" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.SetHalfLocked (SetHalfLocked.MkSetHalfLocked False True (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))))
      " {\"type\":\"SetHalfLocked\",\"value\":{\"every\":false,\"locked\":true,\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
  -- CR 702.100b's counter and marker: the action rides PermanentActed's codec,
  -- the slot written where its ObjectId would be.
  Spec.it s "CounterAndMark" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.CounterAndMark (PermanentActed.MkPermanentActed PermanentAction.Evolve (SlotName.MkSlotName (Text.pack "self")) () () () ()))
      " {\"type\":\"CounterAndMark\",\"value\":{\"action\":\"Evolve\",\"permanent\":\"self\"}} "
  Spec.it s "Specialize" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Specialize SpecializeInto.MkSpecializeInto {SpecializeInto.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self")), SpecializeInto.form = Just (CardName.MkCardName (Text.pack "Alora, Cheerful Mastermind"))})
      " {\"type\":\"Specialize\",\"value\":{\"form\":\"Alora, Cheerful Mastermind\",\"ref\":{\"type\":\"InSlot\",\"value\":\"self\"}}} "
  Spec.it s "Combine" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Combine Combine.MkCombine {Combine.card = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self")), Combine.host = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "host")), Combine.origin = Nothing, Combine.as = CombineAs.Augmenting})
      " {\"type\":\"Combine\",\"value\":{\"card\":{\"type\":\"InSlot\",\"value\":\"self\"},\"host\":{\"type\":\"InSlot\",\"value\":\"host\"}}} "
  Spec.it s "Combine makes a back face" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Combine Combine.MkCombine {Combine.card = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "exiled")), Combine.host = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self")), Combine.origin = Nothing, Combine.as = CombineAs.NightboundBack})
      " {\"type\":\"Combine\",\"value\":{\"as\":\"NightboundBack\",\"card\":{\"type\":\"InSlot\",\"value\":\"exiled\"},\"host\":{\"type\":\"InSlot\",\"value\":\"self\"}}} "
  Spec.it s "BecomeProtector" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.BecomeProtector (SlotName.MkSlotName (Text.pack "target")))
      " {\"type\":\"BecomeProtector\",\"value\":\"target\"} "
  -- CR 702.134a's counter and CR 702.134c's marker. The slot is the ability's
  -- chosen target rather than "self".
  Spec.it s "Mentor" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Mentor (SlotName.MkSlotName (Text.pack "mentored")))
      " {\"type\":\"Mentor\",\"value\":\"mentored\"} "
  -- CR 702.110a's sacrifice and CR 702.110b's marker. Nullary where Mentor above
  -- takes a slot: rule 702.110a names no parameter and chooses rather than targets.
  Spec.it s "Exploit" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.Exploit
      " {\"type\":\"Exploit\"} "
  Spec.it s "GiveGift" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.GiveGift
      " {\"type\":\"GiveGift\"} "
  -- CR 702.189a's mana and CR 702.189b's marker, AddMana's payload: firebending
  -- 2's two retained {R}.
  Spec.it s "Firebend" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Firebend (ManaAddition.MkManaAddition (PlayerRef.Relative PlayerRelation.You) (ManaProduction.OfType (ManaType.Colored Color.Red)) (Quantity.Literal 2) ManaRetention.UntilEndOfCombat Nothing Nothing Nothing False))
      " {\"type\":\"Firebend\",\"value\":{\"count\":{\"type\":\"Literal\",\"value\":2},\"production\":{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Red\"}},\"retention\":\"UntilEndOfCombat\"}} "
  Spec.it s "ItBecomes, neither" $
    CommonSpec.assertCodec
      s
      codec
      (Effect.ItBecomes Nothing)
      " {\"type\":\"ItBecomes\",\"value\":null} "

  Spec.it s "LoseEmblem" $
    CommonSpec.assertCodec
      s
      codec
      (Effect.LoseEmblem (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"LoseEmblem\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "

  Spec.it s "ItBecomes" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ItBecomes (Just Daytime.Night))
      " {\"type\":\"ItBecomes\",\"value\":\"Night\"} "
  -- CR 702.55a's two ids: the card that is exiled, and the slot naming the
  -- creature it haunts.
  Spec.it s "ExileHaunting" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ExileHaunting (ExileHaunting.MkExileHaunting (SlotName.MkSlotName (Text.pack "became")) (SlotName.MkSlotName (Text.pack "haunted")) Nothing))
      " {\"type\":\"ExileHaunting\",\"value\":{\"card\":\"became\",\"host\":\"haunted\"}} "
  Spec.it s "PlaySubgame" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PlaySubgame (PlaySubgame.MkPlaySubgame (SlotName.MkSlotName (Text.pack "winner")) Nothing 0))
      " {\"type\":\"PlaySubgame\",\"value\":{\"winner\":\"winner\"}} "
  Spec.it s "ChoosePlayer, an opponent" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChoosePlayer (ChoosePlayer.MkChoosePlayer (PlayerScope.Related PlayerRelation.Opponent) Nothing (SlotName.MkSlotName (Text.pack "opponent")) Nothing Nothing False False (PlayerRef.Relative PlayerRelation.You) (PlayerRef.Relative PlayerRelation.You)))
      " {\"type\":\"ChoosePlayer\",\"value\":{\"scope\":{\"type\":\"Opponent\"},\"slot\":\"opponent\"}} "
  Spec.it s "ChoosePlayer, a player" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChoosePlayer (ChoosePlayer.MkChoosePlayer (PlayerScope.Related PlayerRelation.AnyPlayer) Nothing (SlotName.MkSlotName (Text.pack "chosen")) Nothing Nothing False False (PlayerRef.Relative PlayerRelation.You) (PlayerRef.Relative PlayerRelation.You)))
      " {\"type\":\"ChoosePlayer\",\"value\":{\"scope\":{\"type\":\"AnyPlayer\"},\"slot\":\"chosen\"}} "
  Spec.it s "ChoosePlayerAtRandom" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChoosePlayerAtRandom (ChoosePlayerAtRandom.MkChoosePlayerAtRandom (PlayerScope.Related PlayerRelation.Opponent) (SlotName.MkSlotName (Text.pack "opponent")) Nothing Nothing))
      " {\"type\":\"ChoosePlayerAtRandom\",\"value\":{\"scope\":{\"type\":\"Opponent\"},\"slot\":\"opponent\"}} "
  Spec.it s "ChooseDamageSource" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseDamageSource (ChooseDamageSource.MkChooseDamageSource (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)) (SlotName.MkSlotName (Text.pack "source"))))
      " {\"type\":\"ChooseDamageSource\",\"value\":{\"filter\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}},\"slot\":\"source\"}} "
  Spec.it s "ChooseCastSpell" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseCastSpell (ChooseCastSpell.MkChooseCastSpell (Filter.HasCardType CardType.Sorcery) (SlotName.MkSlotName (Text.pack "caster")) (SlotName.MkSlotName (Text.pack "sorcery"))))
      " {\"type\":\"ChooseCastSpell\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Sorcery\"},\"player\":\"caster\",\"spell\":\"sorcery\"}} "
  Spec.it s "ChoosePermanents" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChoosePermanents (ChoosePermanents.MkChoosePermanents (ChosenPermanents.MkChosenPermanents (Filter.HasCardType CardType.Creature) (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer"))) (HowMany.UpTo (Just (Quantity.Literal 2))) Nothing Zone.Battlefield Set.empty CardSelection.ByChoice Set.empty) (SlotName.MkSlotName (Text.pack "chosen")) Nothing Nothing False Nothing False))
      " {\"type\":\"ChoosePermanents\",\"value\":{\"permanents\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"chooser\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"},\"count\":{\"type\":\"UpTo\",\"value\":{\"type\":\"Literal\",\"value\":2}}},\"slot\":\"chosen\"}} "
  Spec.it s "ChooseGroup" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseGroup (ChooseGroup.MkChooseGroup Grouping.Sectors (SlotName.MkSlotName (Text.pack "sector")) Nothing (PlayerRef.Relative PlayerRelation.You) CardSelection.ByChoice))
      " {\"type\":\"ChooseGroup\",\"value\":{\"among\":{\"type\":\"Sectors\"},\"slot\":\"sector\"}} "
  Spec.it s "RollDie" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.RollDie RollDie.MkRollDie {RollDie.sides = 20, RollDie.count = Quantity.Literal 1, RollDie.keep = Nothing, RollDie.modifier = Nothing, RollDie.reading = DiceReading.ChooseOne, RollDie.slot = SlotName.MkSlotName (Text.pack "result"), RollDie.other = Nothing, RollDie.roller = PlayerRef.Relative PlayerRelation.You, RollDie.extreme = Nothing, RollDie.store = Nothing, RollDie.emptying = False, RollDie.natural = Nothing})
      " {\"type\":\"RollDie\",\"value\":{\"sides\":20,\"slot\":\"result\"}} "
  -- CR 706.2's modifier, so the elided field above is not the only shape this
  -- arm round-trips.
  Spec.it s "RollDie with a modifier" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.RollDie RollDie.MkRollDie {RollDie.sides = 20, RollDie.count = Quantity.Literal 1, RollDie.keep = Nothing, RollDie.modifier = Just (Quantity.Literal 3), RollDie.reading = DiceReading.ChooseOne, RollDie.slot = SlotName.MkSlotName (Text.pack "result"), RollDie.other = Nothing, RollDie.roller = PlayerRef.Relative PlayerRelation.You, RollDie.extreme = Nothing, RollDie.store = Nothing, RollDie.emptying = False, RollDie.natural = Nothing})
      " {\"type\":\"RollDie\",\"value\":{\"modifier\":{\"type\":\"Literal\",\"value\":3},\"sides\":20,\"slot\":\"result\"}} "
  Spec.it s "FlipCoin" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.FlipCoin FlipCoin.MkFlipCoin {FlipCoin.count = FlipCoin.defaultCount, FlipCoin.reading = CoinReading.Wins, FlipCoin.slot = SlotName.MkSlotName (Text.pack "flip"), FlipCoin.misses = Nothing, FlipCoin.flipper = FlipCoin.defaultFlipper, FlipCoin.each = Nothing})
      " {\"type\":\"FlipCoin\",\"value\":{\"slot\":\"flip\"}} "
  Spec.it s "ExileHandThenDraw" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.ExileHandThenDraw
      " {\"type\":\"ExileHandThenDraw\"} "
  Spec.it s "Note" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Note NoteKind.ManaSpent)
      " {\"type\":\"Note\",\"value\":{\"type\":\"ManaSpent\"}} "
  Spec.it s "Proliferate" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Proliferate Nothing)
      " {\"type\":\"Proliferate\"} "
  -- CR 115.1: Powerful Broker's targeted form.
  Spec.it s "Proliferate targeted" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Proliferate (Just (AnotherCounter.EachKind (SlotStep.MkSlotStep (SlotName.MkSlotName (Text.pack "target")) KindStep.Another))))
      " {\"type\":\"Proliferate\",\"value\":{\"type\":\"EachKind\",\"value\":{\"slot\":\"target\",\"step\":\"Another\"}}} "
  Spec.it s "Rethrow" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.Rethrow
      " {\"type\":\"Rethrow\"} "
  Spec.it s "RerollStoredResults" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.RerollStoredResults (SlotName.MkSlotName (Text.pack "self")))
      " {\"type\":\"RerollStoredResults\",\"value\":\"self\"} "
  -- CR 201.4's chooser and CR 201.4a's restriction on which names they may
  -- choose; an absent "among" offers every name.
  Spec.it s "ChooseCardName" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseCardName (ChooseCardName.MkChooseCardName (PlayerRef.Relative PlayerRelation.You) (Filter.Not (Filter.HasCardType CardType.Land)) Nothing CardSelection.ByChoice EarlierChoices.Forgotten Nothing Nothing))
      " {\"type\":\"ChooseCardName\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"restriction\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}}} "
  -- Alhammarret, High Arbiter: the names of the revealed cards only.
  Spec.it s "ChooseCardName among" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseCardName (ChooseCardName.MkChooseCardName (PlayerRef.Relative PlayerRelation.You) (Filter.And []) (Just (SlotName.MkSlotName (Text.pack "revealed"))) CardSelection.ByChoice EarlierChoices.Forgotten Nothing Nothing))
      " {\"type\":\"ChooseCardName\",\"value\":{\"among\":\"revealed\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"restriction\":{\"type\":\"And\",\"value\":[]}}} "
  -- Discord, Lord of Disharmony: randomness picks the name.
  Spec.it s "ChooseCardName at random" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseCardName (ChooseCardName.MkChooseCardName (PlayerRef.Relative PlayerRelation.You) (Filter.Not (Filter.HasCardType CardType.Land)) Nothing CardSelection.AtRandom EarlierChoices.Forgotten Nothing Nothing))
      " {\"type\":\"ChooseCardName\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"restriction\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}},\"selection\":\"AtRandom\"}} "
  -- Day of the Moon: the names chosen before stay chosen.
  Spec.it s "ChooseCardName keeping earlier names" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseCardName (ChooseCardName.MkChooseCardName (PlayerRef.Relative PlayerRelation.You) (Filter.HasCardType CardType.Creature) Nothing CardSelection.ByChoice EarlierChoices.Kept Nothing Nothing))
      " {\"type\":\"ChooseCardName\",\"value\":{\"earlier\":\"Kept\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"restriction\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  Spec.it s "ChooseCardName with an identical mana cost" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseCardName (ChooseCardName.MkChooseCardName (PlayerRef.Relative PlayerRelation.You) (Filter.HasCardType CardType.Creature) Nothing CardSelection.ByChoice EarlierChoices.Forgotten (Just (NameLikeness.SameManaCost (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "thatHost"))))) Nothing))
      " {\"type\":\"ChooseCardName\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"restriction\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"likeness\":{\"type\":\"SameManaCost\",\"value\":{\"type\":\"InSlot\",\"value\":\"thatHost\"}}}} "
  Spec.it s "ChooseCardName bound at a slot" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseCardName (ChooseCardName.MkChooseCardName (PlayerRef.Relative PlayerRelation.You) (Filter.And []) Nothing CardSelection.ByChoice EarlierChoices.Forgotten Nothing (Just (SlotName.MkSlotName (Text.pack "named")))))
      " {\"type\":\"ChooseCardName\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"restriction\":{\"type\":\"And\",\"value\":[]},\"bound\":\"named\"}} "
  Spec.it s "ChooseCardName with the same mana value" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseCardName (ChooseCardName.MkChooseCardName (PlayerRef.Relative PlayerRelation.You) (Filter.HasCardType CardType.Creature) Nothing CardSelection.ByChoice EarlierChoices.Forgotten (Just (NameLikeness.SameManaValue (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "thatHost"))))) Nothing))
      " {\"type\":\"ChooseCardName\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"restriction\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"likeness\":{\"type\":\"SameManaValue\",\"value\":{\"type\":\"InSlot\",\"value\":\"thatHost\"}}}} "
  Spec.it s "ChooseQuality" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseQuality (ChooseQuality.MkChooseQuality (ChosenQuality.Colors (ChooseBetween.MkChooseBetween 1 1) ColorlessOption.ColorsOnly Nothing CardSelection.ByChoice) False False (QualityChooser.Player (PlayerRef.Relative PlayerRelation.You)) Nothing))
      " {\"type\":\"ChooseQuality\",\"value\":{\"quality\":{\"type\":\"Colors\",\"value\":{\"least\":1,\"most\":1}}}} "
  -- Shapeshifter: a choice its static ability reads.
  Spec.it s "ChooseQuality linked" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseQuality (ChooseQuality.MkChooseQuality (ChosenQuality.Number ChoiceOrdinal.First 0 (Just 7) CardSelection.ByChoice ChoiceDistinct.MayRepeat) True False (QualityChooser.Player (PlayerRef.Relative PlayerRelation.You)) Nothing))
      " {\"type\":\"ChooseQuality\",\"value\":{\"linked\":true,\"quality\":{\"type\":\"Number\",\"value\":{\"least\":0,\"most\":7}}}} "
  -- A Killer Among Us: a secret choice.
  Spec.it s "ChooseQuality secret" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseQuality (ChooseQuality.MkChooseQuality (ChosenQuality.Number ChoiceOrdinal.First 0 (Just 7) CardSelection.ByChoice ChoiceDistinct.MayRepeat) True True (QualityChooser.Player (PlayerRef.Relative PlayerRelation.You)) Nothing))
      " {\"type\":\"ChooseQuality\",\"value\":{\"linked\":true,\"quality\":{\"type\":\"Number\",\"value\":{\"least\":0,\"most\":7}},\"secret\":true}} "
  -- Two Streams Facility: each player chooses a word.
  Spec.it s "ChooseQuality by each player" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseQuality (ChooseQuality.MkChooseQuality (ChosenQuality.Word (Text.pack "a" :| [Text.pack "b"])) True False (QualityChooser.EachPlayer (PlayerRef.Relative PlayerRelation.AnyPlayer) ChoiceDistinct.MayRepeat) Nothing))
      " {\"type\":\"ChooseQuality\",\"value\":{\"chooser\":{\"type\":\"EachPlayer\",\"value\":{}},\"linked\":true,\"quality\":{\"type\":\"Word\",\"value\":[\"a\",\"b\"]}}} "
  -- Harsh Mercy: each player chooses a creature type.
  Spec.it s "ChooseQuality of a subtype by each player" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseQuality (ChooseQuality.MkChooseQuality (ChosenQuality.Subtype (SubtypeChoice.plain SubtypeFamily.CreatureType)) False False (QualityChooser.EachPlayer (PlayerRef.Relative PlayerRelation.AnyPlayer) ChoiceDistinct.MayRepeat) Nothing))
      " {\"type\":\"ChooseQuality\",\"value\":{\"chooser\":{\"type\":\"EachPlayer\",\"value\":{}},\"quality\":{\"type\":\"Subtype\",\"value\":{\"family\":\"CreatureType\"}}}} "
  -- Volo's Journal: one of the cast spell's creature types not noted yet.
  Spec.it s "ChooseQuality of a subtype among a slot's" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseQuality (ChooseQuality.MkChooseQuality (ChosenQuality.Subtype (SubtypeChoice.plain SubtypeFamily.CreatureType) {SubtypeChoice.ordinal = ChoiceOrdinal.Latest, SubtypeChoice.distinct = ChoiceDistinct.Distinct}) True False (QualityChooser.Player (PlayerRef.Relative PlayerRelation.You)) (Just (QualitiesHeld.MkQualitiesHeld (SlotName.MkSlotName (Text.pack "thatSpell")) HeldShare.Some))))
      " {\"type\":\"ChooseQuality\",\"value\":{\"among\":{\"slot\":\"thatSpell\"},\"linked\":true,\"quality\":{\"type\":\"Subtype\",\"value\":{\"distinct\":\"Distinct\",\"family\":\"CreatureType\",\"ordinal\":\"Latest\"}}}} "
  Spec.it s "ChooseQuality of colors among a slot's" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseQuality (ChooseQuality.MkChooseQuality (ChosenQuality.Colors (ChooseBetween.MkChooseBetween 0 2) ColorlessOption.ColorsOnly Nothing CardSelection.ByChoice) True False (QualityChooser.Player (PlayerRef.Relative PlayerRelation.You)) (Just (QualitiesHeld.MkQualitiesHeld (SlotName.MkSlotName (Text.pack "hand")) HeldShare.Some))))
      " {\"type\":\"ChooseQuality\",\"value\":{\"among\":{\"slot\":\"hand\"},\"linked\":true,\"quality\":{\"type\":\"Colors\",\"value\":{\"least\":0,\"most\":2}}}} "
  Spec.it s "ChooseQuality at random among the colors an object isn't" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseQuality (ChooseQuality.MkChooseQuality (ChosenQuality.Colors (ChooseBetween.MkChooseBetween 1 1) ColorlessOption.ColorsOnly Nothing CardSelection.AtRandom) False False (QualityChooser.Player (PlayerRef.Relative PlayerRelation.You)) (Just (QualitiesHeld.MkQualitiesHeld (SlotName.MkSlotName (Text.pack "self")) HeldShare.None))))
      " {\"type\":\"ChooseQuality\",\"value\":{\"among\":{\"share\":\"None\",\"slot\":\"self\"},\"quality\":{\"type\":\"Colors\",\"value\":{\"least\":1,\"most\":1,\"selection\":\"AtRandom\"}}}} "
  Spec.it s "ChooseQuality refuses the subtypes an object hasn't" $
    Spec.assertBool
      s
      (Either.isLeft (fromJson =<< Common.parse (Text.pack " {\"type\":\"ChooseQuality\",\"value\":{\"among\":{\"share\":\"None\",\"slot\":\"self\"},\"quality\":{\"type\":\"Subtype\",\"value\":{\"family\":\"CreatureType\"}}}} ")))
      "expected a decode failure"
  Spec.it s "ChooseQuality refuses a slot confining another quality" $
    Spec.assertBool
      s
      (Either.isLeft (fromJson =<< Common.parse (Text.pack " {\"type\":\"ChooseQuality\",\"value\":{\"among\":{\"slot\":\"thatSpell\"},\"quality\":{\"type\":\"Parity\"}}} ")))
      "expected a decode failure"
  Spec.it s "ChooseQuality refuses each player choosing a second subtype" $
    Spec.assertBool
      s
      (Either.isLeft (fromJson =<< Common.parse (Text.pack " {\"type\":\"ChooseQuality\",\"value\":{\"chooser\":{\"type\":\"EachPlayer\",\"value\":{}},\"quality\":{\"type\":\"Subtype\",\"value\":{\"family\":\"CreatureType\",\"ordinal\":\"Second\"}}}} ")))
      "expected a decode failure"
  Spec.it s "ChooseQuality refuses a card name, ChooseCardName's" $
    Spec.assertBool
      s
      (Either.isLeft (fromJson =<< Common.parse (Text.pack " {\"type\":\"ChooseQuality\",\"value\":{\"quality\":{\"type\":\"CardName\",\"value\":{\"type\":\"And\",\"value\":[]}}}} ")))
      "expected a decode failure"
  -- Menacing Ogre: each player secretly chooses a number.
  Spec.it s "ChooseQuality by each player in secret" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseQuality (ChooseQuality.MkChooseQuality (ChosenQuality.Number ChoiceOrdinal.First 0 Nothing CardSelection.ByChoice ChoiceDistinct.MayRepeat) False True (QualityChooser.EachPlayer (PlayerRef.Relative PlayerRelation.AnyPlayer) ChoiceDistinct.MayRepeat) Nothing))
      " {\"type\":\"ChooseQuality\",\"value\":{\"chooser\":{\"type\":\"EachPlayer\",\"value\":{}},\"quality\":{\"type\":\"Number\",\"value\":{\"least\":0}},\"secret\":true}} "
  Spec.it s "ChooseQuality refuses each player choosing a number in the open" $
    Spec.assertBool
      s
      (Either.isLeft (fromJson =<< Common.parse (Text.pack " {\"type\":\"ChooseQuality\",\"value\":{\"chooser\":{\"type\":\"EachPlayer\",\"value\":{}},\"quality\":{\"type\":\"Number\",\"value\":{\"least\":0}}}} ")))
      "expected a decode failure"
  -- Prisoner's Dilemma: each opponent secretly chooses a word.
  Spec.it s "ChooseQuality by each opponent choosing a word in secret" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseQuality (ChooseQuality.MkChooseQuality (ChosenQuality.Word (Text.pack "silence" :| [Text.pack "snitch"])) False True (QualityChooser.EachPlayer (PlayerRef.Relative PlayerRelation.Opponent) ChoiceDistinct.MayRepeat) Nothing))
      " {\"type\":\"ChooseQuality\",\"value\":{\"chooser\":{\"type\":\"EachPlayer\",\"value\":{\"players\":{\"type\":\"Relative\",\"value\":\"Opponent\"}}},\"quality\":{\"type\":\"Word\",\"value\":[\"silence\",\"snitch\"]},\"secret\":true}} "
  Spec.it s "ChooseQuality refuses each player choosing a distinct word in secret" $
    Spec.assertBool
      s
      (Either.isLeft (fromJson =<< Common.parse (Text.pack " {\"type\":\"ChooseQuality\",\"value\":{\"chooser\":{\"type\":\"EachPlayer\",\"value\":{\"distinct\":\"Distinct\"}},\"quality\":{\"type\":\"Word\",\"value\":[\"a\"]},\"secret\":true}} ")))
      "expected a decode failure"
  -- CR 400.11c: the filter and CR 701.20a's reveal, Burning Wish's "reveal a
  -- sorcery card". Everything else about the sentence is the rule's -- the pool is
  -- the resolving controller's own (CR 108.3b) and the destination their hand.
  Spec.it s "FromOutsideTheGame" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.FromOutsideTheGame (FromOutsideTheGame.MkFromOutsideTheGame 1 False OutsideDestination.Hand (Filter.HasCardType CardType.Sorcery) True Set.empty Nothing Nothing False CardSelection.ByChoice Nothing False Nothing))
      " {\"type\":\"FromOutsideTheGame\",\"value\":{\"count\":1,\"destination\":\"Hand\",\"filter\":{\"type\":\"HasCardType\",\"value\":\"Sorcery\"},\"reveal\":true,\"upTo\":false}} "
  -- CR 608.2n: no payload at all -- the spell exiling itself is the whole of it.
  Spec.it s "ExileThisSpell" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.ExileThisSpell
      " {\"type\":\"ExileThisSpell\"} "
  -- CR 701.39a: rule 701.39a fixes the chooser, the kind of counter and the
  -- candidate pool, leaving an author N and a name for the creature chosen.
  Spec.it s "Bolster" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Bolster (Bolster.MkBolster (Quantity.Literal 3) Nothing))
      " {\"type\":\"Bolster\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":3}}} "
  -- Optimus Prime, Autobot Leader's "the chosen creature".
  Spec.it s "Bolster, binding the chosen creature" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Bolster (Bolster.MkBolster (Quantity.Literal 2) (Just (SlotName.MkSlotName (Text.pack "chosen")))))
      " {\"type\":\"Bolster\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":2},\"slot\":\"chosen\"}} "
  -- CR 701.46a: the count alone; the adapter is the source, by the rule.
  Spec.it s "Adapt" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Adapt (Quantity.Literal 4))
      " {\"type\":\"Adapt\",\"value\":{\"type\":\"Literal\",\"value\":4}} "
  -- CR 701.47a: the subtype and the count, which are rule 701.47a's two printed
  -- variables. The Army type and the token's other characteristics are the
  -- rulebook's and appear nowhere in card data.
  Spec.it s "Amass" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Amass (Amass.MkAmass (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 3) (AmassKind.Army (Subtype.Listed ListedSubtype.Zombie) Color.Black) Nothing))
      " {\"type\":\"Amass\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":3},\"kind\":{\"type\":\"Army\",\"value\":\"Zombie\"}}} "
  -- CR 701.47c: Surrounded by Orcs names the Army it amassed in its next clause.
  Spec.it s "Amass, binding the amassed Army" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Amass (Amass.MkAmass (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 3) (AmassKind.Army (Subtype.Listed ListedSubtype.Orc) Color.Black) (Just (SlotName.MkSlotName (Text.pack "army")))))
      " {\"type\":\"Amass\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":3},\"kind\":{\"type\":\"Army\",\"value\":\"Orc\"},\"slot\":\"army\"}} "
  -- CR 701.47a: Azog, Moria's Ruin has the destroyed creature's controller amass.
  Spec.it s "Amass, by another player" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Amass (Amass.MkAmass (PlayerRef.HolderOfBound Holder.Controller Hop.Itself (SlotName.MkSlotName (Text.pack "target"))) (Quantity.Literal 2) (AmassKind.Army (Subtype.Listed ListedSubtype.Goblin) Color.Black) Nothing))
      " {\"type\":\"Amass\",\"value\":{\"player\":{\"type\":\"HolderOfBound\",\"value\":{\"holder\":\"Controller\",\"hop\":\"Itself\",\"slot\":\"target\"}},\"quantity\":{\"type\":\"Literal\",\"value\":2},\"kind\":{\"type\":\"Army\",\"value\":\"Goblin\"}}} "
  -- CR 701.71a: empower Jace N prints only the count.
  Spec.it s "Amass, empowering Jace" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Amass (Amass.MkAmass (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 2) AmassKind.EmpowerJace Nothing))
      " {\"type\":\"Amass\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":2},\"kind\":{\"type\":\"EmpowerJace\"}}} "
  -- CR 701.68a: who and how many, Draw's shape -- rule 701.68a fixes the kind of
  -- counter and the candidate pool, leaving an author the blighter and N.
  Spec.it s "Blight" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Blight (Blight.MkBlight (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1) Nothing))
      " {\"type\":\"Blight\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":1}}} "
  -- CR 701.68c: Grub, Notorious Auntie copies the creature it blighted.
  Spec.it s "Blight, binding the blighted creature" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Blight (Blight.MkBlight (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1) (Just (SlotName.MkSlotName (Text.pack "blighted")))))
      " {\"type\":\"Blight\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"slot\":\"blighted\"}} "
  -- CR 701.68a's "you" is whoever the instruction ADDRESSES: High Perfect Morcant's
  -- "each opponent blights 1" is the arm that needs the reference to be writable.
  Spec.it s "Blight for an opponent" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Blight (Blight.MkBlight (PlayerRef.Relative PlayerRelation.Opponent) (Quantity.Literal 2) Nothing))
      " {\"type\":\"Blight\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"Opponent\"},\"quantity\":{\"type\":\"Literal\",\"value\":2}}} "
  -- CR 701.51b: nullary, the rule fixing whose deck and which card.
  Spec.it s "OpenAttraction" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.OpenAttraction
      " {\"type\":\"OpenAttraction\"} "
  -- CR 701.52a: nullary, the rule fixing the die.
  Spec.it s "RollToVisit" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.RollToVisit
      " {\"type\":\"RollToVisit\"} "
  -- The Unstable FAQ: the assembling permanent, or null for the player.
  Spec.it s "Assemble" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Assemble (Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self")))))
      " {\"type\":\"Assemble\",\"value\":{\"type\":\"InSlot\",\"value\":\"self\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Assemble Nothing)
      " {\"type\":\"Assemble\",\"value\":null} "
  -- The Unstable FAQ's reassemble: the Contraptions moved.
  Spec.it s "Reassemble" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Reassemble (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"Reassemble\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  -- The Unstable FAQ's crank: nullary, the resolving controller cranking.
  Spec.it s "Crank" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.Crank
      " {\"type\":\"Crank\"} "
  -- CR 701.33: nullary, "this scheme" being the effect's source (CR 314.7).
  Spec.it s "Abandon" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.Abandon
      " {\"type\":\"Abandon\"} "
  Spec.it s "ResetModes" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.ResetModes
      " {\"type\":\"ResetModes\"} "
  -- CR 701.32b: My Laughter Echoes' "set that scheme in motion again".
  Spec.it s "SetInMotion" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.SetInMotion (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "became"))))
      " {\"type\":\"SetInMotion\",\"value\":{\"type\":\"InSlot\",\"value\":\"became\"}} "
  -- CR 701.31: the payload is Parun.Codec.Planeswalk's.
  Spec.it s "Planeswalk" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Planeswalk (Planeswalk.MkPlaneswalk Nothing PlaneswalkAway.FromEveryCard))
      " {\"type\":\"Planeswalk\",\"value\":{}} "
  Spec.it s "ChaosEnsues" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChaosEnsues Nothing)
      " {\"type\":\"ChaosEnsues\"} "
  -- CR 311.7's last case: Pools of Becoming's "each of the revealed cards'
  -- chaos abilities triggers".
  Spec.it s "ChaosEnsues for an object" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChaosEnsues (Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "revealed")))))
      " {\"type\":\"ChaosEnsues\",\"value\":{\"type\":\"InSlot\",\"value\":\"revealed\"}} "
  -- CR 901.9: nullary, the roller being the resolving controller.
  Spec.it s "RollPlanarDie" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.RollPlanarDie
      " {\"type\":\"RollPlanarDie\"} "
  -- CR 702.159b: nullary, the prize's actions being the effects after it.
  Spec.it s "ClaimPrize" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.ClaimPrize
      " {\"type\":\"ClaimPrize\"} "
  -- CR 701.54a: nullary, because rule 701.54 fixes the chooser, the count and the
  -- qualification, leaving an author nothing to write.
  Spec.it s "TemptWithTheRing" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.TemptWithTheRing
      " {\"type\":\"TemptWithTheRing\"} "
  -- CR 701.61a: nullary, because rule 701.61a fixes both halves and the
  -- forager, leaving an author nothing to write.
  Spec.it s "Forage" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.Forage
      " {\"type\":\"Forage\"} "
  -- CR 701.69a. Both ObjectRef arms, and not Untap, whose wire shape it shares.
  Spec.it s "Heal round-trips both ObjectRef arms, and is not Untap" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Heal (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"Heal\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Heal (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"Heal\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
    Spec.assertBool
      s
      ( toJson (Effect.Heal (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))))
          /= toJson (Effect.Untap (Untap.plain (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target")))))
      )
      "Heal and Untap of the same slot encode differently"
  -- CR 115.7d: Redirect's "you may choose new targets for target spell", and
  -- a chooser a reference names.
  Spec.it s "ChooseNewTargets round-trips with and without a chooser" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseNewTargets (ChooseNewTargets.MkChooseNewTargets (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) (PlayerRef.Relative PlayerRelation.You)))
      " {\"type\":\"ChooseNewTargets\",\"value\":{\"objects\":{\"type\":\"InSlot\",\"value\":\"spell\"}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChooseNewTargets (ChooseNewTargets.MkChooseNewTargets (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "winner")))))
      " {\"type\":\"ChooseNewTargets\",\"value\":{\"chooser\":{\"type\":\"InSlot\",\"value\":\"winner\"},\"objects\":{\"type\":\"InSlot\",\"value\":\"spell\"}}} "
  -- CR 115.7a / 115.7b: Deflection's "change the target of target spell",
  -- Mizzium Meddler's "change a target ... to this creature", Ricochet's
  -- "to the player with the lowest result", and a barred player, Chef's Kiss's
  -- "can't be you".
  Spec.it s "ChangeTargets round-trips each count, with and without a named or a barred new target, by choice or at random" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChangeTargets (ChangeTargets.MkChangeTargets (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) ChangeCount.Every Nothing [] CardSelection.AtRandom))
      " {\"type\":\"ChangeTargets\",\"value\":{\"objects\":{\"type\":\"InSlot\",\"value\":\"spell\"},\"selection\":\"AtRandom\"}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChangeTargets (ChangeTargets.MkChangeTargets (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) ChangeCount.Every Nothing [] CardSelection.ByChoice))
      " {\"type\":\"ChangeTargets\",\"value\":{\"objects\":{\"type\":\"InSlot\",\"value\":\"spell\"}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChangeTargets (ChangeTargets.MkChangeTargets (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) ChangeCount.One (Just (RecipientRef.Permanents (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))))) [] CardSelection.ByChoice))
      " {\"type\":\"ChangeTargets\",\"value\":{\"objects\":{\"type\":\"InSlot\",\"value\":\"spell\"},\"count\":\"One\",\"onto\":{\"type\":\"Permanents\",\"value\":{\"type\":\"InSlot\",\"value\":\"self\"}}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChangeTargets (ChangeTargets.MkChangeTargets (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) ChangeCount.Every (Just (RecipientRef.Players (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "lowest"))))) [] CardSelection.ByChoice))
      " {\"type\":\"ChangeTargets\",\"value\":{\"objects\":{\"type\":\"InSlot\",\"value\":\"spell\"},\"onto\":{\"type\":\"Players\",\"value\":{\"type\":\"InSlot\",\"value\":\"lowest\"}}}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ChangeTargets (ChangeTargets.MkChangeTargets (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) ChangeCount.Every Nothing [RecipientRef.Players (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "lowest")))] CardSelection.AtRandom))
      " {\"type\":\"ChangeTargets\",\"value\":{\"objects\":{\"type\":\"InSlot\",\"value\":\"spell\"},\"barred\":[{\"type\":\"Players\",\"value\":{\"type\":\"InSlot\",\"value\":\"lowest\"}}],\"selection\":\"AtRandom\"}} "
  -- CR 701.36a: rule 701.36a fixes the quality, the count and the chooser, so
  -- the only thing an author writes is the slot binding the token.
  Spec.it s "Populate" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Populate Nothing)
      " {\"type\":\"Populate\"} "
  Spec.it s "Populate with a slot" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Populate (Just (SlotName.MkSlotName (Text.pack "token"))))
      " {\"type\":\"Populate\",\"value\":\"token\"} "
  -- CR 701.56a: nullary, rule 701.56a fixing the candidate set and leaving the
  -- time traveller every choice the action has.
  Spec.it s "TimeTravel" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.TimeTravel
      " {\"type\":\"TimeTravel\"} "
  -- CR 701.70a: nullary, rule 701.70a fixing the draw, the discard and the
  -- token, leaving an author nothing to write.
  Spec.it s "Recruit" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.Recruit
      " {\"type\":\"Recruit\"} "
  -- CR 701.57a: the N, the one number rule 701.57a leaves to the card.
  Spec.it s "Discover" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Discover (Discover.MkDiscover (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 5) Nothing))
      " {\"type\":\"Discover\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":5}}} "
  -- Hit the Mother Lode's "the discovered card" (CR 701.57c), bound at a slot.
  Spec.it s "Discover, binding a slot" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Discover (Discover.MkDiscover (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 10) (Just (SlotName.MkSlotName (Text.pack "discovered")))))
      " {\"type\":\"Discover\",\"value\":{\"quantity\":{\"type\":\"Literal\",\"value\":10},\"slot\":\"discovered\"}} "
  -- Zoyowa's Justice's "that player discovers X" (CR 701.57a).
  Spec.it s "Discover, by another player" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Discover (Discover.MkDiscover (PlayerRef.HolderOfBound Holder.Owner Hop.Itself (SlotName.MkSlotName (Text.pack "target"))) (Quantity.Literal 3) Nothing))
      " {\"type\":\"Discover\",\"value\":{\"player\":{\"type\":\"HolderOfBound\",\"value\":{\"holder\":\"Owner\",\"hop\":\"Itself\",\"slot\":\"target\"}},\"quantity\":{\"type\":\"Literal\",\"value\":3}}} "
  -- CR 701.48a: nullary, rule 701.48a fixing both branches and the learner.
  Spec.it s "Learn" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      Effect.Learn
      " {\"type\":\"Learn\"} "
  -- CR 701.58a fixes the listing, so the payload is who cloaks, which cards
  -- where not the top of their own library, whether in a random order, and the
  -- slot a later effect reads the cloaked permanent under.
  Spec.it s "Cloak" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Cloak (Cloak.MkCloak (PlayerRef.Relative PlayerRelation.You) Nothing False TapState.Untapped Nothing))
      " {\"type\":\"Cloak\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  -- CR 701.62a: Manifest Dread's "manifest dread", the instructed player its
  -- payload (Unwanted Remake's "its controller manifests dread").
  Spec.it s "ManifestDread" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ManifestDread (ManifestDread.MkManifestDread (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1) Nothing))
      " {\"type\":\"ManifestDread\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":1}}} "
  -- Valgavoth's Onslaught's "manifest dread X times, then put X +1/+1 counters
  -- on each of those creatures".
  Spec.it s "ManifestDread, several times, binding the manifested" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.ManifestDread (ManifestDread.MkManifestDread (PlayerRef.Relative PlayerRelation.You) (Quantity.InSlot (SlotName.MkSlotName (Text.pack "X"))) (Just (SlotName.MkSlotName (Text.pack "manifested")))))
      " {\"type\":\"ManifestDread\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"InSlot\",\"value\":\"X\"},\"slot\":\"manifested\"}} "
  -- CR 701.49: the plain keyword action, whose payload is absent -- rule 701.49
  -- fixes the venturer, and CR 701.49a lets the player choose from every dungeon
  -- card they own, leaving an author nothing to write.
  Spec.it s "Venture" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Venture Nothing)
      " {\"type\":\"Venture\"} "
  -- CR 701.49d: the "venture into [quality]" variant, whose payload is CR 205.3p's
  -- dungeon type.
  Spec.it s "Venture into a quality" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Venture (Just (Subtype.Listed ListedSubtype.Undercity)))
      " {\"type\":\"Venture\",\"value\":\"Undercity\"} "
  Spec.it s "PlayerSacrifices" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.PlayerSacrifices (PlayerSacrifices.MkPlayerSacrifices (PlayerRef.EachInSlot (SlotName.MkSlotName (Text.pack "t"))) Nothing (Filter.HasCardType CardType.Creature) [] (Quantity.Literal 1) Nothing Nothing CardSelection.ByChoice))
      " {\"type\":\"PlayerSacrifices\",\"value\":{\"players\":{\"type\":\"EachInSlot\",\"value\":\"t\"},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"quantity\":{\"type\":\"Literal\",\"value\":1}}} "
  Spec.it s "Vote" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.Vote (Vote.MkVote (PlayerRef.Relative PlayerRelation.You) (VoteChoices.Objects (VoteObjects.MkVoteObjects (Filter.HasCardType CardType.Creature) (SlotName.MkSlotName (Text.pack "elected")) False Nothing Nothing)) False False))
      " {\"type\":\"Vote\",\"value\":{\"starter\":{\"type\":\"Relative\",\"value\":\"You\"},\"choices\":{\"type\":\"Objects\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"slot\":\"elected\"}}}} "
  -- CR 500.7: a slot read with an empty skip set, a self-scoped arm carrying
  -- CR 500.11's skip of one step, and a two-member set.
  Spec.it s "TakeExtraTurn" $ do
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.TakeExtraTurn TakeExtraTurn.MkTakeExtraTurn {TakeExtraTurn.player = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")), TakeExtraTurn.skips = Set.empty, TakeExtraTurn.count = Quantity.Literal 1, TakeExtraTurn.after = ExtraTurnPlacement.ThisTurn})
      " {\"type\":\"TakeExtraTurn\",\"value\":{\"player\":{\"type\":\"InSlot\",\"value\":\"target\"},\"skips\":[]}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.TakeExtraTurn TakeExtraTurn.MkTakeExtraTurn {TakeExtraTurn.player = PlayerRef.Relative PlayerRelation.You, TakeExtraTurn.skips = Set.singleton (PhaseSelector.Step (Phase.Beginning BeginningStep.Untap)), TakeExtraTurn.count = Quantity.Literal 1, TakeExtraTurn.after = ExtraTurnPlacement.ThisTurn})
      " {\"type\":\"TakeExtraTurn\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"skips\":[{\"type\":\"Step\",\"value\":{\"type\":\"Beginning\",\"value\":\"Untap\"}}]}} "
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (Effect.TakeExtraTurn TakeExtraTurn.MkTakeExtraTurn {TakeExtraTurn.player = PlayerRef.Relative PlayerRelation.AnyPlayer, TakeExtraTurn.skips = Set.fromList [PhaseSelector.Step (Phase.Beginning BeginningStep.Untap), PhaseSelector.CombatPhase], TakeExtraTurn.count = Quantity.Literal 1, TakeExtraTurn.after = ExtraTurnPlacement.ThisTurn})
      " {\"type\":\"TakeExtraTurn\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"},\"skips\":[{\"type\":\"Step\",\"value\":{\"type\":\"Beginning\",\"value\":\"Untap\"}},{\"type\":\"CombatPhase\"}]}} "

-- The stand-in a parametricity test hands over in place of a real card codec:
-- any Value at all, so long as both instantiations are given the same one.
sentinel :: Value.Value
sentinel = Value.text (Text.pack "SENTINEL")

-- The artifact count the conditional self-replacement above (CR 614.15 / 616.1a)
-- reads; its "three or more" threshold lives in the Condition at the use site.
threeArtifacts :: Count.Count Quantity.Quantity
threeArtifacts =
  Count.MkCount
    (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)))
    (Filter.And [Filter.HasCardType CardType.Artifact, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])
    Aggregation.Members
