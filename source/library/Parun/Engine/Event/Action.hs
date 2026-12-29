{-# LANGUAGE Safe #-}

-- The sacrifice, draw and discard entry points over Parun.Engine.Event.Core's
-- funnels (CR 701.21, 121, 701.9).
module Parun.Engine.Event.Action where

import qualified Control.Monad as Monad
import qualified Data.Set as Set
import qualified Parun.Engine.Event.Core as Core
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SacrificeCause as SacrificeCause
import qualified Parun.Types.Settle as Settle

-- CR 701.21/701.21a: sacrifice one permanent, to its owner's graveyard through
-- changeZone. Unlike destroy, no indestructible gate and no regeneration shield
-- is consulted. Restricted to permanents on the battlefield, so anything else
-- is a no-op.
--
-- sacrificeAll is the same door for an instruction that names several, and
-- sacrificeInBatch for a batch nested in a larger event.
sacrifice :: Settle.Settle -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
sacrifice settle pid oid = Monad.void $ Core.sacrificeIn settle SacrificeCause.Ordinary Nothing [(pid, oid)]

-- sacrificeAll for a batch that is one PART of a larger simultaneous event, whose
-- board is `asOf`. destroyInBatch's door one funnel over, and CR 704.3's
-- state-based-action check is the same event: Parun.Engine.Sba's CR 704.5s / 715.4
-- Saga sacrifices stand on the board the pass began in, so a replacement effect
-- belonging to a Saga the same pass is sacrificing still applies to the rest.
sacrificeInBatch :: Settle.Settle -> GameState.GameState -> [(PlayerId.PlayerId, ObjectId.ObjectId)] -> Game.Type.Game ()
sacrificeInBatch settle asOf = Monad.void . Core.sacrificeIn settle SacrificeCause.Ordinary (Just asOf)

-- CR 121.1, one card at a time per CR 121.2, with CR 614's say first (CR
-- 121.6). An empty library records the failed draw, which CR 704.5b makes a
-- loss at the next state-based-action check.
--
-- Each draw is its own event, carrying which of this player's draws this turn
-- it was, so a card can ask (CR 702.94a). Both the tally and the event happen
-- only when the card actually moved.
--
-- CR 121.9's reveal window is inside this funnel, so every route that draws
-- opens it.
--
-- `settle` is drawSeries', for a sequence a replacement makes in its place.
drawCard :: Settle.Settle -> PlayerId.PlayerId -> Game.Type.Game ()
drawCard settle pid = Monad.void (Core.drawCardSpentReturning DrawKind.Other settle Set.empty pid)

-- CR 504.1: a draw in the draw step, an instruction to draw one card (CR
-- 121.2a), so Quantum Riddler's "if you would draw one or more cards" reaches
-- it: the active player's turn-based draw (DrawKind.TurnBased), or one a static
-- ability gives another player (DrawKind.Other, Teferi, Who Slows the Sunset's
-- emblem). `settle` is drawSeries', for a sequence a replacement makes in its
-- place, and is run after the draw as well, so what a replacement queued in its
-- place is done before the next player's draw (CR 805.6a).
drawForTurn :: Settle.Settle -> DrawKind.DrawKind -> PlayerId.PlayerId -> Game.Type.Game ()
drawForTurn settle kind pid = Core.drawInstruction settle kind Set.empty pid 1 <* Settle.queued settle

-- The single discard funnel (CR 701.9a). `pid` is the discarding player, and
-- `cause` is why (see DiscardCause).
--
-- The event is not redundant with the Moved event: a redirected discard is
-- still a discard (CR 701.9c) while its Moved event no longer reads
-- hand-to-graveyard, so a discard trigger reads this record and never the zone
-- pair.
--
-- Recorded only when the move completed (CR 603.2g). The id recorded is the one
-- the funnel minted, since CR 702.29c's abilities trigger from wherever the
-- card winds up.
discard :: Settle.Settle -> DiscardCause.DiscardCause -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
discard settle cause pid oid = Monad.void (Core.discardReturning settle cause Nothing pid oid)
