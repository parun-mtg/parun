{-# LANGUAGE Safe #-}

module Parun.Types.ManaCost where

import qualified Parun.Types.ManaSymbol as ManaSymbol

newtype ManaCost = MkManaCost
  { unwrap :: [ManaSymbol.ManaSymbol]
  }
  deriving (Eq, Ord, Show)
