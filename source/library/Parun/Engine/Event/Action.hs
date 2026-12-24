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

-- CR 701.21/701.21a: the single sacrifice funnel, one permanent. The permanent
-- goes to its OWNER's graveyard through changeZone, and -- unlike destroy --
-- with no indestructible gate and no regeneration shield consulted, since
-- sacrificing is not destroying. Restricted to permanents on the battlefield, so
-- anything else is a no-op.
--
-- The door for a caller whose instruction names ONE permanent -- a cost's
-- SacrificeThis, a trigger's own source, `apply`'s CR 614.1c as-enters
-- sacrifice. sacrificeAll is the same door for an instruction that names
-- several, sacrificeInBatch for a batch nested in a larger event, and
-- sacrificeIn is the shared body.
sacrifice :: Settle.Settle -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
sacrifice settle pid oid = Monad.void $ Core.sacrificeIn settle SacrificeCause.Ordinary Nothing [(pid, oid)]

-- sacrificeAll for a batch that is one PART of a larger simultaneous event, whose
-- board is `asOf`. destroyInBatch's door one funnel over, and CR 704.3's
-- state-based-action check is the same event: Parun.Engine.Sba's CR 704.5s / 715.4
-- Saga sacrifices stand on the board the pass began in, so a replacement effect
-- belonging to a Saga the same pass is sacrificing still applies to the rest.
sacrificeInBatch :: Settle.Settle -> GameState.GameState -> [(PlayerId.PlayerId, ObjectId.ObjectId)] -> Game.Type.Game ()
sacrificeInBatch settle asOf = Monad.void . Core.sacrificeIn settle SacrificeCause.Ordinary (Just asOf)

-- CR 121.1, one card at a time per CR 121.2, with CR 614's say first (CR 121.6).
-- An empty library records the failed draw, which CR 704.5b makes a loss at the
-- next state-based-action check. Shared by the draw step, opening hands and the
-- Draw effect.
--
-- The tally and the event are for CR 121.2's "individual card draws": each draw
-- is its own event, carrying which of this player's draws this turn it was, so a
-- card can ask (CR 702.94a). Both happen only when the card actually moved --
-- an empty library draws nothing, and a CR 616.1 loop that cancelled the move
-- means no card reached the hand, so neither is a draw to count.
--
-- CR 121.9's reveal window closes the draw, and it is inside this funnel rather
-- than beside its callers because rule 121.9 says "as they draw it": every route
-- that draws -- the draw step, an opening hand, a Draw effect -- opens the same
-- window, and none of them learns that it did.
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

-- The single discard funnel (CR 701.9a). `pid` is the discarding player, whom that
-- rule makes the card's owner either way, and `cause` is why (see DiscardCause).
--
-- The move goes through the CR 400.7 funnel, so a discarded card gets a new
-- incarnation and Rest in Peace's redirect composes. The EVENT is what this adds,
-- and it is not redundant with the Moved event: per CR 701.9c a redirected discard
-- is still a discard while its Moved event no longer reads hand-to-graveyard, so a
-- discard trigger reads this record and never the zone pair.
--
-- Recorded only when the move COMPLETED -- an unknown id or a cancelled CR 616.1
-- loop must record nothing (CR 603.2g). The id recorded is the one the funnel
-- MINTED, since CR 702.29c's abilities trigger from wherever the card winds up.
discard :: Settle.Settle -> DiscardCause.DiscardCause -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
discard settle cause pid oid = Monad.void (Core.discardReturning settle cause Nothing pid oid)
