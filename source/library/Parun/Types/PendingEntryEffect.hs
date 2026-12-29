{-# LANGUAGE Safe #-}

module Parun.Types.PendingEntryEffect where

import qualified Data.Sequence as Seq
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 614.1c: the effects of an "as [this permanent] enters, [do something]"
-- rewrite that has applied and not yet run -- Monstrous War-Leech's mill.
-- Queued because the module that applies the replacement
-- (Parun.Engine.Event.Core) is below the module that can run a card's effects.
--
-- The environment is READ AT APPLICATION, not at drain time. `controller` is CR
-- 109.5's "you", the entering permanent's controller (CR 614.12), and cannot
-- wait: a rewrite later in the same CR 616.1 loop may hand the permanent to
-- somebody else (EntryRewrite.UnderControlOf). Under EntryRun.ThenByPutter it
-- is CR 110.2a's putter instead.
--
-- `object` is the permanent that entered, both the effects' source and what
-- every Filter.IsSource in them resolves against.
data PendingEntryEffect = MkPendingEntryEffect
  { object :: ObjectId.ObjectId,
    controller :: PlayerId.PlayerId,
    effects :: Seq.Seq (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    -- | CR 614.1c / 614.1a: whether the effects run with the permanent still
    -- entering, or after it has entered; `controller` is the putter for the
    -- latter (EntryRun.ThenByPutter).
    run :: EntryRun.EntryRun,
    -- | CR 508.4: put the permanent into combat attacking, after the effects
    -- (EntryRewrite.EntersAttacking); Parun.Engine.Combat sits above the module
    -- applying the rewrite, as Resolve does. Cleared by an effect's own
    -- CR 508.4 rider, whose specification governs (CR 508.4e).
    attacking :: Bool
  }
  deriving (Eq, Ord, Show)
