{-# LANGUAGE Safe #-}

-- | A face of the object a card sheet reads, which the sheet draws as a card
-- of its own beside the others (Parun.Web.Card's sheet).
module Parun.Web.Side where

import qualified Data.Text as Text
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Face as Face

-- | How a face stands to the object now.
data Standing
  = -- | The object has it, or is read by its name.
    MkCurrent
  | -- | A face printed on the card the object doesn't have now.
    MkOther
  | -- | A Room's door the object has locked (CR 709.5).
    MkLocked
  | -- | A card merged under the object (CR 731.2).
    MkMerged
  deriving (Eq, Show)

data Side = MkSide
  { -- | Its name; empty where it has none to show.
    name :: Text.Text,
    -- | The printed face, where card data prints one.
    face :: Maybe (Face.Face Card.Card),
    standing :: Standing,
    -- | Its Oracle text, a line each, as Parun.Web.Card's oracle words it.
    text :: [Text.Text]
  }
  deriving (Eq, Show)
