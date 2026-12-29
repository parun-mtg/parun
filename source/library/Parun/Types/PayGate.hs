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
-- plus which of that rule's two branches the clause's instructions are: Mana
-- Leak's "counter target spell unless its controller pays {3}" is @IfNotPaid@
-- (CR 118.12a), Merfolk Seer's "you may pay {1}{U}. If you do, draw a card"
-- @IfPaid@. The act need not spend a resource (CR 701.63a's endure, CR
-- 702.123a's fabricate).
--
-- Paid at RESOLUTION, which is why this cannot ride Parun.Types.CastingCosts,
-- whose costs are announced at CR 601.2b and paid at CR 601.2f-h.
--
-- A field on Parun.Types.Clause rather than an arm of Parun.Types.Effect: an
-- Effect arm holding other effects would put a BRANCH inside the ISA, which
-- design.md section 1 keeps out. A CR 608.2f loop's per-member offer is
-- Parun.Types.ForEach.payGate.
--
-- The clause is CR 608.2e's span, so a gate may govern only some of an
-- ability's instructions (Stymied Hopes' "Scry 1"). Two clauses hanging off ONE
-- payment are `offeredAt` below.
data PayGate = MkPayGate
  { -- | Which players are offered the cost. A Parun.Types.PlayerRef and not a
    -- slot: CR 118.12a's rewriting is per player and a card may name several
    -- at once (Rishadan Cutpurse), in APNAP order (CR 101.4). Not the
    -- resolving controller: Mana Leak's payer is the TARGETED spell's.
    --
    -- Whichever players the gate's answer selects are bound under
    -- Parun.Engine.Binding.gatePlayers, so the clause's own instructions can
    -- say "they"; see Parun.Engine.Resolve.payGateAdmits, and
    -- Parun.Engine.Resolve.Arms.Zones.forEachNumber for a loop over numbers'
    -- body.
    payer :: PlayerRef.PlayerRef,
    -- | Whether the players `payer` names are offered the cost each alone or
    -- together. Severally is every gate but My Forces Are Innumerable's "your
    -- opponents ... they may sacrifice two creatures", which its ruling makes
    -- one payment by the opposing team (Parun.Engine.Resolve.Effect.payGatePaid).
    grouping :: PayerGrouping.PayerGrouping,
    -- | CR 118.12: what that player is offered the chance to pay -- Mana Leak's
    -- {3}, or a non-mana cost. Whole Costs, so Parun.Engine.Cost.canPay and
    -- .pay are the one payment path.
    --
    -- NOT totalled through CR 601.2f, a cost paid during resolution being
    -- neither a cast's nor an activation's, so no increase or reduction
    -- applies. An {X} in it is the one announced at CR 601.2b (CR 107.3a,
    -- 118.4; Parun.Engine.Resolve.Common.announcedXOn), unless `x` below says
    -- otherwise.
    --
    -- A CHOICE of whole costs, in printed order: Torment of Venom's "unless
    -- they sacrifice another nonland permanent of their choice or discard a
    -- card". The payer picks one payable option or declines
    -- (Parun.Engine.Resolve.Common.payGateAgreed).
    cost :: CostChoice.CostChoice,
    -- | CR 118.6's other kind of cost: one the card DESCRIBES in terms of
    -- another object rather than printing, Flash's "unless you pay its mana
    -- cost reduced by {2}". Nothing where `cost` above is the whole of the
    -- offer.
    --
    -- It supplies the MANA part alone: a gate writing one states no mana of its
    -- own in `cost`, and the components it states are paid beside the derived
    -- mana.
    --
    -- Settled HERE, as the gate is offered, and never a CR 601.2f reduction:
    -- that rule totals a cost being CAST or ACTIVATED.
    basis :: Maybe CostBasis.CostBasis,
    -- | Which of CR 118.12's branches this clause's instructions are. See
    -- Parun.Types.PayBranch, and Parun.Engine.Resolve.payGateAdmits for where the
    -- comparison is made.
    branch :: PayBranch.PayBranch,
    -- | CR 118.12's other axis: is this a cost the payer may decline, or one
    -- they must pay if able? See Parun.Types.PayObligation. Mana Leak's is
    -- Optional (CR 118.12a's rewriting prints the "may"), Standstill's
    -- Mandatory.
    obligation :: PayObligation.PayObligation,
    -- | The "for each" the cost above is multiplied by, one whole copy of the
    -- cost per thing counted -- Rakshasa's Disdain's "pays {1} for each card in
    -- your graveyard", CR 702.24a's "for each age counter on it". Nothing is
    -- unmultiplied. A count the payer names (Intrepid Adversary) is
    -- Effect.PayAny's.
    --
    -- ZERO, or a quantity that will not evaluate (CR 107.2), leaves no copies:
    -- {0} when the cost has a mana part, payable by CR 118.5, and CR 118.6's
    -- unpayable Nothing when it has none (Parun.Engine.Cost.repeated); see
    -- #2875.
    --
    -- ONE COST, not several offers: CR 702.24a allows no partial payment.
    --
    -- Evaluated against the RESOLUTION and not against the payer
    -- (Parun.Engine.Resolve.Effect.payGatePaidBy): CR 109.5 makes "your
    -- graveyard" the countering spell's controller's.
    perEach :: Maybe Quantity.Quantity,
    -- | The value of an {X} in `cost` when it was not announced: chosen by the
    -- payer as the offer is made (CR 107.3f), Flameblast Dragon's "you may pay
    -- {X}{R}", or defined by the text, Warden of the Grove's "endures X, where
    -- X is the number of counters on this creature" (Parun.Types.GateX).
    -- Nothing reads CR 107.3a's announcement instead. Unlike `perEach`, it
    -- leaves the {R} single and multiplies no component, so endure X's
    -- counters are one placement (CR 701.63a).
    x :: Maybe GateX.GateX,
    -- | Which clause of this mode MAKES the offer, when it is not this one: CR
    -- 118.12 offers a resolution cost once and reads the one answer (Don't
    -- Make a Sound). Nothing means this clause is the offer.
    --
    -- An ordinal rather than an equality over gates: two adjacent clauses that
    -- coincidentally state the same cost are two offers.
    --
    -- The gate a sharing clause carries RESTATES the one it names, and is
    -- offered itself where there is no recorded answer: the named clause never
    -- reached its own gate, its CR 701.46a "if" or CR 603.5 "may" having said
    -- no (Parun.Engine.Resolve.payGateAdmits).
    offeredAt :: Maybe ClauseIndex.ClauseIndex,
    -- | The act CR 113.7a's source performs on each outcome of this offer,
    -- recorded as Parun.Types.GameEvent's PermanentActed with the players
    -- that outcome selects (Parun.Types.PayBranch): IfPaid once anybody pays,
    -- with the mana every payer spent (CR 702.30a's echo, CR 702.24a's
    -- cumulative upkeep); IfNotPaid for the players who did not pay (Heart of
    -- Bogardan). Recorded once, by the clause that makes the offer, and not
    -- read on a loop's per-member offer (Parun.Types.ForEach).
    marks :: Map.Map PayBranch.PayBranch PermanentAction.PermanentAction
  }
  deriving (Eq, Ord, Show)
