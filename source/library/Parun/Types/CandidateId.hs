{-# LANGUAGE Safe #-}

module Parun.Types.CandidateId where

import qualified Parun.Types.FloatingCandidate as FloatingCandidate
import qualified Parun.Types.PermanentCandidate as PermanentCandidate

-- | CR 614.5's identity: what counts as one replacement effect for the rule
-- that an effect gets only one opportunity to affect an event, without which
-- Hardened Scales and Corpsejack Menace re-fire on each other's output forever.
--
-- A permanent's static replacement ability is identified by (source, effect
-- value, ordinal among equals), not (source, list index), which would break CR
-- 616.2: a Clone applies its own `EntryR AsCopy` at index 0, replacing its
-- copiable snapshot with a Primal Plasma's, whose `EntryR (ChoiceOf ...)` is
-- then also index 0. The ordinal is what CR 702.136b needs, and counts only
-- rows equal in (source, effect), so gaining and losing whole abilities never
-- renumbers a surviving one. Parun.Engine.Replacement.collect assigns it.
--
-- A copied row equal to one the object had before the copy is told from it by
-- Parun.Engine.Event.Step.spentUnlessCopied, not here.
--
-- A floating replacement is identified by (source, timestamp): the counter is
-- monotone, so two Fogs are two instances even from one source object.
data CandidateId
  = OfPermanent PermanentCandidate.PermanentCandidate
  | OfFloating FloatingCandidate.FloatingCandidate
  deriving (Eq, Ord, Show)
