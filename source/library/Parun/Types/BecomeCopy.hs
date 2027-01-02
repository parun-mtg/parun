{-# LANGUAGE Safe #-}

module Parun.Types.BecomeCopy where

import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Quantity as Quantity

-- | An effect turning an object that already exists into a copy of another one (CR 707.1, 707.4).
--
-- NEITHER SIDE is confined to the battlefield (CR 707.1). A copied CARD's
-- effect FOLLOWS it onto the stack (data/scenarios/cast's "a graveyard card
-- that is a copy is priced"). A SPELL resolves the copied text with the
-- original's choices (CR 707.2) (data/scenarios/copy's "a spell that becomes a
-- copy of a Bolt"), or none where the original is a card NAME.
--
-- With no DURATION the copiable values are STAMPED onto the subject's copy
-- snapshot, which has nowhere to record an ending. A stated one is stored as a
-- Parun.Types.ActiveCopy row layered over the stamp (CR 707.3). A stamp made
-- while a row stands takes its subject out of the row (CR 613.7).
data BecomeCopy card ability = MkBecomeCopy
  { original :: CopyOriginal.CopyOriginal card,
    subject :: ObjectRef.ObjectRef,
    -- | CR 611.2a: how long the copy lasts; Nothing on a card that states no duration.
    duration :: Maybe Duration.Duration,
    -- | CR 707.9's "except ..." clause, part of the copy's copiable values (CR 707.9a, 707.2).
    exceptions :: [CopyException.CopyException Quantity.Quantity ability],
    -- | CR 707.10c: whether each subject's controller may choose new targets for it.
    newTargets :: Bool,
    -- | CR 608.2f: the original also becomes a copy of the one subject, each as it was before.
    exchange :: Bool
  }
  deriving (Eq, Ord, Show)
