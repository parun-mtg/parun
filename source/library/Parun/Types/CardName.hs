{-# LANGUAGE Safe #-}

module Parun.Types.CardName where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Text as Text

-- | A card's printed name ("Goblin Piker"), as a registry is asked for it.
--
-- Not a Parun.Slug: slugifying a name is a registry's business.
newtype CardName = MkCardName
  { unwrap :: Text.Text
  }
  deriving (Eq, Ord, Show)

-- A RENDERING of several names as one string, and never a name an object has:
-- every rules question about a name goes through
-- Parun.Types.ProjectedCharacteristics.names (CR 709.4a).
--
-- Unspaced, which Parun.Slug.fromText slugifies as it does the printed "Wax //
-- Wane".
join :: NonEmpty.NonEmpty CardName -> CardName
join names = MkCardName (Text.intercalate (Text.pack "//") (fmap unwrap (NonEmpty.toList names)))
