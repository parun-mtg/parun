{-# LANGUAGE Safe #-}

module Parun.Types.AlsoCommander where

import qualified Data.Set as Set
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Subtype as Subtype

-- | Which cards can be a deck's other commander beside the card saying so: one
-- with any of these subtypes or any of these names.
--
-- docs/decisions/which-cards-a-tomik-card-means.md.
data AlsoCommander = MkAlsoCommander
  { -- | CR 205.3: "a Ral card".
    subtypes :: Set.Set Subtype.Subtype,
    -- | CR 201.2: a character no subtype names, by the names of its cards.
    names :: Set.Set CardName.CardName
  }
  deriving (Eq, Ord, Show)
