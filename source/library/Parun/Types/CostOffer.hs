{-# LANGUAGE Safe #-}

module Parun.Types.CostOffer where

import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator

-- | CR 601.2b: what offered a candidate cost, as a scenario's cast names it
-- where the mana alone leaves two.
data CostOffer
  = -- | CR 702: a keyword ability the designator names.
    ByKeyword (KeywordDesignator.KeywordDesignator Keyword.Keyword)
  | -- | CR 118.9: no keyword ability -- the printed cost, a printed alternative, or an effect's.
    ByNoKeyword
  | -- | CR 603.7g: a card's own permission creating a delayed ability, never ByNoKeyword's.
    Arming
  deriving (Eq, Ord, Show)
