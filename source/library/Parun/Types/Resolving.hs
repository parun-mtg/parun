{-# LANGUAGE Safe #-}

module Parun.Types.Resolving where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ResolutionMoment as ResolutionMoment
import qualified Parun.Types.StackObjectKind as StackObjectKind

-- | CR 608: a moment of the resolution of a spell or ability, described as it
-- began to resolve. What the log holds between its first and its last is what
-- it did.
data Resolving = MkResolving
  { moment :: !ResolutionMoment.ResolutionMoment,
    -- | CR 405.1: the spell or ability, by its id on the stack.
    object :: !ObjectId.ObjectId,
    kind :: !StackObjectKind.StackObjectKind,
    -- | CR 113.7: an ability's source; Nothing for a spell, or one sourceless (CR 726.2) or hidden.
    source :: !(Maybe ObjectId.ObjectId),
    -- | CR 405.4 / 113.8: who controlled it.
    controller :: !PlayerId.PlayerId
  }
  deriving (Eq, Ord, Show)
