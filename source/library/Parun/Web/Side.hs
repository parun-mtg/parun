{-# LANGUAGE Safe #-}

-- | A face of the object a card sheet reads, which the sheet draws as a card
-- of its own beside the others (Parun.Web.Card's sheet).
module Parun.Web.Side where

import qualified Data.Text as Text
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Face as Face
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.Rarity as Rarity

-- | A text the reader may have a sheet show.
data View
  = -- | The renderer's wording (Parun.Oracle) of the abilities it has now.
    MkRendered
  | -- | The Oracle text (CR 108.1), which no effect changes.
    MkOracle
  | -- | The words printed on the physical card (ObjectView.printed).
    MkPrinted
  deriving (Bounded, Enum, Eq, Show)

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
  | -- | A face of the physical card, whatever the object is now.
    MkOnCard
  deriving (Eq, Show)

data Side = MkSide
  { -- | Its name; empty where it has none to show.
    name :: Text.Text,
    -- | The printed face, where card data prints one.
    face :: Maybe (Face.Face Card.Card),
    standing :: Standing,
    -- | What it says in each view (textIn), a line each; Nothing where that
    -- view leaves it out. Each is worked out only when read.
    oracle :: Maybe [Text.Text],
    rendered :: Maybe [Text.Text],
    printed :: Maybe [Text.Text],
    -- | Which printing `printed` is the text of.
    printing :: Maybe PrintingIdentity.PrintingIdentity,
    -- | How rare `printing` is, where that is known.
    rarity :: Maybe Rarity.Rarity,
    -- | The view that says what it is now, before the reader picks one.
    opening :: View,
    -- | Whether the renderer words every ability `rendered` is of.
    whole :: Bool,
    -- | Whether its abilities have changed and the renderer can't word them
    -- all, so `opening` is Oracle text that may be out of date.
    outOfDate :: Bool
  }
  deriving (Eq, Show)

-- | What the side says in the view, where the view has it.
textIn :: View -> Side -> Maybe [Text.Text]
textIn view = case view of
  MkOracle -> oracle
  MkRendered -> rendered
  MkPrinted -> printed
