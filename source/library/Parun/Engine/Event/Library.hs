{-# LANGUAGE Safe #-}

-- Shuffling, reordering and scrying a library (CR 701.24, 701.22).
module Parun.Engine.Event.Library where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Event.Reveal as Reveal
import qualified Parun.Engine.Game as Game
import qualified Parun.Types.Arrival as Arrival
import qualified Parun.Types.ArrivalEnd as ArrivalEnd
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OpenSearch as OpenSearch
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Zone as Zone

-- Ask the interpreter to shuffle this player's library (CR 103.3 / 701.24).
--
-- Here rather than in Parun.Engine.Mulligan, which is where it used to live, so
-- that a library is randomized in exactly one place now that a CR 614.6 redirect
-- shuffles one (see changeZoneAttaching). Parun.Engine.Mulligan sits ABOVE this
-- module, so the setup callers reach down to it and this one does not have to
-- reach up.
--
-- CR 701.20d / 701.20e: every card shuffled is reordered, so each one revealed or
-- looked at becomes a new object (forgetShown). Parun.VisibilitySpec's "CR
-- 701.20d a revealed card shuffled into its library" case is the proof.
shuffleLibrary :: PlayerId.PlayerId -> Game.Type.Game ()
shuffleLibrary = shuffleLibraryExcept Set.empty

-- CR 701.24g: a redirect's shuffle of `pid`'s library, leaving out the cards
-- the open arrivingTogether scope already put at an end of it (noteArrival),
-- which then go back to that end in the order they held. A card put there LATER
-- in the scope lands on the shuffled library and needs nothing. Still one
-- Prompt.Shuffle and one Shuffle event (CR 701.24f). data/scenarios/zone-change's
-- CR 701.24g Wrath of God scenarios are the proof, in both orders of the moves.
shuffleAroundArrivals :: PlayerId.PlayerId -> Game.Type.Game ()
shuffleAroundArrivals pid = do
  pending <- State.gets (foldMap Foldable.toList . Scratch.arrivals . GameState.scratch)
  let placedAt position =
        Set.fromList
          ( do
              arrival <- pending
              Monad.guard (Arrival.owner arrival == pid)
              Monad.guard (Arrival.end arrival == ArrivalEnd.IntoLibrary position)
              Foldable.toList (Arrival.cards arrival)
          )
      tops = placedAt LibraryPosition.Top
      bottoms = placedAt LibraryPosition.Bottom
      regroup pile =
        let (top, rest) = Seq.partition (\x -> Set.member x tops) pile
            (bottom, middle) = Seq.partition (\x -> Set.member x bottoms) rest
         in top <> middle <> bottom
  shuffleLibraryExcept (tops <> bottoms) pid
  State.modify' (\g -> g {GameState.library = Map.adjust regroup pid (GameState.library g)})

-- CR 701.24a / 608.2f: the shuffle of a redirect that took an entry (Don't
-- Blink), its cards now in `pid`'s library. "If one or more creatures would
-- enter" is one shuffle for all that enter together, so inside an open event it
-- waits for the event to close (Scratch.pendingShuffles, which
-- Resolve.Common.runPendingShuffles spends once per library). Proved by the
-- scenario dont-blink-shuffles-two-creatures-entering-together-in-one-shuffle.
shuffleForEntry :: PlayerId.PlayerId -> Game.Type.Game ()
shuffleForEntry pid = do
  open <- State.gets Record.eventOpen
  if open
    then State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.pendingShuffles = Scratch.pendingShuffles (GameState.scratch gs) Seq.|> pid}})
    else shuffleLibrary pid

-- shuffleLibrary leaving `leftOut` out: CR 701.24b's found cards, which "aren't
-- included in the shuffle, even though they remain in the library". They keep
-- their places, and are not reordered, so none of them becomes a new object.
shuffleLibraryExcept :: Set.Set ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
shuffleLibraryExcept leftOut pid = do
  gs <- State.get
  let whole = Game.zoneMembers Zone.Library pid gs
      ids = filter (\x -> Set.notMember x leftOut) whole
  answer <- Game.ask (Prompt.Shuffle ids)
  let mixed = Game.honourShuffle ids answer
      refill remaining oid
        | Set.member oid leftOut = (remaining, oid)
        | otherwise = case remaining of
            next : rest -> (rest, next)
            [] -> ([], oid)
      shuffled = snd (Traversable.mapAccumL refill mixed whole)
  -- modify' rather than putting `gs` back: it was read before the prompt, and a
  -- prompt may write state -- Game.choose writes Bookkeeping.sinceQuestion. This one
  -- does not (Prompt.Shuffle is bare, being randomness rather than a choice),
  -- so this is defending the invariant rather than fixing a live bug.
  State.modify' (\g -> g {GameState.library = Map.insert pid (Seq.fromList shuffled) (GameState.library g)})
  State.modify' (Reveal.forgetAllShown mixed)
  -- CR 701.23h: the search of this library ends with its shuffle, and the next
  -- is a new one.
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.openSearches = Seq.filter ((/= pid) . OpenSearch.owner) (Scratch.openSearches (GameState.scratch g))}})
  State.modify' (Record.recordEvent (GameEvent.PlayerActed (PlayerActed.MkPlayerActed PlayerAction.Shuffle pid)))

