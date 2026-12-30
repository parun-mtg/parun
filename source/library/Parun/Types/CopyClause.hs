{-# LANGUAGE Safe #-}

module Parun.Types.CopyClause where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.WithCounters as WithCounters

-- | CR 707.9: one part of a copy effect's "except ..." clause: the
-- characteristics it modifies and the counters it adds, applied always or only
-- if a condition holds (CR 707.9f).
--
-- A condition is judged against the permanent as the copy effect would make it
-- with only the unconditional parts applied; Parun.Engine.Binding.copiedObject
-- names the object copied.
data CopyClause ability = MkCopyClause
  { -- | CR 707.9f: Nothing for a part that always applies.
    condition :: Maybe Condition.Condition,
    -- | CR 707.9a / 707.9b: modifications written into the copiable values.
    exceptions :: [CopyException.CopyException Integer ability],
    -- | CR 707.9e: it also enters with these counters; an amount may read Binding.copiedObject.
    --
    -- Placed through Parun.Engine.Event's addCopyExceptionCounters, so
    -- CR 614.16 sees it, and only where the copy is actually made. A later copy
    -- effect on the same entry takes them back
    -- (data/scenarios/copy/cr-707-9e-a-copy-effect-applied-after-altered-ego-s-takes-back-its.json).
    counters :: Maybe WithCounters.WithCounters,
    -- | CR 707.9e / 122.1: it also enters with the copied permanent's counters, read at the copy.
    copiedCounters :: Bool
  }
  deriving (Eq, Ord, Show)
