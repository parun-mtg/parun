{-# LANGUAGE Safe #-}

module Parun.Types.DeckOptions where

import qualified Parun.Types.DeckOption as DeckOption

-- | The options a card's player chooses among as they build their deck.
data DeckOptions card = MkDeckOptions
  { -- | Whether exactly one is chosen, rather than any number of them.
    exactlyOne :: Bool,
    -- | In printed order, each with a name of its own.
    options :: [DeckOption.DeckOption card]
  }
  deriving (Eq, Ord, Show)
