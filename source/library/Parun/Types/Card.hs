{-# LANGUAGE Safe #-}

-- | CR 108.2: a card. Its printed characteristics live on its FACES.
--
-- The knot is tied here rather than in Parun.Types.Face so that a
-- token-defining effect keeps naming a whole card (CR 707.8a).
module Parun.Types.Card where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Text as Text
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Layout as Layout

data Card = MkCard
  { -- | CR 709-723: how this card's faces combine; Normal for every card with exactly one face.
    layout :: Layout.Layout,
    -- | CR 709.2 / 716.2c: one CARD's faces, in printed order.
    --
    -- Positional rules read that order (CR 709.5, CR 710.1a, CR 712.6a), though
    -- a face is REFERRED to by name.
    faces :: NonEmpty.NonEmpty (Face.Face Card),
    -- | A synthetic test card, outside the Oracle card reference; the rules never read this.
    synthetic :: Bool,
    -- | Whether its only paper printings are silver-bordered or acorn-stamped.
    --
    -- (docs/decisions/which-cards-are-un-cards.md, script/ingest/un-cards.jq)
    unCard :: Bool,
    -- | What tells this card from another of its name or file slug, in its key's brackets, an un-set's by the letter of its collector number; the rules never read this.
    variant :: Maybe Text.Text
  }
  deriving (Eq, Ord, Show)
