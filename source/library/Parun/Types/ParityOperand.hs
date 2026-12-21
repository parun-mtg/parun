{-# LANGUAGE Safe #-}

module Parun.Types.ParityOperand where

import qualified Parun.Types.Parity as Parity

-- | Which parity Filter.MeasureParity asks the candidate's measure for.
data ParityOperand
  = -- | A printed parity: Void Winnower's "even mana values".
    Printed Parity.Parity
  | -- | CR 607.2d: the parity of the number the source last chose (Gollum, Riddle Master's "the chosen quality").
    ChosenParity
  deriving (Eq, Ord, Show)
