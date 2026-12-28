{-# LANGUAGE Safe #-}

module Parun.Types.BoosterSheet where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural

-- | Printings a booster's cards are drawn from.
data BoosterSheet = MkBoosterSheet
  { -- | Whether a booster drawing enough of it holds a card of every colour
    -- (Parun.Play.Booster.balance).
    balanced :: Bool,
    -- | How often each printing comes, against the sheet's others, by set code
    -- and then collector number (Parun.Types.PrintingTable.printings).
    cards :: Map.Map Text.Text (Map.Map Text.Text Natural.Natural)
  }
  deriving (Eq, Show)
