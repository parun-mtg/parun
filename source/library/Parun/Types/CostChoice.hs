{-# LANGUAGE Safe #-}

module Parun.Types.CostChoice where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword

-- | CR 118.8 / 601.2b: one printed additional cost whose payment offers the
-- payer a CHOICE -- Caustic Exhale's "behold a Dragon or pay {1}". Also CR
-- 118.12's resolution-time cost (Parun.Types.PayGate.cost), and a choice
-- printed inside an activation cost (Parun.Types.ActivatedAbility.costChoices,
-- CR 602.2b).
--
-- A list of whole Costs and not of components, because a branch can be MANA,
-- which CR 601.2f keeps apart from the non-mana components.
--
-- The choice is an announcement (CR 601.2b), not a payment (CR 601.2h):
-- Parun.Engine.Cost.candidateCostsGiven offers one candidate cost per option,
-- so the total CR 601.2f locks in is already settled. An option the board
-- cannot pay is not offered (CR 118.3).
--
-- NONEMPTY because a choice with no options would be CR 118.6's unpayable cost
-- written by accident. As an additional cost, one option is mandatory and
-- belongs here only when it pays MANA, which CastingCosts.additionalCosts has
-- no part for -- Water Whip's waterbend {5} -- and Parun.CardSpec holds a card
-- to that. A gate's one option is its whole cost.
--
-- The options are in PRINTED order, which Prompt.ChooseCost offers them in.
newtype CostChoice = MkCostChoice
  { unwrap :: NonEmpty.NonEmpty (Cost.Cost Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)
