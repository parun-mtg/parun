{-# LANGUAGE Safe #-}

module Parun.Types.SkipWindow where

import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.TurnKind as TurnKind

-- | CR 500.11 / 614.10: what a skip names, and what is about to begin. The two
-- are compared by equality, but a skip of any turn takes an extra one too.
data SkipWindow
  = -- | A step or phase of the turn (CR 500.1).
    PartOfTurn PhaseSelector.PhaseSelector
  | -- | The whole turn, of the kind named (CR 500.11).
    WholeTurn TurnKind.TurnKind
  deriving (Eq, Ord, Show)
