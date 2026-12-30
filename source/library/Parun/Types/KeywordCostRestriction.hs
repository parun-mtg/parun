{-# LANGUAGE Safe #-}

module Parun.Types.KeywordCostRestriction where

import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.KeywordCostPart as KeywordCostPart

-- | CR 101.2: one effect saying a creature can't pay part of a CR 702 keyword's
-- cost. A continuous effect outside the layer system (CR 613.11), gathered LIVE
-- from the battlefield on every read.
--
-- THE KEYWORD'S COST ALONE. The same Parun.Types.CostComponent is printable
-- outside one (data/cards/synthetic-crewed-battery.json), so
-- Parun.Engine.Keyword and Parun.Engine.Cost's keyword candidates are the only
-- minters of Parun.Types.Filter's CantPayKeywordCost atom.
--
-- Open-half card data: Parun.Engine.KeywordCostRestriction is the only rules
-- module that may interpret it, and it answers a set of ids.
data KeywordCostRestriction = MkKeywordCostRestriction
  { -- | Which keyword's cost the creatures can't pay part of.
    part :: KeywordCostPart.KeywordCostPart,
    -- | Which creatures are prohibited, re-derived every time it is asked (CR 611.3a).
    affected :: Affected.Affected
  }
  deriving (Eq, Ord, Show)
