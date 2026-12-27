{-# LANGUAGE Safe #-}

module Parun.Types.ShortcutProposal where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ShortcutPoint as ShortcutPoint
import qualified Parun.Types.ShortcutStep as ShortcutStep

-- | CR 733.2b: a proposed shortcut as each other player is shown it.
data ShortcutProposal = MkShortcutProposal
  { proposer :: PlayerId.PlayerId,
    steps :: NonEmpty.NonEmpty ShortcutStep.ShortcutStep,
    times :: Natural.Natural,
    -- | Who has shortened it already, and to where.
    stopped :: Maybe (PlayerId.PlayerId, ShortcutPoint.ShortcutPoint)
  }
  deriving (Eq, Ord, Show)
