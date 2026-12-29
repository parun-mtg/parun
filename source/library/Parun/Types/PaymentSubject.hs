{-# LANGUAGE Safe #-}

module Parun.Types.PaymentSubject where

import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure

-- | WHAT a cost is being paid for, at the one grain CR 106.6's restrictions ask
-- about: a spell being cast, an ability being activated, a permanent being
-- unlocked or turned face up, a card being foretold, suspended or plotted, or
-- none of those.
--
-- CR 601.2h's payment is a cast's, CR 602.2b's is an activation's, and CR 116.2m
-- \/ 709.5e's, CR 116.2b's and CR 116.2h's are three special actions' -- a
-- restricted mana may admit any of them, under a predicate each
-- (Parun.Types.ManaRestriction).
--
-- Not one per special action, of which CR 116.2 lists twelve: what earns an arm
-- is a PRINTED rider naming that payment, or an object the action acts on once
-- its cost is paid (Parun.Engine.Cost.actedOn). The rest share ForNeither with CR
-- 508.1j \/ 509.1f's combat toll and CR 118.12's resolution-time payment, which
-- are no special action at all.
--
-- Carried into Parun.Engine.Cost.pay from the caller rather than derived there,
-- on Parun.Types.PaymentMoment's precedent and for its reason: the cost itself
-- does not say which door it came in by, and a parameter is what makes a new
-- caller state its subject instead of inheriting a default.
--
-- Deliberately no codec. A payment in flight is never serialised -- this is a
-- runtime argument, as PaymentMoment is, and not a field of any type
-- Parun.Codec covers.
data PaymentSubject
  = -- | None of the arms below: a special action acting on no object of its
    -- payer's (CR 116.2g's companion), a combat toll, or CR 118.12's payment as a spell or
    -- ability resolves, with the CR 702 keyword that minted the resolving
    -- ability (CR 702.24a's cumulative upkeep cost, which Adarkar Unicorn's
    -- mana pays) and the cost as announced (Parun.Engine.Cost.announcingFor).
    ForNeither (Maybe Keyword.Keyword) ManaNarrowing.ManaNarrowing
  | -- | CR 601.2h: the object being CAST, and the mana the cost cast for
    -- admits (Parun.Types.CandidateCost.spendOnly).
    Casting ObjectId.ObjectId ManaNarrowing.ManaNarrowing
  | -- | CR 602.2b: the SOURCE of the ability being activated, which "activate
    -- abilities of artifacts" is about. CR 400.7d's record of the mana spent
    -- goes on the ability object instead, which Parun.Engine.Cost.pay takes as
    -- its own argument.
    --
    -- Beside it: the kind, which side of CR 605.1a the ability falls on (Karn's
    -- Sylex); the ability's name, which says which card lent it
    -- (Parun.Engine.Binding.acquiredSource; Drana and Linvala); its keyword (CR
    -- 717.2c's "to gain a Class level"); and the mana the payment may spend
    -- (Throne of Eldraine, Parun.Types.ActivationRestriction.SpendOnly).
    Activating ObjectId.ObjectId AbilityKind.AbilityKind (Maybe AbilityName.AbilityName) (Maybe Keyword.Keyword) ManaNarrowing.ManaNarrowing
  | -- | CR 116.2m \/ 709.5e: the PERMANENT whose locked half's unlock cost is
    -- being paid.
    Unlocking ObjectId.ObjectId
  | -- | CR 116.2b: the PERMANENT being turned face up, the procedure (CR
    -- 708.7) turning it, and the cost as announced.
    TurningFaceUp ObjectId.ObjectId TurnUpProcedure.TurnUpProcedure ManaNarrowing.ManaNarrowing
  | -- | CR 116.2h \/ 702.143a: the CARD being foretold from its owner's hand.
    Foretelling ObjectId.ObjectId
  | -- | CR 116.2f \/ 116.2k: the CARD being suspended or plotted, and the cost as
    -- announced. No printed rider tells the two apart.
    SettingAside ObjectId.ObjectId ManaNarrowing.ManaNarrowing
  deriving (Eq, Ord, Show)
