{-# LANGUAGE Safe #-}

module Parun.Types.PaymentMoment where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | WHEN a cost is being paid: is a spell or ability resolving, whose cause the
-- payment's events keep?
--
-- A cost paid under CR 601.2h, or CR 602.2b, causes nothing but life changes
-- and draws (Parun.Engine.Cost.payingToward), and CR 508.1j's or CR 509.1f's
-- combat toll causes nothing. A cost paid under CR 118.12 keeps the resolving
-- object's cause, though it is still a cost and no effect
-- (docs/decisions/whether-a-cost-paid-on-resolution-is-an-effect.md).
--
-- Carried into Parun.Engine.Cost.pay because nothing about a cost says which
-- moment it is being paid at; only the caller knows.
data PaymentMoment
  = -- | CR 601.2h's payment, and CR 508.1j \/ 509.1f's combat toll: no spell or
    -- ability is resolving.
    OutsideResolution
  | -- | CR 118.12's payment, made as the spell or ability resolves; the Seq is
    -- each earlier payer of the same offer who paid, with the public objects
    -- they took (CR 101.4b), and the Bool whether the payment's parts are made
    -- at once (CR 101.4), so in no order.
    DuringResolution (Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId)) Bool
  deriving (Eq, Ord, Show)
