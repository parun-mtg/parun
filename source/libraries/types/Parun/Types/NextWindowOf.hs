{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.NextWindowOf where

import qualified Data.Data as Data
import qualified Parun.Types.NextWindow as NextWindow
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 611.2a: the payload of Parun.Types.Duration's DuringNextOf arm: which
-- window, of whose turn.
data NextWindowOf = MkNextWindowOf
  { window :: NextWindow.NextWindow,
    player :: PlayerRef.PlayerRef
  }
  deriving (Data.Data, Eq, Ord, Show)
