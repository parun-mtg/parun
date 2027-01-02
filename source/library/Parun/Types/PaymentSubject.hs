{-# LANGUAGE Safe #-}

module Parun.Types.PaymentSubject where

import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure

-- | What a cost is being paid for, at the one grain CR 106.6's restrictions ask
-- about (Parun.Types.ManaRestriction). A special action earns an arm by a
-- printed rider naming that payment, or by an object it acts on once its cost
-- is paid (Parun.Engine.Cost.actedOn); the rest share ForNeither.
--
-- Deliberately no codec: a payment in flight is never serialised.
data PaymentSubject
  = -- | None of the arms below: another special action, a combat toll, or CR 118.12's payment.
    --
    -- Carries the CR 702 keyword that minted a resolving ability and the cost
    -- as announced (Parun.Engine.Cost.announcingFor).
    ForNeither (Maybe Keyword.Keyword) ManaNarrowing.ManaNarrowing
  | -- | CR 601.2h: the object being CAST, and the mana the cost admits (CandidateCost.spendOnly).
    Casting ObjectId.ObjectId ManaNarrowing.ManaNarrowing
  | -- | CR 602.2b: the SOURCE of the ability being activated, with what the ability is.
    --
    -- Its kind (CR 605.1a), its name (which card lent it,
    -- Parun.Engine.Binding.acquiredSource), its keyword and the mana it may
    -- spend. CR 400.7d's record of mana spent goes on the ability object
    -- instead, which Parun.Engine.Cost.pay takes as its own argument.
    Activating ObjectId.ObjectId AbilityKind.AbilityKind (Maybe AbilityName.AbilityName) (Maybe Keyword.Keyword) ManaNarrowing.ManaNarrowing
  | -- | CR 116.2m \/ 709.5e: the PERMANENT whose locked half's unlock cost is being paid.
    Unlocking ObjectId.ObjectId
  | -- | CR 116.2b / 708.7: the PERMANENT being turned face up, how, and the cost as announced.
    TurningFaceUp ObjectId.ObjectId TurnUpProcedure.TurnUpProcedure ManaNarrowing.ManaNarrowing
  | -- | CR 116.2h \/ 702.143a: the CARD being foretold from its owner's hand.
    Foretelling ObjectId.ObjectId
  | -- | CR 116.2a \/ 116.2f \/ 116.2k: the CARD being played as a land, suspended or plotted, and the cost as announced.
    SettingAside ObjectId.ObjectId ManaNarrowing.ManaNarrowing
  deriving (Eq, Ord, Show)
