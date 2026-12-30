{-# LANGUAGE Safe #-}

module Parun.Types.Clause where

import qualified Data.Sequence as Seq
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.IfTaken as IfTaken
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.OrElse as OrElse
import qualified Parun.Types.PayGate as PayGate

-- | CR 608.2e's own unit: one of the steps or actions a spell or ability may
-- have, its `effects` in written order (CR 608.2c).
--
-- The clause is what a resolution-time rider covers (CR 608.2d), and the mode
-- what a cast-time choice covers (CR 601.2b-c/700.2b), so target slots are the
-- mode's.
data Clause card ability = MkClause
  { -- | CR 118.12's "If you do": hangs off the earlier clauses named, any one of them being enough.
    --
    -- Keyed on whether a named clause's instructions ran, never on the board
    -- afterwards; a mandatory one counts only if its payment was started
    -- (Parun.Engine.Resolve.recordTaken). (Parun.ResolveSpec's "Tweeze's
    -- discard is not offered")
    --
    -- Not CR 603.12's reflexive "when you do", which uses the stack
    -- (TriggerCondition's Reflexive).
    ifTaken :: Maybe IfTaken.IfTaken,
    -- | CR 701.46a's gate on this clause's effects, read as the clause is applied (CR 608.2c).
    --
    -- An earlier clause can flip it, so a printed "instead" is no pair of
    -- opposite conditions: bind the number first (Effect.BindAmount).
    condition :: Maybe Condition.Condition,
    -- | CR 608.2d's "or": the sibling clauses this one is exclusive with, and who announces which.
    --
    -- Symmetric, since the announcement happens at whichever member is reached
    -- first (Parun.CardSpec's cardBranchesAreAsymmetric). Not modality, which
    -- is announced as the spell is cast (CR 601.2b).
    --
    -- Independent of `optionality` (data/scenarios/room/cr-709-5g-*.json).
    orElse :: Maybe OrElse.OrElse,
    -- | CR 603.5's printed "may" over all this clause's effects as one question, and who it asks.
    optionality :: Optionality.Optionality,
    -- | CR 118.12's cost paid on resolution, with which of that rule's branches the effects are.
    --
    -- Parun.Engine.Resolve asks the riders in the order `ifTaken`, `condition`,
    -- `orElse`, the "may", this; but this before the "may" where a clause has
    -- both (Parun.Engine.Resolve.mayAndGate).
    payGate :: Maybe PayGate.PayGate,
    -- | CR 608.2f: the instructions are one action, each judged on the board the first began on.
    simultaneous :: Bool,
    effects :: Seq.Seq (Effect.Effect card ability)
  }
  deriving (Eq, Ord, Show)
