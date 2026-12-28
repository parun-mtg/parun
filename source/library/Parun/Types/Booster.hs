{-# LANGUAGE Safe #-}

module Parun.Types.Booster where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified Parun.Types.BoosterLayout as BoosterLayout
import qualified Parun.Types.BoosterSheet as BoosterSheet
import qualified Parun.Types.Rarity as Rarity

-- | What a set's boosters hold, as a file of data/boosters says it.
data Booster = MkBooster
  { -- | The set's name.
    name :: Text.Text,
    -- | The day it came out, as MTGJSON writes it (2025-04-11).
    releaseDate :: Text.Text,
    layouts :: NonEmpty.NonEmpty BoosterLayout.BoosterLayout,
    -- | By the names the layouts give them.
    sheets :: Map.Map Text.Text BoosterSheet.BoosterSheet,
    -- | Each printing on a sheet, by set code and then collector number.
    rarities :: Map.Map Text.Text (Map.Map Text.Text Rarity.Rarity)
  }
  deriving (Eq, Show)
