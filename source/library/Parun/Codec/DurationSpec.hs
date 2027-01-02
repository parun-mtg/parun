{-# LANGUAGE Safe #-}

module Parun.Codec.DurationSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Duration as Duration
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.NextStepOf as NextStepOf
import qualified Parun.Types.NextWindow as NextWindow
import qualified Parun.Types.NextWindowOf as NextWindowOf
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseAnchor as PhaseAnchor
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StepEdge as StepEdge
import qualified Parun.Types.UntilPaid as UntilPaid
import qualified Parun.Types.WhileLimit as WhileLimit

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Duration" $ do
  Spec.it s "UntilEndOfTurn" $
    CommonSpec.assertCodec
      s
      Duration.codec
      Duration.UntilEndOfTurn
      " {\"type\":\"UntilEndOfTurn\"} "
  -- CR 611.2a: for the rest of the game.
  Spec.it s "Indefinite" $
    CommonSpec.assertCodec
      s
      Duration.codec
      Duration.Indefinite
      " {\"type\":\"Indefinite\"} "
  -- Alchemy's "perpetually" (Pearl Collector), which no rule of the CR names.
  -- Distinct on the wire from Indefinite above, whose lifetime it shares: the two
  -- differ only in whether the effect follows its objects across a zone change,
  -- so a codec that collapsed them would silently make every rest-of-game effect
  -- perpetual.
  Spec.it s "Perpetual" $ do
    CommonSpec.assertCodec
      s
      Duration.codec
      Duration.Perpetual
      " {\"type\":\"Perpetual\"} "
    Spec.assertBool
      s
      (Codec.encode Duration.codec Duration.Perpetual /= Codec.encode Duration.codec Duration.Indefinite)
      "perpetual and indefinite encode differently"
  -- CR 611.2a: until a seat's next turn, carrying its reference.
  Spec.it s "UntilNextTurnOf carries its reference" $
    CommonSpec.assertCodec
      s
      Duration.codec
      (Duration.UntilNextTurnOf (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "opponent"))))
      " {\"type\":\"UntilNextTurnOf\",\"value\":{\"type\":\"InSlot\",\"value\":\"opponent\"}} "
  -- CR 611.2a: until a step of your turn next begins.
  Spec.it s "UntilNextStepOf carries its step, and leaves out you" $
    CommonSpec.assertCodec
      s
      Duration.codec
      (Duration.UntilNextStepOf (NextStepOf.MkNextStepOf (Phase.Ending EndingStep.EndStep) (PlayerRef.Relative PlayerRelation.You) StepEdge.Begins))
      " {\"type\":\"UntilNextStepOf\",\"value\":{\"step\":{\"type\":\"Ending\",\"value\":\"EndStep\"}}} "
  -- CR 611.2a: until the END of your next turn, a whole turn later.
  Spec.it s "UntilEndOfYourNextTurn" $
    CommonSpec.assertCodec
      s
      Duration.codec
      Duration.UntilEndOfYourNextTurn
      " {\"type\":\"UntilEndOfYourNextTurn\"} "
  -- CR 611.2a: the next turn whoever takes it (Peace Talks).
  Spec.it s "UntilEndOfNextTurn" $
    CommonSpec.assertCodec s Duration.codec Duration.UntilEndOfNextTurn " {\"type\":\"UntilEndOfNextTurn\"} "
  -- CR 611.2a: the arm above's window against a seat a reference names, carrying
  -- that reference (Suspend Aggression's "their next turn").
  Spec.it s "UntilEndOfNextTurnOf carries its reference" $
    CommonSpec.assertCodec
      s
      Duration.codec
      (Duration.UntilEndOfNextTurnOf (PlayerRef.HolderOfBound Holder.Owner Hop.Itself (SlotName.MkSlotName (Text.pack "exiled"))))
      " {\"type\":\"UntilEndOfNextTurnOf\",\"value\":{\"type\":\"HolderOfBound\",\"value\":{\"holder\":\"Owner\",\"hop\":\"Itself\",\"slot\":\"exiled\"}}} "
  -- CR 611.2a: the WINDOW, carrying its unit and the reference its seat is
  -- sampled from (Wall of Dust's "its controller's next turn").
  Spec.it s "DuringNextOf carries its window and reference" $
    CommonSpec.assertCodec
      s
      Duration.codec
      (Duration.DuringNextOf (NextWindowOf.MkNextWindowOf NextWindow.Turn (PlayerRef.HolderOfBound Holder.Controller Hop.Itself (SlotName.MkSlotName (Text.pack "thatAttacker")))))
      " {\"type\":\"DuringNextOf\",\"value\":{\"player\":{\"type\":\"HolderOfBound\",\"value\":{\"holder\":\"Controller\",\"hop\":\"Itself\",\"slot\":\"thatAttacker\"}},\"window\":\"Turn\"}} "
  -- CR 611.2a: the same window against CR 109.5's "you" (Galvanic Relay).
  Spec.it s "DuringYourNextTurn" $
    CommonSpec.assertCodec
      s
      Duration.codec
      Duration.DuringYourNextTurn
      " {\"type\":\"DuringYourNextTurn\"} "
  -- CR 611.2a / 500.7: the extra turn the same resolution created (Alchemist's
  -- Gambit).
  Spec.it s "DuringThatExtraTurn" $
    CommonSpec.assertCodec
      s
      Duration.codec
      Duration.DuringThatExtraTurn
      " {\"type\":\"DuringThatExtraTurn\"} "
  -- CR 611.2a / 500.8: the combat phase the same resolution added (Bumi,
  -- Unleashed).
  Spec.it s "DuringThatCombatPhase names the anchor the combat phase was added after" $
    CommonSpec.assertCodec
      s
      Duration.codec
      (Duration.DuringThatCombatPhase PhaseAnchor.ThisMainPhase)
      " {\"type\":\"DuringThatCombatPhase\",\"value\":\"ThisMainPhase\"} "
  -- CR 611.2b, carrying its Condition.
  Spec.it s "ForAsLongAs carries its condition" $
    CommonSpec.assertCodec
      s
      Duration.codec
      (Duration.ForAsLongAs (Condition.Compares (Compares.MkCompares (Quantity.Literal 0) Comparison.Exactly (Quantity.Literal 0))) WhileLimit.Unlimited)
      " {\"type\":\"ForAsLongAs\",\"value\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"Literal\",\"value\":0},\"comparison\":\"Exactly\",\"threshold\":{\"type\":\"Literal\",\"value\":0}}}} "
  -- CR 611.2b / 514.2: until end of turn as well (Temporal Aperture).
  Spec.it s "UntilEndOfTurnForAsLongAs carries its condition" $
    CommonSpec.assertCodec
      s
      Duration.codec
      (Duration.ForAsLongAs (Condition.Compares (Compares.MkCompares (Quantity.Literal 0) Comparison.Exactly (Quantity.Literal 0))) WhileLimit.UntilEndOfTurn)
      " {\"type\":\"UntilEndOfTurnForAsLongAs\",\"value\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"Literal\",\"value\":0},\"comparison\":\"Exactly\",\"threshold\":{\"type\":\"Literal\",\"value\":0}}}} "
  -- CR 500.5a: until end of combat.
  Spec.it s "UntilEndOfCombat" $
    CommonSpec.assertCodec
      s
      Duration.codec
      Duration.UntilEndOfCombat
      " {\"type\":\"UntilEndOfCombat\"} "
  -- CR 500.5a / 611.2a: until end of combat on your next turn (Brazen Cannonade).
  Spec.it s "UntilEndOfCombatOnYourNextTurn" $
    CommonSpec.assertCodec
      s
      Duration.codec
      Duration.UntilEndOfCombatOnYourNextTurn
      " {\"type\":\"UntilEndOfCombatOnYourNextTurn\"} "
  -- CR 611.2a / 116.2c: "You may pay {U} to end this effect" (Gliding Licid).
  Spec.it s "UntilPaid carries the offer" $
    CommonSpec.assertCodec
      s
      Duration.codec
      (Duration.UntilPaid (UntilPaid.MkUntilPaid (PlayerRef.Relative PlayerRelation.You) (Just (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored Color.Blue)])) [])) Nothing))
      " {\"type\":\"UntilPaid\",\"value\":{\"cost\":{\"mana\":[{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Blue\"}}]}}} "
  -- CR 611.2a / Scout's Warning: "the next ... this turn", ended by its own use.
  Spec.it s "UntilUsed" $
    CommonSpec.assertCodec
      s
      Duration.codec
      (Duration.UntilUsed Nothing WhileLimit.UntilEndOfTurn)
      " {\"type\":\"UntilUsed\"} "
  -- CR 611.2a / Savage Summoning: "the next ... That spell", binding its user.
  Spec.it s "UntilUsed, binding a slot" $
    CommonSpec.assertCodec
      s
      Duration.codec
      (Duration.UntilUsed (Just (SlotName.MkSlotName (Text.pack "nextSpell"))) WhileLimit.UntilEndOfTurn)
      " {\"type\":\"UntilUsed\",\"value\":\"nextSpell\"} "
  -- Draconic Debut's "the next ... you cast", with no "this turn".
  Spec.it s "UntilUsed, at any time" $
    CommonSpec.assertCodec
      s
      Duration.codec
      (Duration.UntilUsed Nothing WhileLimit.Unlimited)
      " {\"type\":\"UntilNextUsed\"} "
  Spec.it s "UntilEvent, or the end of the turn" $
    CommonSpec.assertCodec
      s
      Duration.codec
      (Duration.UntilEvent DurationEvent.SourceTurnedFaceDown WhileLimit.UntilEndOfTurn)
      " {\"type\":\"UntilEndOfTurnOrEvent\",\"value\":{\"type\":\"SourceTurnedFaceDown\"}} "
  -- CR 611.2a / Vesuvan Shapeshifter: "until this creature is turned face down".
  Spec.it s "UntilEvent" $
    CommonSpec.assertCodec
      s
      Duration.codec
      (Duration.UntilEvent DurationEvent.SourceTurnedFaceDown WhileLimit.Unlimited)
      " {\"type\":\"UntilEvent\",\"value\":{\"type\":\"SourceTurnedFaceDown\"}} "
