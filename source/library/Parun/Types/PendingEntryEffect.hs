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
-- rewrite that has applied and not yet run. Queued because the module that
-- applies the replacement (Parun.Engine.Event.Core) is below the module that
-- can run a card's effects.
--
-- `controller` is CR 109.5's "you", the entering permanent's controller
-- (CR 614.12), read AT APPLICATION: a rewrite later in the same CR 616.1 loop
-- may hand the permanent to somebody else. Under EntryRun.ThenByPutter it is
-- CR 110.2a's putter.
--
-- `object` is the permanent that entered, the effects' source and their
-- Filter.IsSource.
data PendingEntryEffect = MkPendingEntryEffect
  { object :: ObjectId.ObjectId,
    controller :: PlayerId.PlayerId,
    effects :: Seq.Seq (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    -- | CR 614.1c / 614.1a: whether the effects run while the permanent is entering, or after.
    run :: EntryRun.EntryRun,
    -- | CR 508.4: put the permanent into combat attacking, after the effects.
    --
    -- Cleared by an effect's own CR 508.4 rider, whose specification governs
    -- (CR 508.4e).
    attacking :: Bool
  }
  deriving (Eq, Ord, Show)
