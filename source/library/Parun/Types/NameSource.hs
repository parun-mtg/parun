{-# LANGUAGE Safe #-}

module Parun.Types.NameSource where

import qualified Parun.Types.CardName as CardName

-- | Where the name Parun.Types.Modification's SetName gives comes from.
data NameSource
  = -- | CR 612.8: the name the card prints (Witness Protection).
    Printed CardName.CardName
  | -- | CR 607.2d: the last name chosen for the effect's source, ObjectChoices.names (Psychic Paper).
    Chosen
  deriving (Eq, Ord, Show)
