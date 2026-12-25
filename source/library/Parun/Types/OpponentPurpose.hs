{-# LANGUAGE Safe #-}

module Parun.Types.OpponentPurpose where

import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.SlotName as SlotName

-- | What a Prompt.ChooseOpponent's answer is for, which tells two of one
-- object's apart.
data OpponentPurpose
  = -- | CR 601.7a / 602.3a: the opponent who announces this target slot's targets (Volcanic Offering asks twice).
    Announces SlotName.SlotName
  | -- | CR 702.174a: the opponent recorded under this key, one gift instance's promise.
    Records PlayerChoice.PlayerChoice
  deriving (Eq, Ord, Show)
