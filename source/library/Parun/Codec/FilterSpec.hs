{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}

module Parun.Codec.FilterSpec where

import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilityTrait as AbilityTrait
import qualified Parun.Types.ActedOn as ActedOn
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.Actor as Actor
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AnchorPool as AnchorPool
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.BlockRoads as BlockRoads
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlockStatus as BlockStatus
import qualified Parun.Types.BoundMeasure as BoundMeasure
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSide as CardSide
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChoiceReading as ChoiceReading
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ControlMargin as ControlMargin
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterLinked as CounterLinked
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagedParty as DamagedParty
import qualified Parun.Types.DealtDamageTo as DealtDamageTo
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.ExileMark as ExileMark
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Expansion as Expansion
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FilterPerspective as FilterPerspective
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HoldsBound as HoldsBound
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCostPart as KeywordCostPart
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LetterPlace as LetterPlace
import qualified Parun.Types.LibraryDeparture as LibraryDeparture
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Lookback as Lookback
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.NameChooser as NameChooser
import qualified Parun.Types.NamePlace as NamePlace
import qualified Parun.Types.NoteList as NoteList
import qualified Parun.Types.NotePeriod as NotePeriod
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PairedAction as PairedAction
import qualified Parun.Types.ParityOperand as ParityOperand
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PrintedFact as PrintedFact
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.PrintingBorder as PrintingBorder
import qualified Parun.Types.PrintingMark as PrintingMark
import qualified Parun.Types.ProducedType as ProducedType
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.Rarity as Rarity
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SelfInclusion as SelfInclusion
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourceLink as SourceLink
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Ties as Ties
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.Zone as Zone

-- | The `keyword` parameter is instantiated at 'Keyword.Keyword', the only
-- concrete instantiation anywhere in the pool, so HasKeyword's case pins a real
-- keyword's wire shape rather than a stand-in's.
codec :: Codec.Codec (Filter.Filter Keyword.Keyword)
codec = Filter.codec Keyword.codec

