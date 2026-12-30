{-# LANGUAGE Safe #-}

module Parun.Types.Cause where

import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.StackObjectKind as StackObjectKind

-- | CR 609.1: the spell or ability whose effect made an event. Strict, so an
-- event in the log holds no game state.
data Cause = MkCause
  { -- | CR 609.1: its controller as the effect was applied.
    controller :: !PlayerId.PlayerId,
    -- | CR 113.7: its source.
    source :: !ObjectId.ObjectId,
    -- | CR 702.72c / 702.29a: the family of the keyword that minted the ability, if one did.
    keyword :: !(Maybe KeywordFamily.KeywordFamily),
    -- | CR 112.1 / 113.3: whether it resolved as a spell or an ability; Nothing if off the stack.
    kind :: !(Maybe StackObjectKind.StackObjectKind)
  }
  deriving (Eq, Ord, Show)
