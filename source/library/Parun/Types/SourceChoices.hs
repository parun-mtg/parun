{-# LANGUAGE Safe #-}

module Parun.Types.SourceChoices where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChosenSubtype as ChosenSubtype
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintedQuality as PrintedQuality

-- | CR 607.2d: what a source had chosen, as a stored effect bakes it when it
-- begins (CR 608.2h, Parun.Types.ActivePlayerEffect.choices).
data SourceChoices = MkSourceChoices
  { -- | CR 201.4: the chosen card names, keyed by who chose each.
    names :: Map.Map PlayerId.PlayerId (Set.Set CardName.CardName),
    -- | CR 105.2: the chosen colours.
    colors :: Set.Set Color.Color,
    -- | CR 205.3: the chosen subtypes, each with its chooser, in the order chosen.
    subtype :: Maybe (NonEmpty.NonEmpty ChosenSubtype.ChosenSubtype),
    -- | CR 205.2a: the chosen card types, in the order chosen.
    cardType :: Maybe (NonEmpty.NonEmpty CardType.CardType),
    -- | CR 607.2d: the numbers chosen, the last one newest.
    number :: Maybe (NonEmpty.NonEmpty Natural.Natural),
    -- | CR 607.2d: ObjectChoices.printed.
    printed :: Map.Map PrintedQuality.PrintedQuality Text.Text,
    -- | CR 607.5: the acquisition of the source's abilities these belong to.
    acquisition :: Acquisition.Acquisition,
    -- | CR 603.7 / 608.2c: the resolution whose entrants alone are read; Nothing reads all.
    resolution :: Maybe ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
