{-# LANGUAGE Safe #-}

module Parun.Types.EnclosingEvent where

import qualified Data.Set as Set
import qualified Parun.Types.DestructionCause as DestructionCause
import qualified Parun.Types.ObjectId as ObjectId

-- | CR 614.6 / 608.2f / 704.3: the one event a destruction, a sacrifice or a
-- loss of life is part of: a destruction a replacement modified, while the
-- effects it queued in the destruction's place run, a loop's one action over all
-- its members, a simultaneous clause's instructions, or the payments of one CR
-- 118.12 offer (CR 101.4) and what follows from not paying
-- (Parun.Engine.Event.Caused.asPartOf). `state` is the whole game, as in
-- Parun.Types.Snapshots.
data EnclosingEvent state = MkEnclosingEvent
  { -- | The board the event began on, which its replacements are gathered
    -- from (CR 614.4).
    board :: !state,
    -- | Whether an effect or a rule performs the event (CR 122.1c), which a
    -- destruction among the queued effects inherits.
    cause :: !DestructionCause.DestructionCause,
    -- | CR 614.4 / 614.17a: the permanents the clause's instructions so far have
    -- taken off the battlefield (Parun.Engine.Resolve.Common.applyClause), or an
    -- offer's payments (Parun.Engine.Resolve.Effect.payRehearsed), whose effects
    -- a later instruction's entry or damage is still subject to
    -- (Parun.Engine.Event.Core.withDeparted). Empty for any other event.
    departed :: !(Set.Set ObjectId.ObjectId)
  }
  deriving (Eq, Ord, Show)
