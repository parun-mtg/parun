{-# LANGUAGE Safe #-}

module Parun.Types.DeckChoice where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.DeckOption as DeckOption
import qualified Parun.Types.OptionList as OptionList

-- | One set of options a card's player chooses among as they build their deck,
-- and how many of them.
data DeckChoice card = MkDeckChoice
  { fewest :: Natural.Natural,
    -- | Nothing for as many as there are.
    atMost :: Maybe Natural.Natural,
    -- | Whose members are options too, after those listed.
    every :: Maybe OptionList.OptionList,
    -- | In printed order, each with a name no other option of the card has.
    options :: [DeckOption.DeckOption card]
  }
  deriving (Eq, Ord, Show)
