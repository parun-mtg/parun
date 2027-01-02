{-# LANGUAGE Safe #-}

-- | Card advantage, which no CR rule defines: Toofer, Keeper of the Full Grip's
-- reminder text and rulings of 2024-11-08, and
-- docs/decisions/when-a-spell-gains-its-controller-card-advantage.md.
module Parun.Engine.CardAdvantage where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Ante as Ante
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ResolutionMoment as ResolutionMoment
import qualified Parun.Types.Resolving as Resolving
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- | How many cards each player has: those in their hand and those representing
-- the permanents they control, a merged or melded one being several (CR 731.2,
-- 701.42a) and a token none (CR 111.6).
cardsHeld :: GameState.GameState -> Map.Map PlayerId.PlayerId Integer
cardsHeld gs =
  let grants = Projection.controlGrants gs
      permanents = Map.fromListWith (+) $ do
        oid <- Set.toList (GameState.battlefield gs)
        obj <- Maybe.maybeToList (Game.lookupObject oid gs)
        pid <- Maybe.maybeToList (Projection.controllerOfGiven grants oid gs)
        pure (pid, toInteger (Foldable.length (Ante.cardsOf obj)))
   in Map.unionWith (+) (fmap (toInteger . Seq.length) (GameState.hand gs)) permanents

-- | How each player's `cardsHeld` changed from the first game to the second,
-- leaving out a player whose did not.
changeOver :: GameState.GameState -> GameState.GameState -> Map.Map PlayerId.PlayerId Integer
changeOver before after = Map.filter (/= 0) (Map.unionWith (+) (cardsHeld after) (fmap negate (cardsHeld before)))

-- | CR 601.2i: stamp the spell that has just become cast with what its casting
-- changed since `before`, the game it was announced in. Forced, so that it
-- holds neither game.
noteCast :: GameState.GameState -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
noteCast before sid gs =
  let change = changeOver before gs
   in seq change gs {GameState.objects = Map.adjust (\obj -> obj {Object.cardsOverCast = change}) sid (GameState.objects gs)}

-- | Record that the spell which began to resolve on the board `before`, and has
-- now left the stack, gained its controller card advantage, if it did. One with
-- no legal target did not resolve (CR 608.2b); a FENCE, since no cast in the
-- pool is known to leave its controller up on cards by itself.
noteResolved :: GameState.GameState -> Resolving.Resolving -> Game.Type.Game ()
noteResolved before began = do
  gs <- State.get
  let spell = Resolving.object began
      you = Resolving.controller began
      change = Map.unionWith (+) (foldMap Object.cardsOverCast (Game.lookupObject spell before)) (changeOver before gs)
      changeOf pid = Map.findWithDefault 0 pid change
      gained = changeOf you > Foldable.sum (fmap changeOf (Game.opponentsOf you gs))
      cause = Cause.MkCause {Cause.controller = you, Cause.source = spell, Cause.keyword = Nothing, Cause.kind = Just StackObjectKind.Spell}
  Monad.when (Resolving.kind began == StackObjectKind.Spell && not (fizzled before spell gs) && gained)
    . Event.causedBy (Just cause)
    $ State.modify' (Event.recordAct PlayerAction.GainCardAdvantage you)

-- | CR 608.2b: has the log since `before` marked this spell as having no legal
-- target?
fizzled :: GameState.GameState -> ObjectId.ObjectId -> GameState.GameState -> Bool
fizzled before spell gs =
  let eventsOf = TurnRegisters.events . GameState.turn
      marks logged = case LoggedEvent.event logged of
        GameEvent.Resolving mark -> Resolving.object mark == spell && Resolving.moment mark == ResolutionMoment.NoLegalTarget
        _ -> False
   in Foldable.any marks (Seq.drop (Seq.length (eventsOf before)) (eventsOf gs))
