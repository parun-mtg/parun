{-# LANGUAGE Safe #-}

module Parun.Types.KeywordCostRestriction where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.KeywordCostPart as KeywordCostPart

-- | CR 101.2: one printed KEYWORD COST PROHIBITION, an effect saying a creature
-- can't pay part of a CR 702 keyword's cost: "can't crew Vehicles" (CR
-- 702.122d) or "can't be beamed up" (CR 702.196b). A continuous effect outside
-- the layer system (CR 613.11), so not a Parun.Types.Modification, and gathered
-- LIVE from the battlefield on every read.
--
-- THE KEYWORD'S COST ALONE. The same Parun.Types.CostComponent is printable
-- outside one (data/cards/synthetic-crewed-battery.json, Meloku the Clouded
-- Mirror), so the narrowing is made where the KEYWORD is known:
-- Parun.Engine.Keyword and Parun.Engine.Cost's keyword candidates are the only
-- minters of Parun.Types.Filter's CantPayKeywordCost atom.
--
-- Open-half card data: Parun.Engine.KeywordCostRestriction is the only rules
-- module that may interpret it, and it answers a set of ids.
data KeywordCostRestriction = MkKeywordCostRestriction
  { -- | Which keyword's cost the creatures can't pay part of.
    part :: KeywordCostPart.KeywordCostPart,
    -- | Which creatures are prohibited. An Affected, not a bare ObjectId,
    -- so the set is re-derived every time it is asked -- CR 611.3a's static
    -- effect is not locked in, which is what Revoke Privileges' set shows as the
    -- Aura moves.
    affected :: Affected.Affected
  }
  deriving (Eq, Ord, Show)
