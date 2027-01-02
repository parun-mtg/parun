{-# LANGUAGE Safe #-}

module Parun.Codec.Operand where

import qualified Parun.Codec.BoundMeasure as BoundMeasure
import qualified Parun.Codec.CounterName as CounterName
import qualified Parun.Codec.Measure as Measure
import qualified Parun.Codec.OtherCandidates as OtherCandidates
import qualified Parun.Codec.PlayerMeasure as PlayerMeasure
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.Operand as Operand

codec :: Codec.Codec Operand.Operand
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Literal" Common.integer Operand.Literal (\x -> case x of Operand.Literal y -> Just y; _ -> Nothing),
      Arm.payload "OfSource" Measure.codec Operand.OfSource (\x -> case x of Operand.OfSource y -> Just y; _ -> Nothing),
      Arm.payload "OfSourceCounters" CounterName.codec Operand.OfSourceCounters (\x -> case x of Operand.OfSourceCounters y -> Just y; _ -> Nothing),
      Arm.payload "Own" Measure.codec Operand.Own (\x -> case x of Operand.Own y -> Just y; _ -> Nothing),
      Arm.payload "OfBound" BoundMeasure.codec Operand.OfBound (\x -> case x of Operand.OfBound y -> Just y; _ -> Nothing),
      Arm.payload "AmountInSlot" SlotName.codec Operand.AmountInSlot (\x -> case x of Operand.AmountInSlot y -> Just y; _ -> Nothing),
      Arm.nullary "EnclosingAmount" Operand.EnclosingAmount,
      Arm.payload "OfEachOtherCandidate" OtherCandidates.codec Operand.OfEachOtherCandidate (\x -> case x of Operand.OfEachOtherCandidate y -> Just y; _ -> Nothing),
      Arm.payload "Yours" PlayerMeasure.codec Operand.Yours (\x -> case x of Operand.Yours y -> Just y; _ -> Nothing),
      Arm.nullary "ChosenNumber" Operand.ChosenNumber,
      Arm.nullary "ChosenYear" Operand.ChosenYear
    ]

tagOf :: Operand.Operand -> String
tagOf x = case x of
  Operand.Literal {} -> "Literal"
  Operand.OfSource {} -> "OfSource"
  Operand.OfSourceCounters {} -> "OfSourceCounters"
  Operand.Own {} -> "Own"
  Operand.OfBound {} -> "OfBound"
  Operand.AmountInSlot {} -> "AmountInSlot"
  Operand.EnclosingAmount {} -> "EnclosingAmount"
  Operand.OfEachOtherCandidate {} -> "OfEachOtherCandidate"
  Operand.Yours {} -> "Yours"
  Operand.ChosenNumber {} -> "ChosenNumber"
  Operand.ChosenYear {} -> "ChosenYear"
