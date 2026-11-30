{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.ManaCost where

import qualified Data.Data as Data
import qualified Parun.Types.ManaSymbol as ManaSymbol

-- | A list, never fixed arity: fixed arity is the recurring root cause behind the
-- shapes that later need rewriting (see the design doc, section 2.11).
newtype ManaCost = MkManaCost
  { unwrap :: [ManaSymbol.ManaSymbol]
  }
  deriving (Data.Data, Eq, Ord, Show)
