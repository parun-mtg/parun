{-# LANGUAGE Safe #-}

module Parun.Types.PayBranch where

import qualified Numeric.Natural as Natural

-- | CR 118.12's two halves: which side of "[Do something]. If [a player] [does,
-- doesn't, or can't], [effect]" a clause's instructions are. @IfNotPaid@ is
-- CR 118.12a's "unless".
--
-- Orthogonal to Parun.Types.PayObligation, whether the payer had a choice.
--
-- The payment's own "may" is Prompt.ChooseToPay, so
-- Parun.Types.Clause.optionality stays Mandatory for it; a clause's optionality
-- is the "may" of its "[effect]", asked after the payment (Wandering Archaic).
data PayBranch
  = -- | Run when the cost was paid, with PayGate.cost's option at this position, or any if Nothing.
    IfPaid (Maybe Natural.Natural)
  | -- | Run when the cost was not paid: declined, or unpayable (CR 118.3).
    --
    -- A player the gate never named gets no answer at all, so a gate naming
    -- nobody skips its clause (Parun.Engine.Resolve.payGateAdmits).
    IfNotPaid
  | -- | CR 118.12a: run once when NO offered player paid ("unless any player pays").
    IfNonePaid
  deriving (Eq, Ord, Show)
