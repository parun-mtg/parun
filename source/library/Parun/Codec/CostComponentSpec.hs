{-# LANGUAGE Safe #-}

module Parun.Codec.CostComponentSpec where

import qualified Data.Either as Either
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChosenQuality as ChosenQuality.Codec
import qualified Parun.Codec.CostComponent as CostComponent
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Behold as Behold
import qualified Parun.Types.BlightCost as BlightCost
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardTally as CardTally
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CardsFromHand as CardsFromHand
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChosenCounters as ChosenCounters
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ComputedLife as ComputedLife
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.CostRole as CostRole
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.CounterSpread as CounterSpread
import qualified Parun.Types.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Types.CountersOnPayer as CountersOnPayer
import qualified Parun.Types.CountersOnThis as CountersOnThis
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.ExileCardsTotalling as ExileCardsTotalling
import qualified Parun.Types.ExileMaterials as ExileMaterials
import qualified Parun.Types.ExilePermanents as ExilePermanents
import qualified Parun.Types.ExileTopFromGraveyard as ExileTopFromGraveyard
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.Gift as Gift
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaCostSource as ManaCostSource
import qualified Parun.Types.ManaSubstitute as ManaSubstitute
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.Types.MoveCardsFromHand as MoveCardsFromHand
import qualified Parun.Types.MoveThisFrom as MoveThisFrom
import qualified Parun.Types.MoveTopOfLibrary as MoveTopOfLibrary
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.OutsideDestination as OutsideDestination
import qualified Parun.Types.PlayerCostAction as PlayerCostAction
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayersActCost as PlayersActCost
import qualified Parun.Types.ReturnPermanents as ReturnPermanents
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeChoice as SubtypeChoice
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.TapForTotalPower as TapForTotalPower
import qualified Parun.Types.TapPermanents as TapPermanents
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TotalPowerAct as TotalPowerAct
import qualified Parun.Types.VanillaCreatureToken as VanillaCreatureToken
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.Zone as Zone

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation
-- anywhere in the pool.
codec :: Codec.Codec (CostComponent.CostComponent Keyword.Keyword)
codec = CostComponent.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CostComponent" $ do
  Spec.it s "PayPlayerCounters names a kind other than energy" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.PayPlayerCounters PlayerCounterKind.Merch (CostAmount.Fixed 2))
      " {\"type\":\"PayPlayerCounters\",\"value\":{\"amount\":{\"type\":\"Fixed\",\"value\":2},\"kind\":\"Merch\"}} "
  Spec.it s "TapThis" $
    CommonSpec.assertCodec
      s
      codec
      CostComponent.TapThis
      " {\"type\":\"TapThis\"} "
  Spec.it s "UntapThis" $
    CommonSpec.assertCodec
      s
      codec
      CostComponent.UntapThis
      " {\"type\":\"UntapThis\"} "
  Spec.it s "ExertThis" $
    CommonSpec.assertCodec
      s
      codec
      CostComponent.ExertThis
      " {\"type\":\"ExertThis\"} "
  Spec.it s "SacrificeThis" $
    CommonSpec.assertCodec
      s
      codec
      CostComponent.SacrificeThis
      " {\"type\":\"SacrificeThis\"} "
  Spec.it s "ReturnThis" $
    CommonSpec.assertCodec
      s
      codec
      CostComponent.ReturnThis
      " {\"type\":\"ReturnThis\"} "
  Spec.it s "PayLife" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.PayLife (CostAmount.Fixed 2))
      " {\"type\":\"PayLife\",\"value\":{\"type\":\"Fixed\",\"value\":2}} "
  -- CR 601.2b's announced X, which carries no number until it is announced.
  Spec.it s "PayLife of an announced X" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.PayLife (CostAmount.Announced (SlotName.MkSlotName (Text.pack "X"))))
      " {\"type\":\"PayLife\",\"value\":{\"type\":\"Announced\",\"value\":\"X\"}} "
  Spec.it s "PayComputedLife" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.PayComputedLife (ComputedLife.HalfLife Rounding.Up))
      " {\"type\":\"PayComputedLife\",\"value\":{\"type\":\"HalfLife\",\"value\":\"Up\"}} "
  -- The count and the Filter both ride the payload, positionally.
  Spec.it s "Sacrifice" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed 2)) (Filter.HasSubtype (Subtype.Listed ListedSubtype.Mountain)) Set.empty))
      " {\"type\":\"Sacrifice\",\"value\":{\"count\":{\"type\":\"Fixed\",\"value\":2},\"whichPermanents\":{\"type\":\"HasSubtype\",\"value\":\"Mountain\"}}} "
  -- The THRESHOLD and the Filter ride the payload positionally, Sacrifice's
  -- shape -- but the Natural means something else here (CR 702.122a's total
  -- power, not a count of objects), which is why the two are separate arms.
  Spec.it s "TapForTotalPower" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.TapForTotalPower (TapForTotalPower.MkTapForTotalPower 6 (Filter.HasCardType CardType.Creature) Nothing TotalPowerAct.Tap))
      " {\"type\":\"TapForTotalPower\",\"value\":{\"totalPower\":6,\"whichPermanents\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- A COUNT and a Filter, Sacrifice's payload shape spelled over tapping --
  -- Springleaf Drum's one untapped creature.
  Spec.it s "TapPermanents" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.TapPermanents (TapPermanents.MkTapPermanents (CostAmount.Fixed 1) (Filter.HasCardType CardType.Creature) Nothing TapState.Tapped))
      " {\"type\":\"TapPermanents\",\"value\":{\"count\":{\"type\":\"Fixed\",\"value\":1},\"whichPermanents\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- TapPermanents' payload shape spelled over a return to hand -- Meloku the
  -- Clouded Mirror's one land.
  Spec.it s "ReturnPermanents" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.ReturnPermanents (ReturnPermanents.MkReturnPermanents (CostAmount.Fixed 1) (Filter.HasCardType CardType.Land) Zone.Hand))
      " {\"type\":\"ReturnPermanents\",\"value\":{\"count\":{\"type\":\"Fixed\",\"value\":1},\"whichPermanents\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}} "
  -- The same shape spelled over an exile -- Food Chain's one creature.
  Spec.it s "ExilePermanents" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.ExilePermanents (ExilePermanents.MkExilePermanents 1 (Filter.HasCardType CardType.Creature) Zone.Battlefield))
      " {\"type\":\"ExilePermanents\",\"value\":{\"count\":1,\"whichPermanents\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  Spec.it s "Unattach" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.Unattach (Filter.HasSubtype (Subtype.Listed ListedSubtype.Equipment)))
      " {\"type\":\"Unattach\",\"value\":{\"type\":\"HasSubtype\",\"value\":\"Equipment\"}} "
  Spec.it s "DiscardCards" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly (CostAmount.Fixed 2)) (Filter.And []) CardSelection.ByChoice Nothing Set.empty))
      " {\"type\":\"DiscardCards\",\"value\":{\"count\":{\"type\":\"Fixed\",\"value\":2},\"whichCards\":{\"type\":\"And\",\"value\":[]}}} "
  Spec.it s "DiscardThis" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.DiscardThis DiscardCause.Ordinary)
      " {\"type\":\"DiscardThis\"} "
  Spec.it s "RevealThis" $
    CommonSpec.assertCodec
      s
      codec
      CostComponent.RevealThis
      " {\"type\":\"RevealThis\"} "
  Spec.it s "PayEnergy" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.PayPlayerCounters PlayerCounterKind.Energy (CostAmount.Fixed 2))
      " {\"type\":\"PayEnergy\",\"value\":{\"type\":\"Fixed\",\"value\":2}} "
  -- CR 107.3a's X in the arm above: the announcement supplies the number.
  Spec.it s "PayEnergy of an announced X" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.PayPlayerCounters PlayerCounterKind.Energy (CostAmount.Announced (SlotName.MkSlotName (Text.pack "X"))))
      " {\"type\":\"PayEnergy\",\"value\":{\"type\":\"Announced\",\"value\":\"X\"}} "
  -- CR 606.4's two halves.
  Spec.it s "AddLoyaltyToThis" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.AddLoyaltyToThis 2)
      " {\"type\":\"AddLoyaltyToThis\",\"value\":2} "
  Spec.it s "RemoveLoyaltyFromThis" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.RemoveLoyaltyFromThis (CostAmount.Fixed 1))
      " {\"type\":\"RemoveLoyaltyFromThis\",\"value\":{\"type\":\"Fixed\",\"value\":1}} "
  -- Its X form: Tamiyo, Compleated Sage's [-X].
  Spec.it s "RemoveLoyaltyFromThis of an announced X" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.RemoveLoyaltyFromThis (CostAmount.Announced (SlotName.MkSlotName (Text.pack "X"))))
      " {\"type\":\"RemoveLoyaltyFromThis\",\"value\":{\"type\":\"Announced\",\"value\":\"X\"}} "
  -- CR 118.1's counter removal as an activation cost, Barkhide Troll's.
  Spec.it s "RemoveCountersFromThis" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.RemoveCountersFromThis (CountersOnThis.MkCountersOnThis CounterKind.PlusOnePlusOne (CostAmount.Fixed 1) Nothing))
      " {\"type\":\"RemoveCountersFromThis\",\"value\":{\"count\":{\"type\":\"Fixed\",\"value\":1},\"kind\":{\"type\":\"PlusOnePlusOne\"}}} "
  -- The same removal aimed at a permanent the payer chooses, Zameck Guildmage's.
  Spec.it s "RemoveCounters" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.RemoveCounters (CountersFromPermanents.MkCountersFromPermanents (ObjectCount.Exactly (CostAmount.Fixed 1)) (WhichCounters.OfKind CounterKind.PlusOnePlusOne) (Filter.HasCardType CardType.Creature) CounterSpread.FromOne Nothing))
      " {\"type\":\"RemoveCounters\",\"value\":{\"count\":{\"type\":\"Fixed\",\"value\":1},\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"PlusOnePlusOne\"}},\"whichPermanent\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- Its X form spread from among, Retribution of the Ancients'.
  Spec.it s "RemoveCounters of an announced X" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.RemoveCounters (CountersFromPermanents.MkCountersFromPermanents (ObjectCount.Exactly (CostAmount.Announced (SlotName.MkSlotName (Text.pack "X")))) (WhichCounters.OfKind CounterKind.PlusOnePlusOne) (Filter.HasCardType CardType.Creature) CounterSpread.FromAmong Nothing))
      " {\"type\":\"RemoveCounters\",\"value\":{\"count\":{\"type\":\"Announced\",\"value\":\"X\"},\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"PlusOnePlusOne\"}},\"spread\":\"FromAmong\",\"whichPermanent\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- Sacrifice's X form, Grim Hireling's.
  Spec.it s "Sacrifice of an announced X" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Announced (SlotName.MkSlotName (Text.pack "X")))) (Filter.HasCardType CardType.Creature) Set.empty))
      " {\"type\":\"Sacrifice\",\"value\":{\"count\":{\"type\":\"Announced\",\"value\":\"X\"},\"whichPermanents\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- CR 118.12's counter-placing cost, CR 701.63a's endure.
  Spec.it s "PutCountersOnThis" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.PutCountersOnThis (CountersOnThis.MkCountersOnThis CounterKind.PlusOnePlusOne (CostAmount.Fixed 1) Nothing))
      " {\"type\":\"PutCountersOnThis\",\"value\":{\"count\":{\"type\":\"Fixed\",\"value\":1},\"kind\":{\"type\":\"PlusOnePlusOne\"}}} "
  -- Its named-counter form, Yisan, the Wanderer Bard's verse counter.
  Spec.it s "PutCountersOnThis of a named counter" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.PutCountersOnThis (CountersOnThis.MkCountersOnThis (CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "verse"))) (CostAmount.Fixed 1) Nothing))
      " {\"type\":\"PutCountersOnThis\",\"value\":{\"count\":{\"type\":\"Fixed\",\"value\":1},\"kind\":{\"type\":\"Named\",\"value\":\"verse\"}}} "
  -- The Serpent Society's ward: the payer gets the counters.
  Spec.it s "PutCountersOnPayer" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.PutCountersOnPayer (CountersOnPayer.MkCountersOnPayer PlayerCounterKind.Poison 5))
      " {\"type\":\"PutCountersOnPayer\",\"value\":{\"count\":5,\"kind\":\"Poison\"}} "
  -- CR 701.68a as a cost, CR 601.2f/602.1a/118.12's three positions for it.
  Spec.it s "Blight" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.Blight (BlightCost.MkBlightCost (CostAmount.Fixed 2) Nothing))
      " {\"type\":\"Blight\",\"value\":{\"amount\":{\"type\":\"Fixed\",\"value\":2}}} "
  -- CR 107.3a's X in the arm above: the announcement supplies the number.
  Spec.it s "Blight of an announced X" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.Blight (BlightCost.MkBlightCost (CostAmount.Announced (SlotName.MkSlotName (Text.pack "X"))) Nothing))
      " {\"type\":\"Blight\",\"value\":{\"amount\":{\"type\":\"Announced\",\"value\":\"X\"}}} "
  -- Sheltering Ancient's non-keyword "Put a +1/+1 counter on a creature an
  -- opponent controls".
  Spec.it s "Blight that is not the keyword action" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.Blight (BlightCost.MkBlightCost (CostAmount.Fixed 1) (Just (ChosenCounters.MkChosenCounters CounterKind.PlusOnePlusOne (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)])))))
      " {\"type\":\"Blight\",\"value\":{\"amount\":{\"type\":\"Fixed\",\"value\":1},\"plain\":{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"whichPermanent\":{\"type\":\"And\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Creature\"},{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"Opponent\"}}]}}}} "
  -- CR 701.61a as a cost, nullary on the wire because the rule states no number:
  -- Thornvault Forager's "{T}, Forage".
  -- A Killer Among Us's "Reveal the creature type you chose".
  Spec.it s "RevealSecretChoice" $
    CommonSpec.assertCodec
      s
      codec
      CostComponent.RevealSecretChoice
      " {\"type\":\"RevealSecretChoice\"} "
  Spec.it s "UnstoreResult" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.UnstoreResult 6)
      " {\"type\":\"UnstoreResult\",\"value\":6} "
  Spec.it s "Forage" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.Forage (Filter.And []))
      " {\"type\":\"Forage\"} "
  -- CR 705.1 as a cost, nullary on the wire for the arm above's reason: the
  -- rule fixes the whole flip -- Karplusan Minotaur's "Cumulative upkeep--Flip a
  -- coin".
  Spec.it s "FlipCoin" $
    CommonSpec.assertCodec
      s
      codec
      CostComponent.FlipCoin
      " {\"type\":\"FlipCoin\"} "
  -- Clay Golem's "Roll a d8".
  Spec.it s "RollDie" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.RollDie 8)
      " {\"type\":\"RollDie\",\"value\":8} "
  -- Wall of Shards' "An opponent gains 1 life".
  Spec.it s "PlayersAct" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.PlayersAct (PlayersActCost.MkPlayersActCost (PlayerCostAction.GainLife 1) (PlayerRef.Relative PlayerRelation.Opponent) GroupQuantifier.AnyMember))
      " {\"type\":\"PlayersAct\",\"value\":{\"action\":{\"type\":\"GainLife\",\"value\":1},\"players\":{\"type\":\"Relative\",\"value\":\"Opponent\"},\"quantifier\":\"AnyMember\"}} "
  -- Reverent Silence's "have each other player gain 6 life".
  Spec.it s "PlayersAct for each other player" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.PlayersAct (PlayersActCost.MkPlayersActCost (PlayerCostAction.GainLife 6) (PlayerRef.Relative PlayerRelation.AnotherPlayer) GroupQuantifier.EachMember))
      " {\"type\":\"PlayersAct\",\"value\":{\"action\":{\"type\":\"GainLife\",\"value\":6},\"players\":{\"type\":\"Relative\",\"value\":\"AnotherPlayer\"},\"quantifier\":\"EachMember\"}} "
  -- Varchild's War-Riders' "Have an opponent create a 1/1 red Survivor
  -- creature token".
  Spec.it s "PlayersAct creating a token" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.PlayersAct (PlayersActCost.MkPlayersActCost (PlayerCostAction.CreateToken (VanillaCreatureToken.MkVanillaCreatureToken (Set.singleton Color.Red) [Subtype.Listed ListedSubtype.Survivor] 1 1)) (PlayerRef.Relative PlayerRelation.Opponent) GroupQuantifier.AnyMember))
      " {\"type\":\"PlayersAct\",\"value\":{\"action\":{\"type\":\"CreateToken\",\"value\":{\"colors\":[\"Red\"],\"subtypes\":[\"Survivor\"],\"power\":1,\"toughness\":1}},\"players\":{\"type\":\"Relative\",\"value\":\"Opponent\"},\"quantifier\":\"AnyMember\"}} "
  -- Tresserhorn's Lord, Returned's "have target opponent draw three cards".
  Spec.it s "PlayersAct drawing cards" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.PlayersAct (PlayersActCost.MkPlayersActCost (PlayerCostAction.DrawCards 3) (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) GroupQuantifier.EachMember))
      " {\"type\":\"PlayersAct\",\"value\":{\"action\":{\"type\":\"DrawCards\",\"value\":3},\"players\":{\"type\":\"InSlot\",\"value\":\"target\"},\"quantifier\":\"EachMember\"}} "
  -- Unprinted: each opponent gaining life as a cost, so refused.
  Spec.it s "PlayersAct rejects each opponent" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"type\":\"PlayersAct\",\"value\":{\"action\":{\"type\":\"GainLife\",\"value\":1},\"players\":{\"type\":\"Relative\",\"value\":\"Opponent\"},\"quantifier\":\"EachMember\"}}")))
      "expected a decode failure"
  -- Unprinted: each other player creating a token as a cost, so refused.
  Spec.it s "PlayersAct rejects each other player creating a token" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"type\":\"PlayersAct\",\"value\":{\"action\":{\"type\":\"CreateToken\",\"value\":{\"subtypes\":[\"Survivor\"],\"power\":1,\"toughness\":1}},\"players\":{\"type\":\"Relative\",\"value\":\"AnotherPlayer\"},\"quantifier\":\"EachMember\"}}")))
      "expected a decode failure"
  -- Braid of Fire's "Add {R}".
  Spec.it s "AddMana" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.AddMana (ManaType.Colored Color.Red))
      " {\"type\":\"AddMana\",\"value\":{\"type\":\"Colored\",\"value\":\"Red\"}} "
  -- Collector Protector's "Give an opponent a nonland card you own from outside
  -- the game".
  Spec.it s "GiveFromOutsideTheGame" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.GiveFromOutsideTheGame (Filter.Not (Filter.HasCardType CardType.Land)))
      " {\"type\":\"GiveFromOutsideTheGame\",\"value\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}} "
  -- Greatest Show in the Multiverse's "exile five instant and/or sorcery cards you
  -- own ... from outside the game", its count and qualities left out.
  Spec.it s "FromOutsideTheGame" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.FromOutsideTheGame (FromOutsideTheGame.MkFromOutsideTheGame 1 False OutsideDestination.Exile (Filter.And []) False Set.empty Nothing Nothing False CardSelection.ByChoice Nothing False Nothing))
      " {\"type\":\"FromOutsideTheGame\",\"value\":{\"count\":1,\"destination\":\"Exile\",\"filter\":{\"type\":\"And\",\"value\":[]},\"reveal\":false,\"upTo\":false}} "
  -- Herald of Leshrac's "Gain control of a land you don't control".
  Spec.it s "GainControl" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.GainControl (Filter.HasCardType CardType.Land))
      " {\"type\":\"GainControl\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}} "
  -- CR 406.2's halves: the one that names the object the cost is on, from a
  -- graveyard or off the battlefield, and the one that names a count and a
  -- criterion.
  Spec.it s "MoveThisFrom" $ do
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.MoveThisFrom (MoveThisFrom.MkMoveThisFrom Zone.Graveyard CostDestination.Exile))
      " {\"type\":\"MoveThisFrom\",\"value\":{\"zone\":\"Graveyard\"}} "
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.MoveThisFrom (MoveThisFrom.MkMoveThisFrom Zone.Graveyard CostDestination.LibraryBottom))
      " {\"type\":\"MoveThisFrom\",\"value\":{\"destination\":\"LibraryBottom\",\"zone\":\"Graveyard\"}} "
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.MoveThisFrom (MoveThisFrom.MkMoveThisFrom Zone.Battlefield CostDestination.LibraryBottom))
      " {\"type\":\"MoveThisFrom\",\"value\":{\"destination\":\"LibraryBottom\",\"zone\":\"Battlefield\"}} "
  -- Unprinted: the object a cost is on, on top of a library, so refused.
  Spec.it s "MoveThisFrom rejects LibraryTop" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"type\":\"MoveThisFrom\",\"value\":{\"destination\":\"LibraryTop\",\"zone\":\"Battlefield\"}}")))
      "expected a decode failure"
  Spec.it s "MoveCardsFromGraveyard" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard (ObjectCount.Exactly (CostAmount.Fixed 1)) (Filter.HasCardType CardType.Creature) CostDestination.Exile (PlayerScope.Related PlayerRelation.You) Nothing))
      " {\"type\":\"MoveCardsFromGraveyard\",\"value\":{\"count\":{\"type\":\"Fixed\",\"value\":1},\"whichCards\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- CR 702.167a's [materials], which CR 702.167b reads across two zones -- a
  -- separate tag from the arm above, whose pool is the graveyard alone.
  Spec.it s "ExileMaterials" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.ExileMaterials (ExileMaterials.MkExileMaterials 1 False (Filter.HasCardType CardType.Creature) [] Nothing))
      " {\"type\":\"ExileMaterials\",\"value\":{\"count\":1,\"whichObjects\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  Spec.it s "ExileTopFromGraveyard" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.ExileTopFromGraveyard (ExileTopFromGraveyard.MkExileTopFromGraveyard 1 (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"ExileTopFromGraveyard\",\"value\":{\"count\":1,\"whichCards\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  Spec.it s "PutExiledIntoGraveyard" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.PutExiledIntoGraveyard (Filter.HasCardType CardType.Creature))
      " {\"type\":\"PutExiledIntoGraveyard\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- CR 701.59a: a bare total mana value, no criterion beside it.
  Spec.it s "CollectEvidence" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.CollectEvidence CostRole.Additional (CostAmount.Fixed 3))
      " {\"type\":\"CollectEvidence\",\"value\":{\"type\":\"Fixed\",\"value\":3}} "
  -- CR 118.9: Conspiracy Unraveler's evidence, as a candidate cost carries it.
  Spec.it s "CollectEvidenceInstead" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.CollectEvidence CostRole.Alternative (CostAmount.Fixed 10))
      " {\"type\":\"CollectEvidenceInstead\",\"value\":{\"type\":\"Fixed\",\"value\":10}} "
  -- CR 107.3f: Incinerator of the Guilty's collect evidence X.
  Spec.it s "CollectEvidence of X" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.CollectEvidence CostRole.Additional (CostAmount.Announced (SlotName.MkSlotName (Text.pack "X"))))
      " {\"type\":\"CollectEvidence\",\"value\":{\"type\":\"Announced\",\"value\":\"X\"}} "
  -- CR 701.59a with the total read off the targets: Urgent Necropsy.
  Spec.it s "CollectEvidenceOfTargets" $
    CommonSpec.assertCodec
      s
      codec
      CostComponent.CollectEvidenceOfTargets
      " {\"type\":\"CollectEvidenceOfTargets\"} "
  -- CR 406.2 with a threshold: Baron Helmut Zemo's fifteen black mana symbols.
  Spec.it s "ExileCardsTotalling" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.ExileCardsTotalling (ExileCardsTotalling.MkExileCardsTotalling (CostAmount.Fixed 15) Comparison.AtLeast 0 (CardTally.ManaSymbolsOf Color.Black) (Filter.HasColor Color.Black) Zone.Graveyard))
      " {\"type\":\"ExileCardsTotalling\",\"value\":{\"tally\":{\"type\":\"ManaSymbolsOf\",\"value\":\"Black\"},\"threshold\":{\"type\":\"Fixed\",\"value\":15},\"whichCards\":{\"type\":\"HasColor\",\"value\":\"Black\"}}} "
  -- CR 406.2 out of the hand: a count and a criterion.
  Spec.it s "MoveCardsFromHand" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.MoveCardsFromHand (MoveCardsFromHand.MkMoveCardsFromHand (CostAmount.Fixed 1) (Filter.And []) CostDestination.Exile))
      " {\"type\":\"MoveCardsFromHand\",\"value\":{\"count\":{\"type\":\"Fixed\",\"value\":1},\"whichCards\":{\"type\":\"And\",\"value\":[]}}} "
  -- CR 400.3: Leashling's card on top of the library.
  Spec.it s "MoveCardsFromHand to LibraryTop" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.MoveCardsFromHand (MoveCardsFromHand.MkMoveCardsFromHand (CostAmount.Fixed 1) (Filter.And []) CostDestination.LibraryTop))
      " {\"type\":\"MoveCardsFromHand\",\"value\":{\"count\":{\"type\":\"Fixed\",\"value\":1},\"destination\":\"LibraryTop\",\"whichCards\":{\"type\":\"And\",\"value\":[]}}} "
  -- CR 701.20a out of the hand: a count and a criterion.
  Spec.it s "RevealCardsFromHand" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.RevealCardsFromHand (CardsFromHand.MkCardsFromHand (ObjectCount.Exactly (CostAmount.Fixed 1)) (Filter.HasCardType CardType.Creature) Nothing))
      " {\"type\":\"RevealCardsFromHand\",\"value\":{\"count\":{\"type\":\"Fixed\",\"value\":1},\"whichCards\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- CR 701.4a over the hand and the battlefield at once: a count and a
  -- criterion.
  Spec.it s "Behold" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.Behold (Behold.MkBehold {Behold.count = 1, Behold.whichObjects = Filter.HasCardType CardType.Creature, Behold.chosenType = Nothing, Behold.cardZone = Zone.Hand}))
      " {\"type\":\"Behold\",\"value\":{\"count\":1,\"whichObjects\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- CR 701.4a then CR 406.2: a bare criterion, one object.
  Spec.it s "BeholdAndExile" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.BeholdAndExile (Filter.HasCardType CardType.Creature))
      " {\"type\":\"BeholdAndExile\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- CR 118.12's hand-to-battlefield cost: a bare criterion, one card.
  Spec.it s "PutCardFromHandOntoBattlefield" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.PutCardFromHandOntoBattlefield (Filter.HasCardType CardType.Land))
      " {\"type\":\"PutCardFromHandOntoBattlefield\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}} "
  -- CR 701.17a as a cost: a count, the cards coming off the top with nothing
  -- to choose, into the defaulted graveyard.
  Spec.it s "MoveTopOfLibrary" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.MoveTopOfLibrary (MoveTopOfLibrary.MkMoveTopOfLibrary 1 Zone.Graveyard))
      " {\"type\":\"MoveTopOfLibrary\",\"value\":{\"count\":1}} "
  -- CR 406.2 as a cost / Arc-Slogger: the same move into exile.
  Spec.it s "MoveTopOfLibrary into exile" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.MoveTopOfLibrary (MoveTopOfLibrary.MkMoveTopOfLibrary 10 Zone.Exile))
      " {\"type\":\"MoveTopOfLibrary\",\"value\":{\"count\":10,\"destination\":\"Exile\"}} "
  -- Unprinted: the top of a library moved to a hand, so refused.
  Spec.it s "MoveTopOfLibrary rejects Hand" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"type\":\"MoveTopOfLibrary\",\"value\":{\"count\":1,\"destination\":\"Hand\"}}")))
      "expected a decode failure"
  -- CR 701.20a as a cost, MoveTopOfLibrary's shape: the top cards, nothing to choose.
  Spec.it s "RevealTopOfLibrary" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.RevealTopOfLibrary 2)
      " {\"type\":\"RevealTopOfLibrary\",\"value\":2} "
  -- CR 121.1 as a cost, nullary: Psychic Vortex's "Draw a card".
  Spec.it s "DrawCard" $
    CommonSpec.assertCodec
      s
      codec
      CostComponent.DrawCard
      " {\"type\":\"DrawCard\"} "
  -- CR 305.2a, nullary: Boulder Jockey's {D}.
  Spec.it s "GiveUpLandPlay" $
    CommonSpec.assertCodec
      s
      codec
      CostComponent.GiveUpLandPlay
      " {\"type\":\"GiveUpLandPlay\"} "
  -- CR 702.174a as a cost: the gift whose promise it is -- Scrapshooter's.
  Spec.it s "ChooseOpponent" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.ChooseOpponent Gift.Card)
      " {\"type\":\"ChooseOpponent\",\"value\":{\"type\":\"Card\"}} "
  -- CR 601.2h: the quality chosen -- Caller of the Hunt's creature type and
  -- Liquid Fire's number.
  Spec.it s "ChooseQuality" $ do
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.ChooseQuality (ChosenQuality.Subtype (SubtypeChoice.plain SubtypeFamily.CreatureType)))
      " {\"type\":\"ChooseQuality\",\"value\":{\"type\":\"Subtype\",\"value\":{\"family\":\"CreatureType\"}}} "
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.ChooseQuality (ChosenQuality.Number ChoiceOrdinal.First 0 (Just 5) CardSelection.ByChoice ChoiceDistinct.MayRepeat))
      " {\"type\":\"ChooseQuality\",\"value\":{\"type\":\"Number\",\"value\":{\"least\":0,\"most\":5}}} "
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.ChooseQuality (ChosenQuality.Word (Text.pack "A through M" NonEmpty.:| [Text.pack "N through Z"])))
      " {\"type\":\"ChooseQuality\",\"value\":{\"type\":\"Word\",\"value\":[\"A through M\",\"N through Z\"]}} "
  -- Unprinted: every other quality as a cost (CostComponent.unprintedAsCost),
  -- so refused.
  Spec.it s "ChooseQuality rejects every quality no printed cost chooses" $ do
    let refused inner = do
          Spec.assertBool s (Either.isRight (Codec.decode (ChosenQuality.Codec.codec Keyword.codec) =<< Common.parse (Text.pack inner))) ("a quality elsewhere: " <> inner)
          Spec.assertBool s (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack ("{\"type\":\"ChooseQuality\",\"value\":" <> inner <> "}")))) ("refused as a cost: " <> inner)
    refused "{\"type\":\"Subtype\",\"value\":{\"family\":\"CreatureType\",\"except\":[\"Wall\"]}}"
    refused "{\"type\":\"Subtype\",\"value\":{\"family\":\"CreatureType\",\"among\":[\"Elf\"]}}"
    refused "{\"type\":\"Colors\",\"value\":{\"least\":1,\"most\":1}}"
    refused "{\"type\":\"CardType\"}"
    refused "{\"type\":\"Parity\"}"
    refused "{\"type\":\"Letter\"}"
    refused "{\"type\":\"Number\",\"value\":{\"least\":1}}"
    refused "{\"type\":\"Number\",\"value\":{\"least\":1,\"most\":6,\"selection\":\"AtRandom\"}}"
    refused "{\"type\":\"ExiledCard\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"pile\":{\"type\":\"OwnAbilities\"}}}"
  -- CR 701.67a as a cost: a bare amount, which is how much of the cost's generic
  -- mana rule 701.67b lets taps pay for.
  Spec.it s "Waterbend" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.Waterbend (CostAmount.Fixed 4))
      " {\"type\":\"Waterbend\",\"value\":{\"type\":\"Fixed\",\"value\":4}} "
  -- Hama, the Bloodbender's alternative cost, never printed.
  Spec.it s "WaterbendInstead" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.WaterbendInstead [CostAmount.Fixed 1, CostAmount.Announced (SlotName.MkSlotName (Text.pack "X"))])
      " {\"type\":\"WaterbendInstead\",\"value\":[{\"type\":\"Fixed\",\"value\":1},{\"type\":\"Announced\",\"value\":\"X\"}]} "
  -- CR 602.1e's offer: a bare criterion.
  Spec.it s "InsteadOfMana" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.InsteadOfMana (ManaSubstitute.TapPermanent (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"InsteadOfMana\",\"value\":{\"type\":\"TapPermanent\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- CR 101.1: Katara, Water Tribe's Hope's "X can't be 0".
  Spec.it s "VariableAtLeast" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.VariableAtLeast 1)
      " {\"type\":\"VariableAtLeast\",\"value\":1} "
  -- CR 107.3: Bringer of Green Zenith's Twilight's "If you do, X is 5."
  Spec.it s "VariableIs" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.VariableIs 5)
      " {\"type\":\"VariableIs\",\"value\":5} "
  -- CR 118.1: Say Its Name's "Exile this card and two other cards ...".
  Spec.it s "OneInstruction" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.OneInstruction 2)
      " {\"type\":\"OneInstruction\",\"value\":2} "
  -- CR 118.6: Merseine's "Pay enchanted creature's mana cost".
  Spec.it s "PayManaCostOf" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.PayManaCostOf (ManaCostSource.OfObject Hop.Host))
      " {\"type\":\"PayManaCostOf\",\"value\":{\"type\":\"OfObject\",\"value\":\"Host\"}} "
  -- CR 107.3a's variable of the same cost: the amount arrives with the
  -- announcement rather than off the card (Parun.Engine.Cost.substituteX).
  Spec.it s "Waterbend of an announced X" $
    CommonSpec.assertCodec
      s
      codec
      (CostComponent.Waterbend (CostAmount.Announced (SlotName.MkSlotName (Text.pack "X"))))
      " {\"type\":\"Waterbend\",\"value\":{\"type\":\"Announced\",\"value\":\"X\"}} "
