{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.ArrivalEnd where

import qualified Data.Data as Data
import qualified Parun.Types.LibraryPosition as LibraryPosition

-- | Where in its owner's pile a card put there arrives.
data ArrivalEnd
  = -- | CR 401.2: a stated end of a library.
    IntoLibrary LibraryPosition.LibraryPosition
  | -- | CR 404.1: the top of a graveyard.
    OntoGraveyard
  deriving (Data.Data, Eq, Ord, Show)