-- Write a whole new order back to a player's library: CR 701.22a's scry, CR
-- 701.25a's surveil and CR 701.29a's fateseal, CR 401.4's arrangement and CR
-- 701.30a's clash.
--
-- `placed` is the cards the instruction put back, wherever they land -- the
-- reordered ones of CR 701.20d / 701.20e, each of which becomes a new object if
-- it was revealed or looked at (forgetShown), as a card put into the
-- library it is already in does (stayPut). Parun.ClashSpec's "CR 701.20d a
-- card the clash bottoms" case is the proof.
reorderLibrary :: PlayerId.PlayerId -> [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
reorderLibrary pid placed order gs =
  Reveal.forgetAllShown placed gs {GameState.library = Map.insert pid (Seq.fromList order) (GameState.library gs)}

-- The top `n` CARDS of `pid`'s library (CR 108.2), and every other object in it
-- in library order. A token put there waits for CR 704.5d and is no card, so the
-- look passes it; it stays among the rest, since a rewrite of the library
-- (reorderLibrary) must keep it, and where among them is unobservable.
topCards :: Integer -> PlayerId.PlayerId -> GameState.GameState -> ([ObjectId.ObjectId], [ObjectId.ObjectId])
topCards n pid gs =
  let looked = List.genericTake n (Game.cardsIn Zone.Library pid gs)
   in (looked, filter (\x -> Foldable.notElem x looked) (Game.zoneMembers Zone.Library pid gs))

-- CR 701.22a: one player's scry DECISION, answered with the cards looked at,
-- the library order it makes and how many went to the bottom -- Nothing where
-- there was nothing to look at. A
-- short library is looked at as far as it goes; rule 701.22 states no penalty
-- for scrying more than there is. The move and the CR 701.22d event come after every scryer has
-- decided (CR 701.22c): the Scry arm's, or scryInstruction's for its one.
--
-- The library is REWRITTEN rather than funnelled through changeZone:
-- nothing crosses a zone boundary, so CR 400.7 mints no new incarnation and the
-- ids the prompt named still move; CR 701.20e's new objects come after
-- (reorderLibrary). Looking mints nothing either (CR 701.20b).
--
-- Every card looked at is logged (look) before the question, and where
-- none is asked: the look is the rule's, the question the engine's.
decideScry :: Integer -> PlayerId.PlayerId -> Game.Type.Game (PlayerId.PlayerId, Maybe Scried)
decideScry n pid = do
  gs <- State.get
  let (looked, beneath) = topCards n pid gs
  Foldable.traverse_ (Reveal.look pid) looked
  -- A single looked-at card that is the whole library IS a decision: The
  -- Temporal Anchor sees it put on the bottom (PlayerAction.ScryToBottom).
  if Foldable.null looked
    then pure (pid, Nothing)
    else do
      answer <- Game.choose (Prompt.ChooseScry (Decide.deciderFor pid gs) pid looked)
      let (toBottom, onTop) = splitLooked looked answer
      pure (pid, Just (MkScried looked (onTop <> beneath <> toBottom) (List.genericLength toBottom)))

-- | One player's decided scry: the cards looked at, the library's new order,
-- and how many of them went to the bottom.
data Scried = MkScried [ObjectId.ObjectId] [ObjectId.ObjectId] Natural.Type.Natural

-- | CR 701.22a / 701.22d: move one player's decided scry into place, then
-- record the scry, counting the cards looked at (Celeborn the Wise's ruling:
-- the cards actually looked at, not the N), and, where one or more cards went
-- to the bottom, the PlayerAction.ScryToBottom that counts them.
completeScry :: PlayerId.PlayerId -> Maybe Scried -> GameState.GameState -> GameState.GameState
completeScry pid decided =
  let bottomed = case decided of
        Just (MkScried _ _ n) | n > 0 -> Record.recordEvent (GameEvent.CountedAct (CountedAct.MkCountedAct PlayerAction.ScryToBottom pid n Nothing))
        _ -> id
      lookedAt = maybe 0 (\(MkScried looked _ _) -> List.genericLength looked) decided :: Natural.Type.Natural
   in bottomed . Record.recordEvent (GameEvent.CountedAct (CountedAct.MkCountedAct PlayerAction.Scry pid lookedAt Nothing)) . maybe id (\(MkScried looked whole _) -> reorderLibrary pid looked whole) decided

-- Repair a look-and-split answer into the two groups the effect then moves: the
-- cards going AWAY from the top, and the cards staying on top in reading order.
--
-- Filtered, deduped and COMPLETED, Effect.Discard's arm's posture: a card named
-- in neither list stays on top behind the ones that were named, and a card named
-- in BOTH goes away, the first list winning. One function for all three keyword
-- actions, the repair being a question about the ANSWER.
splitLooked :: [ObjectId.ObjectId] -> ([ObjectId.ObjectId], [ObjectId.ObjectId]) -> ([ObjectId.ObjectId], [ObjectId.ObjectId])
splitLooked looked (away, kept) =
  let named xs = ListUtils.nubOrd (filter (\c -> Foldable.elem c looked) xs)
      leaving = named away
      onTop = filter (\c -> Foldable.notElem c leaving) (named kept)
      unnamed = filter (\c -> Foldable.notElem c leaving && Foldable.notElem c onTop) looked
   in (leaving, onTop <> unnamed)
