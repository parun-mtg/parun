{-# LANGUAGE Safe #-}

module Parun.Types.DamagePrevented where

import qualified Data.Map as Map
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Recipient as Recipient

-- | CR 615.1: how much damage a prevention shield stopped, what would have
-- dealt each part of it, who each part was headed for, and WHICH prevention
-- effect stopped it.
--
-- `by` is the applying instance's CR 614.5 identity, which CR 615.13's
-- "prevented THIS WAY" compares against.
--
-- `amounts` is CR 615.13's one application, PER SOURCE (CR 120.1) and then PER
-- RECIPIENT: the rule counts one prevention however many simultaneous events
-- and sources it was applied to, so this event is recorded once and carries the
-- whole map.
data DamagePrevented = MkDamagePrevented
  { by :: CandidateId.CandidateId,
    amounts :: Map.Map ObjectId.ObjectId (Map.Map Recipient.Recipient Natural.Natural)
  }
  deriving (Eq, Ord, Show)
