{-# LANGUAGE Safe #-}

module Parun.Types.CostBasis where

import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.SlotName as SlotName

-- | CR 118.6's "a cost ... based on the mana cost of an object": the mana part
-- of a Parun.Types.PayGate's cost, settled as the gate is offered (CR 118.12).
--
-- The gate's own Parun.Types.Cost then states no mana part (Parun.CardSpec's
-- cardCostBasisStatesMana). A slot holding two objects names no one cost.
data CostBasis = MkCostBasis
  { -- | The object whose mana cost this is, by the slot an earlier clause bound it at (CR 400.7j).
    --
    -- Read through the projection (CR 613, CR 707.2), so a copy owes the copied
    -- mana cost
    -- (data/scenarios/cost/cr-707-2-a-clone-put-by-flash-is-bought-at-the-copied-mana-cost.json).
    -- An object with no mana cost (CR 202.1b), or a slot naming nothing, leaves
    -- the gate unpayable (CR 118.6).
    slot :: SlotName.SlotName,
    -- | CR 118.7: what that mana cost is reduced by; the empty ManaCost is no reduction.
    reducedBy :: ManaCost.ManaCost
  }
  deriving (Eq, Ord, Show)
