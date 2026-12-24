{-# LANGUAGE Safe #-}

module Parun.Types.PermanentActed where

import qualified Parun.Types.PermanentAction as PermanentAction

-- | CR 603.2: a permanent performed a Parun.Types.PermanentAction, beside the
-- permanent the `permanent` parameter names -- the actor's id on
-- Parun.Types.GameEvent's PermanentActed, and a Parun.Types.ActingPermanent on
-- Parun.Types.TriggerCondition's PermanentActs -- and the card the act revealed,
-- which the `revealed` parameter carries: CR 701.44a's explore reveal on the
-- event, a Filter on that card on the trigger ("explores a land card"), and
-- nothing on Parun.Types.Effect's CounterAndMark -- and the mana the act spent,
-- which the `spent` parameter carries: CR 702.24a's cumulative upkeep payment
-- on the event (Balduvian Fallen's "spent this way"), nothing elsewhere -- and
-- who paid for the act, which the `payer` parameter carries: every player who
-- paid on the event (every player who did not, for CR 702.24a's declined
-- cumulative upkeep), a Parun.Types.PlayerRelation the payer must hold on the
-- trigger (Hibernation's End's "whenever you pay"; none asks nothing), nothing
-- on the effect -- and, in the `linked` parameter, the CR 701.43d paragraph an
-- exert was made through, by the name Parun.Types.Exert gives its linked
-- triggers: none on the event for any other act, none on the trigger asks
-- nothing (CR 607.2h), nothing on the effect.
data PermanentActed revealed spent payer linked permanent = MkPermanentActed
  { action :: PermanentAction.PermanentAction,
    permanent :: permanent,
    revealed :: revealed,
    spent :: spent,
    payer :: payer,
    linked :: linked
  }
  deriving (Eq, Ord, Show)
