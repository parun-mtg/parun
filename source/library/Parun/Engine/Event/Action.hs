{-# LANGUAGE Safe #-}

-- The sacrifice, draw and discard entry points over Parun.Engine.Event.Core's
-- funnels (CR 701.21, 121, 701.9).
module Parun.Engine.Event.Action where

import qualified Control.Monad as Monad
import qualified Data.Set as Set
import qualified Parun.Engine.Event.Core as Core
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SacrificeCause as SacrificeCause
import qualified Parun.Types.Settle as Settle

-- CR 701.21a. No indestructible gate and no regeneration shield, unlike
-- destroy. Anything but a permanent on the battlefield is a no-op.
sacrifice :: Settle.Settle -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
sacrifice settle pid oid = Monad.void $ Core.sacrificeIn settle SacrificeCause.Ordinary Nothing [(pid, oid)]

-- `sacrifice` paying "Sacrifice this [permanent]" in the cost of its own
-- ability, which an effect may let a player activate as though they controlled
-- it (docs/decisions/what-as-though-you-control-them-pays.md).
sacrificeToActivate :: Settle.Settle -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
sacrificeToActivate settle pid oid = Monad.void $ Core.sacrificeWhere PlayerEffect.activatesAsController settle SacrificeCause.Ordinary Nothing [(pid, oid)]

-- `sacrifice` for a batch that is one PART of a larger simultaneous event whose
-- board is `asOf` (CR 704.3), so a replacement effect of a permanent the same
-- event sacrifices still applies to the rest.
sacrificeInBatch :: Settle.Settle -> GameState.GameState -> [(PlayerId.PlayerId, ObjectId.ObjectId)] -> Game.Type.Game ()
sacrificeInBatch settle asOf = Monad.void . Core.sacrificeIn settle SacrificeCause.Ordinary (Just asOf)

-- CR 121.1, with CR 614's say first (CR 121.6). An empty library records the
-- failed draw (CR 704.5b). The tally and the draw event happen only when the
-- card actually moved.
--
-- `settle` is drawSeries', for a sequence a replacement makes in its place.
drawCard :: Settle.Settle -> PlayerId.PlayerId -> Game.Type.Game ()
drawCard settle pid = Monad.void (Core.drawCardSpentReturning DrawKind.Other settle Set.empty pid)

-- CR 504.1: a draw in the draw step, an instruction to draw one card (CR
-- 121.2a): the active player's turn-based draw (DrawKind.TurnBased), or one a
-- static ability gives another player (DrawKind.Other). `settle` is
-- drawSeries', run after the draw as well, so what a replacement queued in its
-- place is done before the next player's draw (CR 805.6a).
drawForTurn :: Settle.Settle -> DrawKind.DrawKind -> PlayerId.PlayerId -> Game.Type.Game ()
drawForTurn settle kind pid = Core.drawInstruction settle kind Set.empty pid 1 <* Settle.queued settle

-- The single discard funnel (CR 701.9a). A discard trigger reads the event
-- recorded here and never the Moved event's zone pair: a redirected discard is
-- still a discard (CR 701.9c). Recorded only when the move completed (CR
-- 603.2g), under the id the funnel minted (CR 702.29c).
discard :: Settle.Settle -> DiscardCause.DiscardCause -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
discard settle cause pid oid = Monad.void (Core.discardReturning settle cause Nothing pid oid)
