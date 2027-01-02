{-# LANGUAGE Safe #-}

module Parun.Codec.Filter where

import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.AbilityKind as AbilityKind
import qualified Parun.Codec.AbilityTrait as AbilityTrait
import qualified Parun.Codec.ActedOn as ActedOn
import qualified Parun.Codec.ActivationCriteria as ActivationCriteria
import qualified Parun.Codec.AloneAmong as AloneAmong
import qualified Parun.Codec.Anchor as Anchor
import qualified Parun.Codec.BlockRole as BlockRole
import qualified Parun.Codec.BlockStatus as BlockStatus
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Codec.ChoiceReading as ChoiceReading
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.Comparison as Comparison
import qualified Parun.Codec.ControlMargin as ControlMargin
import qualified Parun.Codec.ControllerRelation as ControllerRelation
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.CounterLinked as CounterLinked
import qualified Parun.Codec.CounterMotion as CounterMotion
import qualified Parun.Codec.DamageKind as DamageKind
import qualified Parun.Codec.DealtDamageTo as DealtDamageTo
import qualified Parun.Codec.DeclaredRole as DeclaredRole
import qualified Parun.Codec.Designation as Designation
import qualified Parun.Codec.EnteredZone as EnteredZone
import qualified Parun.Codec.ExileMark as ExileMark
import qualified Parun.Codec.ExiledPile as ExiledPile
import qualified Parun.Codec.Expansion as Expansion
import qualified Parun.Codec.FilterPerspective as FilterPerspective
import qualified Parun.Codec.Holder as Holder
import qualified Parun.Codec.HoldsBound as HoldsBound
import qualified Parun.Codec.Hop as Hop
import qualified Parun.Codec.KeywordCostPart as KeywordCostPart
import qualified Parun.Codec.KeywordDesignator as KeywordDesignator
import qualified Parun.Codec.KeywordFamily as KeywordFamily
import qualified Parun.Codec.Layout as Layout
import qualified Parun.Codec.LetterPlace as LetterPlace
import qualified Parun.Codec.LibraryDeparture as LibraryDeparture
import qualified Parun.Codec.Lookback as Lookback
import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.Codec.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Codec.Measure as Measure
import qualified Parun.Codec.Measures as Measures
import qualified Parun.Codec.NameChooser as NameChooser
import qualified Parun.Codec.NamePlace as NamePlace
import qualified Parun.Codec.NoteList as NoteList
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.Operand as Operand
import qualified Parun.Codec.ParityOperand as ParityOperand
import qualified Parun.Codec.PermanentAction as PermanentAction
import qualified Parun.Codec.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.PlayerRole as PlayerRole
import qualified Parun.Codec.PrintedFact as PrintedFact
import qualified Parun.Codec.PrintedQuality as PrintedQuality
import qualified Parun.Codec.ProducedType as ProducedType
import qualified Parun.Codec.ProductionTag as ProductionTag
import qualified Parun.Codec.ProhibitedCost as ProhibitedCost
import qualified Parun.Codec.SeatSide as SeatSide
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.StickerKind as StickerKind
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.Supertype as Supertype
import qualified Parun.Codec.Trait as Trait
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AbilityKind as AbilityKind.Type
import qualified Parun.Types.ActivationCriteria as ActivationCriteria.Type
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AttackWindow as AttackWindow.Type
import qualified Parun.Types.BlockRole as BlockRole.Type
import qualified Parun.Types.CardSide as CardSide
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChoiceReading as ChoiceReading.Type
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ControlMargin as ControlMargin
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.DamageKind as DamageKind.Type
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FilterPerspective as FilterPerspective
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.KeywordFamily as KeywordFamily.Type
import qualified Parun.Types.Lookback as Lookback.Type
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.NamePlace as NamePlace.Type
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.ParityOperand as ParityOperand
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.ProhibitedCost as ProhibitedCost.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourceLink as SourceLink
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.Zone as ZoneType

-- | The keyword codec is a PARAMETER because Parun.Codec.Keyword imports this
-- module (CR 702.29e's typecycling filter), and a direct reference would close
-- a module cycle. The knot ties at the value level, and 'Codec.schema' breaks
-- it at the schema level: Parun.JsonSchema.Define.define registers the name
-- before running the body.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (Filter.Filter keyword)
codec keywordCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "HasCardType" CardType.codec Filter.HasCardType (\x -> case x of Filter.HasCardType y -> Just y; _ -> Nothing),
      Arm.payload "HasSupertype" Supertype.codec Filter.HasSupertype (\x -> case x of Filter.HasSupertype y -> Just y; _ -> Nothing),
      Arm.payload "HasColor" Color.codec Filter.HasColor (\x -> case x of Filter.HasColor y -> Just y; _ -> Nothing),
      Arm.payload "HasSubtype" Subtype.codec Filter.HasSubtype (\x -> case x of Filter.HasSubtype y -> Just y; _ -> Nothing),
      Arm.payload "ProducesColorOf" SlotName.codec Filter.ProducesColorOf (\x -> case x of Filter.ProducesColorOf y -> Just y; _ -> Nothing),
      Arm.payload "CouldProduceTypeOf" ProducedType.codec Filter.CouldProduceTypeOf (\x -> case x of Filter.CouldProduceTypeOf y -> Just y; _ -> Nothing),
      Arm.payload "HasName" CardName.codec Filter.HasName (\x -> case x of Filter.HasName y -> Just y; _ -> Nothing),
      Arm.payload "HasNameOriginallyPrintedIn" Expansion.codec Filter.HasNameOriginallyPrintedIn (\x -> case x of Filter.HasNameOriginallyPrintedIn y -> Just y; _ -> Nothing),
      Arm.payload "NameContains" nameContains (uncurry Filter.NameContains) (\x -> case x of Filter.NameContains p t -> Just (p, t); _ -> Nothing),
      Arm.payload "TextHasWord" Common.text Filter.TextHasWord (\x -> case x of Filter.TextHasWord y -> Just y; _ -> Nothing),
      Arm.nullary "NameAlliterates" Filter.NameAlliterates,
      Arm.payload "NameHasChosenLetter" LetterPlace.codec Filter.NameHasChosenLetter (\x -> case x of Filter.NameHasChosenLetter y -> Just y; _ -> Nothing),
      Arm.payload "NameBeginsWithAny" Common.text Filter.NameBeginsWithAny (\x -> case x of Filter.NameBeginsWithAny y -> Just y; _ -> Nothing),
      Arm.payload "HasKeyword" keywordCodec Filter.HasKeyword (\x -> case x of Filter.HasKeyword y -> Just y; _ -> Nothing),
      Arm.payload "HasKeywordFamily" KeywordFamily.codec Filter.HasKeywordFamily (\x -> case x of Filter.HasKeywordFamily y -> Just y; _ -> Nothing),
      Arm.payload "HasNamedAbility" Common.text Filter.HasNamedAbility (\x -> case x of Filter.HasNamedAbility y -> Just y; _ -> Nothing),
      Arm.payload "HasEnchant" CardType.codec Filter.HasEnchant (\x -> case x of Filter.HasEnchant y -> Just y; _ -> Nothing),
      Arm.payload "HasProtectionFrom" Color.codec Filter.HasProtectionFrom (\x -> case x of Filter.HasProtectionFrom y -> Just y; _ -> Nothing),
      Arm.payload "Measures" Measures.codec Filter.Measures (\x -> case x of Filter.Measures y -> Just y; _ -> Nothing),
      Arm.payload "ControlledByRole" PlayerRole.codec Filter.ControlledByRole (\x -> case x of Filter.ControlledByRole y -> Just y; _ -> Nothing),
      Arm.payload "HeldByBound" heldByBound (uncurry Filter.HeldByBound) (\x -> case x of Filter.HeldByBound h y -> Just (h, y); _ -> Nothing),
      -- Runtime-only, and accepted here anyway: the codec must stay total, so a
      -- corpus lint keeps the pool honest instead (#199) -- the treatment
      -- Modification.SetController's baked PlayerId gets.
      Arm.payload "HeldByPlayer" heldByPlayer (uncurry Filter.HeldByPlayer) (\x -> case x of Filter.HeldByPlayer h y -> Just (h, y); _ -> Nothing),
      Arm.payload "HeldByRecipient" Holder.codec Filter.HeldByRecipient (\x -> case x of Filter.HeldByRecipient y -> Just y; _ -> Nothing),
      Arm.payload "HeldByMatching" (heldByMatching keywordCodec) (uncurry Filter.HeldByMatching) (\x -> case x of Filter.HeldByMatching h f -> Just (h, f); _ -> Nothing),
      Arm.payload "Shares" (shares (codec keywordCodec)) (uncurry Filter.Shares) (\x -> case x of Filter.Shares t a -> Just (t, a); _ -> Nothing),
      Arm.payload "MeasureParity" measureParity (uncurry Filter.MeasureParity) (\x -> case x of Filter.MeasureParity m p -> Just (m, p); _ -> Nothing),
      Arm.nullary "ManaCostRepeatsSymbol" Filter.ManaCostRepeatsSymbol,
      Arm.payload "ManaCostHasSymbol" ManaSymbolKind.codec Filter.ManaCostHasSymbol (\x -> case x of Filter.ManaCostHasSymbol y -> Just y; _ -> Nothing),
      Arm.payload "HasNumeral" Common.natural Filter.HasNumeral (\x -> case x of Filter.HasNumeral y -> Just y; _ -> Nothing),
      Arm.payload "HasManaCost" ManaCost.codec Filter.HasManaCost (\x -> case x of Filter.HasManaCost y -> Just y; _ -> Nothing),
      Arm.payload "ControllerIs" Holder.codec Filter.ControllerIs (\x -> case x of Filter.ControllerIs y -> Just y; _ -> Nothing),
      Arm.payload "HeldBy" heldBy (uncurry Filter.HeldBy) (\x -> case x of Filter.HeldBy h r -> Just (h, r); _ -> Nothing),
      Arm.payload "IsPlayer" ControllerRelation.bare Filter.IsPlayer (\x -> case x of Filter.IsPlayer y -> Just y; _ -> Nothing),
      Arm.payload "IsPlayerInRole" PlayerRole.codec Filter.IsPlayerInRole (\x -> case x of Filter.IsPlayerInRole y -> Just y; _ -> Nothing),
      Arm.payload "IsControllerOfBound" SlotName.codec Filter.IsControllerOfBound (\x -> case x of Filter.IsControllerOfBound y -> Just y; _ -> Nothing),
      Arm.payload "Controls" (controls keywordCodec) (uncurry Filter.Controls) (\x -> case x of Filter.Controls n y -> Just (n, y); _ -> Nothing),
      Arm.payload "CardsInZone" (cardsInZone keywordCodec) (\(z, m, f) -> Filter.CardsInZone z m f) (\x -> case x of Filter.CardsInZone z m f -> Just (z, m, f); _ -> Nothing),
      Arm.payload "HasLife" ControlMargin.codec Filter.HasLife (\x -> case x of Filter.HasLife y -> Just y; _ -> Nothing),
      Arm.payload "HasPlayerCounters" playerCounters (uncurry Filter.HasPlayerCounters) (\x -> case x of Filter.HasPlayerCounters kind margin -> Just (kind, margin); _ -> Nothing),
      Arm.payload "FromPerspective" (fromPerspective keywordCodec) (uncurry Filter.FromPerspective) (\x -> case x of Filter.FromPerspective y f -> Just (y, f); _ -> Nothing),
      Arm.payload "HoldsBoundAtLeast" (HoldsBound.codec (codec keywordCodec)) Filter.HoldsBoundAtLeast (\x -> case x of Filter.HoldsBoundAtLeast y -> Just y; _ -> Nothing),
      Arm.payload "TappedForManaThisTurn" (codec keywordCodec) Filter.TappedForManaThisTurn (\x -> case x of Filter.TappedForManaThisTurn y -> Just y; _ -> Nothing),
      Arm.payload "IsAttackedBy" (codec keywordCodec) Filter.IsAttackedBy (\x -> case x of Filter.IsAttackedBy y -> Just y; _ -> Nothing),
      Arm.nullary "IsSource" Filter.IsSource,
      Arm.nullary "BecameSource" Filter.BecameSource,
      Arm.payload "IsObject" ObjectId.codec Filter.IsObject (\x -> case x of Filter.IsObject y -> Just y; _ -> Nothing),
      Arm.nullary "TargetsSource" Filter.TargetsSource,
      -- Recursive for Controls' reason: the payload describes the one
      -- TARGET, and a card author writes it exactly as they write any other filter.
      Arm.payload "TargetsOnlyOne" (codec keywordCodec) Filter.TargetsOnlyOne (\x -> case x of Filter.TargetsOnlyOne y -> Just y; _ -> Nothing),
      Arm.payload "TargetsMatching" (codec keywordCodec) Filter.TargetsMatching (\x -> case x of Filter.TargetsMatching y -> Just y; _ -> Nothing),
      Arm.payload "TargetedBy" (codec keywordCodec) Filter.TargetedBy (\x -> case x of Filter.TargetedBy y -> Just y; _ -> Nothing),
      Arm.payload "WouldDestroy" (codec keywordCodec) Filter.WouldDestroy (\x -> case x of Filter.WouldDestroy y -> Just y; _ -> Nothing),
      Arm.payload "TargetsPlayer" PlayerRelation.codec Filter.TargetsPlayer (\x -> case x of Filter.TargetsPlayer y -> Just y; _ -> Nothing),
      Arm.payload "IsBound" SlotName.codec Filter.IsBound (\x -> case x of Filter.IsBound y -> Just y; _ -> Nothing),
      Arm.payload "AmountBound" SlotName.codec Filter.AmountBound (\x -> case x of Filter.AmountBound y -> Just y; _ -> Nothing),
      Arm.nullary "IsTarget" Filter.IsTarget,
      Arm.payload "CouldBeTargetedBy" SlotName.codec Filter.CouldBeTargetedBy (\x -> case x of Filter.CouldBeTargetedBy y -> Just y; _ -> Nothing),
      Arm.payload "ControllerRelatesToBound" relatesToBound (\(r, h, y) -> Filter.ControllerRelatesToBound r h y) (\x -> case x of Filter.ControllerRelatesToBound r h y -> Just (r, h, y); _ -> Nothing),
      Arm.payload "HasChosenName" NameChooser.codec Filter.HasChosenName (\x -> case x of Filter.HasChosenName y -> Just y; _ -> Nothing),
      -- A bare tag reads the candidate's colours, a card's usual reading.
      Arm.optionalPayload "HasChosenColor" (Anchor.codec (codec keywordCodec)) Filter.HasChosenColor (\x -> case x of Filter.HasChosenColor y -> Just y; _ -> Nothing),
      Arm.payload "Noted" NoteList.codec Filter.Noted (\x -> case x of Filter.Noted y -> Just y; _ -> Nothing),
      -- A bare tag is the first choice, a card's only one.
      Arm.optionalPayload "HasChosenSubtype" ChoiceReading.codec (Filter.HasChosenSubtype . Maybe.fromMaybe (ChoiceReading.Type.At ChoiceOrdinal.First)) (\x -> case x of Filter.HasChosenSubtype (ChoiceReading.Type.At ChoiceOrdinal.First) -> Just Nothing; Filter.HasChosenSubtype reading -> Just (Just reading); _ -> Nothing),
      Arm.payload "HasChosenPrinted" PrintedQuality.codec Filter.HasChosenPrinted (\x -> case x of Filter.HasChosenPrinted y -> Just y; _ -> Nothing),
      Arm.optionalPayload "HasChosenCardType" ChoiceOrdinal.codec (Filter.HasChosenCardType . Maybe.fromMaybe ChoiceOrdinal.First) (\x -> case x of Filter.HasChosenCardType ChoiceOrdinal.First -> Just Nothing; Filter.HasChosenCardType ordinal -> Just (Just ordinal); _ -> Nothing),
      Arm.payload "IsExiledWithSource" ExiledPile.codec Filter.IsExiledWithSource (\x -> case x of Filter.IsExiledWithSource y -> Just y; _ -> Nothing),
      Arm.nullary "IsLastExiledWithSource" Filter.IsLastExiledWithSource,
      Arm.nullary "IsChosenObject" Filter.IsChosenObject,
      Arm.nullary "OfChosenPlayer" Filter.OfChosenPlayer,
      Arm.nullary "NameStartsLikeCarrierSticker" Filter.NameStartsLikeCarrierSticker,
      Arm.payload "OfRelatedPlayer" PlayerRelation.codec Filter.OfRelatedPlayer (\x -> case x of Filter.OfRelatedPlayer y -> Just y; _ -> Nothing),
      -- Runtime-only, HeldByPlayer's treatment above.
      Arm.payload "OfSpecificPlayer" PlayerId.codec Filter.OfSpecificPlayer (\x -> case x of Filter.OfSpecificPlayer y -> Just y; _ -> Nothing),
      Arm.payload "OfBoundPlayer" SlotName.codec Filter.OfBoundPlayer (\x -> case x of Filter.OfBoundPlayer y -> Just y; _ -> Nothing),
      Arm.optionalPayload "IsAttacking" AloneAmong.codec Filter.IsAttacking (\x -> case x of Filter.IsAttacking y -> Just y; _ -> Nothing),
      Arm.payload "IsAttackingPlayer" ControllerRelation.codec Filter.IsAttackingPlayer (\x -> case x of Filter.IsAttackingPlayer y -> Just y; _ -> Nothing),
      Arm.payload "IsAttackingPlaneswalker" PlayerRelation.codec Filter.IsAttackingPlaneswalker (\x -> case x of Filter.IsAttackingPlaneswalker y -> Just y; _ -> Nothing),
      Arm.payload "IsAttackingBattle" attackingBattle (uncurry Filter.IsAttackingBattle) (\x -> case x of Filter.IsAttackingBattle h r -> Just (h, r); _ -> Nothing),
      Arm.optionalPayload "DeclaredAttackedThisCombat" SlotName.codec Filter.DeclaredAttackedThisCombat (\x -> case x of Filter.DeclaredAttackedThisCombat y -> Just y; _ -> Nothing),
      Arm.optionalPayload "IsBlocking" (codec keywordCodec) Filter.IsBlocking (\x -> case x of Filter.IsBlocking y -> Just y; _ -> Nothing),
      Arm.payload "HasBlockStatus" BlockStatus.codec Filter.HasBlockStatus (\x -> case x of Filter.HasBlockStatus y -> Just y; _ -> Nothing),
      Arm.payload "DeclaredThisTurn" (DeclaredRole.codec (codec keywordCodec)) (Filter.DeclaredThisTurn AttackWindow.Type.ThisTurn) (\x -> case x of Filter.DeclaredThisTurn AttackWindow.Type.ThisTurn y -> Just y; _ -> Nothing),
      Arm.payload "DeclaredThisCombat" (DeclaredRole.codec (codec keywordCodec)) (Filter.DeclaredThisTurn AttackWindow.Type.ThisCombat) (\x -> case x of Filter.DeclaredThisTurn AttackWindow.Type.ThisCombat y -> Just y; _ -> Nothing),
      Arm.nullary "AttackedInControllersLastTurn" Filter.AttackedInControllersLastTurn,
      Arm.nullary "CouldAttackThisTurn" Filter.CouldAttackThisTurn,
      Arm.nullary "DeclaredAttackerThisCombat" Filter.DeclaredAttackerThisCombat,
      Arm.nullary "DeclaredBlockerThisCombat" Filter.DeclaredBlockerThisCombat,
      Arm.nullary "HadToAttackThisCombat" Filter.HadToAttackThisCombat,
      Arm.nullary "IsGoaded" Filter.IsGoaded,
      Arm.payload "LeftLibraryThisTurn" LibraryDeparture.codec Filter.LeftLibraryThisTurn (\x -> case x of Filter.LeftLibraryThisTurn y -> Just y; _ -> Nothing),
      Arm.payload "ActedOnThisTurn" ActedOn.codec Filter.ActedOnThisTurn (\x -> case x of Filter.ActedOnThisTurn y -> Just y; _ -> Nothing),
      Arm.nullary "ConvokedSourceThisTurn" Filter.ConvokedSourceThisTurn,
      Arm.optionalPayload "TappedToPaySourceThisTurn" KeywordFamily.codec (\y -> Filter.TappedToPaySourceThisTurn y Nothing) (\x -> case x of Filter.TappedToPaySourceThisTurn y Nothing -> Just y; _ -> Nothing),
      Arm.payload "TappedToPayBoundThisTurn" tappedToPayBound (uncurry Filter.TappedToPaySourceThisTurn . fmap Just) (\x -> case x of Filter.TappedToPaySourceThisTurn keyword (Just slot) -> Just (keyword, slot); _ -> Nothing),
      Arm.payload "CantPayKeywordCost" KeywordCostPart.codec Filter.CantPayKeywordCost (\x -> case x of Filter.CantPayKeywordCost y -> Just y; _ -> Nothing),
      Arm.optionalPayload "DealtDamageThisTurn" (dealtDamageThisTurn keywordCodec) (maybe (Filter.DealtDamageThisTurn Nothing Nothing False 1 Lookback.Type.ThisTurn) (\(k, b, e, n, w) -> Filter.DealtDamageThisTurn k b e n w)) (\x -> case x of Filter.DealtDamageThisTurn Nothing Nothing False 1 Lookback.Type.ThisTurn -> Just Nothing; Filter.DealtDamageThisTurn k b e n w -> Just (Just (k, b, e, n, w)); _ -> Nothing),
      Arm.nullary "LostLifeThisTurn" Filter.LostLifeThisTurn,
      Arm.nullary "ActivatedThisTurn" Filter.ActivatedThisTurn,
      Arm.payload "ActedThisTurn" PermanentAction.codec Filter.ActedThisTurn (\x -> case x of Filter.ActedThisTurn y -> Just y; _ -> Nothing),
      Arm.payload "DealtDamageTo" DealtDamageTo.codec Filter.DealtDamageTo (\x -> case x of Filter.DealtDamageTo y -> Just y; _ -> Nothing),
      Arm.payload "EnteredThisTurn" EnteredZone.codec Filter.EnteredThisTurn (\x -> case x of Filter.EnteredThisTurn y -> Just y; _ -> Nothing),
      Arm.payload "CountersMovedThisTurn" (countersMovedThisTurn keywordCodec) (uncurry Filter.CountersMovedThisTurn) (\x -> case x of Filter.CountersMovedThisTurn m k -> Just (m, k); _ -> Nothing),
      Arm.nullary "ControlledSinceTurnBegan" Filter.ControlledSinceTurnBegan,
      -- Recursive for Controls' reason: the payload describes the
      -- HOST, and a card author writes it exactly as they write any other filter.
      Arm.payload "AttachedTo" (codec keywordCodec) Filter.AttachedTo (\x -> case x of Filter.AttachedTo y -> Just y; _ -> Nothing),
      Arm.payload "BeforeMove" (codec keywordCodec) Filter.BeforeMove (\x -> case x of Filter.BeforeMove y -> Just y; _ -> Nothing),
      -- Recursive for the arm above's reason, the payload describing the ATTACHER
      -- rather than the host.
      Arm.payload "HasAttached" (codec keywordCodec) Filter.HasAttached (\x -> case x of Filter.HasAttached y -> Just y; _ -> Nothing),
      Arm.payload "IsAttachedTo" (Anchor.codec (codec keywordCodec)) Filter.IsAttachedTo (\x -> case x of Filter.IsAttachedTo y -> Just y; _ -> Nothing),
      Arm.nullary "IsEvaluated" Filter.IsEvaluated,
      Arm.nullary "IsHostOfSource" Filter.IsHostOfSource,
      Arm.nullary "EnteredWithSource" (Filter.LinkedToSource SourceLink.EnteredWith),
      Arm.nullary "HostedAtSource" (Filter.LinkedToSource SourceLink.HostedAt),
      Arm.nullary "PhasedOutWithSource" (Filter.LinkedToSource SourceLink.PhasedOutWith),
      Arm.payload "CounterLinkedToSource" (CounterLinked.codec keywordCodec) Filter.CounterLinkedToSource (\x -> case x of Filter.CounterLinkedToSource y -> Just y; _ -> Nothing),
      Arm.nullary "AttachedNoLaterThanSource" Filter.AttachedNoLaterThanSource,
      Arm.nullary "CanHostSubject" Filter.CanHostSubject,
      Arm.nullary "CanAttachToSubject" Filter.CanAttachToSubject,
      Arm.nullary "CanEnterBattlefield" Filter.CanEnterBattlefield,
      Arm.payload "HostOfSubjectHasCardType" CardType.codec Filter.HostOfSubjectHasCardType (\x -> case x of Filter.HostOfSubjectHasCardType y -> Just y; _ -> Nothing),
      Arm.nullary "IsCommander" Filter.IsCommander,
      Arm.nullary "IsUnCard" Filter.IsUnCard,
      Arm.nullary "IsToken" Filter.IsToken,
      Arm.nullary "IsCard" Filter.IsCard,
      -- No payload is every activated ability, the criteria all Nothing, which
      -- is what Squelch prints.
      Arm.optionalPayload "IsActivatedAbility" (ActivationCriteria.codec keywordCodec) (Filter.IsActivatedAbility . Maybe.fromMaybe everyActivation) (\x -> case x of Filter.IsActivatedAbility y -> Just (if y == everyActivation then Nothing else Just y); _ -> Nothing),
      Arm.nullary "IsAbility" Filter.IsAbility,
      Arm.nullary "IsEmblem" Filter.IsEmblem,
      -- Recursive for AttachedTo's reason, the payload describing the ability's
      -- SOURCE rather than the ability.
      Arm.payload "FromSource" (codec keywordCodec) Filter.FromSource (\x -> case x of Filter.FromSource y -> Just y; _ -> Nothing),
      Arm.nullary "IsTapped" Filter.IsTapped,
      Arm.nullary "IsFaceDown" Filter.IsFaceDown,
      -- Recursive for AttachedTo's reason, the payload describing the CARD
      -- representing the candidate rather than the candidate.
      Arm.payload "RepresentedByCard" (codec keywordCodec) (Filter.RepresentedByCard CardSide.Shown) (\x -> case x of Filter.RepresentedByCard CardSide.Shown y -> Just y; _ -> Nothing),
      Arm.payload "HasBackFace" (codec keywordCodec) (Filter.RepresentedByCard CardSide.Back) (\x -> case x of Filter.RepresentedByCard CardSide.Back y -> Just y; _ -> Nothing),
      Arm.payload "WasOriginally" (codec keywordCodec) (Filter.RepresentedByCard CardSide.Original) (\x -> case x of Filter.RepresentedByCard CardSide.Original y -> Just y; _ -> Nothing),
      Arm.nullary "IsExiledFaceDown" Filter.IsExiledFaceDown,
      Arm.payload "HasExileMark" ExileMark.codec Filter.HasExileMark (\x -> case x of Filter.HasExileMark y -> Just y; _ -> Nothing),
      Arm.nullary "Transformed" Filter.Transformed,
      Arm.nullary "IsDoubleFaced" Filter.IsDoubleFaced,
      Arm.nullary "IsCombined" Filter.IsCombined,
      Arm.payload "Printed" PrintedFact.codec Filter.Printed (\x -> case x of Filter.Printed y -> Just y; _ -> Nothing),
      -- Recursive for AttachedTo's reason, the payload describing the token.
      Arm.payload "CreatesToken" (Common.maybe (codec keywordCodec)) Filter.CreatesToken (\x -> case x of Filter.CreatesToken y -> Just y; _ -> Nothing),
      Arm.nullary "IsRingBearer" Filter.IsRingBearer,
      Arm.nullary "IsPaired" Filter.IsPaired,
      Arm.nullary "IsHaunted" Filter.IsHaunted,
      Arm.payload "IsPairedWith" (Anchor.codec (codec keywordCodec)) Filter.IsPairedWith (\x -> case x of Filter.IsPairedWith y -> Just y; _ -> Nothing),
      Arm.nullary "BandmateOfSource" Filter.BandmateOfSource,
      Arm.payload "IsBlockPartnerOf" (blockPartnerOf (codec keywordCodec)) (uncurry Filter.IsBlockPartnerOf) (\x -> case x of Filter.IsBlockPartnerOf a r -> Just (a, r); _ -> Nothing),
      Arm.payload "HasDesignation" Designation.codec Filter.HasDesignation (\x -> case x of Filter.HasDesignation y -> Just y; _ -> Nothing),
      Arm.payload "OnSideOfSource" SeatSide.codec Filter.OnSideOfSource (\x -> case x of Filter.OnSideOfSource y -> Just y; _ -> Nothing),
      Arm.payload "HasCounters" (hasCounters keywordCodec) (\(c, o, k) -> Filter.HasCounters c o k) (\x -> case x of Filter.HasCounters c o k -> Just (c, o, k); _ -> Nothing),
      Arm.nullary "HasCountersOfAnyKind" Filter.HasCountersOfAnyKind,
      Arm.payload "HasSticker" StickerKind.codec Filter.HasSticker (\x -> case x of Filter.HasSticker y -> Just y; _ -> Nothing),
      Arm.nullary "Stickered" Filter.Stickered,
      -- The bare tag is every activated ability, any kind and any cost.
      Arm.optionalPayload "HasActivatedAbility" hasActivatedAbility (uncurry Filter.HasActivatedAbility . Maybe.fromMaybe (Nothing, ProhibitedCost.Type.EveryCost)) (\x -> case x of Filter.HasActivatedAbility Nothing ProhibitedCost.Type.EveryCost -> Just Nothing; Filter.HasActivatedAbility k c -> Just (Just (k, c)); _ -> Nothing),
      -- The bare tag is any ability at all.
      Arm.optionalPayload "HasAbility" AbilityTrait.codec Filter.HasAbility (\x -> case x of Filter.HasAbility y -> Just y; _ -> Nothing),
      Arm.payload "IsInZone" Zone.codec Filter.IsInZone (\x -> case x of Filter.IsInZone y -> Just y; _ -> Nothing),
      Arm.optionalPayload "WasCastFrom" Zone.codec Filter.WasCastFrom (\x -> case x of Filter.WasCastFrom y -> Just y; _ -> Nothing),
      Arm.payload "TagWasSpent" ProductionTag.codec Filter.TagWasSpent (\x -> case x of Filter.TagWasSpent y -> Just y; _ -> Nothing),
      Arm.nullary "PaidWithManaFromSource" Filter.PaidWithManaFromSource,
      Arm.payload "Paid" (KeywordDesignator.codec keywordCodec) Filter.Paid (\x -> case x of Filter.Paid y -> Just y; _ -> Nothing),
      Arm.payload "EnteredUsing" (KeywordDesignator.codec keywordCodec) Filter.EnteredUsing (\x -> case x of Filter.EnteredUsing y -> Just y; _ -> Nothing),
      Arm.nullary "IsPrototyped" Filter.IsPrototyped,
      Arm.nullary "IsPreparedSpell" Filter.IsPreparedSpell,
      Arm.nullary "IsModal" Filter.IsModal,
      Arm.nullary "WouldCounterSpell" Filter.WouldCounterSpell,
      Arm.payload "HasInsetFrame" Layout.codec Filter.HasInsetFrame (\x -> case x of Filter.HasInsetFrame y -> Just y; _ -> Nothing),
      Arm.payload "And" (Common.list (codec keywordCodec)) Filter.And (\x -> case x of Filter.And y -> Just y; _ -> Nothing),
      Arm.payload "Or" (Common.list (codec keywordCodec)) Filter.Or (\x -> case x of Filter.Or y -> Just y; _ -> Nothing),
      Arm.payload "Not" (codec keywordCodec) Filter.Not (\x -> case x of Filter.Not y -> Just y; _ -> Nothing),
      Arm.payload "Unwritten" (codec keywordCodec) Filter.Unwritten (\x -> case x of Filter.Unwritten y -> Just y; _ -> Nothing)
    ]

-- | IsActivatedAbility's payload when absent: no criterion narrows it.
everyActivation :: ActivationCriteria.Type.ActivationCriteria keyword
everyActivation = ActivationCriteria.Type.MkActivationCriteria Nothing Nothing Nothing Nothing ProhibitedCost.Type.EveryCost False

-- | CR 110.2's comparison keyed by name: the margin, and the filter
-- describing the permanents being counted -- recursive like Not, and for the
-- atom's own reason rather than the combinator's.
controls :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (ControlMargin.ControlMargin, Filter.Filter keyword)
controls keywordCodec =
  Fields.object $
    (,)
      <$> Fields.required "margin" ControlMargin.codec fst
      <*> Fields.required "filter" (codec keywordCodec) snd

-- | Which damage counts: its kind, the filter its source matched, and whether
-- only damage with an excess.
dealtDamageThisTurn :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (Maybe DamageKind.Type.DamageKind, Maybe (Filter.Filter keyword), Bool, Natural.Natural, Lookback.Type.Lookback)
dealtDamageThisTurn keywordCodec =
  Fields.objectWith windowIsPrinted $
    (,,,,)
      <$> Fields.defaulted "kind" Nothing (Common.maybe DamageKind.codec) (\(k, _, _, _, _) -> k)
      <*> Fields.defaulted "by" Nothing (Common.maybe (codec keywordCodec)) (\(_, b, _, _, _) -> b)
      <*> Fields.defaulted "excess" False Common.boolean (\(_, _, e, _, _) -> e)
      <*> Fields.defaulted "sourcesAtLeast" 1 Common.natural (\(_, _, _, n, _) -> n)
      <*> Fields.defaulted "window" Lookback.Type.ThisTurn Lookback.codec (\(_, _, _, _, w) -> w)

-- | Unprinted: a ThisCombat window, refused; Parun.Codec.FilterSpec's
-- "rejects" case proves it.
windowIsPrinted :: (Maybe DamageKind.Type.DamageKind, Maybe (Filter.Filter keyword), Bool, Natural.Natural, Lookback.Type.Lookback) -> Either Text.Text (Maybe DamageKind.Type.DamageKind, Maybe (Filter.Filter keyword), Bool, Natural.Natural, Lookback.Type.Lookback)
windowIsPrinted asked@(_, _, _, _, window)
  | window == Lookback.Type.ThisCombat = Left (Text.pack "DealtDamageThisTurn: a ThisCombat window is unprinted and not supported")
  | otherwise = Right asked

-- | Which holder, and the player Filter it must match.
heldByMatching :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (Holder.Holder, Filter.Filter keyword)
heldByMatching keywordCodec =
  Fields.object $
    (,)
      <$> Fields.required "holder" Holder.codec fst
      <*> Fields.required "player" (codec keywordCodec) snd

-- | The slot naming the "you", and the filter judged from it.
fromPerspective :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (FilterPerspective.FilterPerspective, Filter.Filter keyword)
fromPerspective keywordCodec =
  Fields.object $
    (,)
      <$> Fields.required "perspective" FilterPerspective.codec fst
      <*> Fields.required "filter" (codec keywordCodec) snd

-- | The zone, the margin, and the filter its cards match; every card when unsaid.
cardsInZone :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (ZoneType.Zone, ControlMargin.ControlMargin, Filter.Filter keyword)
cardsInZone keywordCodec =
  Fields.object $
    (,,)
      <$> Fields.required "zone" Zone.codec (\(z, _, _) -> z)
      <*> Fields.required "margin" ControlMargin.codec (\(_, m, _) -> m)
      <*> Fields.defaulted "filter" (Filter.And []) (codec keywordCodec) (\(_, _, f) -> f)

-- | The counters' kind, and how their count compares; at least one when unsaid.
hasCounters :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (Comparison.Comparison, Operand.Operand, CounterKind.CounterKind keyword)
hasCounters keywordCodec =
  Fields.object $
    (,,)
      <$> Fields.defaulted "comparison" Comparison.AtLeast Comparison.codec (\(c, _, _) -> c)
      <*> Fields.defaulted "operand" (Operand.Literal 1) Operand.codec (\(_, o, _) -> o)
      <*> Fields.required "kind" (CounterKind.codec keywordCodec) (\(_, _, k) -> k)

-- | Which way the counters moved, a put's putter related to the perspective,
-- and their kind. Refuses CounterMotion.TakenOff, whose damage no tally holds
-- (Parun.Engine.Filter.countersMoved).
countersMovedThisTurn :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (CounterMotion.CounterMotion, Maybe (CounterKind.CounterKind keyword))
countersMovedThisTurn keywordCodec =
  Fields.objectWith (\moved -> case fst moved of CounterMotion.TakenOff _ -> Left (Text.pack "CountersMovedThisTurn: no tally holds what damage took off"); _ -> Right moved) $
    (,)
      <$> Fields.required "motion" CounterMotion.codec fst
      <*> Fields.defaulted "kind" Nothing (Common.maybe (CounterKind.codec keywordCodec)) snd

-- | CR 605.1a's kind, any for an absent key, and the costs reached, every one
-- for an absent key.
hasActivatedAbility :: Codec.Codec (Maybe AbilityKind.Type.AbilityKind, ProhibitedCost.Type.ProhibitedCost)
hasActivatedAbility =
  Fields.object $
    (,)
      <$> Fields.defaulted "kind" Nothing (Common.maybe AbilityKind.codec) fst
      <*> Fields.defaulted "costs" ProhibitedCost.Type.EveryCost ProhibitedCost.codec snd

-- | The text, and where in the name it is, anywhere unless said.
nameContains :: Codec.Codec (NamePlace.Type.NamePlace, Text.Text)
nameContains =
  Fields.object $
    (,)
      <$> Fields.defaulted "place" NamePlace.Type.Anywhere NamePlace.codec fst
      <*> Fields.required "text" Common.text snd

-- | Which of the candidate's players, and how it relates to the perspective.
heldBy :: Codec.Codec (Holder.Holder, ControllerRelation.ControllerRelation)
heldBy =
  Fields.object $
    (,)
      <$> Fields.required "holder" Holder.codec fst
      <*> Fields.required "relation" ControllerRelation.bare snd

-- | Whose seat of the attacked battle is read, and its relation.
attackingBattle :: Codec.Codec (Holder.Holder, PlayerRelation.PlayerRelation)
attackingBattle =
  Fields.object $
    (,)
      <$> Fields.required "holder" Holder.codec fst
      <*> Fields.required "relation" PlayerRelation.codec snd

-- | The measure read, and the parity asked of it.
measureParity :: Codec.Codec (Measure.Measure, ParityOperand.ParityOperand)
measureParity =
  Fields.object $
    (,)
      <$> Fields.required "measure" Measure.codec fst
      <*> Fields.required "parity" ParityOperand.codec snd

-- | CR 603.2's bound holder keyed by name: which of the candidate's players,
-- and the slot binding the player it must be.
playerCounters :: Codec.Codec (PlayerCounterKind.PlayerCounterKind, ControlMargin.ControlMargin)
playerCounters =
  Fields.object $
    (,)
      <$> Fields.required "kind" PlayerCounterKind.codec fst
      <*> Fields.required "margin" ControlMargin.codec snd

heldByBound :: Codec.Codec (Holder.Holder, SlotName.SlotName)
heldByBound =
  Fields.object $
    (,)
      <$> Fields.required "holder" Holder.codec fst
      <*> Fields.required "slot" SlotName.codec snd

-- | The bound holder baked: which of the candidate's players, and the player it
-- must be.
heldByPlayer :: Codec.Codec (Holder.Holder, PlayerId.PlayerId)
heldByPlayer =
  Fields.object $
    (,)
      <$> Fields.required "holder" Holder.codec fst
      <*> Fields.required "player" PlayerId.codec snd

-- | What is shared, and with which object.
shares :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec (Filter.Filter keyword) -> Codec.Codec (Trait.Trait, Anchor.Anchor (Filter.Filter keyword))
shares filterCodec =
  Fields.object $
    (,)
      <$> Fields.required "trait" Trait.codec fst
      <*> Fields.required "anchor" (Anchor.codec filterCodec) snd

-- | The object blocked or blocking, and the side of it the candidate is on.
blockPartnerOf :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec (Filter.Filter keyword) -> Codec.Codec (Anchor.Anchor (Filter.Filter keyword), BlockRole.Type.BlockRole)
blockPartnerOf filterCodec =
  Fields.object $
    (,)
      <$> Fields.required "anchor" (Anchor.codec filterCodec) fst
      <*> Fields.required "role" BlockRole.codec snd

-- | CR 110.2's comparison across two objects keyed by name: the relation, the
-- hop, and the slot holding the object whose controller it is relative to.
relatesToBound :: Codec.Codec (PlayerRelation.PlayerRelation, Hop.Hop, SlotName.SlotName)
relatesToBound =
  Fields.object $
    (,,)
      <$> Fields.required "relation" PlayerRelation.codec (\(r, _, _) -> r)
      <*> Fields.required "hop" Hop.codec (\(_, h, _) -> h)
      <*> Fields.required "slot" SlotName.codec (\(_, _, y) -> y)

-- Exhaustive, not over Parun.Engine.Children: the codec is an interpreter, every atom a tag of its own.
tagOf :: Filter.Filter keyword -> String
tagOf x = case x of
  Filter.HasCardType {} -> "HasCardType"
  Filter.HasSupertype {} -> "HasSupertype"
  Filter.HasColor {} -> "HasColor"
  Filter.HasSubtype {} -> "HasSubtype"
  Filter.ProducesColorOf {} -> "ProducesColorOf"
  Filter.CouldProduceTypeOf {} -> "CouldProduceTypeOf"
  Filter.HasName {} -> "HasName"
  Filter.HasNameOriginallyPrintedIn {} -> "HasNameOriginallyPrintedIn"
  Filter.NameContains {} -> "NameContains"
  Filter.TextHasWord {} -> "TextHasWord"
  Filter.NameAlliterates {} -> "NameAlliterates"
  Filter.NameHasChosenLetter {} -> "NameHasChosenLetter"
  Filter.NameBeginsWithAny {} -> "NameBeginsWithAny"
  Filter.HasKeyword {} -> "HasKeyword"
  Filter.HasKeywordFamily {} -> "HasKeywordFamily"
  Filter.HasNamedAbility {} -> "HasNamedAbility"
  Filter.HasEnchant {} -> "HasEnchant"
  Filter.HasProtectionFrom {} -> "HasProtectionFrom"
  Filter.Measures {} -> "Measures"
  Filter.ControlledByRole {} -> "ControlledByRole"
  Filter.HeldByBound {} -> "HeldByBound"
  Filter.HeldByPlayer {} -> "HeldByPlayer"
  Filter.HeldByRecipient {} -> "HeldByRecipient"
  Filter.HeldByMatching {} -> "HeldByMatching"
  Filter.Shares {} -> "Shares"
  Filter.MeasureParity {} -> "MeasureParity"
  Filter.ManaCostRepeatsSymbol -> "ManaCostRepeatsSymbol"
  Filter.ManaCostHasSymbol {} -> "ManaCostHasSymbol"
  Filter.HasNumeral {} -> "HasNumeral"
  Filter.HasManaCost {} -> "HasManaCost"
  Filter.ControllerIs {} -> "ControllerIs"
  Filter.HeldBy {} -> "HeldBy"
  Filter.IsPlayer {} -> "IsPlayer"
  Filter.IsPlayerInRole {} -> "IsPlayerInRole"
  Filter.IsControllerOfBound {} -> "IsControllerOfBound"
  Filter.Controls {} -> "Controls"
  Filter.CardsInZone {} -> "CardsInZone"
  Filter.HasLife {} -> "HasLife"
  Filter.HasPlayerCounters {} -> "HasPlayerCounters"
  Filter.FromPerspective {} -> "FromPerspective"
  Filter.HoldsBoundAtLeast {} -> "HoldsBoundAtLeast"
  Filter.TappedForManaThisTurn {} -> "TappedForManaThisTurn"
  Filter.IsAttackedBy {} -> "IsAttackedBy"
  Filter.IsSource {} -> "IsSource"
  Filter.BecameSource {} -> "BecameSource"
  Filter.IsObject {} -> "IsObject"
  Filter.TargetsSource {} -> "TargetsSource"
  Filter.TargetsOnlyOne {} -> "TargetsOnlyOne"
  Filter.TargetsMatching {} -> "TargetsMatching"
  Filter.TargetedBy {} -> "TargetedBy"
  Filter.TargetsPlayer {} -> "TargetsPlayer"
  Filter.WouldDestroy {} -> "WouldDestroy"
  Filter.IsBound {} -> "IsBound"
  Filter.AmountBound {} -> "AmountBound"
  Filter.IsTarget {} -> "IsTarget"
  Filter.CouldBeTargetedBy {} -> "CouldBeTargetedBy"
  Filter.ControllerRelatesToBound {} -> "ControllerRelatesToBound"
  Filter.HasChosenName {} -> "HasChosenName"
  Filter.HasChosenColor {} -> "HasChosenColor"
  Filter.Noted {} -> "Noted"
  Filter.HasChosenSubtype {} -> "HasChosenSubtype"
  Filter.HasChosenCardType {} -> "HasChosenCardType"
  Filter.HasChosenPrinted {} -> "HasChosenPrinted"
  Filter.IsExiledWithSource {} -> "IsExiledWithSource"
  Filter.IsLastExiledWithSource -> "IsLastExiledWithSource"
  Filter.IsChosenObject -> "IsChosenObject"
  Filter.OfChosenPlayer {} -> "OfChosenPlayer"
  Filter.NameStartsLikeCarrierSticker {} -> "NameStartsLikeCarrierSticker"
  Filter.OfRelatedPlayer {} -> "OfRelatedPlayer"
  Filter.OfSpecificPlayer {} -> "OfSpecificPlayer"
  Filter.OfBoundPlayer {} -> "OfBoundPlayer"
  Filter.IsAttacking {} -> "IsAttacking"
  Filter.IsAttackingPlayer {} -> "IsAttackingPlayer"
  Filter.IsAttackingPlaneswalker {} -> "IsAttackingPlaneswalker"
  Filter.IsAttackingBattle {} -> "IsAttackingBattle"
  Filter.DeclaredAttackedThisCombat {} -> "DeclaredAttackedThisCombat"
  Filter.IsBlocking {} -> "IsBlocking"
  Filter.HasBlockStatus {} -> "HasBlockStatus"
  Filter.DeclaredThisTurn AttackWindow.Type.ThisTurn _ -> "DeclaredThisTurn"
  Filter.DeclaredThisTurn AttackWindow.Type.ThisCombat _ -> "DeclaredThisCombat"
  Filter.CouldAttackThisTurn {} -> "CouldAttackThisTurn"
  Filter.AttackedInControllersLastTurn {} -> "AttackedInControllersLastTurn"
  Filter.DeclaredAttackerThisCombat {} -> "DeclaredAttackerThisCombat"
  Filter.DeclaredBlockerThisCombat {} -> "DeclaredBlockerThisCombat"
  Filter.HadToAttackThisCombat {} -> "HadToAttackThisCombat"
  Filter.IsGoaded {} -> "IsGoaded"
  Filter.LeftLibraryThisTurn {} -> "LeftLibraryThisTurn"
  Filter.ActedOnThisTurn {} -> "ActedOnThisTurn"
  Filter.ConvokedSourceThisTurn {} -> "ConvokedSourceThisTurn"
  Filter.TappedToPaySourceThisTurn _ Nothing -> "TappedToPaySourceThisTurn"
  Filter.TappedToPaySourceThisTurn _ (Just _) -> "TappedToPayBoundThisTurn"
  Filter.CantPayKeywordCost {} -> "CantPayKeywordCost"
  Filter.DealtDamageThisTurn {} -> "DealtDamageThisTurn"
  Filter.LostLifeThisTurn {} -> "LostLifeThisTurn"
  Filter.ActivatedThisTurn {} -> "ActivatedThisTurn"
  Filter.ActedThisTurn {} -> "ActedThisTurn"
  Filter.DealtDamageTo {} -> "DealtDamageTo"
  Filter.EnteredThisTurn {} -> "EnteredThisTurn"
  Filter.CountersMovedThisTurn {} -> "CountersMovedThisTurn"
  Filter.ControlledSinceTurnBegan {} -> "ControlledSinceTurnBegan"
  Filter.AttachedTo {} -> "AttachedTo"
  Filter.BeforeMove {} -> "BeforeMove"
  Filter.HasAttached {} -> "HasAttached"
  Filter.IsAttachedTo {} -> "IsAttachedTo"
  Filter.IsEvaluated {} -> "IsEvaluated"
  Filter.IsHostOfSource {} -> "IsHostOfSource"
  Filter.LinkedToSource SourceLink.EnteredWith -> "EnteredWithSource"
  Filter.LinkedToSource SourceLink.HostedAt -> "HostedAtSource"
  Filter.LinkedToSource SourceLink.PhasedOutWith -> "PhasedOutWithSource"
  Filter.CounterLinkedToSource {} -> "CounterLinkedToSource"
  Filter.AttachedNoLaterThanSource {} -> "AttachedNoLaterThanSource"
  Filter.CanHostSubject {} -> "CanHostSubject"
  Filter.CanAttachToSubject {} -> "CanAttachToSubject"
  Filter.CanEnterBattlefield {} -> "CanEnterBattlefield"
  Filter.HostOfSubjectHasCardType {} -> "HostOfSubjectHasCardType"
  Filter.IsCommander {} -> "IsCommander"
  Filter.IsUnCard {} -> "IsUnCard"
  Filter.IsToken {} -> "IsToken"
  Filter.IsCard {} -> "IsCard"
  Filter.IsActivatedAbility {} -> "IsActivatedAbility"
  Filter.IsAbility {} -> "IsAbility"
  Filter.IsEmblem {} -> "IsEmblem"
  Filter.FromSource {} -> "FromSource"
  Filter.IsTapped {} -> "IsTapped"
  Filter.IsFaceDown {} -> "IsFaceDown"
  Filter.RepresentedByCard CardSide.Shown _ -> "RepresentedByCard"
  Filter.RepresentedByCard CardSide.Back _ -> "HasBackFace"
  Filter.RepresentedByCard CardSide.Original _ -> "WasOriginally"
  Filter.IsExiledFaceDown {} -> "IsExiledFaceDown"
  Filter.HasExileMark {} -> "HasExileMark"
  Filter.Transformed {} -> "Transformed"
  Filter.IsDoubleFaced {} -> "IsDoubleFaced"
  Filter.IsCombined {} -> "IsCombined"
  Filter.Printed {} -> "Printed"
  Filter.CreatesToken {} -> "CreatesToken"
  Filter.IsRingBearer {} -> "IsRingBearer"
  Filter.IsPaired {} -> "IsPaired"
  Filter.IsHaunted {} -> "IsHaunted"
  Filter.IsPairedWith {} -> "IsPairedWith"
  Filter.IsBlockPartnerOf {} -> "IsBlockPartnerOf"
  Filter.BandmateOfSource {} -> "BandmateOfSource"
  Filter.HasDesignation {} -> "HasDesignation"
  Filter.OnSideOfSource {} -> "OnSideOfSource"
  Filter.HasCounters {} -> "HasCounters"
  Filter.HasCountersOfAnyKind {} -> "HasCountersOfAnyKind"
  Filter.HasSticker {} -> "HasSticker"
  Filter.Stickered {} -> "Stickered"
  Filter.HasActivatedAbility {} -> "HasActivatedAbility"
  Filter.HasAbility {} -> "HasAbility"
  Filter.IsInZone {} -> "IsInZone"
  Filter.WasCastFrom {} -> "WasCastFrom"
  Filter.TagWasSpent {} -> "TagWasSpent"
  Filter.PaidWithManaFromSource {} -> "PaidWithManaFromSource"
  Filter.Paid {} -> "Paid"
  Filter.EnteredUsing {} -> "EnteredUsing"
  Filter.IsPrototyped {} -> "IsPrototyped"
  Filter.IsPreparedSpell {} -> "IsPreparedSpell"
  Filter.IsModal {} -> "IsModal"
  Filter.WouldCounterSpell {} -> "WouldCounterSpell"
  Filter.HasInsetFrame {} -> "HasInsetFrame"
  Filter.And {} -> "And"
  Filter.Or {} -> "Or"
  Filter.Not {} -> "Not"
  Filter.Unwritten {} -> "Unwritten"

-- TappedToPaySourceThisTurn's payload where it names a slot.
tappedToPayBound :: Codec.Codec (Maybe KeywordFamily.Type.KeywordFamily, SlotName.SlotName)
tappedToPayBound =
  Fields.object $
    (,)
      <$> Fields.optional "keyword" KeywordFamily.codec fst
      <*> Fields.required "slot" SlotName.codec snd
