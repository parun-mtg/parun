{-# LANGUAGE Safe #-}

-- | CR 309 and CR 701.49: dungeon cards, the venture marker, and venturing into
-- the dungeon.
--
-- A dungeon's rooms, their arrows and their effects are card data
-- (Parun.Types.Face.rooms), and this module supplies every room ability's
-- trigger condition, which CR 309.4c says is not printed.
module Parun.Engine.Dungeon where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.DungeonRoom as DungeonRoom
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LimitedAct as LimitedAct
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.RoomIndex as RoomIndex
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.VentureMarkerEntered as VentureMarkerEntered
import qualified Parun.Types.Zone as Zone

-- | CR 309.1 \/ 205.2a. Projected, since a copy or type-changing effect (CR
-- 613.1a, 613.1d) reaches a card in any zone
-- (data/scenarios/dungeon/cr-309-2a-bombardment-makes-a-dungeon-a-missile-so-a-venture-starts-another.json).
isDungeon :: ObjectId.ObjectId -> GameState.GameState -> Bool
isDungeon oid gs = Set.member CardType.Dungeon (Projection.cardTypesOf oid gs)

-- | CR 309.3: the dungeon card this player owns (CR 309.2a) in the command zone.
--
-- The one carrying the venture marker wins: an effect that ends can leave two,
-- and `enter` took CR 309.4a's single marker off the other.
inDungeon :: PlayerId.PlayerId -> GameState.GameState -> Maybe ObjectId.ObjectId
inDungeon pid gs =
  let dungeons = filter (\x -> isDungeon x gs) (Game.zoneMembers Zone.Command pid gs)
      marked oid = Maybe.isJust (Object.ventureRoom =<< Game.lookupObject oid gs)
   in Maybe.listToMaybe (filter marked dungeons <> dungeons)

-- | CR 309.4: topmost first.
roomsOf :: ObjectId.ObjectId -> GameState.GameState -> Seq.Seq (DungeonRoom.DungeonRoom Card.Type.Card)
roomsOf oid gs = maybe Seq.empty Face.rooms (Game.faceOf oid gs)

roomAt :: RoomIndex.RoomIndex -> Seq.Seq (DungeonRoom.DungeonRoom Card.Type.Card) -> Maybe (DungeonRoom.DungeonRoom Card.Type.Card)
roomAt room = Seq.lookup (Natural.toIntSaturating (RoomIndex.unwrap room))

-- | CR 309.6. Parun.CardSpec's lint holds position and the absence of arrows
-- together by requiring the last room to be the only exitless one.
isBottommost :: Seq.Seq a -> RoomIndex.RoomIndex -> Bool
isBottommost rooms room = RoomIndex.unwrap room + 1 == Natural.length rooms

-- | CR 309.4c, whose sentence has no intervening "if".
roomAbility :: RoomIndex.RoomIndex -> DungeonRoom.DungeonRoom Card.Type.Card -> TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)
roomAbility room dungeonRoom =
  Mint.triggerOf (TriggerCondition.RoomEntered room) Nothing (DungeonRoom.ability dungeonRoom)

