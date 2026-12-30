{-# LANGUAGE Safe #-}

module Parun.Types.CostChoice where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword

-- | CR 118.8 / 601.2b: one printed additional cost whose payment offers the
-- payer a choice. Also CR 118.12's resolution-time cost
-- (Parun.Types.PayGate.cost), and a choice printed inside an activation cost
-- (CR 602.2b).
--
-- Whole Costs, since an option can be mana. The choice is an announcement
-- (CR 601.2b), not a payment (CR 601.2h), so the total CR 601.2f locks in is
-- already settled. An option the board cannot pay is not offered (CR 118.3).
--
-- As an additional cost, a single option is mandatory and belongs here only
-- when it pays mana (Parun.CardSpec). A gate's one option is its whole cost.
-- The options are in printed order, which Prompt.ChooseCost offers them in.
newtype CostChoice = MkCostChoice
  { unwrap :: NonEmpty.NonEmpty (Cost.Cost Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)
