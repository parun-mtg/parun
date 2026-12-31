{-# LANGUAGE Safe #-}

module Parun.Types.NameSource where

import qualified Parun.Types.CardName as CardName

-- | Where the name Parun.Types.Modification's SetName gives comes from.
data NameSource
  = -- | CR 612.8: the name the card prints.
    Printed CardName.CardName
  | -- | CR 607.2d: the last name chosen for the effect's source, ObjectChoices.names.
    Chosen
  | -- | CR 201.2b: no name at all (Fear of Forgetting Names).
    Nameless
  deriving (Eq, Ord, Show)
