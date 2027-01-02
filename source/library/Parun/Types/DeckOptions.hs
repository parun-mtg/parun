{-# LANGUAGE Safe #-}

module Parun.Types.DeckOptions where

import qualified Parun.Types.DeckChoice as DeckChoice

-- | What a card's player chooses for it as they build their deck.
data DeckOptions card = MkDeckOptions
  { -- | Whether they give it a name of its own, one no card has.
    newName :: Bool,
    -- | In printed order.
    choices :: [DeckChoice.DeckChoice card]
  }
  deriving (Eq, Ord, Show)
