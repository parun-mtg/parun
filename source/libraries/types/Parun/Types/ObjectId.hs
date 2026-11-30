{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.ObjectId where

import qualified Data.Data as Data
import qualified Numeric.Natural as Natural

newtype ObjectId = MkObjectId
  { unwrap :: Natural.Natural
  }
  deriving (Data.Data, Eq, Ord, Show)
