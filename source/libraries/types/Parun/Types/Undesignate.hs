{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.Undesignate where

import qualified Data.Data as Data
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.ObjectRef as ObjectRef

-- | CR 701.60a and CR 723.3b: the named permanents lose this designation.
data Undesignate = MkUndesignate
  { designation :: Designation.Designation,
    ref :: ObjectRef.ObjectRef
  }
  deriving (Data.Data, Eq, Ord, Show)
