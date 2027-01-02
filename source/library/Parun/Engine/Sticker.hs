{-# LANGUAGE Safe #-}

-- | CR 123.3: putting a sticker a player has access to
-- (Parun.Engine.StickerSupply) on an object.
module Parun.Engine.Sticker where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Event.Counters as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.NameWords as NameWords
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.StickerSupply as StickerSupply
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.StickerPut as StickerPut
import qualified Parun.Types.StickerRef as StickerRef

-- | CR 123.3c / 107.17a.
payTickets :: ObjectId.ObjectId -> StickerRef.StickerRef -> GameState.GameState -> GameState.GameState
payTickets oid ref gs = case fmap Object.owner (Game.lookupObject oid gs) of
  Nothing -> gs
  Just owner -> snd (Event.removePlayerCounters owner PlayerCounterKind.Ticket owner (StickerSupply.ticketCost ref gs) gs)

-- | CR 123.3 / 613.7k, with the placement recorded. CR 123.6b: @position@ is a
-- name sticker's. @outside@: the object is not in the game yet, so the event
-- names none.
put :: Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> StickerRef.StickerRef -> Maybe Natural.Natural -> GameState.GameState -> GameState.GameState
put outside placer oid ref position gs =
  Event.recordEvent (GameEvent.StickerPut StickerPut.MkStickerPut {StickerPut.placer = placer, StickerPut.object = if outside then Nothing else Just oid, StickerPut.kind = StickerRef.kind ref}) (stage oid ref position gs)

-- | `put` without its event: the sticker already on the object when a game
-- begins, which no one placed (a scenario's board).
stage :: ObjectId.ObjectId -> StickerRef.StickerRef -> Maybe Natural.Natural -> GameState.GameState -> GameState.GameState
stage oid ref position gs =
  let (ts, stamped) = Game.freshTimestamp gs
      placement = StickerPlacement.MkStickerPlacement {StickerPlacement.sticker = ref, StickerPlacement.timestamp = ts, StickerPlacement.position = position}
   in stamped {GameState.objects = Map.adjust (\o -> o {Object.stickers = Object.stickers o |> placement}) oid (GameState.objects stamped)}

-- | CR 123.3d: this sticker leaves the first of these objects it is on.
takeOff :: [ObjectId.ObjectId] -> StickerRef.StickerRef -> GameState.GameState -> GameState.GameState
takeOff oids ref gs =
  let isIt p = StickerPlacement.sticker p == ref
      holds oid = maybe False (Foldable.any isIt . Object.stickers) (Game.lookupObject oid gs)
      without o = o {Object.stickers = Seq.filter (not . isIt) (Object.stickers o)}
   in case Foldable.find holds oids of
        Nothing -> gs
        Just oid -> gs {GameState.objects = Map.adjust without oid (GameState.objects gs)}

-- | CR 123.3, among what `StickerSupply.offered` allows; when @optional@ the
-- placer may decline (CR 702.33h's "may"). CR 123.3b: an object the placer does
-- not own takes nothing. CR 123.6b, 123.3c: a name sticker's position is chosen
-- and the tickets paid as it goes on. CR 123.3d: given @from@, the sticker is
-- moved off one of those objects, its tickets unpaid; the move puts it
-- (docs/synthetic-readings/whether-moving-a-sticker-puts-it-on-its-new-object.md).
-- @outside@ is `put`'s.
place :: Bool -> Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> Set.Set StickerKind.StickerKind -> Maybe Natural.Natural -> Bool -> Maybe [ObjectId.ObjectId] -> Game.Type.Game (Maybe StickerRef.StickerRef)
place outside optional placer oid kinds cap free from = do
  gs <- State.get
  let owned = fmap Object.owner (Game.lookupObject oid gs) == Just placer
      candidates = StickerSupply.offered placer oid kinds cap free from gs
  picked <-
    if not owned
      then pure Nothing
      else
        if optional
          then Game.mayChooseAmong (\decider who -> Prompt.ChooseStickerOrNone decider who oid) placer candidates
          else Game.chooseAmong (\decider who -> Prompt.ChooseSticker decider who oid) placer candidates
  Foldable.for_ picked $ \ref -> do
    position <- if StickerRef.kind ref == StickerKind.Name then fmap Just (namePosition oid) else pure Nothing
    State.modify' $ case from of
      Just oids -> takeOff (filter (/= oid) oids) ref
      Nothing -> if free then id else payTickets oid ref
    State.modify' (put outside placer oid ref position)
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
