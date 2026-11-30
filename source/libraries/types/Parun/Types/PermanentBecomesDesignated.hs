{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.PermanentBecomesDesignated where

import qualified Data.Data as Data
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 603.2 over a CR 701's designation: which designation is gained, and which
-- permanents gaining it fire the ability.
data PermanentBecomesDesignated = MkPermanentBecomesDesignated
  { designation :: Designation.Designation,
    filter :: Filter.Filter Keyword.Keyword
  }
  deriving (Data.Data, Eq, Ord, Show)