spec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Filter" $ do
  Spec.it s "TappedToPayBoundThisTurn names a slot" $
    CommonSpec.assertCodec
      s
      (Filter.codec Keyword.codec)
      (Filter.TappedToPaySourceThisTurn Nothing (Just (SlotName.MkSlotName (Text.pack "thatSpell"))))
      " {\"type\":\"TappedToPayBoundThisTurn\",\"value\":{\"slot\":\"thatSpell\"}} "
  Spec.it s "NameHasChosenLetter carries its place" $
    CommonSpec.assertCodec
      s
      (Filter.codec Keyword.codec)
      (Filter.NameHasChosenLetter LetterPlace.InFirstWord)
      " {\"type\":\"NameHasChosenLetter\",\"value\":\"InFirstWord\"} "
  Spec.it s "NameAlliterates" $ CommonSpec.assertCodec s codec Filter.NameAlliterates " {\"type\":\"NameAlliterates\"} "
  Spec.it s "TextHasWord carries its word" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.TextHasWord (Text.pack "artifact"))
      " {\"type\":\"TextHasWord\",\"value\":\"artifact\"} "
  Spec.it s "NameContains carries its text" $
    CommonSpec.assertCodec
      s
      (Filter.codec Keyword.codec)
      (Filter.NameContains NamePlace.Anywhere (Text.pack "T"))
      " {\"type\":\"NameContains\",\"value\":{\"text\":\"T\"}} "
  Spec.it s "NameContains carries its place" $
    CommonSpec.assertCodec
      s
      (Filter.codec Keyword.codec)
      (Filter.NameContains NamePlace.FirstWord (Text.pack "The"))
      " {\"type\":\"NameContains\",\"value\":{\"place\":\"FirstWord\",\"text\":\"The\"}} "
  Spec.it s "NameHasChosenLetter carries where the letter is" $
    CommonSpec.assertCodec
      s
      (Filter.codec Keyword.codec)
      (Filter.NameHasChosenLetter LetterPlace.Anywhere)
      " {\"type\":\"NameHasChosenLetter\",\"value\":\"Anywhere\"} "
  Spec.it s "NameBeginsWithAny carries its letters" $
    CommonSpec.assertCodec
      s
      (Filter.codec Keyword.codec)
      (Filter.NameBeginsWithAny (Text.pack "ABC"))
      " {\"type\":\"NameBeginsWithAny\",\"value\":\"ABC\"} "
  Spec.it s "HasCardType" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasCardType CardType.Creature)
      " {\"type\":\"HasCardType\",\"value\":\"Creature\"} "
  Spec.it s "HasSupertype" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasSupertype (Supertype.Listed ListedSupertype.Basic))
      " {\"type\":\"HasSupertype\",\"value\":\"Basic\"} "
  Spec.it s "HasColor" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasColor Color.Black)
      " {\"type\":\"HasColor\",\"value\":\"Black\"} "
  Spec.it s "HasSubtype" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasSubtype (Subtype.Listed ListedSubtype.Mountain))
      " {\"type\":\"HasSubtype\",\"value\":\"Mountain\"} "
  Spec.it s "HasName" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasName (CardName.MkCardName (Text.pack "The Underworld Cookbook")))
      " {\"type\":\"HasName\",\"value\":\"The Underworld Cookbook\"} "
  Spec.it s "HasNameOriginallyPrintedIn" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasNameOriginallyPrintedIn (Expansion.UnsafeMkExpansion (Text.pack "ARN")))
      " {\"type\":\"HasNameOriginallyPrintedIn\",\"value\":\"ARN\"} "
  Spec.it s "HasKeyword" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasKeyword Keyword.Flying)
      " {\"type\":\"HasKeyword\",\"value\":{\"type\":\"Flying\"}} "
  Spec.it s "HasNamedAbility" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasNamedAbility (Text.pack "landfall"))
      " {\"type\":\"HasNamedAbility\",\"value\":\"landfall\"} "
  Spec.it s "HasKeywordFamily" $ do
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasKeywordFamily KeywordFamily.Toxic)
      " {\"type\":\"HasKeywordFamily\",\"value\":\"Toxic\"} "
    -- The two atoms must not share a wire shape: a card asking for the family
    -- and one asking for toxic 2 have to round-trip back to different filters.
    Spec.assertBool
      s
      (Codec.encode codec (Filter.HasKeywordFamily KeywordFamily.Toxic) /= Codec.encode codec (Filter.HasKeyword (Keyword.Toxic 2)))
      "the toxic family filter is not the toxic 2 filter"
  Spec.it s "HasEnchant" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasEnchant CardType.Creature)
      " {\"type\":\"HasEnchant\",\"value\":\"Creature\"} "
  Spec.it s "HasProtectionFrom" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasProtectionFrom Color.Red)
      " {\"type\":\"HasProtectionFrom\",\"value\":\"Red\"} "
  Spec.it s "Shares Sector Source" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Shares Trait.Sector Anchor.Source)
      " {\"type\":\"Shares\",\"value\":{\"trait\":{\"type\":\"Sector\"},\"anchor\":{\"type\":\"Source\"}}} "
  Spec.it s "ControlledByRole Defending" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.ControlledByRole PlayerRole.Defending)
      " {\"type\":\"ControlledByRole\",\"value\":\"Defending\"} "
  Spec.it s "ControlledByRole Active" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.ControlledByRole PlayerRole.Active)
      " {\"type\":\"ControlledByRole\",\"value\":\"Active\"} "
  Spec.it s "IsPlayerInRole Active" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsPlayerInRole PlayerRole.Active)
      " {\"type\":\"IsPlayerInRole\",\"value\":\"Active\"} "
  Spec.it s "HeldByBound" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HeldByBound Holder.Controller (SlotName.MkSlotName (Text.pack "thatPlayer")))
      " {\"type\":\"HeldByBound\",\"value\":{\"holder\":\"Controller\",\"slot\":\"thatPlayer\"}} "
  -- Runtime-only (Parun.CardSpec lints it out of the pool), but round-tripped
  -- here for the reason its codec arm exists at all: the codec is total.
  Spec.it s "HeldByPlayer" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HeldByPlayer Holder.Owner (PlayerId.MkPlayerId 1))
      " {\"type\":\"HeldByPlayer\",\"value\":{\"holder\":\"Owner\",\"player\":1}} "
  -- Runtime-only for HeldByPlayer's reason, and round-tripped here for
  -- its reason.
  Spec.it s "IsObject" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsObject (ObjectId.MkObjectId 7))
      " {\"type\":\"IsObject\",\"value\":7} "
  Spec.it s "HeldByRecipient" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HeldByRecipient Holder.Controller)
      " {\"type\":\"HeldByRecipient\",\"value\":\"Controller\"} "
  Spec.it s "HeldByMatching" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HeldByMatching Holder.Controller Filter.LostLifeThisTurn)
      " {\"type\":\"HeldByMatching\",\"value\":{\"holder\":\"Controller\",\"player\":{\"type\":\"LostLifeThisTurn\"}}} "
  Spec.it s "ControllerIs CastFromPile" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.ControllerIs Holder.CastFromPile)
      " {\"type\":\"ControllerIs\",\"value\":\"CastFromPile\"} "
  Spec.it s "ManaCostRepeatsSymbol" $
    CommonSpec.assertCodec
      s
      codec
      Filter.ManaCostRepeatsSymbol
      " {\"type\":\"ManaCostRepeatsSymbol\"} "
  Spec.it s "ManaCostHasSymbol" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.ManaCostHasSymbol ManaSymbolKind.PhyrexianSymbol)
      " {\"type\":\"ManaCostHasSymbol\",\"value\":{\"type\":\"PhyrexianSymbol\"}} "
  Spec.it s "HasNumeral" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasNumeral 5)
      " {\"type\":\"HasNumeral\",\"value\":5} "
  Spec.it s "HasManaCost" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasManaCost (ManaCost.MkManaCost [ManaSymbol.Generic 1]))
      " {\"type\":\"HasManaCost\",\"value\":[{\"type\":\"Generic\",\"value\":1}]} "
  Spec.it s "MeasureParity" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.MeasureParity Measure.Power ParityOperand.ChosenParity)
      " {\"type\":\"MeasureParity\",\"value\":{\"measure\":\"Power\",\"parity\":{\"type\":\"ChosenParity\"}}} "
  Spec.it s "HeldBy" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.Opponent))
      " {\"type\":\"HeldBy\",\"value\":{\"holder\":\"Owner\",\"relation\":\"Opponent\"}} "
  Spec.it s "HeldBy NamedBySource Enchanted" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HeldBy Holder.Controller (ControllerRelation.NamedBySource SourcePlayer.Enchanted))
      " {\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":{\"type\":\"NamedBySource\",\"value\":{\"type\":\"Enchanted\"}}}} "
  Spec.it s "IsPlayer" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent))
      " {\"type\":\"IsPlayer\",\"value\":\"Opponent\"} "
  Spec.it s "IsPlayer NamedBySource Enchanted" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsPlayer (ControllerRelation.NamedBySource SourcePlayer.Enchanted))
      " {\"type\":\"IsPlayer\",\"value\":{\"type\":\"NamedBySource\",\"value\":{\"type\":\"Enchanted\"}}} "
  Spec.it s "IsControllerOfBound" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsControllerOfBound (SlotName.MkSlotName (Text.pack "permanent")))
      " {\"type\":\"IsControllerOfBound\",\"value\":\"permanent\"} "
  -- Nested, unlike every atom above: the payload carries a whole Filter beside
  -- the margin, so this pins the recursion and both keys as well as the tag.
  Spec.it s "Controls" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Controls (ControlMargin.MoreThanYou 2) (Filter.HasCardType CardType.Land))
      " {\"type\":\"Controls\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"margin\":{\"type\":\"MoreThanYou\",\"value\":2}}} "
  Spec.it s "CardsInZone, its filter elided at every card" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.CardsInZone Zone.Hand (ControlMargin.MoreThanYou 2) (Filter.And []))
      " {\"type\":\"CardsInZone\",\"value\":{\"margin\":{\"type\":\"MoreThanYou\",\"value\":2},\"zone\":\"Hand\"}} "
  Spec.it s "CardsInZone with a filter" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.CardsInZone Zone.Graveyard (ControlMargin.FewerThanYou 2) (Filter.HasCardType CardType.Creature))
      " {\"type\":\"CardsInZone\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"margin\":{\"type\":\"FewerThanYou\",\"value\":2},\"zone\":\"Graveyard\"}} "
  Spec.it s "HasPlayerCounters" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasPlayerCounters PlayerCounterKind.Poison (ControlMargin.AtLeast 7))
      " {\"type\":\"HasPlayerCounters\",\"value\":{\"kind\":\"Poison\",\"margin\":{\"type\":\"AtLeast\",\"value\":7}}} "
  Spec.it s "HasLife" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasLife (ControlMargin.MoreThanYou 1))
      " {\"type\":\"HasLife\",\"value\":{\"type\":\"MoreThanYou\",\"value\":1}} "
  Spec.it s "FromPerspective" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.FromPerspective (FilterPerspective.OfBound (SlotName.MkSlotName (Text.pack "thatPlayer"))) (Filter.HasLife (ControlMargin.MoreThanYou 1)))
      " {\"type\":\"FromPerspective\",\"value\":{\"filter\":{\"type\":\"HasLife\",\"value\":{\"type\":\"MoreThanYou\",\"value\":1}},\"perspective\":{\"type\":\"OfBound\",\"value\":\"thatPlayer\"}}} "
  Spec.it s "HoldsBoundAtLeast" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HoldsBoundAtLeast (HoldsBound.MkHoldsBound Holder.Controller BoundReading.BeforeMove 2 (SlotName.MkSlotName (Text.pack "discarded")) (Filter.Not (Filter.HasCardType CardType.Land))))
      " {\"type\":\"HoldsBoundAtLeast\",\"value\":{\"atLeast\":2,\"filter\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}},\"holder\":\"Controller\",\"reading\":\"BeforeMove\",\"slot\":\"discarded\"}} "
  Spec.it s "IsSource" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsSource
      " {\"type\":\"IsSource\"} "
  Spec.it s "TargetsSource" $
    CommonSpec.assertCodec
      s
      codec
      Filter.TargetsSource
      " {\"type\":\"TargetsSource\"} "
  Spec.it s "TargetsOnlyOne" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.TargetsOnlyOne (Filter.HasCardType CardType.Creature))
      " {\"type\":\"TargetsOnlyOne\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "TargetsMatching" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.TargetsMatching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)))
      " {\"type\":\"TargetsMatching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}} "
  Spec.it s "TargetedBy" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.TargetedBy Filter.IsAbility)
      " {\"type\":\"TargetedBy\",\"value\":{\"type\":\"IsAbility\"}} "
  Spec.it s "WouldDestroy" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.WouldDestroy (Filter.HasCardType CardType.Land))
      " {\"type\":\"WouldDestroy\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}} "
  Spec.it s "TargetsPlayer You" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.TargetsPlayer PlayerRelation.You)
      " {\"type\":\"TargetsPlayer\",\"value\":\"You\"} "
  Spec.it s "IsBound" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsBound (SlotName.MkSlotName (Text.pack "looked")))
      " {\"type\":\"IsBound\",\"value\":\"looked\"} "
  Spec.it s "AmountBound" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.AmountBound (SlotName.MkSlotName (Text.pack "thatOptionalCost1")))
      " {\"type\":\"AmountBound\",\"value\":\"thatOptionalCost1\"} "
  Spec.it s "CouldProduceTypeOf" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.CouldProduceTypeOf (ProducedType.OfSlot (SlotName.MkSlotName (Text.pack "thatManaSource"))))
      " {\"type\":\"CouldProduceTypeOf\",\"value\":{\"type\":\"OfSlot\",\"value\":\"thatManaSource\"}} "
  Spec.it s "IsTarget" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsTarget
      " {\"type\":\"IsTarget\"} "
  Spec.it s "CouldBeTargetedBy" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.CouldBeTargetedBy (SlotName.MkSlotName (Text.pack "thatSpell")))
      " {\"type\":\"CouldBeTargetedBy\",\"value\":\"thatSpell\"} "
  Spec.it s "Shares Name Bound" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Shares Trait.Name (Anchor.Bound Nothing (SlotName.MkSlotName (Text.pack "castSpell"))))
      " {\"type\":\"Shares\",\"value\":{\"trait\":{\"type\":\"Name\"},\"anchor\":{\"type\":\"Bound\",\"value\":{\"slot\":\"castSpell\"}}}} "
  Spec.it s "ControllerRelatesToBound" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.ControllerRelatesToBound PlayerRelation.You Hop.Itself (SlotName.MkSlotName (Text.pack "from")))
      " {\"type\":\"ControllerRelatesToBound\",\"value\":{\"relation\":\"You\",\"hop\":\"Itself\",\"slot\":\"from\"}} "
  Spec.it s "ControllerRelatesToBound under Hop.Host" $ do
    CommonSpec.assertCodec
      s
      codec
      (Filter.ControllerRelatesToBound PlayerRelation.You Hop.Host (SlotName.MkSlotName (Text.pack "target")))
      " {\"type\":\"ControllerRelatesToBound\",\"value\":{\"relation\":\"You\",\"hop\":\"Host\",\"slot\":\"target\"}} "
    Spec.assertNeWith s "CR 303.4b's host is not the bound object itself" (Codec.encode codec (Filter.ControllerRelatesToBound PlayerRelation.You Hop.Host (SlotName.MkSlotName (Text.pack "target")))) (Codec.encode codec (Filter.ControllerRelatesToBound PlayerRelation.You Hop.Itself (SlotName.MkSlotName (Text.pack "target"))))
  Spec.it s "Shares CreatureType Bound" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Shares Trait.CreatureType (Anchor.Bound Nothing (SlotName.MkSlotName (Text.pack "thatDepartedPermanent"))))
      " {\"type\":\"Shares\",\"value\":{\"trait\":{\"type\":\"CreatureType\"},\"anchor\":{\"type\":\"Bound\",\"value\":{\"slot\":\"thatDepartedPermanent\"}}}} "
  Spec.it s "Measures" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Measures (Measures.MkMeasures Measure.Toughness Comparison.LessThan (Operand.OfBound (BoundMeasure.MkBoundMeasure (SlotName.MkSlotName (Text.pack "thatExploitedCreature")) Measure.Toughness))))
      " {\"type\":\"Measures\",\"value\":{\"measure\":\"Toughness\",\"comparison\":\"LessThan\",\"operand\":{\"type\":\"OfBound\",\"value\":{\"slot\":\"thatExploitedCreature\",\"measure\":\"Toughness\"}}}} "
  Spec.it s "HasChosenName" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasChosenName NameChooser.CandidateOwner)
      " {\"type\":\"HasChosenName\",\"value\":\"CandidateOwner\"} "
  Spec.it s "HasChosenColor" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasChosenColor Nothing)
      " {\"type\":\"HasChosenColor\"} "
  Spec.it s "HasChosenColor, at an anchor" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasChosenColor (Just (Anchor.AnyObject (GroupQuantifier.MostCommon Ties.TiesExcluded) AnchorPool.Permanents SelfInclusion.IncludesCandidate (Filter.And []))))
      " {\"type\":\"HasChosenColor\",\"value\":{\"type\":\"UniquelyMostCommonPermanent\",\"value\":{\"type\":\"And\",\"value\":[]}}} "
  Spec.it s "Noted" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Noted (NoteList.MkNoteList (CardName.MkCardName (Text.pack "Regicide")) NotePeriod.Draft))
      " {\"type\":\"Noted\",\"value\":{\"card\":\"Regicide\"}} "
  Spec.it s "HasChosenSubtype" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasChosenSubtype (ChoiceReading.At ChoiceOrdinal.First))
      " {\"type\":\"HasChosenSubtype\"} "
  Spec.it s "HasChosenSubtype Second" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasChosenSubtype (ChoiceReading.At ChoiceOrdinal.Second))
      " {\"type\":\"HasChosenSubtype\",\"value\":\"Second\"} "
  Spec.it s "HasChosenSubtype AnyChoice" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasChosenSubtype ChoiceReading.AnyChoice)
      " {\"type\":\"HasChosenSubtype\",\"value\":\"AnyChoice\"} "
  Spec.it s "HasChosenCardType" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasChosenCardType ChoiceOrdinal.First)
      " {\"type\":\"HasChosenCardType\"} "
  Spec.it s "HasChosenPrinted" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasChosenPrinted PrintedQuality.Set)
      " {\"type\":\"HasChosenPrinted\",\"value\":\"Set\"} "
  Spec.it s "HasChosenCardType Third" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasChosenCardType ChoiceOrdinal.Third)
      " {\"type\":\"HasChosenCardType\",\"value\":\"Third\"} "
  Spec.it s "IsExiledWithSource" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsExiledWithSource ExiledPile.AsItEntered)
      " {\"type\":\"IsExiledWithSource\",\"value\":{\"type\":\"AsItEntered\"}} "
  Spec.it s "IsLastExiledWithSource" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsLastExiledWithSource
      " {\"type\":\"IsLastExiledWithSource\"} "
  Spec.it s "IsChosenObject" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsChosenObject
      " {\"type\":\"IsChosenObject\"} "
  Spec.it s "OfChosenPlayer" $
    CommonSpec.assertCodec
      s
      codec
      Filter.OfChosenPlayer
      " {\"type\":\"OfChosenPlayer\"} "
  Spec.it s "NameStartsLikeCarrierSticker" $
    CommonSpec.assertCodec
      s
      codec
      Filter.NameStartsLikeCarrierSticker
      " {\"type\":\"NameStartsLikeCarrierSticker\"} "
  Spec.it s "OfRelatedPlayer" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.OfRelatedPlayer PlayerRelation.Opponent)
      " {\"type\":\"OfRelatedPlayer\",\"value\":\"Opponent\"} "
  -- Runtime-only for HeldByPlayer's reason, and round-tripped for it too.
  Spec.it s "OfSpecificPlayer" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.OfSpecificPlayer (PlayerId.MkPlayerId 1))
      " {\"type\":\"OfSpecificPlayer\",\"value\":1} "
  Spec.it s "OfBoundPlayer" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.OfBoundPlayer (SlotName.MkSlotName (Text.pack "target")))
      " {\"type\":\"OfBoundPlayer\",\"value\":\"target\"} "
  Spec.it s "IsAttacking" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsAttacking Nothing)
      " {\"type\":\"IsAttacking\"} "
  Spec.it s "IsAttacking alone" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsAttacking (Just AloneAmong.EveryAttacker))
      " {\"type\":\"IsAttacking\",\"value\":\"EveryAttacker\"} "
  Spec.it s "IsAttackingPlayer" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.You))
      " {\"type\":\"IsAttackingPlayer\",\"value\":{\"type\":\"You\"}} "
  Spec.it s "IsAttackingPlayer NamedBySource Enchanted" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsAttackingPlayer (ControllerRelation.NamedBySource SourcePlayer.Enchanted))
      " {\"type\":\"IsAttackingPlayer\",\"value\":{\"type\":\"NamedBySource\",\"value\":{\"type\":\"Enchanted\"}}} "
  Spec.it s "IsAttackingPlaneswalker" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsAttackingPlaneswalker PlayerRelation.You)
      " {\"type\":\"IsAttackingPlaneswalker\",\"value\":\"You\"} "
  Spec.it s "IsAttackingBattle" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsAttackingBattle Holder.Protector PlayerRelation.You)
      " {\"type\":\"IsAttackingBattle\",\"value\":{\"holder\":\"Protector\",\"relation\":\"You\"}} "
  Spec.it s "IsBlocking" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsBlocking Nothing)
      " {\"type\":\"IsBlocking\"} "
  Spec.it s "IsBlocking with a nest" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsBlocking (Just Filter.IsToken))
      " {\"type\":\"IsBlocking\",\"value\":{\"type\":\"IsToken\"}} "
  Spec.it s "HasBlockStatus" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasBlockStatus BlockStatus.Unblocked)
      " {\"type\":\"HasBlockStatus\",\"value\":\"Unblocked\"} "
  Spec.it s "DeclaredThisTurn" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.DeclaredThisTurn AttackWindow.ThisTurn (DeclaredRole.Blocked Nothing))
      " {\"type\":\"DeclaredThisTurn\",\"value\":{\"type\":\"Blocked\"}} "
  Spec.it s "DeclaredThisCombat" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.DeclaredThisTurn AttackWindow.ThisCombat (DeclaredRole.BlockedBy (Just (BlockRoads.AnyRoad, Filter.IsBound (SlotName.MkSlotName (Text.pack "target"))))))
      " {\"type\":\"DeclaredThisCombat\",\"value\":{\"type\":\"BlockedBy\",\"value\":{\"type\":\"IsBound\",\"value\":\"target\"}}} "
  Spec.it s "CouldAttackThisTurn" $
    CommonSpec.assertCodec
      s
      codec
      Filter.CouldAttackThisTurn
      " {\"type\":\"CouldAttackThisTurn\"} "
  Spec.it s "ActedOnThisTurn" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.ActedOnThisTurn (ActedOn.MkActedOn {ActedOn.action = PairedAction.Crew, ActedOn.actor = Actor.Source}))
      " {\"type\":\"ActedOnThisTurn\",\"value\":{\"action\":\"Crew\",\"actor\":{\"type\":\"Source\"}}} "
  Spec.it s "ConvokedSourceThisTurn" $
    CommonSpec.assertCodec
      s
      codec
      Filter.ConvokedSourceThisTurn
      " {\"type\":\"ConvokedSourceThisTurn\"} "
  Spec.it s "TappedToPaySourceThisTurn" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.TappedToPaySourceThisTurn Nothing Nothing)
      " {\"type\":\"TappedToPaySourceThisTurn\"} "
  Spec.it s "TappedToPaySourceThisTurn keyword" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.TappedToPaySourceThisTurn (Just KeywordFamily.Saddle) Nothing)
      " {\"type\":\"TappedToPaySourceThisTurn\",\"value\":\"Saddle\"} "
  Spec.it s "DeclaredAttackerThisCombat" $
    CommonSpec.assertCodec
      s
      codec
      Filter.DeclaredAttackerThisCombat
      " {\"type\":\"DeclaredAttackerThisCombat\"} "
  Spec.it s "HadToAttackThisCombat" $
    CommonSpec.assertCodec
      s
      codec
      Filter.HadToAttackThisCombat
      " {\"type\":\"HadToAttackThisCombat\"} "
  -- CR 701.15b: Kang, Suspicious Captain's "goaded creatures".
  Spec.it s "IsGoaded" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsGoaded
      " {\"type\":\"IsGoaded\"} "
  Spec.it s "DeclaredAttackedThisCombat" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.DeclaredAttackedThisCombat Nothing)
      " {\"type\":\"DeclaredAttackedThisCombat\"} "
  Spec.it s "DeclaredAttackedThisCombat with a slot" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.DeclaredAttackedThisCombat (Just (SlotName.MkSlotName (Text.pack "thatAttackingPlayer"))))
      " {\"type\":\"DeclaredAttackedThisCombat\",\"value\":\"thatAttackingPlayer\"} "
  Spec.it s "DeclaredBlockerThisCombat" $
    CommonSpec.assertCodec
      s
      codec
      Filter.DeclaredBlockerThisCombat
      " {\"type\":\"DeclaredBlockerThisCombat\"} "
  Spec.it s "LeftLibraryThisTurn" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.LeftLibraryThisTurn LibraryDeparture.Milled)
      " {\"type\":\"LeftLibraryThisTurn\",\"value\":\"Milled\"} "
  Spec.it s "CantPayKeywordCost" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.CantPayKeywordCost KeywordCostPart.BeamMeUp)
      " {\"type\":\"CantPayKeywordCost\",\"value\":\"BeamMeUp\"} "
  Spec.it s "DealtDamageThisTurn" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.DealtDamageThisTurn Nothing Nothing False 1 Lookback.ThisTurn)
      " {\"type\":\"DealtDamageThisTurn\"} "
  Spec.it s "DealtDamageThisTurn, by a source" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.DealtDamageThisTurn Nothing (Just (Filter.IsInZone Zone.Stack)) False 1 Lookback.ThisTurn)
      " {\"type\":\"DealtDamageThisTurn\",\"value\":{\"by\":{\"type\":\"IsInZone\",\"value\":\"Stack\"}}} "
  Spec.it s "DealtDamageThisTurn, combat damage by a source" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.DealtDamageThisTurn (Just DamageKind.Combat) (Just (Filter.HasSupertype (Supertype.Listed ListedSupertype.Legendary))) False 1 Lookback.ThisTurn)
      " {\"type\":\"DealtDamageThisTurn\",\"value\":{\"kind\":\"Combat\",\"by\":{\"type\":\"HasSupertype\",\"value\":\"Legendary\"}}} "
  Spec.it s "DealtDamageThisTurn, excess damage" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.DealtDamageThisTurn Nothing Nothing True 1 Lookback.ThisTurn)
      " {\"type\":\"DealtDamageThisTurn\",\"value\":{\"excess\":true}} "
  Spec.it s "DealtDamageThisTurn, by at least three sources" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.DealtDamageThisTurn Nothing Nothing False 3 Lookback.ThisTurn)
      " {\"type\":\"DealtDamageThisTurn\",\"value\":{\"sourcesAtLeast\":3}} "
  Spec.it s "DealtDamageThisTurn, this game" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.DealtDamageThisTurn Nothing Nothing False 1 Lookback.AsThisObject)
      " {\"type\":\"DealtDamageThisTurn\",\"value\":{\"window\":\"AsThisObject\"}} "
  Spec.it s "DealtDamageThisTurn rejects a ThisCombat window" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"type\":\"DealtDamageThisTurn\",\"value\":{\"window\":\"ThisCombat\"}}")))
      "expected a decode failure"
  Spec.it s "LostLifeThisTurn" $
    CommonSpec.assertCodec
      s
      codec
      Filter.LostLifeThisTurn
      " {\"type\":\"LostLifeThisTurn\"} "
  Spec.it s "ActivatedThisTurn" $
    CommonSpec.assertCodec
      s
      codec
      Filter.ActivatedThisTurn
      " {\"type\":\"ActivatedThisTurn\"} "
  Spec.it s "ActedThisTurn" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.ActedThisTurn PermanentAction.Fight)
      " {\"type\":\"ActedThisTurn\",\"value\":\"Fight\"} "
  Spec.it s "CountersMovedThisTurn" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.CountersMovedThisTurn (CounterMotion.Put PlayerRelation.You) (Just CounterKind.PlusOnePlusOne))
      " {\"type\":\"CountersMovedThisTurn\",\"value\":{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"motion\":{\"type\":\"Put\",\"value\":\"You\"}}} "
  Spec.it s "CountersMovedThisTurn of any kind" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.CountersMovedThisTurn (CounterMotion.Removed Nothing) Nothing)
      " {\"type\":\"CountersMovedThisTurn\",\"value\":{\"motion\":{\"type\":\"Removed\"}}} "
  Spec.it s "CountersMovedThisTurn refuses a motion counting damage" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"type\":\"CountersMovedThisTurn\",\"value\":{\"motion\":{\"type\":\"TakenOff\",\"value\":\"You\"}}}")))
      "no tally holds what damage took off"
  Spec.it s "DealtDamageTo" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.DealtDamageTo DealtDamageTo.MkDealtDamageTo {DealtDamageTo.party = DamagedParty.Source, DealtDamageTo.kind = Nothing, DealtDamageTo.window = Lookback.ThisTurn, DealtDamageTo.dealer = Actor.Candidate})
      " {\"type\":\"DealtDamageTo\",\"value\":{\"party\":{\"type\":\"Source\"}}} "
  Spec.it s "EnteredThisTurn" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.EnteredThisTurn EnteredZone.MkEnteredZone {EnteredZone.to = Zone.Graveyard, EnteredZone.from = Set.singleton Zone.Battlefield, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False})
      " {\"type\":\"EnteredThisTurn\",\"value\":{\"from\":[\"Battlefield\"],\"to\":\"Graveyard\"}} "
  Spec.it s "ControlledSinceTurnBegan" $
    CommonSpec.assertCodec
      s
      codec
      Filter.ControlledSinceTurnBegan
      " {\"type\":\"ControlledSinceTurnBegan\"} "
  Spec.it s "AttackedInControllersLastTurn" $
    CommonSpec.assertCodec
      s
      codec
      Filter.AttackedInControllersLastTurn
      " {\"type\":\"AttackedInControllersLastTurn\"} "
  Spec.it s "AttachedTo" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.AttachedTo (Filter.HasCardType CardType.Creature))
      " {\"type\":\"AttachedTo\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- Aura Graft's "attached to a permanent", which the general atom spells as the
  -- trivial nest -- and the shape that would break a codec whose payload were
  -- optional rather than required.
  Spec.it s "AttachedTo with the trivial nest" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.AttachedTo (Filter.And []))
      " {\"type\":\"AttachedTo\",\"value\":{\"type\":\"And\",\"value\":[]}} "
  Spec.it s "HasAttached" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasAttached (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)))
      " {\"type\":\"HasAttached\",\"value\":{\"type\":\"HasSubtype\",\"value\":\"Aura\"}} "
  -- CR 106.12: Desolation's "tapped a land for mana this turn".
  Spec.it s "TappedForManaThisTurn" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.TappedForManaThisTurn (Filter.HasCardType CardType.Land))
      " {\"type\":\"TappedForManaThisTurn\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}} "
  -- CR 508.6: Undercellar Sweep's "a player you're attacking".
  Spec.it s "IsAttackedBy" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsAttackedBy (Filter.HasCardType CardType.Creature))
      " {\"type\":\"IsAttackedBy\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "BeforeMove" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.BeforeMove Filter.IsSource)
      " {\"type\":\"BeforeMove\",\"value\":{\"type\":\"IsSource\"}} "
  -- CR 303.4b's atom is not CR 701.3a's, and the two tags are what says so: a
  -- codec that spelled both "AttachedTo" would read an enchanted creature as an
  -- Aura.
  Spec.it s "HasAttached with the trivial nest" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasAttached (Filter.And []))
      " {\"type\":\"HasAttached\",\"value\":{\"type\":\"And\",\"value\":[]}} "
  Spec.it s "IsAttachedTo Source" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsAttachedTo Anchor.Source)
      " {\"type\":\"IsAttachedTo\",\"value\":{\"type\":\"Source\"}} "
  Spec.it s "IsAttachedTo Evaluated" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsAttachedTo Anchor.Evaluated)
      " {\"type\":\"IsAttachedTo\",\"value\":{\"type\":\"Evaluated\"}} "
  Spec.it s "BecameSource" $
    CommonSpec.assertCodec
      s
      codec
      Filter.BecameSource
      " {\"type\":\"BecameSource\"} "
  Spec.it s "IsEvaluated" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsEvaluated
      " {\"type\":\"IsEvaluated\"} "
  Spec.it s "Shares CreatureType Evaluated" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Shares Trait.CreatureType Anchor.Evaluated)
      " {\"type\":\"Shares\",\"value\":{\"trait\":{\"type\":\"CreatureType\"},\"anchor\":{\"type\":\"Evaluated\"}}} "
  Spec.it s "EnteredWithSource" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.LinkedToSource SourceLink.EnteredWith)
      " {\"type\":\"EnteredWithSource\"} "
  Spec.it s "HostedAtSource" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.LinkedToSource SourceLink.HostedAt)
      " {\"type\":\"HostedAtSource\"} "
  Spec.it s "PhasedOutWithSource" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.LinkedToSource SourceLink.PhasedOutWith)
      " {\"type\":\"PhasedOutWithSource\"} "
  Spec.it s "CounterLinkedToSource" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.CounterLinkedToSource (CounterLinked.RemovedWith CounterKind.PlusOnePlusOne))
      " {\"type\":\"CounterLinkedToSource\",\"value\":{\"type\":\"RemovedWith\",\"value\":{\"type\":\"PlusOnePlusOne\"}}} "
  Spec.it s "AttachedNoLaterThanSource" $
    CommonSpec.assertCodec
      s
      codec
      Filter.AttachedNoLaterThanSource
      " {\"type\":\"AttachedNoLaterThanSource\"} "
  Spec.it s "IsHostOfSource" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsHostOfSource
      " {\"type\":\"IsHostOfSource\"} "
  Spec.it s "CanHostSubject" $
    CommonSpec.assertCodec
      s
      codec
      Filter.CanHostSubject
      " {\"type\":\"CanHostSubject\"} "
  Spec.it s "CanAttachToSubject" $
    CommonSpec.assertCodec
      s
      codec
      Filter.CanAttachToSubject
      " {\"type\":\"CanAttachToSubject\"} "
  Spec.it s "CanEnterBattlefield" $
    CommonSpec.assertCodec
      s
      codec
      Filter.CanEnterBattlefield
      " {\"type\":\"CanEnterBattlefield\"} "
  Spec.it s "HostOfSubjectHasCardType" $ do
    CommonSpec.assertCodec
      s
      codec
      (Filter.HostOfSubjectHasCardType CardType.Creature)
      " {\"type\":\"HostOfSubjectHasCardType\",\"value\":\"Creature\"} "
    Spec.assertNeWith s "CR 205.2a's read is of the host, not of the candidate" (Codec.encode codec (Filter.HostOfSubjectHasCardType CardType.Creature)) (Codec.encode codec (Filter.HasCardType CardType.Creature))
  Spec.it s "IsCommander" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsCommander
      " {\"type\":\"IsCommander\"} "
  Spec.it s "IsUnCard" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsUnCard
      " {\"type\":\"IsUnCard\"} "
  Spec.it s "IsToken" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsToken
      " {\"type\":\"IsToken\"} "
  Spec.it s "IsCard" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsCard
      " {\"type\":\"IsCard\"} "
  Spec.it s "IsActivatedAbility" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsActivatedAbility (ActivationCriteria.MkActivationCriteria Nothing Nothing Nothing Nothing ProhibitedCost.EveryCost False))
      " {\"type\":\"IsActivatedAbility\"} "
  Spec.it s "IsActivatedAbility with a loyalty kind" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsActivatedAbility (ActivationCriteria.MkActivationCriteria Nothing Nothing (Just LoyaltyKind.LoyaltyAbility) Nothing ProhibitedCost.EveryCost False))
      " {\"type\":\"IsActivatedAbility\",\"value\":{\"whichLoyalty\":\"LoyaltyAbility\"}} "
  -- Imprison's shape: CR 605.1a's kind and CR 107.5's tap symbol.
  Spec.it s "IsActivatedAbility with a kind and a cost" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsActivatedAbility (ActivationCriteria.MkActivationCriteria Nothing (Just AbilityKind.NonManaAbility) Nothing Nothing ProhibitedCost.WithTapSymbol False))
      " {\"type\":\"IsActivatedAbility\",\"value\":{\"whichCost\":\"WithTapSymbol\",\"whichKind\":\"NonManaAbility\"}} "
  Spec.it s "IsActivatedAbility with a keyword" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsActivatedAbility (ActivationCriteria.MkActivationCriteria (Just (KeywordDesignator.OfKeyword Keyword.Boast)) Nothing Nothing Nothing ProhibitedCost.EveryCost False))
      " {\"type\":\"IsActivatedAbility\",\"value\":{\"grantedBy\":{\"type\":\"OfKeyword\",\"value\":{\"type\":\"Boast\"}}}} "
  Spec.it s "IsAbility" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsAbility
      " {\"type\":\"IsAbility\"} "
  Spec.it s "IsEmblem" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsEmblem
      " {\"type\":\"IsEmblem\"} "
  Spec.it s "FromSource" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.FromSource (Filter.HasCardType CardType.Artifact))
      " {\"type\":\"FromSource\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}} "
  Spec.it s "IsTapped" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsTapped
      " {\"type\":\"IsTapped\"} "
  Spec.it s "IsFaceDown" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsFaceDown
      " {\"type\":\"IsFaceDown\"} "
  Spec.it s "RepresentedByCard" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.RepresentedByCard CardSide.Shown (Filter.HasCardType CardType.Creature))
      " {\"type\":\"RepresentedByCard\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "RepresentedByCard, by its back face" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.RepresentedByCard CardSide.Back (Filter.HasCardType CardType.Creature))
      " {\"type\":\"HasBackFace\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "RepresentedByCard, as it originally was" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.RepresentedByCard CardSide.Original (Filter.HasCardType CardType.Creature))
      " {\"type\":\"WasOriginally\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "CreatesToken, any at all" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.CreatesToken Nothing)
      " {\"type\":\"CreatesToken\",\"value\":null} "
  Spec.it s "CreatesToken, of a kind" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.CreatesToken (Just (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"CreatesToken\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "Printed, in a set" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Printed (PrintedFact.InSet (Text.pack "MOM")))
      " {\"type\":\"Printed\",\"value\":{\"type\":\"InSet\",\"value\":\"MOM\"}} "
  Spec.it s "Printed, its card originally in a set" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Printed (PrintedFact.OriginallyIn (Text.pack "MRD")))
      " {\"type\":\"Printed\",\"value\":{\"type\":\"OriginallyIn\",\"value\":\"MRD\"}} "
  Spec.it s "Printed, at a rarity" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Printed (PrintedFact.AtRarity Rarity.MkMythic))
      " {\"type\":\"Printed\",\"value\":{\"type\":\"AtRarity\",\"value\":\"mythic\"}} "
  Spec.it s "Printed, with a border" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Printed (PrintedFact.Bordered PrintingBorder.MkSilver))
      " {\"type\":\"Printed\",\"value\":{\"type\":\"Bordered\",\"value\":\"silver\"}} "
  Spec.it s "Printed, bearing a mark" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Printed (PrintedFact.Marked PrintingMark.Playtest))
      " {\"type\":\"Printed\",\"value\":{\"type\":\"Marked\",\"value\":\"Playtest\"}} "
  Spec.it s "Printed, with a watermark" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Printed (PrintedFact.Watermarked (Just (Text.pack "boros"))))
      " {\"type\":\"Printed\",\"value\":{\"type\":\"Watermarked\",\"value\":\"boros\"}} "
  Spec.it s "Printed, with any watermark" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Printed (PrintedFact.Watermarked Nothing))
      " {\"type\":\"Printed\",\"value\":{\"type\":\"Watermarked\"}} "
  Spec.it s "Printed, with an artist" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Printed (PrintedFact.ByArtist (Text.pack "Kev Walker")))
      " {\"type\":\"Printed\",\"value\":{\"type\":\"ByArtist\",\"value\":\"Kev Walker\"}} "
  Spec.it s "Printed Landscape" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Printed PrintedFact.Landscape)
      " {\"type\":\"Printed\",\"value\":{\"type\":\"Landscape\"}} "
  Spec.it s "IsExiledFaceDown" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsExiledFaceDown
      " {\"type\":\"IsExiledFaceDown\"} "
  Spec.it s "HasExileMark" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasExileMark ExileMark.Foretold)
      " {\"type\":\"HasExileMark\",\"value\":\"Foretold\"} "
  Spec.it s "Transformed" $
    CommonSpec.assertCodec
      s
      codec
      Filter.Transformed
      " {\"type\":\"Transformed\"} "
  Spec.it s "IsRingBearer" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsRingBearer
      " {\"type\":\"IsRingBearer\"} "
  Spec.it s "IsPaired" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsPaired
      " {\"type\":\"IsPaired\"} "
  Spec.it s "IsHaunted" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsHaunted
      " {\"type\":\"IsHaunted\"} "
  Spec.it s "IsPairedWith Source" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsPairedWith Anchor.Source)
      " {\"type\":\"IsPairedWith\",\"value\":{\"type\":\"Source\"}} "
  Spec.it s "IsPairedWith Bound" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsPairedWith (Anchor.Bound Nothing (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"IsPairedWith\",\"value\":{\"type\":\"Bound\",\"value\":{\"slot\":\"target\"}}} "
  Spec.it s "IsBlockPartnerOf" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsBlockPartnerOf Anchor.Source BlockRole.Blocker)
      " {\"type\":\"IsBlockPartnerOf\",\"value\":{\"anchor\":{\"type\":\"Source\"},\"role\":\"Blocker\"}} "
  Spec.it s "HasActivatedAbility" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasActivatedAbility Nothing ProhibitedCost.EveryCost)
      " {\"type\":\"HasActivatedAbility\"} "
  Spec.it s "HasActivatedAbility NonManaAbility" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasActivatedAbility (Just AbilityKind.NonManaAbility) ProhibitedCost.EveryCost)
      " {\"type\":\"HasActivatedAbility\",\"value\":{\"kind\":\"NonManaAbility\"}} "
  Spec.it s "HasActivatedAbility WithTapSymbol" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasActivatedAbility Nothing ProhibitedCost.WithTapSymbol)
      " {\"type\":\"HasActivatedAbility\",\"value\":{\"costs\":\"WithTapSymbol\"}} "
  Spec.it s "HasActivatedAbility ManaAbility WithTapSymbol" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasActivatedAbility (Just AbilityKind.ManaAbility) ProhibitedCost.WithTapSymbol)
      " {\"type\":\"HasActivatedAbility\",\"value\":{\"costs\":\"WithTapSymbol\",\"kind\":\"ManaAbility\"}} "
  Spec.it s "HasAbility" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasAbility Nothing)
      " {\"type\":\"HasAbility\"} "
  Spec.it s "HasAbility named" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasAbility (Just (AbilityTrait.IsNamed (AbilityName.MkAbilityName (Text.pack "music")))))
      " {\"type\":\"HasAbility\",\"value\":{\"type\":\"IsNamed\",\"value\":\"music\"}} "
  Spec.it s "IsInZone Graveyard" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.IsInZone Zone.Graveyard)
      " {\"type\":\"IsInZone\",\"value\":\"Graveyard\"} "
  -- The spelling Drannith Magistrate's "from anywhere other than their hands"
  -- takes: nested under Not, where Grafdigger's Cage nests two of them under Or.
  Spec.it s "Not (IsInZone Hand)" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Not (Filter.IsInZone Zone.Hand))
      " {\"type\":\"Not\",\"value\":{\"type\":\"IsInZone\",\"value\":\"Hand\"}} "
  Spec.it s "WasCastFrom Graveyard" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.WasCastFrom (Just Zone.Graveyard))
      " {\"type\":\"WasCastFrom\",\"value\":\"Graveyard\"} "
  -- Nine-Lives Familiar's bare "if you cast it" writes the bare tag.
  Spec.it s "WasCastFrom Nothing" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.WasCastFrom Nothing)
      " {\"type\":\"WasCastFrom\"} "
  -- Aven Interrupter's own spelling: "from graveyards or from exile" is two of
  -- these under an Or, where the atom above stands alone on Patrician Geist.
  Spec.it s "Or [WasCastFrom Graveyard, WasCastFrom Exile]" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Or [Filter.WasCastFrom (Just Zone.Graveyard), Filter.WasCastFrom (Just Zone.Exile)])
      " {\"type\":\"Or\",\"value\":[{\"type\":\"WasCastFrom\",\"value\":\"Graveyard\"},{\"type\":\"WasCastFrom\",\"value\":\"Exile\"}]} "
  -- Shadow the Hedgehog's "if mana from an artifact was spent to cast it". No
  -- Arm.tagged codec forces a constructor's ARM, only its tag, so a constructor
  -- with no arm here round trips nowhere and a card naming it fails to parse.
  Spec.it s "TagWasSpent Artifact" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.TagWasSpent (ProductionTag.CardType CardType.Artifact))
      " {\"type\":\"TagWasSpent\",\"value\":{\"CardType\":\"Artifact\"}} "
  -- Tecutlan, the Searing Rift's "using mana produced by Tecutlan".
  Spec.it s "PaidWithManaFromSource" $
    CommonSpec.assertCodec
      s
      codec
      Filter.PaidWithManaFromSource
      " {\"type\":\"PaidWithManaFromSource\"} "
  -- Hallar, the Firefletcher's "if that spell was kicked".
  Spec.it s "Paid" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Paid (KeywordDesignator.OfFamily KeywordFamily.Kicker))
      " {\"type\":\"Paid\",\"value\":{\"type\":\"OfFamily\",\"value\":\"Kicker\"}} "
  -- Malfegor Avatar's "if it was unearthed".
  Spec.it s "EnteredUsing" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.EnteredUsing (KeywordDesignator.OfFamily KeywordFamily.Unearth))
      " {\"type\":\"EnteredUsing\",\"value\":{\"type\":\"OfFamily\",\"value\":\"Unearth\"}} "
  -- Synthetic Prototype Audit's "target prototyped spell".
  Spec.it s "IsPrototyped" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsPrototyped
      " {\"type\":\"IsPrototyped\"} "
  Spec.it s "IsCombined" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsCombined
      " {\"type\":\"IsCombined\"} "
  -- Codie, Ravenous Codex's "a prepared spell".
  Spec.it s "IsPreparedSpell" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsPreparedSpell
      " {\"type\":\"IsPreparedSpell\"} "
  -- Riku of Many Paths's "a modal spell".
  Spec.it s "IsModal" $
    CommonSpec.assertCodec
      s
      codec
      Filter.IsModal
      " {\"type\":\"IsModal\"} "
  Spec.it s "WouldCounterSpell" $
    CommonSpec.assertCodec
      s
      (Filter.codec Keyword.codec)
      Filter.WouldCounterSpell
      " {\"type\":\"WouldCounterSpell\"} "
  -- Edgewall Innkeeper's "has an Adventure".
  Spec.it s "HasInsetFrame" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasInsetFrame Layout.Adventure)
      " {\"type\":\"HasInsetFrame\",\"value\":{\"type\":\"Adventure\"}} "
  Spec.it s "HasDesignation Renowned" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasDesignation Designation.Renowned)
      " {\"type\":\"HasDesignation\",\"value\":\"Renowned\"} "
  Spec.it s "HasDesignation Monstrous" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasDesignation Designation.Monstrous)
      " {\"type\":\"HasDesignation\",\"value\":\"Monstrous\"} "
  Spec.it s "HasDesignation Suspected" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasDesignation Designation.Suspected)
      " {\"type\":\"HasDesignation\",\"value\":\"Suspected\"} "
  Spec.it s "OnSideOfSource" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.OnSideOfSource SeatSide.Rightward)
      " {\"type\":\"OnSideOfSource\",\"value\":\"Rightward\"} "
  -- CR 122.1's count read, the one Filter atom with a CounterKind payload. At
  -- least one, the presence read most printings ask, is left unsaid.
  Spec.it s "HasCounters" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasCounters Comparison.AtLeast (Operand.Literal 1) CounterKind.PlusOnePlusOne)
      " {\"type\":\"HasCounters\",\"value\":{\"kind\":{\"type\":\"PlusOnePlusOne\"}}} "
  Spec.it s "HasCounters operand" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasCounters Comparison.AtLeast (Operand.Literal 3) CounterKind.PlusOnePlusOne)
      " {\"type\":\"HasCounters\",\"value\":{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"operand\":{\"type\":\"Literal\",\"value\":3}}} "
  Spec.it s "HasCounters comparison" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.HasCounters Comparison.LessThan Operand.EnclosingAmount CounterKind.PlusOnePlusOne)
      " {\"type\":\"HasCounters\",\"value\":{\"comparison\":\"LessThan\",\"kind\":{\"type\":\"PlusOnePlusOne\"},\"operand\":{\"type\":\"EnclosingAmount\"}}} "
  -- CR 122.1's kind-agnostic presence read. Razorfin Abolisher's whole target
  -- filter is this atom BARE, so this case is also the card's own round trip and
  -- there is nothing for it to add to the nested-composite list below.
  Spec.it s "HasCountersOfAnyKind" $
    CommonSpec.assertCodec
      s
      codec
      Filter.HasCountersOfAnyKind
      " {\"type\":\"HasCountersOfAnyKind\"} "
  Spec.it s "HasSticker" $ CommonSpec.assertCodec s codec (Filter.HasSticker StickerKind.Art) " {\"type\":\"HasSticker\",\"value\":\"Art\"} "
  Spec.it s "Stickered" $ CommonSpec.assertCodec s codec Filter.Stickered " {\"type\":\"Stickered\"} "
  Spec.it s "And" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.And [Filter.HasCardType CardType.Land, Filter.HasSupertype (Supertype.Listed ListedSupertype.Basic)])
      " {\"type\":\"And\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Land\"},{\"type\":\"HasSupertype\",\"value\":\"Basic\"}]} "
  Spec.it s "Or" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Or [Filter.HasCardType CardType.Creature, Filter.HasCardType CardType.Enchantment])
      " {\"type\":\"Or\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Creature\"},{\"type\":\"HasCardType\",\"value\":\"Enchantment\"}]} "
  Spec.it s "Not" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Not (Filter.HasColor Color.Black))
      " {\"type\":\"Not\",\"value\":{\"type\":\"HasColor\",\"value\":\"Black\"}} "
  Spec.it s "Unwritten" $
    CommonSpec.assertCodec
      s
      codec
      (Filter.Unwritten (Filter.HasColor Color.White))
      " {\"type\":\"Unwritten\",\"value\":{\"type\":\"HasColor\",\"value\":\"White\"}} "
  -- Nested And/Or/Not, exercising the recursion the per-constructor cases above
  -- do not.
  Spec.it s "nested And/Or/Not round-trips" $
    let doomBlade = Filter.Not (Filter.HasColor Color.Black)
        terror = Filter.And [Filter.Not (Filter.HasColor Color.Black), Filter.Not (Filter.HasCardType CardType.Artifact)]
        reprisal = Filter.Measures (Measures.MkMeasures Measure.Power Comparison.AtLeast (Operand.Literal 4))
        basicLand = Filter.And [Filter.HasCardType CardType.Land, Filter.HasSupertype (Supertype.Listed ListedSupertype.Basic)]
        angelicEdict = Filter.Or [Filter.HasCardType CardType.Creature, Filter.HasCardType CardType.Enchantment]
        controlled = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)
        bySubtype = Filter.HasSubtype (Subtype.Listed ListedSubtype.Wall)
        isSource = Filter.IsSource
        ravenousRats = Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent)
        killShot = Filter.IsAttacking Nothing
        flashFoliage = Filter.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.You)
        -- Soul Snare's whole target filter, the composite the new atom ships in.
        soulSnare = Filter.Or [Filter.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.You), Filter.IsAttackingPlaneswalker PlayerRelation.You]
        -- Synthetic Bulwark Snare's whole target filter, the composite this atom
        -- ships in.
        bulwarkSnare = Filter.Or [Filter.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.You), Filter.IsAttackingBattle Holder.Protector PlayerRelation.You]
        relentlessAssault = Filter.DeclaredThisTurn AttackWindow.ThisTurn (DeclaredRole.Attacked Nothing Nothing Nothing)
        -- Break Open's whole target filter, the composite the new atom actually
        -- ships in.
        breakOpen = Filter.And [Filter.IsFaceDown, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)]
        crownOfTheAges = Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura), Filter.AttachedTo (Filter.HasCardType CardType.Creature)]
        labyrinthOfSkophos = Filter.Or [Filter.IsAttacking Nothing, Filter.IsBlocking Nothing]
        -- Hollow Warrior's toll criterion, the deepest nest of the two new
        -- combat-phase atoms a card actually writes.
        hollowWarrior =
          Filter.And
            [ Filter.HasCardType CardType.Creature,
              Filter.Not Filter.IsTapped,
              Filter.Not Filter.DeclaredAttackerThisCombat,
              Filter.Not Filter.DeclaredBlockerThisCombat
            ]
        auraGraftTarget = Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura), Filter.AttachedTo (Filter.And [])]
        -- Miracle Worker: two levels of nesting under the attachment, which no
        -- other entry here reaches.
        miracleWorker =
          Filter.And
            [ Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura),
              Filter.AttachedTo (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])
            ]
        auraGraftDestination = Filter.CanHostSubject
        oreskosExplorer = Filter.Controls (ControlMargin.MoreThanYou 1) (Filter.HasCardType CardType.Land)
        roundTrip :: (Stack.HasCallStack) => Filter.Filter Keyword.Keyword -> Filter.Filter Keyword.Keyword -> m ()
        roundTrip f v = Spec.assertEqWith s "preserved" (Codec.decode codec (Codec.encode codec f)) (Right v)
     in Foldable.traverse_
          (\f -> roundTrip f f)
          [ doomBlade,
            terror,
            reprisal,
            basicLand,
            angelicEdict,
            controlled,
            bySubtype,
            isSource,
            ravenousRats,
            killShot,
            flashFoliage,
            soulSnare,
            bulwarkSnare,
            relentlessAssault,
            breakOpen,
            crownOfTheAges,
            labyrinthOfSkophos,
            hollowWarrior,
            auraGraftTarget,
            miracleWorker,
            auraGraftDestination,
            oreskosExplorer
          ]
  Spec.describe s "Common.maybe codec" $ do
    Spec.it s "CR 702.29e's typecycling filter, present" $
      CommonSpec.assertFromJson s (Codec.decode (Common.maybe codec)) "{\"type\":\"HasCardType\",\"value\":\"Creature\"}" (Just (Filter.HasCardType CardType.Creature))
    Spec.it s "absent (JSON null)" $
      CommonSpec.assertFromJson s (Codec.decode (Common.maybe codec)) "null" Nothing
