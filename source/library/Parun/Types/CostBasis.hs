{-# LANGUAGE Safe #-}

module Parun.Types.CostBasis where

import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.SlotName as SlotName

-- | CR 118.6's "a cost ... based on the mana cost of an object": the mana part
-- of a Parun.Types.PayGate's cost, described rather than printed, as in Flash's
-- "unless you pay its mana cost reduced by {2}".
--
-- The gate's own Parun.Types.Cost then states no mana part; Parun.CardSpec's
-- cardCostBasisStatesMana holds the corpus to it.
--
-- A slot and not a whole Parun.Types.ObjectRef: a slot holding two names no one
-- cost, which is why Parun.Engine.Resolve reports the read at SlotArity.One.
--
-- Settled as the gate is offered (CR 118.12), through
-- Parun.Engine.CostAdjustments.reducedManaCost.
data CostBasis = MkCostBasis
  { -- | The object whose mana cost this is, by the slot an earlier clause bound
    -- it at (CR 400.7j) -- Flash's "it" is the creature its first clause put
    -- onto the battlefield.
    --
    -- Read through the projection (CR 613, CR 707.2), so a copy owes the COPIED
    -- mana cost: data/scenarios/cost's "CR 707.2: a Clone put onto the
    -- battlefield by Flash" case proves it.
    --
    -- An object with no mana cost -- a land (CR 202.1b) -- leaves the gate
    -- unpayable (CR 118.6). So does a slot naming nothing.
    slot :: SlotName.SlotName,
    -- | CR 118.7's reduction applied to that mana cost -- Flash's {2}, taken off
    -- by Parun.Engine.CostAdjustments.reducedManaCost exactly as every other reduction is
    -- (CR 118.7a-g).
    --
    -- Not a Maybe: the empty ManaCost IS {0} (CR 118.5), so "its mana cost"
    -- unreduced has one spelling here rather than two.
    reducedBy :: ManaCost.ManaCost
  }
  deriving (Eq, Ord, Show)
