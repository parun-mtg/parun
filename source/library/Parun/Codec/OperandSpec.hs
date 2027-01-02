{-# LANGUAGE Safe #-}

module Parun.Codec.OperandSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Operand as Operand
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BoundMeasure as BoundMeasure
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OtherCandidates as OtherCandidates
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerMeasure as PlayerMeasure
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Operand" $ do
  Spec.it s "Literal" $
    CommonSpec.assertCodec
      s
      Operand.codec
      (Operand.Literal 4)
      " {\"type\":\"Literal\",\"value\":4} "
  Spec.it s "OfSource" $
    CommonSpec.assertCodec
      s
      Operand.codec
      (Operand.OfSource Measure.Toughness)
      " {\"type\":\"OfSource\",\"value\":\"Toughness\"} "
  Spec.it s "OfSourceCounters" $
    CommonSpec.assertCodec
      s
      Operand.codec
      (Operand.OfSourceCounters (CounterName.UnsafeMkCounterName (Text.pack "charge")))
      " {\"type\":\"OfSourceCounters\",\"value\":\"charge\"} "
  Spec.it s "Own" $
    CommonSpec.assertCodec
      s
      Operand.codec
      (Operand.Own Measure.Power)
      " {\"type\":\"Own\",\"value\":\"Power\"} "
  Spec.it s "OfBound" $
    CommonSpec.assertCodec
      s
      Operand.codec
      (Operand.OfBound (BoundMeasure.MkBoundMeasure (SlotName.MkSlotName (Text.pack "thatExploitedCreature")) Measure.Toughness))
      " {\"type\":\"OfBound\",\"value\":{\"slot\":\"thatExploitedCreature\",\"measure\":\"Toughness\"}} "
  Spec.it s "AmountInSlot" $
    CommonSpec.assertCodec
      s
      Operand.codec
      (Operand.AmountInSlot (SlotName.MkSlotName (Text.pack "paid")))
      " {\"type\":\"AmountInSlot\",\"value\":\"paid\"} "
  Spec.it s "EnclosingAmount" $
    CommonSpec.assertCodec
      s
      Operand.codec
      Operand.EnclosingAmount
      " {\"type\":\"EnclosingAmount\"} "
  Spec.it s "OfEachOtherCandidate" $
    CommonSpec.assertCodec
      s
      Operand.codec
      (Operand.OfEachOtherCandidate (OtherCandidates.MkOtherCandidates Measure.ManaValue CandidateScope.EveryCandidate))
      " {\"type\":\"OfEachOtherCandidate\",\"value\":{\"measure\":\"ManaValue\",\"scope\":\"EveryCandidate\"}} "
  Spec.it s "Yours" $
    CommonSpec.assertCodec
      s
      Operand.codec
      (Operand.Yours (PlayerMeasure.CountersOf PlayerCounterKind.Experience))
      " {\"type\":\"Yours\",\"value\":{\"type\":\"CountersOf\",\"value\":\"Experience\"}} "
  Spec.it s "ChosenNumber" $
    CommonSpec.assertCodec
      s
      Operand.codec
      Operand.ChosenNumber
      " {\"type\":\"ChosenNumber\"} "
  Spec.it s "ChosenYear" $
    CommonSpec.assertCodec
      s
      Operand.codec
      Operand.ChosenYear
      " {\"type\":\"ChosenYear\"} "
