{-# LANGUAGE Safe #-}

module Parun.Codec.CostComponent where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Behold as Behold
import qualified Parun.Codec.BlightCost as BlightCost
import qualified Parun.Codec.CardsFromHand as CardsFromHand
import qualified Parun.Codec.ChosenQuality as ChosenQuality
import qualified Parun.Codec.ComputedLife as ComputedLife
import qualified Parun.Codec.CostAmount as CostAmount
import qualified Parun.Codec.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Codec.CountersOnPayer as CountersOnPayer
import qualified Parun.Codec.CountersOnThis as CountersOnThis
import qualified Parun.Codec.DiscardCards as DiscardCards
import qualified Parun.Codec.ExileCardsTotalling as ExileCardsTotalling
import qualified Parun.Codec.ExileMaterials as ExileMaterials
import qualified Parun.Codec.ExilePermanents as ExilePermanents
import qualified Parun.Codec.ExileTopFromGraveyard as ExileTopFromGraveyard
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Codec.Gift as Gift
import qualified Parun.Codec.ManaCostSource as ManaCostSource
import qualified Parun.Codec.ManaSubstitute as ManaSubstitute
import qualified Parun.Codec.ManaType as ManaType
import qualified Parun.Codec.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.Codec.MoveCardsFromHand as MoveCardsFromHand
import qualified Parun.Codec.MoveThisFrom as MoveThisFrom
import qualified Parun.Codec.MoveTopOfLibrary as MoveTopOfLibrary
import qualified Parun.Codec.PlayerCounterKind as Codec.PlayerCounterKind
import qualified Parun.Codec.PlayersActCost as PlayersActCost
import qualified Parun.Codec.ReturnPermanents as ReturnPermanents
import qualified Parun.Codec.Sacrifice as Sacrifice
import qualified Parun.Codec.TapForTotalPower as TapForTotalPower
import qualified Parun.Codec.TapPermanents as TapPermanents
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardSelection as CardSelection.Type
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChosenQuality as ChosenQuality.Type
import qualified Parun.Types.CostAmount as CostAmount.Type
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostRole as CostRole
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.SubtypeChoice as SubtypeChoice

-- | 'tagOf' below names every constructor, so a new one is a
-- @-Wincomplete-patterns@ error here; what it does not force is the matching
-- ARM, and a constructor whose tag has none encodes as @{}@.
--
-- The keyword codec is a PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (CostComponent.CostComponent keyword)
codec keywordCodec =
  Arm.tagged
    tagOf
    [ Arm.nullary "TapThis" CostComponent.TapThis,
      Arm.nullary "UntapThis" CostComponent.UntapThis,
      Arm.nullary "ExertThis" CostComponent.ExertThis,
      Arm.nullary "SacrificeThis" CostComponent.SacrificeThis,
      Arm.nullary "ReturnThis" CostComponent.ReturnThis,
      Arm.payload "PayLife" CostAmount.codec CostComponent.PayLife (\x -> case x of CostComponent.PayLife y -> Just y; _ -> Nothing),
      Arm.payload "PayComputedLife" (ComputedLife.codec keywordCodec) CostComponent.PayComputedLife (\x -> case x of CostComponent.PayComputedLife y -> Just y; _ -> Nothing),
      Arm.payload "Sacrifice" (Sacrifice.codec keywordCodec) CostComponent.Sacrifice (\x -> case x of CostComponent.Sacrifice y -> Just y; _ -> Nothing),
      Arm.payload "TapForTotalPower" (TapForTotalPower.codec keywordCodec) CostComponent.TapForTotalPower (\x -> case x of CostComponent.TapForTotalPower y -> Just y; _ -> Nothing),
      Arm.payload "TapPermanents" (TapPermanents.codec keywordCodec) CostComponent.TapPermanents (\x -> case x of CostComponent.TapPermanents y -> Just y; _ -> Nothing),
      Arm.payload "ReturnPermanents" (ReturnPermanents.codec keywordCodec) CostComponent.ReturnPermanents (\x -> case x of CostComponent.ReturnPermanents y -> Just y; _ -> Nothing),
      Arm.payload "ExilePermanents" (ExilePermanents.codec keywordCodec) CostComponent.ExilePermanents (\x -> case x of CostComponent.ExilePermanents y -> Just y; _ -> Nothing),
      Arm.payload "Unattach" (Filter.codec keywordCodec) CostComponent.Unattach (\x -> case x of CostComponent.Unattach y -> Just y; _ -> Nothing),
      Arm.payload "DiscardCards" (DiscardCards.codec keywordCodec) CostComponent.DiscardCards (\x -> case x of CostComponent.DiscardCards y -> Just y; _ -> Nothing),
      -- The component carries a DiscardCause, but the WIRE does not: only a
      -- cycling ability's cost is a cycle (CR 702.29c), and that is minted from
      -- the keyword by Parun.Engine.Keyword. So this stays nullary over the
      -- Ordinary cause, which leaves ToPayCyclingCost unspellable by card data.
      -- data/scenarios/activate's "CR 702.29c an authored discard-this cost is
      -- not a cycle" proves the cause it decodes to; a round trip cannot.
      Arm.nullary "DiscardThis" (CostComponent.DiscardThis DiscardCause.Ordinary),
      Arm.nullary "RevealThis" CostComponent.RevealThis,
      Arm.payload "PutCardFromHandOntoBattlefield" (Filter.codec keywordCodec) CostComponent.PutCardFromHandOntoBattlefield (\x -> case x of CostComponent.PutCardFromHandOntoBattlefield y -> Just y; _ -> Nothing),
      -- Energy's own tag, for the many cards that pay it.
      Arm.payload "PayEnergy" CostAmount.codec (CostComponent.PayPlayerCounters PlayerCounterKind.Energy) (\x -> case x of CostComponent.PayPlayerCounters PlayerCounterKind.Energy y -> Just y; _ -> Nothing),
      Arm.payload "PayPlayerCounters" playerCountersCodec (uncurry CostComponent.PayPlayerCounters) (\x -> case x of CostComponent.PayPlayerCounters kind y | kind /= PlayerCounterKind.Energy -> Just (kind, y); _ -> Nothing),
      Arm.payload "AddLoyaltyToThis" Common.natural CostComponent.AddLoyaltyToThis (\x -> case x of CostComponent.AddLoyaltyToThis y -> Just y; _ -> Nothing),
      Arm.payload "RemoveLoyaltyFromThis" CostAmount.codec CostComponent.RemoveLoyaltyFromThis (\x -> case x of CostComponent.RemoveLoyaltyFromThis y -> Just y; _ -> Nothing),
      Arm.payload "RemoveCountersFromThis" (CountersOnThis.codec keywordCodec) CostComponent.RemoveCountersFromThis (\x -> case x of CostComponent.RemoveCountersFromThis y -> Just y; _ -> Nothing),
      Arm.payload "RemoveCounters" (CountersFromPermanents.codec keywordCodec) CostComponent.RemoveCounters (\x -> case x of CostComponent.RemoveCounters y -> Just y; _ -> Nothing),
      Arm.payload "PutCountersOnThis" (CountersOnThis.codec keywordCodec) CostComponent.PutCountersOnThis (\x -> case x of CostComponent.PutCountersOnThis y -> Just y; _ -> Nothing),
      Arm.payload "PutCountersOnPayer" CountersOnPayer.codec CostComponent.PutCountersOnPayer (\x -> case x of CostComponent.PutCountersOnPayer y -> Just y; _ -> Nothing),
      Arm.payload "Blight" (BlightCost.codec keywordCodec) CostComponent.Blight (\x -> case x of CostComponent.Blight y -> Just y; _ -> Nothing),
      -- Nullary on the wire, DiscardThis's posture: the Foods' Filter is the
      -- engine's narrowing, which no card prints, so every Filter encodes as the
      -- bare tag and the wire decodes to the unnarrowed one.
      (Arm.nullary "Forage" (CostComponent.Forage (Filter.Type.And [])))
        { Arm.projectValue = \x -> case x of CostComponent.Forage _ -> Just Nothing; _ -> Nothing
        },
      Arm.nullary "FlipCoin" CostComponent.FlipCoin,
      Arm.payload "RollDie" Common.natural CostComponent.RollDie (\x -> case x of CostComponent.RollDie y -> Just y; _ -> Nothing),
      Arm.payload "PlayersAct" PlayersActCost.codec CostComponent.PlayersAct (\x -> case x of CostComponent.PlayersAct y -> Just y; _ -> Nothing),
      Arm.payload "AddMana" ManaType.codec CostComponent.AddMana (\x -> case x of CostComponent.AddMana y -> Just y; _ -> Nothing),
      Arm.payload "GainControl" (Filter.codec keywordCodec) CostComponent.GainControl (\x -> case x of CostComponent.GainControl y -> Just y; _ -> Nothing),
      Arm.payload "MoveThisFrom" MoveThisFrom.codec CostComponent.MoveThisFrom (\x -> case x of CostComponent.MoveThisFrom y -> Just y; _ -> Nothing),
      Arm.payload "MoveCardsFromGraveyard" (MoveCardsFromGraveyard.codec keywordCodec) CostComponent.MoveCardsFromGraveyard (\x -> case x of CostComponent.MoveCardsFromGraveyard y -> Just y; _ -> Nothing),
      Arm.payload "ExileMaterials" (ExileMaterials.codec keywordCodec) CostComponent.ExileMaterials (\x -> case x of CostComponent.ExileMaterials y -> Just y; _ -> Nothing),
      Arm.payload "CollectEvidence" CostAmount.codec (CostComponent.CollectEvidence CostRole.Additional) (\x -> case x of CostComponent.CollectEvidence CostRole.Additional y -> Just y; _ -> Nothing),
      Arm.payload "CollectEvidenceInstead" CostAmount.codec (CostComponent.CollectEvidence CostRole.Alternative) (\x -> case x of CostComponent.CollectEvidence CostRole.Alternative y -> Just y; _ -> Nothing),
      Arm.nullary "CollectEvidenceOfTargets" CostComponent.CollectEvidenceOfTargets,
      Arm.payload "ExileCardsTotalling" (ExileCardsTotalling.codec keywordCodec) CostComponent.ExileCardsTotalling (\x -> case x of CostComponent.ExileCardsTotalling y -> Just y; _ -> Nothing),
      Arm.payload "ExileTopFromGraveyard" (ExileTopFromGraveyard.codec keywordCodec) CostComponent.ExileTopFromGraveyard (\x -> case x of CostComponent.ExileTopFromGraveyard y -> Just y; _ -> Nothing),
      Arm.payload "PutExiledIntoGraveyard" (Filter.codec keywordCodec) CostComponent.PutExiledIntoGraveyard (\x -> case x of CostComponent.PutExiledIntoGraveyard y -> Just y; _ -> Nothing),
      Arm.payload "MoveCardsFromHand" (MoveCardsFromHand.codec keywordCodec) CostComponent.MoveCardsFromHand (\x -> case x of CostComponent.MoveCardsFromHand y -> Just y; _ -> Nothing),
      Arm.payload "RevealCardsFromHand" (CardsFromHand.codec keywordCodec) CostComponent.RevealCardsFromHand (\x -> case x of CostComponent.RevealCardsFromHand y -> Just y; _ -> Nothing),
      Arm.payload "Behold" (Behold.codec keywordCodec) CostComponent.Behold (\x -> case x of CostComponent.Behold y -> Just y; _ -> Nothing),
      Arm.payload "BeholdAndExile" (Filter.codec keywordCodec) CostComponent.BeholdAndExile (\x -> case x of CostComponent.BeholdAndExile y -> Just y; _ -> Nothing),
      Arm.payload "MoveTopOfLibrary" MoveTopOfLibrary.codec CostComponent.MoveTopOfLibrary (\x -> case x of CostComponent.MoveTopOfLibrary y -> Just y; _ -> Nothing),
      Arm.payload "RevealTopOfLibrary" Common.natural CostComponent.RevealTopOfLibrary (\x -> case x of CostComponent.RevealTopOfLibrary y -> Just y; _ -> Nothing),
      Arm.nullary "DrawCard" CostComponent.DrawCard,
      Arm.nullary "RevealSecretChoice" CostComponent.RevealSecretChoice,
      Arm.payload "UnstoreResult" Common.natural CostComponent.UnstoreResult (\x -> case x of CostComponent.UnstoreResult y -> Just y; _ -> Nothing),
      Arm.payload "GiveFromOutsideTheGame" (Filter.codec keywordCodec) CostComponent.GiveFromOutsideTheGame (\x -> case x of CostComponent.GiveFromOutsideTheGame y -> Just y; _ -> Nothing),
      Arm.payload "FromOutsideTheGame" (FromOutsideTheGame.slotless keywordCodec) CostComponent.FromOutsideTheGame (\x -> case x of CostComponent.FromOutsideTheGame y -> Just y; _ -> Nothing),
      Arm.nullary "GiveUpLandPlay" CostComponent.GiveUpLandPlay,
      Arm.payload "ChooseOpponent" Gift.codec CostComponent.ChooseOpponent (\x -> case x of CostComponent.ChooseOpponent y -> Just y; _ -> Nothing),
      Arm.payload "ChooseQuality" (chosenQuality keywordCodec) CostComponent.ChooseQuality (\x -> case x of CostComponent.ChooseQuality y -> Just y; _ -> Nothing),
      Arm.payload "Waterbend" CostAmount.codec CostComponent.Waterbend (\x -> case x of CostComponent.Waterbend y -> Just y; _ -> Nothing),
      Arm.payload "WaterbendInstead" (Common.list CostAmount.codec) CostComponent.WaterbendInstead (\x -> case x of CostComponent.WaterbendInstead y -> Just y; _ -> Nothing),
      Arm.payload "InsteadOfMana" (ManaSubstitute.codec keywordCodec) CostComponent.InsteadOfMana (\x -> case x of CostComponent.InsteadOfMana y -> Just y; _ -> Nothing),
      Arm.payload "VariableAtLeast" Common.natural CostComponent.VariableAtLeast (\x -> case x of CostComponent.VariableAtLeast y -> Just y; _ -> Nothing),
      Arm.payload "VariableIs" Common.natural CostComponent.VariableIs (\x -> case x of CostComponent.VariableIs y -> Just y; _ -> Nothing),
      Arm.payload "OneInstruction" Common.natural CostComponent.OneInstruction (\x -> case x of CostComponent.OneInstruction y -> Just y; _ -> Nothing),
      Arm.payload "PayManaCostOf" (ManaCostSource.codec keywordCodec) CostComponent.PayManaCostOf (\x -> case x of CostComponent.PayManaCostOf y -> Just y; _ -> Nothing)
    ]

tagOf :: CostComponent.CostComponent keyword -> String
tagOf x = case x of
  CostComponent.TapThis {} -> "TapThis"
  CostComponent.UntapThis {} -> "UntapThis"
  CostComponent.ExertThis {} -> "ExertThis"
  CostComponent.SacrificeThis {} -> "SacrificeThis"
  CostComponent.ReturnThis {} -> "ReturnThis"
  CostComponent.PayLife {} -> "PayLife"
  CostComponent.PayComputedLife {} -> "PayComputedLife"
  CostComponent.Sacrifice {} -> "Sacrifice"
  CostComponent.TapForTotalPower {} -> "TapForTotalPower"
  CostComponent.TapPermanents {} -> "TapPermanents"
  CostComponent.ReturnPermanents {} -> "ReturnPermanents"
  CostComponent.ExilePermanents {} -> "ExilePermanents"
  CostComponent.Unattach {} -> "Unattach"
  CostComponent.DiscardCards {} -> "DiscardCards"
  CostComponent.DiscardThis {} -> "DiscardThis"
  CostComponent.RevealThis {} -> "RevealThis"
  CostComponent.PutCardFromHandOntoBattlefield {} -> "PutCardFromHandOntoBattlefield"
  CostComponent.PayPlayerCounters PlayerCounterKind.Energy _ -> "PayEnergy"
  CostComponent.PayPlayerCounters {} -> "PayPlayerCounters"
  CostComponent.AddLoyaltyToThis {} -> "AddLoyaltyToThis"
  CostComponent.RemoveLoyaltyFromThis {} -> "RemoveLoyaltyFromThis"
  CostComponent.RemoveCountersFromThis {} -> "RemoveCountersFromThis"
  CostComponent.RemoveCounters {} -> "RemoveCounters"
  CostComponent.PutCountersOnThis {} -> "PutCountersOnThis"
  CostComponent.PutCountersOnPayer {} -> "PutCountersOnPayer"
  CostComponent.Blight {} -> "Blight"
  CostComponent.Forage {} -> "Forage"
  CostComponent.RollDie {} -> "RollDie"
  CostComponent.FlipCoin {} -> "FlipCoin"
  CostComponent.PlayersAct {} -> "PlayersAct"
  CostComponent.AddMana {} -> "AddMana"
  CostComponent.GainControl {} -> "GainControl"
  CostComponent.MoveThisFrom {} -> "MoveThisFrom"
  CostComponent.MoveCardsFromGraveyard {} -> "MoveCardsFromGraveyard"
  CostComponent.ExileMaterials {} -> "ExileMaterials"
  CostComponent.CollectEvidence CostRole.Additional _ -> "CollectEvidence"
  CostComponent.CollectEvidence CostRole.Alternative _ -> "CollectEvidenceInstead"
  CostComponent.CollectEvidenceOfTargets {} -> "CollectEvidenceOfTargets"
  CostComponent.ExileCardsTotalling {} -> "ExileCardsTotalling"
  CostComponent.ExileTopFromGraveyard {} -> "ExileTopFromGraveyard"
  CostComponent.PutExiledIntoGraveyard {} -> "PutExiledIntoGraveyard"
  CostComponent.MoveCardsFromHand {} -> "MoveCardsFromHand"
  CostComponent.RevealCardsFromHand {} -> "RevealCardsFromHand"
  CostComponent.Behold {} -> "Behold"
  CostComponent.BeholdAndExile {} -> "BeholdAndExile"
  CostComponent.MoveTopOfLibrary {} -> "MoveTopOfLibrary"
  CostComponent.RevealTopOfLibrary {} -> "RevealTopOfLibrary"
  CostComponent.DrawCard {} -> "DrawCard"
  CostComponent.RevealSecretChoice {} -> "RevealSecretChoice"
  CostComponent.UnstoreResult {} -> "UnstoreResult"
  CostComponent.GiveUpLandPlay {} -> "GiveUpLandPlay"
  CostComponent.GiveFromOutsideTheGame {} -> "GiveFromOutsideTheGame"
  CostComponent.FromOutsideTheGame {} -> "FromOutsideTheGame"
  CostComponent.ChooseOpponent {} -> "ChooseOpponent"
  CostComponent.ChooseQuality {} -> "ChooseQuality"
  CostComponent.Waterbend {} -> "Waterbend"
  CostComponent.WaterbendInstead {} -> "WaterbendInstead"
  CostComponent.InsteadOfMana {} -> "InsteadOfMana"
  CostComponent.VariableAtLeast {} -> "VariableAtLeast"
  CostComponent.VariableIs {} -> "VariableIs"
  CostComponent.OneInstruction {} -> "OneInstruction"
  CostComponent.PayManaCostOf {} -> "PayManaCostOf"

-- | CostComponent.ChooseQuality's payload: a ChosenQuality, refusing
-- `unprintedAsCost`.
chosenQuality :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (ChosenQuality.Type.ChosenQuality keyword)
chosenQuality keywordCodec =
  (ChosenQuality.codec keywordCodec)
    { Codec.decode = Codec.decode (ChosenQuality.codec keywordCodec) Monad.>=> unprintedAsCost
    }

-- | Unprinted: a cost choosing anything but a subtype of a family (Caller of
-- the Hunt), a number by choice up to a most (Liquid Fire) or a word (Main
-- Event Horizon). A colour or card type would need
-- Parun.Engine.Resolve.Common.acquireChoices to carry it onto a spell that
-- becomes a copy (CR 707.2), a random number Parun.Engine.Cost.paidInSecondPass
-- to pay it last (CR 601.2h), a subtype from a list
-- Parun.Engine.Children.costComponentChildren to pass it costSubtype, and an
-- exiled card a pile for Parun.Engine.Cost to read.
unprintedAsCost :: ChosenQuality.Type.ChosenQuality keyword -> Either Text.Text (ChosenQuality.Type.ChosenQuality keyword)
unprintedAsCost quality = case quality of
  ChosenQuality.Type.Subtype subtype | Foldable.null (SubtypeChoice.except subtype), Maybe.isNothing (SubtypeChoice.among subtype), SubtypeChoice.selection subtype == CardSelection.Type.ByChoice -> Right quality
  ChosenQuality.Type.Number ChoiceOrdinal.First _ (Just _) CardSelection.Type.ByChoice ChoiceDistinct.MayRepeat -> Right quality
  ChosenQuality.Type.Word _ -> Right quality
  _ -> Left (Text.pack "ChooseQuality: as a cost, only a subtype of a family, a number by choice up to a most, or a word is printed and supported")

-- | CR 122.1: a payment of player counters other than energy.
playerCountersCodec :: Codec.Codec (PlayerCounterKind.PlayerCounterKind, CostAmount.Type.CostAmount)
playerCountersCodec =
  Fields.object $
    (,)
      <$> Fields.required "kind" Codec.PlayerCounterKind.codec fst
      <*> Fields.required "amount" CostAmount.codec snd