-- | CR 309.4c: every room ability of every dungeon card in the command zone,
-- minted rather than printed: there is nothing on the card's face for
-- Event.gatherTriggers to read. With TriggerSource.OfObject, a room ability
-- chooses targets (CR 603.3d) and resolves as a permanent's trigger does.
abilities :: GameState.GameState -> [(TriggerSource.TriggerSource, PlayerId.PlayerId, TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
abilities gs =
  do
    oid <- Set.toList (GameState.command gs)
    obj <- Maybe.maybeToList (Game.lookupObject oid gs)
    (index, room) <- zip [0 ..] (Foldable.toList (roomsOf oid gs))
    pure (TriggerSource.OfObject oid, Object.owner obj, roomAbility (RoomIndex.MkRoomIndex index) room)

-- | CR 704.5t \/ 309.6: the dungeon cards whose owner must remove them from the
-- game.
--
-- "Has triggered but not yet left the stack" also asks the unscanned
-- VentureMarkerEntered naming this dungeon: Engine.performSettle runs this pass
-- before placePendingTriggers, so a room ability triggered on an event this
-- settle has not yet scanned is on no stack and in no batch.
finished :: GameState.GameState -> [ObjectId.ObjectId]
finished gs =
  let onStack oid = Foldable.any (fromDungeon oid) (Game.allStacks gs)
      fromDungeon oid stacked = case fmap Object.source (Game.lookupObject stacked gs) of
        Just (Source.OfTrigger triggered) -> TriggeredAbilitySource.source triggered == oid
        _ -> False
      pending oid = Foldable.any (aboutDungeon oid) (Event.unscannedEvents gs)
      aboutDungeon oid event = case event of
        GameEvent.VentureMarkerEntered (VentureMarkerEntered.MkVentureMarkerEntered _ entered _) -> entered == oid
        _ -> False
      isFinished oid = case Game.lookupObject oid gs of
        Nothing -> False
        Just obj -> case Object.ventureRoom obj of
          Nothing -> False
          Just room -> isBottommost (roomsOf oid gs) room && not (onStack oid) && not (pending oid)
   in filter isFinished (Set.toList (GameState.command gs))

-- | CR 701.49a \/ 701.49d. Read off the PRINTED card: CR 309.2 keeps it outside
-- the game, which is not a zone (CR 400.11), so there is no object to project.
--
-- TWO clauses: CR 701.49d narrows the choice to the indicated dungeon TYPE (CR
-- 205.3p), and Face.dungeonEntryQuality is the card's own "you can't enter this
-- dungeon unless ...". The two coincide on Undercity, but a dungeon carrying a
-- quality and forbidding nothing would answer the first and not the second.
enterable :: Maybe Subtype.Subtype -> GameState.GameState -> PrintingId.PrintingId -> Bool
enterable quality gs printingId = case fmap Card.frontFace (Game.cardOfPrinting printingId gs) of
  -- Unreachable: Parun.Engine.Setup interns every Deck.dungeons entry as it fills
  -- Player.dungeons.
  Nothing -> False
  Just face ->
    Foldable.all (\indicated -> Foldable.elem indicated (TypeLine.subtypes (Face.typeLine face))) quality
      && Foldable.all (\required -> quality == Just required) (Face.dungeonEntryQuality face)

-- CR 701.49a. Minted here rather than at setup, since CR 309.2 keeps dungeon
-- cards outside the game. Nothing is taken out of Player.dungeons: CR 309.5b lets
-- the same card be brought back in after it is finished.
--
-- Ascending by interned id, so a transcript is deterministic.
enter :: PlayerId.PlayerId -> Maybe Subtype.Subtype -> Game.Type.Game ()
enter pid quality = do
  gs0 <- State.get
  let owned = maybe Set.empty Player.dungeons (Map.lookup pid (GameState.players gs0))
      -- CR 309.2a's "from outside the game": a card of the supply already in
      -- the command zone is not, whatever it is now.
      inGame =
        Set.fromList
          ( do
              oid <- Game.zoneMembers Zone.Command pid gs0
              Just (Source.OfCard printingId) <- [fmap Object.source (Game.lookupObject oid gs0)]
              pure printingId
          )
      -- CR 800.4d: a player who has left brings no card in
      -- (Parun.RestartSpec's "a player leaving as they pick a room").
      eligible = if Foldable.elem pid (Game.stillPlaying gs0) then Set.filter (enterable quality gs0) (Set.difference owned inGame) else Set.empty
  picked <- Game.chooseAmong Prompt.ChooseDungeon pid (Set.toAscList eligible)
  Foldable.for_ picked $ \printingId -> do
    -- Re-read, because the choice above wrote the answer into the transcript:
    -- gs0 is the state before the prompt and minting off it would drop that.
    gs <- State.get
    let (oid, gs1) = Game.freshObjectId gs
        (ts, gs2) = Game.freshTimestamp gs1
        obj =
          (Object.newSettled pid (Source.OfCard printingId) Zone.Command ts)
            { Object.identity = Just (Game.mintIdentity oid pid),
              -- CR 309.4a.
              Object.ventureRoom = Just RoomIndex.topmost
            }
        -- CR 309.4a's "their venture marker" is one marker, so it leaves any
        -- other command-zone card of theirs.
        unmarked o = if Object.owner o == pid && Object.zone o == Zone.Command then o {Object.ventureRoom = Nothing} else o
        gs3 =
          Game.insertIntoZone
            Zone.Command
            LibraryPosition.defaultValue
            pid
            oid
            gs2 {GameState.objects = Map.insert oid obj (fmap unmarked (GameState.objects gs2))}
    State.put (Event.recordEvent (GameEvent.VentureMarkerEntered (VentureMarkerEntered.MkVentureMarkerEntered pid oid RoomIndex.topmost)) gs3)

-- CR 309.5b \/ 701.49c, and the CR 704.5t state-based action. Removed from the
-- GAME and not to a zone (CR 309.2c, 400.11), so the object ceases to be.
--
-- CR 309.7: a player completes a dungeon AS it is removed, so the tally, the
-- name and GameEvent.PlayerActed are written here, the one function both roads
-- go through. The OWNER completes it (CR 309.6).
--
-- The event is recorded on the stripped state, so a trigger gathered from it
-- cannot see the dungeon card.
remove :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
remove oid gs = case Game.lookupObject oid gs of
  Nothing -> gs
  Just obj ->
    let owner = Object.owner obj
        -- Nothing for an object with no readable face: unreachable, `enter` always
        -- minting one.
        name = fmap Face.name (Game.faceOf oid gs)
        completed p =
          p
            { Player.completedDungeons = Player.completedDungeons p + 1,
              Player.completedDungeonNames = maybe id Set.insert name (Player.completedDungeonNames p)
            }
        stripped = Game.deleteObject oid gs
     in Event.recordAct
          PlayerAction.CompleteDungeon
          owner
          stripped {GameState.players = Map.adjust completed owner (GameState.players stripped)}

-- CR 701.49b. The arrow is the player's choice where there are several (CR
-- 309.5a), asked through Game.chooseAmong, since the move is mandatory.
advance :: PlayerId.PlayerId -> ObjectId.ObjectId -> RoomIndex.RoomIndex -> Game.Type.Game ()
advance pid oid room = do
  -- Ascending, so a transcript is deterministic.
  gs <- State.get
  let exits = foldMap (Set.toAscList . DungeonRoom.exits) (roomAt room (roomsOf oid gs))
  picked <- Game.chooseAmong (\decider asked -> Prompt.ChooseRoom decider asked oid) pid exits
  Foldable.for_ picked $ \chosen ->
    State.modify' $ \g ->
      Event.recordEvent
        (GameEvent.VentureMarkerEntered (VentureMarkerEntered.MkVentureMarkerEntered pid oid chosen))
        g {GameState.objects = Map.adjust (\o -> o {Object.ventureRoom = Just chosen}) oid (GameState.objects g)}

-- | CR 701.49, the rule's three cases in its own order.
--
-- CR 701.49d's "venture into [quality]" carries the quality into both roads
-- that ENTER a dungeon, and nowhere else.
--
-- The third case is REACHABLE but rare: CR 704.5t normally removes the finished
-- dungeon before its player next has priority, so it takes two ventures inside
-- one resolution.
--
-- CR 101.2: a player an effect limits does nothing at all, CR 701.49d's venture
-- into Undercity included (data/scenarios/dungeon's Keen-Eared Sentry
-- scenarios).
venture :: PlayerId.PlayerId -> Maybe Subtype.Subtype -> Game.Type.Game ()
venture pid quality = do
  gs <- State.get
  Monad.unless (PlayerEffect.prohibitsMore LimitedAct.Venture 1 pid gs) $ case inDungeon pid gs of
    Nothing -> enter pid quality
    Just oid -> case Object.ventureRoom =<< Game.lookupObject oid gs of
      -- A dungeon whose marker `enter` moved to another of this player's, while an
      -- effect made it something else. Treated as CR 701.49a's case rather than
      -- silently doing nothing.
      Nothing -> enter pid quality
      Just room
        | isBottommost (roomsOf oid gs) room -> do
            State.modify' (remove oid)
            enter pid quality
        | otherwise -> advance pid oid room
