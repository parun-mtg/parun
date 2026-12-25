{-# LANGUAGE Safe #-}

module Parun.Types.Undesignate where

import qualified Parun.Types.LosableDesignation as LosableDesignation
import qualified Parun.Types.ObjectRef as ObjectRef

-- | CR 701.60a, CR 723.3b and CR 701.15b: the named permanents lose this designation.
data Undesignate = MkUndesignate
  { designation :: LosableDesignation.LosableDesignation,
    ref :: ObjectRef.ObjectRef
  }
  deriving (Eq, Ord, Show)
