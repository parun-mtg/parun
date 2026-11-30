{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.Decider where

import qualified Data.Data as Data
import qualified Parun.Types.PlayerId as PlayerId

newtype Decider = MkDecider
  { unwrap :: PlayerId.PlayerId
  }
  deriving (Data.Data, Eq, Ord, Show)
