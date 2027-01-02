{-# LANGUAGE Safe #-}

module Parun.Types.DeckChoice where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.DeckOption as DeckOption

-- | One set of options a card's player chooses among as they build their deck,
-- and how many of them.
data DeckChoice card = MkDeckChoice
  { fewest :: Natural.Natural,
    -- | Nothing for as many as there are.
    atMost :: Maybe Natural.Natural,
    -- | Whether each creature type (CR 205.3m) is an option too, after those listed.
    creatureTypes :: Bool,
    -- | In printed order, each with a name no other option of the card has.
    options :: [DeckOption.DeckOption card]
  }
  deriving (Eq, Ord, Show)
