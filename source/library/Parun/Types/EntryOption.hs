{-# LANGUAGE Safe #-}

module Parun.Types.EntryOption where

import qualified Data.Set as Set
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Subtype as Subtype

-- | CR 208.2b / 614.1c: one of the shapes an "as this creature enters, it
-- becomes your choice of ..." ability offers.
--
-- The keywords, subtypes and card types are unioned into the object's copiable
-- snapshot, never assigned over it (Primal Plasma's ruling). P/T is set instead
-- (CR 707.2).
data EntryOption = MkEntryOption
  { power :: Integer,
    toughness :: Integer,
    keywords :: Set.Set Keyword.Keyword,
    subtypes :: Set.Set Subtype.Subtype,
    cardTypes :: Set.Set CardType.CardType
  }
  deriving (Eq, Ord, Show)
