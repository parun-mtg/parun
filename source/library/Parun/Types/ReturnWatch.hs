{-# LANGUAGE Safe #-}

module Parun.Types.ReturnWatch where

import qualified Parun.Types.EntryLink as EntryLink
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ReturnEnding as ReturnEnding
import qualified Parun.Types.Zone as Zone

-- | CR 610.3: one object moved "until" an event, and what the game must
-- remember to move it back. Keyed by the incarnation the move minted
-- (CR 400.7).
--
-- Board state rather than a field on the moved Object, which CR 400.7 would
-- strip from one that moved again.
data ReturnWatch = MkReturnWatch
  { -- | The specified event whose happening ends the duration.
    ending :: ReturnEnding.ReturnEnding,
    -- | CR 610.3's "previous zone", recorded at the move.
    zone :: Zone.Zone,
    -- | CR 610.3 / 607.5: the object whose effect made the move, and under which acquisition.
    link :: EntryLink.EntryLink,
    -- | CR 110.2a: who puts the object back
    -- (docs/decisions/the-controller-of-an-until-move-puts-the-object-back.md).
    putter :: PlayerId.PlayerId
  }
  deriving (Eq, Ord, Show)
