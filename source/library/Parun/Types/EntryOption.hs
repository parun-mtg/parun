{-# LANGUAGE Safe #-}

module Parun.Types.EntryOption where

import qualified Data.Set as Set
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SetPowerToughness as SetPowerToughness
import qualified Parun.Types.Subtype as Subtype

-- | CR 208.2b / 614.1c: one of the shapes an "as this creature enters, it
-- becomes your choice of ..." ability offers.
--
-- The keywords, abilities, subtypes and card types are added to the object's
-- copiable snapshot, never assigned over it (Primal Plasma's and Catch of the
-- Day's rulings). P/T is set instead (CR 707.2).
data EntryOption ability = MkEntryOption
  { -- | CR 208.2b: the base power and toughness, Nothing for an option that says neither.
    size :: Maybe (SetPowerToughness.SetPowerToughness Integer),
    keywords :: Set.Set Keyword.Keyword,
    -- | CR 614.1c: the abilities it gains, a repeat of one it has standing beside it.
    abilities :: [ability],
    subtypes :: Set.Set Subtype.Subtype,
    cardTypes :: Set.Set CardType.CardType
  }
  deriving (Eq, Ord, Show)
