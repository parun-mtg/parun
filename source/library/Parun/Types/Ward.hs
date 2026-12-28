{-# LANGUAGE Safe #-}

module Parun.Types.Ward where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.KeywordCount as KeywordCount

-- | The payload of Parun.Types.Keyword's Ward arm: CR 702.21a's cost, plus CR
-- 702.21b's X as a second field on it.
--
-- PARAMETRIC in the keyword, Parun.Types.Cycling's reason: the cost can name a
-- Keyword and Keyword names THIS. Only @Ward Keyword.Keyword@ is ever written.
data Ward keyword = MkWard
  { -- | CR 702.21a's [cost]. Raffine, Scheming Seer's is {1}, Auntie Ool,
    -- Cursewretch's is a blight. With @perEach@ set this is the cost of ONE of
    -- the things counted, so ward {X} writes {1} here.
    --
    -- A choice of whole costs in printed order, Parun.Types.CostChoice's shape:
    -- Titania, Rugged Rumbler's "Ward--Discard a card or pay {2}" is two, every
    -- other ward one. Not a CostChoice, which is monomorphic in the keyword.
    cost :: NonEmpty.NonEmpty (Cost.Cost keyword),
    -- | CR 702.21b's X, as a multiplier on the cost above: ward {X} is X copies
    -- of {1} (CR 107.4b), evaluated as the ability RESOLVES
    -- (Parun.Engine.Resolve.Effect.payGatePaidBy). It cannot ride Cost's own
    -- {X}, whose value is fixed at CR 601.2b's announcement. Nothing for a ward
    -- whose cost is a printed number.
    --
    -- A Parun.Types.KeywordCount and NOT a Quantity: Quantity names Keyword,
    -- and Keyword names this.
    --
    -- The "CR 702.21b" scenarios under data/scenarios/ prove the
    -- resolution-time read.
    perEach :: Maybe (KeywordCount.KeywordCount keyword)
  }
  deriving (Eq, Ord, Show)
