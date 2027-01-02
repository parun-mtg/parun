{-# LANGUAGE Safe #-}

module Parun.Types.PayGate where

import qualified Data.Map.Strict as Map
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.CostBasis as CostBasis
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.GateX as GateX
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity

-- | CR 118.12's cost, offered to a player as the spell or ability RESOLVES,
-- plus which of that rule's branches the clause's instructions are. The act
-- need not spend a resource (CR 701.63a's endure, CR 702.123a's fabricate).
--
-- Paid at resolution, so not among Parun.Types.CastingCosts, which CR 601.2b
-- announces and CR 601.2f-h pay.
--
-- A field on Parun.Types.Clause because an Effect arm holding other effects
-- would put a branch inside the ISA (design.md section 1). A CR 608.2f loop's
-- per-member offer is Parun.Types.ForEach.payGate.
--
-- A gate may govern only some of an ability's instructions (CR 608.2e). Two
-- clauses hanging off ONE payment are `offeredAt` below.
data PayGate = MkPayGate
  { -- | Which players are offered the cost, in APNAP order (CR 101.4); not always the controller.
    --
    -- Those the gate's answer selects are bound under
    -- Parun.Engine.Binding.gatePlayers for the clause's own instructions.
    payer :: PlayerRef.PlayerRef,
    -- | Whether the players `payer` names are offered the cost each alone or together.
    grouping :: PayerGrouping.PayerGrouping,
    -- | CR 118.12: the whole costs the payer may choose among, in printed order.
    --
    -- NOT totalled through CR 601.2f: no increase or reduction applies, but for
    -- a price on a draw in it (Parun.Engine.Cost.withDrawPrices). An {X}
    -- in it is the one announced at CR 601.2b (CR 107.3a, 118.4), unless `x`
    -- below says otherwise.
    cost :: CostChoice.CostChoice,
    -- | A mana cost derived from another object (Flash's "reduced by {2}"), paid beside `cost`.
    --
    -- The MANA part alone, so `cost` states no mana beside it. Settled as the
    -- gate is offered and never a CR 601.2f reduction, which totals a cost
    -- being cast or activated.
    basis :: Maybe CostBasis.CostBasis,
    -- | Which of CR 118.12's branches this clause's instructions are.
    branch :: PayBranch.PayBranch,
    -- | CR 118.12: whether the payer may decline the cost, or must pay it if able.
    obligation :: PayObligation.PayObligation,
    -- | The "for each" multiplying the cost, one whole copy per thing counted; Nothing for once.
    --
    -- ZERO copies (or CR 107.2's undeterminable count) is {0} when the cost has
    -- a mana part (CR 118.5) and unpayable when it has none (CR 118.6,
    -- Parun.Engine.Cost.repeated).
    --
    -- One cost and one offer: CR 702.24a allows no partial payment.
    --
    -- Evaluated against the resolution, never the payer: CR 109.5's "your
    -- graveyard" is the resolving controller's.
    perEach :: Maybe Quantity.Quantity,
    -- | An {X} chosen at the offer (CR 107.3f) or defined by the text; Nothing when announced.
    --
    -- Unlike `perEach`, it multiplies no other component, so endure X's
    -- counters are one placement (CR 701.63a).
    x :: Maybe GateX.GateX,
    -- | CR 118.12: which clause of this mode MAKES the offer; Nothing when this one does.
    --
    -- An ordinal, since two clauses that state equal costs are still two
    -- offers.
    --
    -- The sharing clause restates the gate it names, and is offered itself
    -- where the named clause never reached its own gate, its CR 701.46a "if" or
    -- CR 603.5 "may" having said no.
    offeredAt :: Maybe ClauseIndex.ClauseIndex,
    -- | The act CR 113.7a's source performs on each outcome, with the players it selects.
    --
    -- Recorded once, by the clause that makes the offer, and not read on a
    -- loop's per-member offer (Parun.Types.ForEach).
    marks :: Map.Map PayBranch.PayBranch PermanentAction.PermanentAction
  }
  deriving (Eq, Ord, Show)
