{-# LANGUAGE Safe #-}

module Parun.Types.DamagePrevented where

import qualified Data.Map as Map
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Recipient as Recipient

-- | CR 615.1: how much damage a prevention effect stopped, per source
-- (CR 120.1) and then per recipient. One application is one event, however many
-- simultaneous events and sources it was applied to (CR 615.13).
--
-- `by` is the applying instance's CR 614.5 identity, which "prevented THIS WAY"
-- compares against.
data DamagePrevented = MkDamagePrevented
  { by :: CandidateId.CandidateId,
    amounts :: Map.Map ObjectId.ObjectId (Map.Map Recipient.Recipient Natural.Natural)
  }
  deriving (Eq, Ord, Show)
