{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.BecameDesignated where

import qualified Data.Data as Data
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.ObjectId as ObjectId

-- | CR 701's designations: which one a permanent gained, and which permanent.
data BecameDesignated = MkBecameDesignated
  { designation :: Designation.Designation,
    object :: ObjectId.ObjectId
  }
  deriving (Data.Data, Eq, Ord, Show)
