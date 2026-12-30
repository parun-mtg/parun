{-# LANGUAGE Safe #-}

module Parun.Types.EnclosingEvent where

import qualified Data.Set as Set
import qualified Parun.Types.DestructionCause as DestructionCause
import qualified Parun.Types.ObjectId as ObjectId

-- | CR 614.6 / 608.2f / 704.3: the one event a destruction, a sacrifice or a
-- loss of life is part of: a modified destruction, while the effects queued in
-- its place run, a loop's one action over all its members, a simultaneous
-- clause's instructions, or the payments of one CR 118.12 offer (CR 101.4) and
-- what follows from not paying. `state` is the whole game.
data EnclosingEvent state = MkEnclosingEvent
  { -- | The board the event began on, which its replacements are gathered from (CR 614.4).
    board :: !state,
    -- | Whether an effect or a rule performs it (CR 122.1c), inherited by destructions it queues.
    cause :: !DestructionCause.DestructionCause,
    -- | CR 614.4 / 614.17a: the permanents this event has taken off, whose effects still apply.
    departed :: !(Set.Set ObjectId.ObjectId)
  }
  deriving (Eq, Ord, Show)
