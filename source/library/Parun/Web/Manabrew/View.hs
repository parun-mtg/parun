{-# LANGUAGE Safe #-}

-- | A game as the Manabrew protocol shows it to one seat, or to a spectator:
-- its GameViewDto, built from what that seat may see (Parun.Engine.PlayerView)
-- and nothing else.
--
-- Not implemented, each sent as the protocol's empty value (#10207): cards in
-- the ante, which it has no zone for; damage prevention, extra turns to come,
-- player keywords, commander casts and damage, dungeons, planes, schemes and
-- attractions; a card's class levels, saga chapters, station levels, choices,
-- granted keywords, alternative costs and lethal-damage forecast; a token's
-- script; and recorded actions, checkpoints and restore votes.
module Parun.Web.Manabrew.View where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.PlayerView as PlayerView.Engine
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Json.Value as Value
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.AbilityView as AbilityView
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Departure as Departure
import qualified Parun.Types.Drew as Drew
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KnownPrintings as KnownPrintings
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerDesignation as PlayerDesignation
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Result as Result
import qualified Parun.Types.RevealWindow as RevealWindow
import qualified Parun.Types.RoomHalf as RoomHalf
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.Status as Status
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Card as Web.Card
import qualified Parun.Web.Manabrew.Wire as Wire

-- | What the match says of its seats that the game does not know.
data Table = MkTable
  { -- | The seats in seating order.
    seats :: NonEmpty.NonEmpty PlayerId.PlayerId,
    -- | What each seat is called.
    naming :: Naming.Naming,
    -- | The set code and collector number each seat's deck gave a card, by
    -- its front face's name, which a client draws it by.
    prints :: Map.Map (PlayerId.PlayerId, Text.Text) (Text.Text, Text.Text)
  }
  deriving (Eq, Show)

-- | A board as one viewer sees it, with what its cards are drawn from.
data Board = MkBoard
  { table :: Table,
    game :: GameState.GameState,
    shown :: PlayerView.PlayerView,
    -- | The game's own cards by their faces' names, which their printed text
    -- is read from.
    cards :: Map.Map CardName.CardName Card.Card
  }

-- | CR 400.2: the game as a seat sees it, or with no seat as every player does.
boardFor :: Table -> Maybe PlayerId.PlayerId -> GameState.GameState -> Board
boardFor t viewer gs = boardOf t gs (PlayerView.Engine.viewFor (viewpointOf viewer) gs)

-- | The viewpoint of a seat, or with none the public one.
viewpointOf :: Maybe PlayerId.PlayerId -> Viewpoint.Viewpoint
viewpointOf = maybe Viewpoint.Public Viewpoint.Seat

boardOf :: Table -> GameState.GameState -> PlayerView.PlayerView -> Board
boardOf t gs view =
  MkBoard
    { table = t,
      game = gs,
      shown = view,
      cards = Map.fromList $ do
        printing <- Map.elems (KnownPrintings.byId (Bookkeeping.printings (GameState.bookkeeping gs)))
        face <- NonEmpty.toList (Card.faces (Printing.card printing))
        pure (Face.name face, Printing.card printing)
    }

-- | The GameViewDto.
gameView :: Text.Text -> Maybe PlayerId.PlayerId -> Board -> Value.Value
gameView gameId deciding board =
  let view = shown board
      seat = Value.text . Wire.player
      seatOrNull = maybe Value.null seat
   in Wire.fields
        [ ("gameId", Just (Value.text gameId)),
          ("turn", Just (Wire.natural (PlayerView.turn view))),
          ("step", Just (Value.string (step (GameState.turn (game board))))),
          ("combatAssignments", Just (Value.array (blocks view))),
          ("activePlayerId", Just (seat (PlayerView.active view))),
          -- The protocol has no word for nobody holding priority (CR 117).
          ("priorityPlayerId", Just (seat (Maybe.fromMaybe (PlayerView.active view) (PlayerView.priority view)))),
          ("players", Just (Value.array (fmap (player board) (PlayerView.seats view)))),
          ("zones", Just (Value.array (zones board))),
          ("stack", Just (Value.array (fmap (stacked board) (PlayerView.stack view)))),
          ("gameOver", Just (Value.boolean (Maybe.isJust (PlayerView.result view)))),
          ("winnerId", Just (seatOrNull (PlayerView.result view >>= winner))),
          ("monarchId", Just (seatOrNull (Map.lookup Crown.Monarch (PlayerView.crowns view)))),
          ("initiativeHolderId", Just (seatOrNull (PlayerView.initiative view))),
          ("dayTime", Just (Value.string (maybe "neither" daytime (PlayerView.daytime view)))),
          ("checkpoints", Just (Value.array [])),
          ("restoreVote", Just Value.null),
          ("snapshotRecording", Just (Value.boolean False)),
          ("decidingPlayerId", fmap seat deciding)
        ]

-- | CR 104.2a: the player who won; Nothing for a draw, and for a team (CR
-- 104.2c) or several players (CR 104.2b), which the protocol names no winner of.
winner :: Result.Result -> Maybe PlayerId.PlayerId
winner result = case result of
  Result.Won (pid :| []) -> Just pid
  Result.Won _ -> Nothing
  Result.TeamWon _ -> Nothing
  Result.Drawn -> Nothing

daytime :: Daytime.Daytime -> String
daytime d = case d of
  Daytime.Day -> "day"
  Daytime.Night -> "night"

-- | The step the turn is in. A first combat damage step (CR 510.4) is told
-- apart once its damage is dealt, when the engine schedules the second next.
step :: TurnRegisters.TurnRegisters -> String
step turn = case (TurnRegisters.phase turn, Seq.lookup 0 (TurnRegisters.remaining turn)) of
  (Phase.Combat CombatStep.CombatDamage, Just (Phase.Combat CombatStep.CombatDamage)) -> "combatFirstStrikeDamage"
  (phase, _) -> stepName phase

stepName :: Phase.Phase -> String
stepName phase = case phase of
  Phase.Beginning BeginningStep.Untap -> "untap"
  Phase.Beginning BeginningStep.Upkeep -> "upkeep"
  Phase.Beginning BeginningStep.DrawStep -> "draw"
  Phase.PrecombatMain -> "main1"
  Phase.Combat CombatStep.BeginningOfCombat -> "combatBegin"
  Phase.Combat CombatStep.DeclareAttackers -> "combatDeclareAttackers"
  Phase.Combat CombatStep.DeclareBlockers -> "combatDeclareBlockers"
  Phase.Combat CombatStep.CombatDamage -> "combatDamage"
  Phase.Combat CombatStep.EndOfCombat -> "combatEnd"
  Phase.PostcombatMain -> "main2"
  Phase.Ending EndingStep.EndStep -> "endOfTurn"
  Phase.Ending EndingStep.Cleanup -> "cleanup"

-- | The phase a step's name says, either combat damage step as one.
phaseNamed :: Text.Text -> Maybe Phase.Phase
phaseNamed name =
  let every =
        fmap Phase.Beginning [BeginningStep.Untap, BeginningStep.Upkeep, BeginningStep.DrawStep]
          <> [Phase.PrecombatMain]
          <> fmap Phase.Combat [CombatStep.BeginningOfCombat, CombatStep.DeclareAttackers, CombatStep.DeclareBlockers, CombatStep.CombatDamage, CombatStep.EndOfCombat]
          <> [Phase.PostcombatMain]
          <> fmap Phase.Ending [EndingStep.EndStep, EndingStep.Cleanup]
   in if name == Text.pack "combatFirstStrikeDamage" then Just (Phase.Combat CombatStep.CombatDamage) else Foldable.find ((== Text.unpack name) . stepName) every

-- | CR 509.1a: each block, a blocker and an attacker it blocks.
blocks :: PlayerView.PlayerView -> [Value.Value]
blocks view = do
  (attacker, blocking) <- Map.toList (PlayerView.blockers view)
  blocker <- Set.toList blocking
  pure (Value.object [Value.pair "blockerId" (Value.text (Wire.card blocker)), Value.pair "attackerId" (Value.text (Wire.card attacker))])

-- | A PlayerDto.
player :: Board -> SeatView.SeatView -> Value.Value
player board s =
  let gs = game board
      view = shown board
      pid = SeatView.player s
      designated d = Value.boolean (Set.member d (SeatView.designations s))
      handSize = PlayerEffect.maximumHandSize pid gs
      -- CR 305.2a: less those given up, the protocol having no field for them.
      landPlays = fmap (\allowed -> Natural.minusSaturating allowed (Map.findWithDefault 0 pid (GameState.landPlaysGivenUp gs))) (PlayerEffect.landPlaysAllowed (PlayerEffect.applying pid gs) pid gs)
      drawn = filter (\logged -> case LoggedEvent.event logged of GameEvent.Drew d -> Drew.player d == pid; _ -> False) (Foldable.toList (Turn.eventsThisTurn gs))
      controller = Decider.unwrap (Decide.deciderFor pid gs)
      yes = Just (Value.boolean True)
      no = Just (Value.boolean False)
      zero = Just (Value.integer 0)
   in Wire.fields
        [ ("id", Just (Value.text (Wire.player pid))),
          ("name", Just (Value.text (Wording.player (naming (table board)) pid))),
          ("status", Just (Value.string (status (SeatView.status s)))),
          ("isHuman", yes),
          ("life", Just (Value.integer (SeatView.life s))),
          ("maxHandSize", Just (Wire.natural (Maybe.fromMaybe 0 handSize))),
          ("unlimitedHandSize", if Maybe.isNothing handSize then yes else no),
          ("landsPlayedThisTurn", Just (Wire.natural (Map.findWithDefault 0 pid (GameState.landsPlayed gs)))),
          ("maxLandPlaysPerTurn", Just (Wire.natural (Maybe.fromMaybe 0 landPlays))),
          ("unlimitedLandPlays", if Maybe.isNothing landPlays then yes else no),
          ("cardsDrawnThisTurn", Just (Wire.natural (Natural.length drawn))),
          ("damagePrevention", zero),
          ("isExtraTurn", Just (Value.boolean (PlayerView.extra view && PlayerView.active view == pid))),
          ("extraTurnCount", zero),
          -- CR 724.1.
          ("controlledBy", if controller == pid then Nothing else Just (Value.text (Wire.player controller))),
          ("playerKeywords", Just (Value.array [])),
          ("commanderCasts", Just (Value.object [])),
          ("counters", Just (tally (Maybe.mapMaybe (\(kind, n) -> fmap (\name -> (Text.pack name, n)) (playerCounter kind)) (Map.toList (SeatView.counters s))))),
          ("manaPool", Just (tally (Map.toList (Map.fromListWith (+) (fmap (\unit -> (Wire.manaType (ManaUnit.manaType unit), 1)) (Mana.unwrap (SeatView.manaPool s))))))),
          ("commanderDamage", Just (Value.object [])),
          ("hasCityBlessing", Just (designated PlayerDesignation.CitysBlessing)),
          ("hasEnduringStory", Just (designated PlayerDesignation.EnduringStory)),
          ("ringLevel", Just (Wire.natural (min 4 (SeatView.ringTemptations s)))),
          ("speed", Just (Wire.natural (Maybe.fromMaybe 0 (SeatView.speed s))))
        ]

status :: Status.Status -> String
status s = case s of
  Status.Playing -> "playing"
  Status.Departed Departure.Conceded -> "conceded"
  Status.Departed _ -> "lost"

-- | Counts by name, those of none left out.
tally :: [(Text.Text, Natural.Type.Natural)] -> Value.Value
tally = Value.object . fmap (\(key, n) -> Value.pair (Text.unpack key) (Wire.natural n)) . filter ((> 0) . snd)

-- | The protocol's name for a player's counter, where it has one.
playerCounter :: PlayerCounterKind.PlayerCounterKind -> Maybe String
playerCounter kind = case kind of
  PlayerCounterKind.Poison -> Just "poison"
  PlayerCounterKind.Energy -> Just "energy"
  PlayerCounterKind.Experience -> Just "experience"
  PlayerCounterKind.Rad -> Just "radiation"
  PlayerCounterKind.Ticket -> Just "ticket"
  PlayerCounterKind.Point -> Nothing
  PlayerCounterKind.Contract -> Nothing
  PlayerCounterKind.Merch -> Nothing
  PlayerCounterKind.Spark -> Nothing
  PlayerCounterKind.Token -> Nothing

-- | The protocol's name for an object's counter.
counter :: CounterKind.CounterKind Keyword.Keyword -> Text.Text
counter kind = case kind of
  CounterKind.PlusOnePlusOne -> Text.pack "P1P1"
  CounterKind.MinusOneMinusOne -> Text.pack "M1M1"
  CounterKind.Named name -> Text.toUpper (CounterName.unwrap name)
  _ -> Text.toTitle (Wording.counterName kind)

-- | A ZoneDto per zone and seat, the battlefield by controller, each top
-- first.
zones :: Board -> [Value.Value]
zones board = do
  let view = shown board
  s <- PlayerView.seats view
  let pid = SeatView.player s
      zone kind size members =
        Value.object
          [ Value.pair "zone" (Value.string kind),
            Value.pair "ownerId" (Value.text (Wire.player pid)),
            Value.pair "cards" (Value.array (fmap (cardView board kind) members)),
            Value.pair "count" (Wire.natural size)
          ]
      whole kind members = zone kind (Natural.length members) members
      controlled o = Maybe.fromMaybe (ObjectView.owner o) (ObjectView.controller o) == pid
  [ whole "battlefield" (filter controlled (PlayerView.battlefield view <> PlayerView.phasedOut view)),
    zone "hand" (SeatView.handSize s) (SeatView.hand s),
    zone "library" (SeatView.librarySize s) (SeatView.library s),
    -- CR 404.1: the newest arrival is on top, and is last here.
    whole "graveyard" (reverse (SeatView.graveyard s)),
    whole "exile" (SeatView.exile s),
    whole "command" (filter controlled (PlayerView.command view))
    ]

-- | A CardView: hidden where the viewer sees neither the object's
-- characteristics nor, face down, the card it is (CR 406.3, 708.5).
cardView :: Board -> String -> ObjectView.ObjectView -> Value.Value
cardView board zone o = case (ObjectView.characteristics o, ObjectView.face o) of
  (Nothing, Nothing) -> Value.object [Value.pair "visibility" (Value.string "hidden"), Value.pair "id" (Value.text (Wire.card (ObjectView.object o)))]
  _ -> Wire.fields ([("visibility", Just (Value.string "visible"))] <> card board o <> [("zone", Just (Value.string zone))])

-- | The CardDto of an object the viewer sees, wherever it is; Nothing for one
-- the view does not hold.
cardOf :: Board -> ObjectId.ObjectId -> Maybe Value.Value
cardOf board oid = fmap (Wire.fields . card board) (Map.lookup oid (Wording.objects (shown board)))

-- | The CardDto of an object the viewer has been shown though the view does
-- not hold it, a card looked at in a library (CR 701.20e) say: as it would be
-- were it revealed. The caller answers for the viewer having been shown it.
shownCard :: Board -> ObjectId.ObjectId -> Maybe Value.Value
shownCard board oid =
  let gs = game board
      revealed = gs {GameState.objects = Map.adjust (\o -> o {Object.revealed = Set.singleton RevealWindow.UntilPriority}) oid (GameState.objects gs)}
   in fmap (Wire.fields . card board {game = revealed}) (PlayerView.Engine.objectView (viewpointOf (PlayerView.viewer (shown board))) revealed oid)

-- | A CardDto's fields. A face-down object the viewer may not look at has no
-- name, text or cost, its characteristics being CR 708.2a's.
card :: Board -> ObjectView.ObjectView -> [(String, Maybe Value.Value)]
card board o =
  let oid = ObjectView.object o
      view = shown board
      object = Game.lookupObject oid (game board)
      on f = Just (Value.boolean (maybe False f object))
      seen = Foldable.asum [ObjectView.face o, ObjectView.characteristics o]
      texts f = Just (Value.array (foldMap (fmap Value.text . f) seen))
      target = Map.lookup oid (PlayerView.attackers view)
      attached = do
        other <- PlayerView.battlefield view
        Just host <- [ObjectView.attachedTo other >>= Recipient.objectOf]
        Monad.guard (host == oid)
        pure (Value.text (Wire.card (ObjectView.object other)))
      size f = Just (maybe Value.null (Value.string . show) (ObjectView.characteristics o >>= f))
      printed = Foldable.asum (fmap (\x -> Map.lookup x (cards board)) (Set.toList (Wording.cardNames o)))
      none = Just (Value.array [])
      no = Just (Value.boolean False)
   in [ ("id", Just (Value.text (Wire.card oid))),
        ("identity", Just (identity board o)),
        ("color", Just (Value.text (foldMap (foldMap Wire.color . Set.toList . ProjectedCharacteristics.colors) seen))),
        ("manaCost", Just (Value.text (foldMap (foldMap Wording.manaCost . ProjectedCharacteristics.manaCost) seen))),
        ("cmc", Just (Value.integer (Maybe.fromMaybe 0 (seen >>= ProjectedCharacteristics.manaValue)))),
        ("types", texts (fmap Oracle.Filter.cardTypeWord . Set.toList . ProjectedCharacteristics.cardTypes)),
        ("subtypes", texts Web.Card.subtypeWords),
        ("supertypes", texts (fmap Oracle.Filter.supertypeWord . Set.toList . ProjectedCharacteristics.supertypes)),
        ("power", size ProjectedCharacteristics.power),
        ("toughness", size ProjectedCharacteristics.toughness),
        ("classLevels", none),
        ("sagaChapters", none),
        ("unlockedDoors", if Set.null (ObjectView.unlockedHalves o) then Nothing else Just (Value.array (fmap (Value.string . door) (Set.toList (ObjectView.unlockedHalves o))))),
        ("isOnAdventure", if ObjectView.onAdventure o then Just (Value.boolean True) else Nothing),
        ("text", Just (Value.text (Text.intercalate (Text.pack "\n") (rulesText board o)))),
        ("choices", none),
        ("controllerId", Just (Value.text (Wire.player (Maybe.fromMaybe (ObjectView.owner o) (ObjectView.controller o))))),
        ("ownerId", Just (Value.text (Wire.player (ObjectView.owner o)))),
        ("tapped", Just (Value.boolean (ObjectView.tapped o == TapState.Tapped))),
        ("isCrewed", no),
        ("isAttacking", Just (Value.boolean (Maybe.isJust target))),
        ("attackingPlayerId", target >>= \t -> case t of AttackTarget.OfPlayer pid -> Just (Value.text (Wire.player pid)); _ -> Nothing),
        ("attackTargetId", fmap (Value.text . attackTarget) target),
        ("keywords", Just (Value.array (fmap Value.text (Web.Card.keywords o)))),
        ("grantedKeywords", none),
        ("counters", Just (tally (fmap (Bifunctor.first counter) (Map.toList (ObjectView.counters o))))),
        ("damage", Just (Wire.natural (ObjectView.damage o))),
        ("summoningSick", Just (Value.boolean (ObjectView.summoningSick o))),
        ("isCopy", Just (Value.boolean (Maybe.isJust (ObjectView.beneathCopy o)))),
        ("isDoubleFaced", Just (Value.boolean (maybe False (\c -> Foldable.elem (Card.layout c) [Layout.Transforming, Layout.ModalDoubleFaced]) printed))),
        ("isTransformed", Just (Value.boolean (Maybe.isJust printed && maybe False (Maybe.isJust . Object.turnedOverAt) object))),
        ("isFaceDown", on (\x -> Facing.isFaceDown (Object.facing x) || Object.exiledFaceDown x)),
        ("isBestowed", on Object.bestowed),
        ("phasedOut", Just (Value.boolean (Foldable.any ((== oid) . ObjectView.object) (PlayerView.phasedOut view)))),
        ("exerted", on (not . Set.null . Object.exertedBy)),
        ("isRingBearer", Just (Value.boolean (Maybe.isJust (ObjectView.ringBearerFor o)))),
        ("attachedTo", fmap (Value.text . recipient) (ObjectView.attachedTo o)),
        ("attachmentIds", Just (Value.array attached)),
        ("mergedCardIds", none),
        ("isMadnessExiled", no),
        ("isPlotted", on (Maybe.isJust . Object.plotted)),
        ("isWarpExiled", on (Maybe.isJust . Object.warped)),
        ("foil", no),
        ("wouldDieInCombat", no)
      ]

-- | What the object's faces say, as the web client's card sheet reads them.
rulesText :: Board -> ObjectView.ObjectView -> [Text.Text]
rulesText board o =
  let look :: CardName.CardName -> Either () (Maybe Card.Card)
      look name = Right (Map.lookup name (cards board))
   in Either.fromRight [] (Web.Card.oracle look o)

-- | A CardIdentity: the object's name and the printing its owner's deck gave
-- it, empty for a name the deck does not hold.
identity :: Board -> ObjectView.ObjectView -> Value.Value
identity board o =
  let names = fmap CardName.unwrap (Set.toList (Wording.cardNames o))
      fronts = foldMap (\name -> foldMap (\c -> [CardName.unwrap (Face.name (NonEmpty.head (Card.faces c)))]) (Map.lookup (CardName.MkCardName name) (cards board))) names
      (setCode, number) = Maybe.fromMaybe (Text.empty, Text.empty) (Foldable.asum (fmap (\name -> Map.lookup (ObjectView.owner o, name) (prints (table board))) (names <> fronts)))
   in Value.object
        [ Value.pair "name" (Value.text (Text.intercalate (Text.pack " // ") names)),
          Value.pair "setCode" (Value.text setCode),
          Value.pair "cardNumber" (Value.text number),
          Value.pair "isToken" (Value.boolean (Game.isToken (ObjectView.object o) (game board)))
        ]

door :: RoomHalf.RoomHalf -> String
door half = case half of
  RoomHalf.LeftHalf -> "left"
  RoomHalf.RightHalf -> "right"

attackTarget :: AttackTarget.AttackTarget -> Text.Text
attackTarget t = case t of
  AttackTarget.OfPlayer pid -> Wire.player pid
  AttackTarget.OfPlaneswalker oid -> Wire.card oid
  AttackTarget.OfBattle oid -> Wire.card oid

-- | The id of what a recipient names; empty for a pile (CR 406.4), which has
-- none and is never attached to or a target on the stack, and for a tracker,
-- which has none either.
recipient :: Recipient.Recipient -> Text.Text
recipient r = Foldable.fold (Foldable.asum [fmap Wire.card (Recipient.objectOf r), fmap Wire.player (Recipient.playerOf r)])

-- | A TargetRef: a player, a spell or ability on the stack, or a card.
targetRef :: Board -> Recipient.Recipient -> Value.Value
targetRef board r =
  let onStack oid = Foldable.any ((== oid) . ObjectView.object) (PlayerView.stack (shown board))
      kind
        | Maybe.isJust (Recipient.playerOf r) = "player"
        | maybe False onStack (Recipient.objectOf r) = "spell"
        | otherwise = "card"
   in Value.object [Value.pair "kind" (Value.string kind), Value.pair "id" (Value.text (recipient r))]

-- | A StackObjectDto: a spell, or an ability by what it came from (CR 113.7a).
stacked :: Board -> ObjectView.ObjectView -> Value.Value
stacked board o =
  let view = shown board
      oid = ObjectView.object o
      source = ObjectView.ability o >>= AbilityView.source
      behind = maybe (Just o) (const (source >>= \x -> Map.lookup x (Wording.objects view))) (ObjectView.ability o)
      permanent = Maybe.isNothing (ObjectView.ability o) && not (Foldable.any (\t -> Wording.isA t o) [CardType.Instant, CardType.Sorcery])
      -- CR 601.2a / 602.2a: the object being announced is on top.
      casting = Maybe.isJust (Scratch.keptFaceDown (GameState.scratch (game board))) && Foldable.any ((== oid) . ObjectView.object) (Maybe.listToMaybe (PlayerView.stack view))
   in Wire.fields
        [ ("id", Just (Value.text (Wire.card oid))),
          ("sourceId", Just (Value.text (Wire.card (Maybe.fromMaybe oid source)))),
          ("controllerId", Just (Value.text (Wire.player (Maybe.fromMaybe (ObjectView.owner o) (ObjectView.controller o))))),
          ("ownerId", Just (Value.text (Wire.player (ObjectView.owner o)))),
          ("identity", fmap (identity board) behind),
          ("text", Just (Value.text (Wording.nameOf view o))),
          ("sourceAbilityText", fmap Value.text (ObjectView.ability o >>= Wording.abilityText view)),
          ("isPermanentSpell", Just (Value.boolean permanent)),
          ("isCasting", Just (Value.boolean casting)),
          ("sourceCard", fmap (Wire.fields . card board) behind),
          ("targets", Just (Value.array (fmap (targetRef board) (ObjectView.targets o))))
        ]
