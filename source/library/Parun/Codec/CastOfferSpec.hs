{-# LANGUAGE Safe #-}

module Parun.Codec.CastOfferSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CastOffer as CastOffer
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.InsteadCost as InsteadCost
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaValuePayment as ManaValuePayment
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.TurnUpEvent as TurnUpEvent

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CastOffer" $ do
  -- CR 310.12b's own offer: both riders written out.
  Spec.it s "MkCastOffer, transformed and without paying its mana cost" $
    CommonSpec.assertCodec
      s
      CastOffer.codec
      CastOffer.MkCastOffer {CastOffer.transformed = True, CastOffer.withoutPayingManaCost = True, CastOffer.payingManaValue = Nothing, CastOffer.payingInstead = Nothing, CastOffer.spending = ManaSpending.AsProduced, CastOffer.restriction = Nothing, CastOffer.offeredBy = Nothing, CastOffer.faceDown = Nothing, CastOffer.payableFromSpent = False, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing, CastOffer.x = Nothing, CastOffer.additionalModes = 0, CastOffer.withoutExtraTurns = False}
      " {\"transformed\":true,\"withoutPayingManaCost\":true} "
  Spec.it s "MkCastOffer, an ordinary cast omits both keys" $
    CommonSpec.assertCodec
      s
      CastOffer.codec
      CastOffer.defaultValue
      " {} "
  -- The two riders are independent (CR 712.8a is about a face, CR 118.9 about a
  -- cost), so each must survive on its own -- which is also what makes the
  -- elision above unambiguous.
  Spec.it s "MkCastOffer, transformed alone" $
    CommonSpec.assertCodec
      s
      CastOffer.codec
      CastOffer.MkCastOffer {CastOffer.transformed = True, CastOffer.withoutPayingManaCost = False, CastOffer.payingManaValue = Nothing, CastOffer.payingInstead = Nothing, CastOffer.spending = ManaSpending.AsProduced, CastOffer.restriction = Nothing, CastOffer.offeredBy = Nothing, CastOffer.faceDown = Nothing, CastOffer.payableFromSpent = False, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing, CastOffer.x = Nothing, CastOffer.additionalModes = 0, CastOffer.withoutExtraTurns = False}
      " {\"transformed\":true} "
  Spec.it s "MkCastOffer, free alone" $
    CommonSpec.assertCodec
      s
      CastOffer.codec
      CastOffer.MkCastOffer {CastOffer.transformed = False, CastOffer.withoutPayingManaCost = True, CastOffer.payingManaValue = Nothing, CastOffer.payingInstead = Nothing, CastOffer.spending = ManaSpending.AsProduced, CastOffer.restriction = Nothing, CastOffer.offeredBy = Nothing, CastOffer.faceDown = Nothing, CastOffer.payableFromSpent = False, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing, CastOffer.x = Nothing, CastOffer.additionalModes = 0, CastOffer.withoutExtraTurns = False}
      " {\"withoutPayingManaCost\":true} "
  -- CR 702.94a's own offer: the alternative cost STATED, which is the rider
  -- withoutPayingManaCost cannot express -- miracle pays something.
  Spec.it s "MkCastOffer, a stated alternative cost" $
    CommonSpec.assertCodec
      s
      CastOffer.codec
      CastOffer.MkCastOffer {CastOffer.transformed = False, CastOffer.withoutPayingManaCost = False, CastOffer.payingManaValue = Nothing, CastOffer.payingInstead = Just (InsteadCost.Stated (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored Color.Red)])) [])), CastOffer.spending = ManaSpending.AsProduced, CastOffer.restriction = Nothing, CastOffer.offeredBy = Nothing, CastOffer.faceDown = Nothing, CastOffer.payableFromSpent = False, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing, CastOffer.x = Nothing, CastOffer.additionalModes = 0, CastOffer.withoutExtraTurns = False}
      " {\"payingInstead\":{\"type\":\"Stated\",\"value\":{\"mana\":[{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Red\"}}]}}} "
  -- Amped Raptor's offer: a cost known only once the half is.
  Spec.it s "MkCastOffer, the mana value paid as energy" $
    CommonSpec.assertCodec
      s
      CastOffer.codec
      CastOffer.defaultValue {CastOffer.payingManaValue = Just ManaValuePayment.Energy}
      " {\"payingManaValue\":\"Energy\"} "
  -- CR 118.14's rider, which Tinybones, the Pickpocket prints beside its offer
  -- and neither cost rider can express: it widens the payment rather than
  -- replacing the cost.
  Spec.it s "MkCastOffer, mana of any type" $
    CommonSpec.assertCodec
      s
      CastOffer.codec
      CastOffer.MkCastOffer {CastOffer.transformed = False, CastOffer.withoutPayingManaCost = False, CastOffer.payingManaValue = Nothing, CastOffer.payingInstead = Nothing, CastOffer.spending = ManaSpending.AnyType, CastOffer.restriction = Nothing, CastOffer.offeredBy = Nothing, CastOffer.faceDown = Nothing, CastOffer.payableFromSpent = False, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing, CastOffer.x = Nothing, CastOffer.additionalModes = 0, CastOffer.withoutExtraTurns = False}
      " {\"spending\":\"AnyType\"} "
  -- CR 702.85a's second condition, which no cost rider can express: it narrows
  -- which HALF the offer reaches rather than what is paid for it.
  Spec.it s "MkCastOffer, a quality the offered half must have" $
    CommonSpec.assertCodec
      s
      CastOffer.codec
      CastOffer.MkCastOffer {CastOffer.transformed = False, CastOffer.withoutPayingManaCost = True, CastOffer.payingManaValue = Nothing, CastOffer.payingInstead = Nothing, CastOffer.spending = ManaSpending.AsProduced, CastOffer.restriction = Just (Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.LessThan (Operand.OfSource Measure.ManaValue))), CastOffer.offeredBy = Nothing, CastOffer.faceDown = Nothing, CastOffer.payableFromSpent = False, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing, CastOffer.x = Nothing, CastOffer.additionalModes = 0, CastOffer.withoutExtraTurns = False}
      " {\"withoutPayingManaCost\":true,\"restriction\":{\"type\":\"Measures\",\"value\":{\"measure\":\"ManaValue\",\"comparison\":\"LessThan\",\"operand\":{\"type\":\"OfSource\",\"value\":\"ManaValue\"}}}} "
  -- Illusionary Mask's offer: face down, turning face up before the events
  -- the set names, and only a card the activation's mana could pay for.
  Spec.it s "MkCastOffer, face down and payable from the spent mana" $
    CommonSpec.assertCodec
      s
      CastOffer.codec
      CastOffer.MkCastOffer {CastOffer.transformed = False, CastOffer.withoutPayingManaCost = True, CastOffer.payingManaValue = Nothing, CastOffer.payingInstead = Nothing, CastOffer.spending = ManaSpending.AsProduced, CastOffer.restriction = Nothing, CastOffer.offeredBy = Nothing, CastOffer.faceDown = Just (Set.singleton TurnUpEvent.BecomesTapped), CastOffer.payableFromSpent = True, CastOffer.reduction = 0, CastOffer.additionalMana = Nothing, CastOffer.x = Nothing, CastOffer.additionalModes = 0, CastOffer.withoutExtraTurns = False}
      " {\"withoutPayingManaCost\":true,\"faceDown\":[\"BecomesTapped\"],\"payableFromSpent\":true} "
  -- God-Eternal Kefnet's "that copy costs {2} less to cast".
  Spec.it s "MkCastOffer, a reduction" $
    CommonSpec.assertCodec
      s
      CastOffer.codec
      CastOffer.defaultValue {CastOffer.reduction = 2}
      " {\"reduction\":2} "
  -- Ogre Battlecaster's "by paying {R}{R} in addition to its other costs".
  Spec.it s "MkCastOffer, an additional mana cost" $
    CommonSpec.assertCodec
      s
      CastOffer.codec
      CastOffer.defaultValue {CastOffer.additionalMana = Just (ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored Color.Red)])}
      " {\"additionalMana\":[{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Red\"}}]} "
  -- Your Wish Is My Command's "you may choose an additional mode."
  Spec.it s "MkCastOffer, an additional mode" $
    CommonSpec.assertCodec
      s
      CastOffer.codec
      CastOffer.defaultValue {CastOffer.additionalModes = 1}
      " {\"additionalModes\":1} "
  -- Twenty Lessons' "If that spell has {X} in its mana cost, X is 3."
  Spec.it s "MkCastOffer, what X is" $
    CommonSpec.assertCodec
      s
      CastOffer.codec
      CastOffer.defaultValue {CastOffer.withoutPayingManaCost = True, CastOffer.x = Just 3}
      " {\"withoutPayingManaCost\":true,\"x\":3} "
  -- Niv-Mizzet's Diary's "It can't cause you to take extra turns."
  Spec.it s "MkCastOffer, no extra turns" $
    CommonSpec.assertCodec
      s
      CastOffer.codec
      CastOffer.defaultValue {CastOffer.withoutExtraTurns = True}
      " {\"withoutExtraTurns\":true} "
