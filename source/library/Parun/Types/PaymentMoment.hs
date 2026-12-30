{-# LANGUAGE Safe #-}

module Parun.Types.PaymentMoment where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | Whether a spell or ability is resolving as a cost is paid, whose cause the
-- payment's events then keep.
--
-- A cost paid under CR 601.2h or CR 602.2b causes only life changes and draws
-- (Parun.Engine.Cost.payingToward), and a combat toll (CR 508.1j, CR 509.1f)
-- nothing. A cost paid under CR 118.12 keeps the resolving object's cause,
-- though it is still a cost and no effect
-- (docs/decisions/whether-a-cost-paid-on-resolution-is-an-effect.md).
data PaymentMoment
  = -- | CR 601.2h's payment, or CR 508.1j \/ 509.1f's combat toll: nothing is resolving.
    OutsideResolution
  | -- | CR 118.12's payment, made as the spell or ability resolves.
    --
    -- The Seq is each earlier payer of the same offer who paid, with the public
    -- objects they took (CR 101.4b); the Bool, whether the payment's parts are
    -- made at once and so in no order (CR 101.4).
    DuringResolution (Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId)) Bool
  deriving (Eq, Ord, Show)
