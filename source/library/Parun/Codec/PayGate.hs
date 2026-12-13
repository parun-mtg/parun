{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.PayGate where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Codec.ClauseIndex as ClauseIndex
import qualified Parun.Codec.Cost as Cost
import qualified Parun.Codec.CostBasis as CostBasis
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.MayScope as MayScope
import qualified Parun.Codec.PayBranch as PayBranch
import qualified Parun.Codec.PayObligation as PayObligation
import qualified Parun.Codec.PayerGrouping as PayerGrouping
import qualified Parun.Codec.PermanentAction as PermanentAction
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.MayScope as MayScope
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayerGrouping as PayerGrouping

-- | The first three keys are required: a gate with no payer names nobody, one
-- with no cost offers nothing, and one with no branch does not say which half of
-- CR 118.12 it is. None has a default an absent key could mean -- least of all
-- the branch, where a default would let a card written a word short play as the
-- opposite card.
--
-- The other nine are elided when unmarked, which is what most cards write: CR
-- 118.12a's rewriting makes an "unless" cost optional, a clause that names no
-- other clause makes its own offer, and a cost is offered once rather than once
-- per counted thing. Rakshasa's Disdain's `perEach` counts a graveyard,
-- Magnetic Mountain's the permanents an earlier clause chose and Leyline Tyrant's
-- a chosen number; CR 702.24a's mint
-- writes one too, but a minted ability never goes on the wire.
-- `basis` is Flash's alone: CR 118.6 lets a cost be described in terms of
-- another object's mana cost rather than printed, and every other gate prints
-- one. `x` is Flameblast Dragon's: an {X} chosen as the ability resolves (CR
-- 107.3f) rather than announced. `marks` is CR 702.30a's mint's alone.
-- `grouping` is Jointly only for a team's one payment (CR 805.2).
-- `mayScope` is OverOffer only where a clause's "may" covers its offer
-- (Complicate's cycling trigger).
--
-- `cost` is the gate's first option and `orCosts` the rest, in printed order
-- (Parun.Types.PayGate.cost), so a one-option gate writes no list.
codec :: Codec.Codec PayGate.PayGate
codec = Fields.object $ do
  payer <- Fields.required "payer" PlayerRef.codec PayGate.payer
  grouping <- Fields.defaulted "grouping" PayerGrouping.Severally PayerGrouping.codec PayGate.grouping
  cost <- Fields.required "cost" (Cost.codec Keyword.codec) (NonEmpty.head . CostChoice.unwrap . PayGate.cost)
  orCosts <- Fields.defaulted "orCosts" [] (Common.list (Cost.codec Keyword.codec)) (NonEmpty.tail . CostChoice.unwrap . PayGate.cost)
  basis <- Fields.defaulted "basis" Nothing (Common.maybe CostBasis.codec) PayGate.basis
  branch <- Fields.required "branch" PayBranch.codec PayGate.branch
  obligation <- Fields.defaulted "obligation" PayObligation.Optional PayObligation.codec PayGate.obligation
  perEach <- Fields.defaulted "perEach" Nothing (Common.maybe Quantity.codec) PayGate.perEach
  x <- Fields.defaulted "x" Nothing (Common.maybe Quantity.codec) PayGate.x
  offeredAt <- Fields.defaulted "offeredAt" Nothing (Common.maybe ClauseIndex.codec) PayGate.offeredAt
  marks <- Fields.defaulted "marks" Nothing (Common.maybe PermanentAction.codec) PayGate.marks
  mayScope <- Fields.defaulted "mayScope" MayScope.AfterOffer MayScope.codec PayGate.mayScope
  pure
    PayGate.MkPayGate
      { PayGate.payer = payer,
        PayGate.grouping = grouping,
        PayGate.cost = CostChoice.MkCostChoice (cost :| orCosts),
        PayGate.basis = basis,
        PayGate.branch = branch,
        PayGate.obligation = obligation,
        PayGate.perEach = perEach,
        PayGate.x = x,
        PayGate.offeredAt = offeredAt,
        PayGate.marks = marks,
        PayGate.mayScope = mayScope
      }
