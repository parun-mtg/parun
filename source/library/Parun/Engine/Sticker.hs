{-# LANGUAGE Safe #-}

-- | CR 123.3: the stickers a player has access to, and putting one on an
-- object. Availability is computed, never stored: a move to a hidden zone frees
-- a sticker with no bookkeeping (CR 123.5).
module Parun.Engine.Sticker where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Event.Counters as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.NameWords as NameWords
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Types.AbilitySticker as AbilitySticker
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PowerToughnessSticker as PowerToughnessSticker
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.StickerContent as StickerContent
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.StickerPut as StickerPut
import qualified Parun.Types.StickerRef as StickerRef
import qualified Parun.Types.StickerSheet as StickerSheet

-- | CR 123.3a: every sticker on one sheet, by position.
refsOn :: PlayerId.PlayerId -> Natural.Natural -> StickerSheet.StickerSheet -> [StickerRef.StickerRef]
refsOn pid slot sheet =
  do
    kind <- [minBound .. maxBound]
    i <- takeWhile (Maybe.isJust . Game.sheetContent sheet kind) [0 ..]
    pure (StickerRef.MkStickerRef {StickerRef.owner = pid, StickerRef.sheet = slot, StickerRef.kind = kind, StickerRef.index = i})

-- | CR 123.3 / 123.2c: the stickers of these kinds on the player's chosen
-- sheets that are on no object they own, in any zone. CR 123.3 reads current
-- ownership, so a stickered card that changed owners frees its sticker, and CR
-- 730.4 puts main-game objects outside a subgame, so they use none up there.
-- Parun.StickerSpec's "CR 123.3 a stickered card changing owners" and "CR 730.4"
-- prove them.
available :: PlayerId.PlayerId -> Set.Set StickerKind.StickerKind -> GameState.GameState -> [StickerRef.StickerRef]
available pid kinds gs = case Map.lookup pid (GameState.players gs) of
  Nothing -> []
  Just player ->
    let used =
          Set.fromList
            ( do
                obj <- Map.elems (GameState.objects gs)
                Monad.guard (Object.owner obj == pid)
                p <- Foldable.toList (Object.stickers obj)
                pure (StickerPlacement.sticker p)
            )
        printed =
          do
            (slot, sheet) <- zip [0 :: Natural.Natural ..] (Foldable.toList (Player.stickerSheets player))
            Monad.guard (Set.member slot (Player.chosenStickerSheets player))
            ref <- refsOn pid slot sheet
            Monad.guard (Set.member (StickerRef.kind ref) kinds)
            pure ref
     in filter (\ref -> Set.notMember ref used) printed

-- | CR 123.3c / 107.17a: a sticker's ticket cost, printed on its sheet; a name
-- or art sticker has none.
ticketCost :: StickerRef.StickerRef -> GameState.GameState -> Natural.Natural
ticketCost ref gs = case Game.stickerContent ref gs of
  Just (StickerContent.Ability sticker) -> AbilitySticker.tickets sticker
  Just (StickerContent.PowerToughness sticker) -> PowerToughnessSticker.tickets sticker
  Just (StickerContent.Name _) -> 0
  Just StickerContent.Art -> 0
  Nothing -> 0

-- | CR 123.3 / 123.3c: the stickers `pid` may put on `oid`: `available`, less
-- each whose ticket cost is above `cap` and, unless the placement is free,
-- above the ticket counters of `oid`'s owner.
offered :: PlayerId.PlayerId -> ObjectId.ObjectId -> Set.Set StickerKind.StickerKind -> Maybe Natural.Natural -> Bool -> GameState.GameState -> [StickerRef.StickerRef]
offered pid oid kinds cap free gs =
  let owner = fmap Object.owner (Game.lookupObject oid gs)
      tickets = maybe 0 (Map.findWithDefault 0 PlayerCounterKind.Ticket . Player.counters) (owner >>= \o -> Map.lookup o (GameState.players gs))
      fits ref =
        let cost = ticketCost ref gs
         in maybe True (cost <=) cap && (free || cost <= tickets)
   in filter fits (available pid kinds gs)

-- | CR 123.3c / 107.17a: the owner of `oid` removes the sticker's ticket cost,
-- through Event.removePlayerCounters.
payTickets :: ObjectId.ObjectId -> StickerRef.StickerRef -> GameState.GameState -> GameState.GameState
payTickets oid ref gs = case fmap Object.owner (Game.lookupObject oid gs) of
  Nothing -> gs
  Just owner -> snd (Event.removePlayerCounters PlayerCounterKind.Ticket owner (ticketCost ref gs) gs)

-- | CR 123.3 / 613.7k: put the sticker on the object, stamped now, and record
-- the placement for "whenever you place a sticker". CR 123.6b: @position@ is a
-- name sticker's.
put :: PlayerId.PlayerId -> ObjectId.ObjectId -> StickerRef.StickerRef -> Maybe Natural.Natural -> GameState.GameState -> GameState.GameState
put placer oid ref position gs =
  Event.recordEvent (GameEvent.StickerPut StickerPut.MkStickerPut {StickerPut.placer = placer, StickerPut.object = oid, StickerPut.kind = StickerRef.kind ref}) (stage oid ref position gs)

-- | `put` without its event: the sticker already on the object when a game
-- begins, which no one placed (a scenario's board).
stage :: ObjectId.ObjectId -> StickerRef.StickerRef -> Maybe Natural.Natural -> GameState.GameState -> GameState.GameState
stage oid ref position gs =
  let (ts, stamped) = Game.freshTimestamp gs
      placement = StickerPlacement.MkStickerPlacement {StickerPlacement.sticker = ref, StickerPlacement.timestamp = ts, StickerPlacement.position = position}
   in stamped {GameState.objects = Map.adjust (\o -> o {Object.stickers = Object.stickers o |> placement}) oid (GameState.objects stamped)}

-- | CR 123.3: the placer puts one sticker of these kinds on the object, asked
-- among what `offered` allows; when @optional@ the placer may decline (CR
-- 702.33h's "may"). CR 123.3b: an object the placer does not own takes
-- nothing. CR 123.6b: a name sticker's position is chosen as it goes on, and
-- CR 123.3c: the owner pays its tickets unless the placement is free. The
-- sticker placed, if any.
place :: Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> Set.Set StickerKind.StickerKind -> Maybe Natural.Natural -> Bool -> Game.Type.Game (Maybe StickerRef.StickerRef)
place optional placer oid kinds cap free = do
  gs <- State.get
  let owned = fmap Object.owner (Game.lookupObject oid gs) == Just placer
      candidates = offered placer oid kinds cap free gs
  picked <-
    if not owned
      then pure Nothing
      else
        if optional
          then Game.mayChooseAmong (\decider who -> Prompt.ChooseStickerOrNone decider who oid) placer candidates
          else Game.chooseAmong (\decider who -> Prompt.ChooseSticker decider who oid) placer candidates
  Foldable.for_ picked $ \ref -> do
    position <- if StickerRef.kind ref == StickerKind.Name then fmap Just (namePosition oid) else pure Nothing
    Monad.unless free (State.modify' (payTickets oid ref))
    State.modify' (put placer oid ref position)
  pure picked

-- | CR 123.6b: the object's CONTROLLER, or its owner for a card with none (CR
-- 108.4a, which Projection.controllerOf answers), chooses where the word goes:
-- the start, or after any number of the words now in its name, the longest
-- name's where it has several
-- (docs/decisions/where-a-name-stickers-word-goes-in-an-object-with-several-names.md).
-- An object whose names hold no word has one position and is not asked.
namePosition :: ObjectId.ObjectId -> Game.Type.Game Natural.Natural
namePosition oid = do
  gs <- State.get
  let most = Foldable.foldl' max 0 (fmap NameWords.wordCount (Set.toList (Projection.namesOf oid gs)))
  case Projection.controllerOf oid gs of
    Just pid | most > 0 -> Maybe.fromMaybe 0 <$> Game.chooseAmong (\decider who -> Prompt.ChooseNamePosition decider who oid) pid [0 .. most]
    _ -> pure 0
