{-# LANGUAGE Safe #-}

module Parun.Types.Operand where

import qualified Parun.Types.BoundMeasure as BoundMeasure
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.OtherCandidates as OtherCandidates
import qualified Parun.Types.PlayerMeasure as PlayerMeasure
import qualified Parun.Types.SlotName as SlotName

-- | What a comparison compares the candidate's measure, or its count of
-- counters, against. Every arm but Literal and Own is answered off
-- Parun.Engine.Filter.Context, so where it may be written is a position
-- question (Parun.FilterPositionLintSpec).
data Operand
  = -- | A printed number.
    Literal Integer
  | -- | CR 113.7: the source's measure.
    OfSource Measure.Measure
  | -- | CR 122.1: how many counters of this name the source has.
    OfSourceCounters CounterName.CounterName
  | -- | CR 208.1: the candidate's own other measure.
    Own Measure.Measure
  | -- | CR 608.2c: a measure of the one object an earlier clause bound at a slot.
    OfBound BoundMeasure.BoundMeasure
  | -- | CR 608.2c: a number an earlier clause bound at a slot.
    AmountInSlot SlotName.SlotName
  | -- | CR 202.3 / 601.2c: the @amount@ the enclosing position names, as a target slot does.
    EnclosingAmount
  | -- | CR 608.2d: a measure of every other candidate the enclosing position offers.
    OfEachOtherCandidate OtherCandidates.OtherCandidates
  | -- | CR 109.5: a number "you" have, your counters of a kind or your life total.
    Yours PlayerMeasure.PlayerMeasure
  | -- | CR 607.2d: the number the source chose.
    ChosenNumber
  | -- | The year chosen for the source as its deck's commander (Printing.chosenYear).
    ChosenYear
  deriving (Eq, Ord, Show)
