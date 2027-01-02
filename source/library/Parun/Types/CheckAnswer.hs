{-# LANGUAGE Safe #-}

module Parun.Types.CheckAnswer where

import qualified Data.Set as Set
import qualified Parun.Types.CommandZoneDecision as CommandZoneDecision
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 101.4b: what a player later in turn order is told an earlier one answered
-- in the same state-based action check (CR 704.3).
data CheckAnswer
  = -- | CR 704.5j: the legend kept, and the ones of its name that go; or a limited player's commanders.
    KeptLegend ObjectId.ObjectId (Set.Set ObjectId.ObjectId)
  | -- | CR 310.11: the battle, and the protector chosen for it.
    ChoseProtector ObjectId.ObjectId PlayerId.PlayerId
  | -- | CR 903.9a: the commander, and whether it goes to the command zone.
    AnsweredCommander ObjectId.ObjectId CommandZoneDecision.CommandZoneDecision
  deriving (Eq, Ord, Show)
