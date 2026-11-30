{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.PlayerId where

import qualified Data.Data as Data
import qualified Numeric.Natural as Natural

newtype PlayerId = MkPlayerId
  { unwrap :: Natural.Natural
  }
  deriving (Data.Data, Eq, Ord, Show)
