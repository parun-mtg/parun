{-# LANGUAGE Safe #-}

module Parun.Types.EnclosingEvent where

import qualified Parun.Types.DestructionCause as DestructionCause

-- | CR 614.6 / 608.2f / 704.3: the one event a destruction, a sacrifice or a
-- loss of life is part of: a destruction a replacement modified, while the effects it queued in
-- the destruction's place run, a loop's one action over all its members, or the
-- payments of one CR 118.12 offer (CR 101.4)
-- (Parun.Engine.Event.Caused.asPartOf). `state` is the whole game, as in
-- Parun.Types.Snapshots.
data EnclosingEvent state = MkEnclosingEvent
  { -- | The board the event began on, which its replacements are gathered
    -- from (CR 614.4).
    board :: !state,
    -- | Whether an effect or a rule performs the event (CR 122.1c), which a
    -- destruction among the queued effects inherits.
    cause :: !DestructionCause.DestructionCause
  }
  deriving (Eq, Ord, Show)
