{-# LANGUAGE Safe #-}

-- What stays put while CR 616.1's loop (Parun.Engine.Event.Core.loop) settles
-- one event.
module Parun.Engine.Event.LoopScope where

import qualified Data.Set as Set
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Zone as Zone

-- | The setting an event is settled in.
data LoopScope = MkLoopScope
  { -- | What is run between the draws a row makes in the event's place (CR
    -- 614.11a; Core.applyReplacementsIn).
    settle :: Settle.Settle,
    -- | The board a batch's candidates are read from, Nothing for a lone
    -- event's live one (CR 608.2f, 704.3; Core.applyReplacementsIn).
    asOf :: Maybe GameState.GameState,
    -- | The ids entering at the same time as the subject, never the subject (CR
    -- 614.12; Core.applyReplacementsIn).
    batch :: Set.Set ObjectId.ObjectId,
    -- | The zone an entering object leaves, while its entry is still to be
    -- offered to the zone-change redirects (CR 614.12).
    diverting :: Maybe Zone.Zone,
    -- | CR 615.7's division of each contested countdown
    -- (Replacement.orderBatch): it caps what a countdown covers here, and a
    -- share of 0 keeps its row out of CR 616.1's offer, which proposeFlips
    -- uses.
    allowances :: Replacement.Allowances
  }
