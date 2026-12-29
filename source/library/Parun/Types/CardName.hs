{-# LANGUAGE Safe #-}

module Parun.Types.CardName where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Text as Text

-- | A card's printed name ("Goblin Piker"), as a registry is asked for it.
--
-- Not a Parun.Slug: a name is what a card calls itself and what a caller types,
-- and slugifying it is a registry's business rather than a caller's. A
-- file-backed registry slugifies to find a path; a map-backed one need not
-- slugify at all.
newtype CardName = MkCardName
  { unwrap :: Text.Text
  }
  deriving (Eq, Ord, Show)

-- A RENDERING of several names as one string, and never a name an object has:
-- every rules question about a name goes through
-- Parun.Types.ProjectedCharacteristics.names (CR 709.4a).
--
-- Unspaced, as data/comprehensive-rules.txt's own Examples write a split
-- card's name ("Fire//Ice"). Parun.Slug.fromText slugifies "Wax//Wane" and the
-- printed "Wax // Wane" alike, so the file name check cannot diverge.
--
-- Here rather than in Parun.Engine.Card because `registry` sits BEFORE
-- `engine` in the layer order and cannot reach it.
join :: NonEmpty.NonEmpty CardName -> CardName
join names = MkCardName (Text.intercalate (Text.pack "//") (fmap unwrap (NonEmpty.toList names)))
