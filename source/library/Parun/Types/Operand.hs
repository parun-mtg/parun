{-# LANGUAGE Safe #-}

module Parun.Types.Operand where

import qualified Parun.Types.BoundMeasure as BoundMeasure
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.OtherCandidates as OtherCandidates
import qualified Parun.Types.PlayerMeasure as PlayerMeasure
import qualified Parun.Types.SlotName as SlotName

-- | What a Parun.Types.Measures comparison compares the candidate's measure
-- against, and a Filter.HasCounters one its count of counters. Literal and Own need nothing beyond the candidate; every other arm is
-- answered off Parun.Engine.Filter.Context, so where it may be written is a
-- position question (Parun.FilterPositionLintSpec).
data Operand
  = -- | A printed number.
    Literal Integer
  | -- | CR 113.7: the source's measure (CR 702.134a's mentor).
    OfSource Measure.Measure
  | -- | CR 122.1: how many counters of this name the source has (Chalice of the Void).
    OfSourceCounters CounterName.CounterName
  | -- | CR 208.1: the candidate's own other measure.
    Own Measure.Measure
  | -- | CR 608.2c: a measure of the one object an earlier clause bound at a slot.
    OfBound BoundMeasure.BoundMeasure
  | -- | CR 608.2c: a number an earlier clause bound at a slot.
    AmountInSlot SlotName.SlotName
  | -- | CR 202.3 / 601.2c: the amount the enclosing target slot, conjure
    -- reference, combat restriction, static ability's affected set, free-cast
    -- grant, cast permission or enter-as-copy offer names (Parun.Types.TargetSlot's,
    -- Parun.Types.FromReference's, Parun.Types.AffectedUnless's,
    -- Parun.Types.Affected's MatchingOffBattlefield's,
    -- Parun.Types.FreeCast's, Parun.Types.CastFromZone's and
    -- Parun.Types.AsCopy's @amount@).
    EnclosingAmount
  | -- | CR 608.2d: a measure of every other candidate the enclosing position offers, within a scope (Crackling Doom).
    OfEachOtherCandidate OtherCandidates.OtherCandidates
  | -- | CR 109.5: a number "you" have, your counters of a kind (Mizzix of the Izmagnus) or your life total (Blazing Hope).
    Yours PlayerMeasure.PlayerMeasure
  | -- | CR 607.2d: the number the source chose (Fluros of Myra's Marvels).
    ChosenNumber
  deriving (Eq, Ord, Show)
