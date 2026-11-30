{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.Measures where

import qualified Data.Data as Data
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Operand as Operand

-- | The payload of Parun.Types.Filter's Measures atom: the candidate's measure
-- relates thus to the operand.
data Measures = MkMeasures
  { measure :: Measure.Measure,
    comparison :: Comparison.Comparison,
    operand :: Operand.Operand
  }
  deriving (Data.Data, Eq, Ord, Show)
