{-# LANGUAGE Safe #-}

module Parun.Types.InsteadCost where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost

-- | CR 118.9: the cost an offer has its spell pay "rather than its mana cost"
-- (Parun.Types.CastOffer's payingInstead).
data InsteadCost
  = -- | CR 118.9: a cost the offer states (miracle's, madness's).
    Stated (Cost.Cost Keyword.Keyword)
  | -- | CR 118.7: the mana cost of the face being cast, reduced by this amount
    -- (Parun.Types.KeywordCost's arm of the same name).
    ManaCostReducedBy ManaCost.ManaCost
  | -- | CR 702.62a: the offered card's own suspend cost (The Face of Boe).
    SuspendCost
  deriving (Eq, Ord, Show)
