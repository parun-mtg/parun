{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Restart: CR 104.3a, a player leaving a game of three or
-- more while a question other than their own concession is pending.
module Parun.RestartSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.IO.Class as MonadIO
import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.Except as Except
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.ByteString as ByteString
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Data.Text.Encoding as Encoding
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.AskedOf as AskedOf
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.KindOf as KindOf
import qualified Parun.Engine.Restart as Restart
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Registry as Registry
import qualified Parun.Scenario as Scenario
import qualified Parun.Scenario.Load as Load
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Departure as Departure
import qualified Parun.Types.Drew as Drew
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Program as Program
import qualified Parun.Types.PromptKind as PromptKind
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Scenario as Scenario.Type
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.Start as Start
import qualified Parun.Types.Status as Status
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

type Suspended = Program.Program (Asked.Asked GameState.GameState) ((), GameState.GameState)

-- | Every way a player can leave at a question another scenario's timeline
-- answers, played on to the end of the step: what went wrong, for each prompt
-- kind and seat, a question there having nowhere to go back to, or one asked
-- of the player gone, or an object of theirs left behind.
leavings :: Scenario.Type.Scenario -> Staged.Staged -> [(PromptKind.PromptKind, PlayerId.PlayerId, Maybe String)]
leavings scenario board =
  let steps :: Natural.Natural -> Scenario.Rehearsal -> GameState.GameState -> [(PromptKind.PromptKind, PlayerId.PlayerId, Maybe String)]
      steps budget rehearsal gs = case Scenario.settled (State.evalStateT (Scenario.finished gs) rehearsal) of
        Right False | budget > 0, Maybe.isNothing (GameState.result gs) -> walk budget rehearsal (State.runStateT Engine.runStep gs)
        _ -> []
      walk :: Natural.Natural -> Scenario.Rehearsal -> Suspended -> [(PromptKind.PromptKind, PlayerId.PlayerId, Maybe String)]
      walk budget rehearsal program = case program of
        Program.Return (_, gs) -> steps (budget - 1) rehearsal gs
        Program.Then asked again k ->
          let kind = KindOf.promptKindOf (Asked.prompt asked)
              found = case AskedOf.deciderOf (Asked.prompt asked) of
                Just _
                  | kind /= PromptKind.Concede,
                    kind /= PromptKind.ChooseAction -> do
                      pid <- Game.stillPlaying (Asked.game asked)
                      pure (kind, pid, maybe (Just "nowhere to go back to") (after 300 (depthOf asked) pid . Restart.leaving pid asked) again)
                _ -> []
           in found <> case Scenario.settled (State.runStateT (Scenario.answerPrompt asked) rehearsal) of
                Right (answer, next) -> walk budget next (k answer)
                Left _ -> []
   in steps 60 (Scenario.rehearsalOf (Scenario.Type.timeline scenario) board) (Staged.state board)

-- | How many games the one asking is nested in (CR 730.1a).
depthOf :: Asked.Asked g r -> Int
depthOf = Foldable.length . Asked.enclosing

-- | What is wrong with the game played on from `pid` leaving the one at this
-- depth, every question answered as little as it can be. The game outside the
-- one they left has them still.
after :: Natural.Natural -> Int -> PlayerId.PlayerId -> Suspended -> Maybe String
after budget nesting pid program =
  let left gs = do
        (oid, obj) <- Map.toList (GameState.objects gs)
        Monad.guard (Object.owner obj == pid && Object.zone obj /= Zone.Ante)
        pure (oid, Object.zone obj)
      playing gs = Foldable.elem pid (Game.stillPlaying gs)
   in case program of
        Program.Return (_, gs)
          | nesting > 0 || Maybe.isJust (GameState.result gs) -> Nothing
          | playing gs -> Just "still playing"
          | Foldable.null (left gs) -> Nothing
          | otherwise -> Just ("left behind " <> show (left gs))
        Program.Then asked _ k ->
          let kind = show (KindOf.promptKindOf (Asked.prompt asked))
              here = depthOf asked == nesting
           in case () of
                _
                  | depthOf asked < nesting -> Nothing
                  | budget == 0 -> Just ("asked without end: " <> kind)
                  | here && playing (Asked.game asked) -> Just ("still playing at " <> kind)
                  | here && AskedOf.deciderOf (Asked.prompt asked) == Just pid -> Just ("asked " <> kind)
                  | otherwise -> after (budget - 1) nesting pid (k (Scenario.quietAnswer (Asked.prompt asked)))

-- | The first question this timeline comes to that `at` admits, by its decider,
-- its kind and how many `at` admitted before it.
suspendedAt :: (Maybe PlayerId.PlayerId -> PromptKind.PromptKind -> Bool) -> Scenario.Type.Scenario -> Staged.Staged -> Maybe (PlayerId.PlayerId -> Suspended)
suspendedAt at scenario board =
  let steps :: Natural.Natural -> Scenario.Rehearsal -> GameState.GameState -> Maybe (PlayerId.PlayerId -> Suspended)
      steps budget rehearsal gs = if budget == 0 then Nothing else walk budget rehearsal (State.runStateT Engine.runStep gs)
      walk budget rehearsal program = case program of
        Program.Return (_, gs) -> steps (budget - 1) rehearsal gs
        Program.Then asked again k
          | at (AskedOf.deciderOf (Asked.prompt asked)) (KindOf.promptKindOf (Asked.prompt asked)) -> fmap (\back pid -> Restart.leaving pid asked back) again
          | otherwise -> case Scenario.settled (State.runStateT (Scenario.answerPrompt asked) rehearsal) of
              Right (answer, next) -> walk budget next (k answer)
              Left _ -> Nothing
   in steps 30 (Scenario.rehearsalOf (Scenario.Type.timeline scenario) board) (Staged.state board)

-- | Every question but priority and concession a player answers in the rest of
-- the step, as little as it can be, and where the step ends.
playedOn :: Suspended -> ([(PlayerId.PlayerId, PromptKind.PromptKind)], GameState.GameState)
playedOn program = case program of
  Program.Return (_, gs) -> ([], gs)
  Program.Then asked _ k ->
    let kind = KindOf.promptKindOf (Asked.prompt asked)
        rest = playedOn (k (Scenario.quietAnswer (Asked.prompt asked)))
     in case AskedOf.deciderOf (Asked.prompt asked) of
          Just pid | Foldable.notElem kind [PromptKind.ChooseAction, PromptKind.Concede] -> Bifunctor.first ((pid, kind) :) rest
          _ -> rest

-- | The same, a player leaving at the first question `at` admits.
leavingNext :: (Maybe PlayerId.PlayerId -> PromptKind.PromptKind -> Bool) -> PlayerId.PlayerId -> Program.Program (Asked.Asked GameState.GameState) a -> Maybe (Program.Program (Asked.Asked GameState.GameState) a)
leavingNext at pid program = case program of
  Program.Return _ -> Nothing
  Program.Then asked again k
    | at (AskedOf.deciderOf (Asked.prompt asked)) (KindOf.promptKindOf (Asked.prompt asked)) -> fmap (Restart.leaving pid asked) again
    | otherwise -> leavingNext at pid (k (Scenario.quietAnswer (Asked.prompt asked)))

-- | A whole game with these decks.
opened :: NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck) -> Program.Program (Asked.Asked GameState.GameState) (Result.Result, GameState.GameState)
opened matchup = State.runStateT (Engine.playFrom matchup) (Setup.gameWith GameSettings.plain (fmap fst matchup))

-- | The game at its next priority.
nextPriority :: Program.Program (Asked.Asked GameState.GameState) (a, GameState.GameState) -> Maybe GameState.GameState
nextPriority program = case program of
  Program.Return _ -> Nothing
  Program.Then asked _ k
    | KindOf.promptKindOf (Asked.prompt asked) == PromptKind.ChooseAction -> Just (Asked.game asked)
    | otherwise -> nextPriority (k (Scenario.quietAnswer (Asked.prompt asked)))

-- | Alice, first of three, casts Unnerve, each opponent holding three cards to
-- discard two of; Bob's are chosen already.
unnerve :: String
unnerve =
  let entry who what = "{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"" <> who <> "\",\"do\":" <> what <> "}"
      three = "\"hand\":[{\"card\":\"Goblin Piker\"},{\"card\":\"Hill Giant\"},{\"card\":\"Lightning Bolt\"}]"
   in "{\"description\":\"Unnerve\",\"board\":{\"active\":\"alice\",\"step\":\"PrecombatMain\",\"seats\":["
        <> "{\"name\":\"alice\",\"battlefield\":[{\"card\":\"Swamp\",\"label\":\"s1\"},{\"card\":\"Swamp\",\"label\":\"s2\"},{\"card\":\"Swamp\",\"label\":\"s3\"},{\"card\":\"Swamp\",\"label\":\"s4\"}],\"hand\":[{\"card\":\"Unnerve\",\"label\":\"unnerve\"}]},"
        <> "{\"name\":\"bob\",\"hand\":[{\"card\":\"Goblin Piker\",\"label\":\"piker\"},{\"card\":\"Hill Giant\",\"label\":\"giant\"},{\"card\":\"Lightning Bolt\",\"label\":\"bolt\"}]},"
        <> "{\"name\":\"carol\","
        <> three
        <> "}]},\"timeline\":["
        <> entry "alice" "{\"Cast\":{\"object\":\"$unnerve\",\"mana\":[\"$s1\",\"$s2\",\"$s3\",\"$s4\"]}}"
        <> ","
        <> entry "alice" "\"Pass\""
        <> ","
        <> entry "bob" "{\"Answer\":{\"prompt\":\"ChooseDiscard\",\"with\":[\"$bolt\",\"$giant\"]}}"
        <> "]}"

-- | Alice casts Urza's Guilt: each player draws two cards, then discards three.
urzasGuilt :: String
urzasGuilt =
  let labelled name label = "{\"card\":\"" <> name <> "\",\"label\":\"" <> label <> "\"}"
      forests n = List.intercalate "," (replicate n "{\"card\":\"Forest\"}")
      cards = "\"library\":[" <> forests 4 <> "],\"hand\":[" <> forests 3
   in "{\"description\":\"Urza's Guilt\",\"board\":{\"active\":\"alice\",\"step\":\"PrecombatMain\",\"seats\":["
        <> "{\"name\":\"alice\",\"battlefield\":["
        <> List.intercalate "," [labelled "Island" "i1", labelled "Island" "i2", labelled "Swamp" "s1", labelled "Swamp" "s2"]
        <> "],"
        <> cards
        <> ","
        <> labelled "Urza's Guilt" "guilt"
        <> "]},{\"name\":\"bob\","
        <> cards
        <> "]},{\"name\":\"carol\","
        <> cards
        <> "]}]},\"timeline\":["
        <> "{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":{\"Cast\":{\"object\":\"$guilt\",\"mana\":[\"$i1\",\"$i2\",\"$s1\",\"$s2\"]}}}]}"

-- | Alice casts Ravenous Chupacabra, Bob with two creatures its ability may
-- target.
chupacabra :: String
chupacabra =
  let card name = "{\"card\":\"" <> name <> "\"}"
      labelled name label = "{\"card\":\"" <> name <> "\",\"label\":\"" <> label <> "\"}"
   in "{\"description\":\"Ravenous Chupacabra\",\"board\":{\"active\":\"alice\",\"step\":\"PrecombatMain\",\"seats\":["
        <> "{\"name\":\"alice\",\"battlefield\":["
        <> List.intercalate "," (fmap (labelled "Swamp") ["s1", "s2", "s3", "s4"])
        <> "],\"hand\":["
        <> labelled "Ravenous Chupacabra" "chupacabra"
        <> "]},{\"name\":\"bob\",\"battlefield\":["
        <> card "Goblin Piker"
        <> ","
        <> card "Hill Giant"
        <> "]},{\"name\":\"carol\"}]},\"timeline\":["
        <> "{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":{\"Cast\":{\"object\":\"$chupacabra\",\"mana\":[\"$s1\",\"$s2\",\"$s3\",\"$s4\"]}}}]}"

-- | Alice's Voice of All, cast through Vedalken Orrery over Bob's Shock, waits
-- on the color she chooses as it enters.
voice :: String
voice =
  let card name = "{\"card\":\"" <> name <> "\"}"
      labelled name label = "{\"card\":\"" <> name <> "\",\"label\":\"" <> label <> "\"}"
      entry who what = "{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"" <> who <> "\",\"do\":" <> what <> "}"
   in "{\"description\":\"Voice of All\",\"board\":{\"active\":\"bob\",\"step\":\"PrecombatMain\",\"seats\":["
        <> "{\"name\":\"alice\",\"battlefield\":["
        <> List.intercalate "," (card "Vedalken Orrery" : fmap (labelled "Plains") ["p1", "p2", "p3", "p4"])
        <> "],\"hand\":["
        <> labelled "Voice of All" "voice"
        <> "]},{\"name\":\"bob\",\"battlefield\":["
        <> labelled "Mountain" "m"
        <> "],\"hand\":["
        <> labelled "Shock" "shock"
        <> "]},{\"name\":\"carol\"}]},\"timeline\":["
        <> entry "bob" "{\"Cast\":{\"object\":\"$shock\",\"targets\":[\"$carol\"],\"mana\":[\"$m\"]}}"
        <> ","
        <> entry "alice" "{\"Cast\":{\"object\":\"$voice\",\"mana\":[\"$p1\",\"$p2\",\"$p3\",\"$p4\"]}}"
        <> "]}"

spec :: forall m n. (Stack.HasCallStack, MonadIO.MonadIO m, Monad n) => DataRoot.DataRoot -> Spec.Spec m n -> Registry.Registry m -> n ()
spec dataRoot s registry = Spec.describe s "Restart" $ do
  let staged :: (Stack.HasCallStack) => ByteString.ByteString -> m (Scenario.Type.Scenario, Staged.Staged)
      staged bytes = do
        scenario <- either (Spec.assertFailure s . Text.unpack) pure (Load.parse bytes)
        board <- case Scenario.Type.start scenario of
          Start.FromBoard board -> pure board
          Start.FromDecks {} -> Spec.assertFailure s "setup: a board"
        placed <- Scenario.stage registry board
        either (Spec.assertFailure s . S.renderFailure) (pure . (,) scenario) placed
      shipped name = MonadIO.liftIO (ByteString.readFile (Load.rootIn dataRoot <> "/" <> name <> ".json")) >>= staged
      asked who kind decider prompt = decider == Just who && prompt == kind
      discards who = asked who PromptKind.ChooseDiscard
      -- `leaver` leaves at the question `at` admits.
      leavingAt at leaver (scenario, board) = maybe (Spec.assertFailure s "setup: the question is asked") (\suspended -> pure (playedOn (suspended leaver))) (suspendedAt at scenario board)
      casting = staged (Encoding.encodeUtf8 (Text.pack unnerve))
      hand who = Foldable.length . Game.zoneMembers Zone.Hand who
      statusOf who gs = fmap Player.status (Map.lookup who (GameState.players gs))
      conceded = Just (Status.Departed Departure.Conceded)
      named zone who gs = List.sort (Maybe.mapMaybe (\oid -> fmap (Text.unpack . CardName.unwrap . Face.name . NonEmpty.head . Card.faces) (Game.cardOf oid gs)) (Game.zoneMembers zone who gs))

  Spec.it s "CR 104.3a / 800.4a a player leaving as they choose what to discard to Unnerve leaves at once, and the next is asked theirs" $ do
    (after', gs) <- casting >>= leavingAt (discards S.bob) S.bob
    Spec.assertEqWith s "Bob has left" (statusOf S.bob gs) conceded
    Spec.assertEqWith s "his cards with him" (named Zone.Hand S.bob gs, named Zone.Graveyard S.bob gs) ([], [])
    Spec.assertEqWith s "Carol alone is asked" after' [(S.carol, PromptKind.ChooseDiscard)]
    Spec.assertEqWith s "and discards two" (hand S.carol gs, Foldable.length (Game.zoneMembers Zone.Graveyard S.carol gs)) (1, 2)
    Spec.assertEqWith s "Unnerve resolved, the game going on" (named Zone.Graveyard S.alice gs, GameState.result gs) (["Unnerve"], Nothing)

  Spec.it s "CR 104.3a a choice made before another player leaves stands, not asked again" $ do
    (after', gs) <- casting >>= leavingAt (discards S.carol) S.carol
    Spec.assertEqWith s "Bob discards what he chose" (named Zone.Graveyard S.bob gs, named Zone.Hand S.bob gs) (["Hill Giant", "Lightning Bolt"], ["Goblin Piker"])
    Spec.assertEqWith s "no one is asked again" after' []
    Spec.assertEqWith s "Carol has left" (statusOf S.carol gs) conceded

  Spec.it s "CR 724.1 / 800.4a a player leaving as they decide for one they control leaves that one to decide" $ do
    (scenario, board) <- casting
    let controlled = board {Staged.state = (Staged.state board) {GameState.control = S.turnControl S.carol S.bob}}
    (after', gs) <- leavingAt (discards S.carol) S.carol (scenario, controlled)
    Spec.assertEqWith s "Bob is asked for himself" after' [(S.bob, PromptKind.ChooseDiscard)]
    Spec.assertEqWith s "and discards two" (hand S.bob gs) 1

  Spec.it s "CR 800.4g / 800.4h what a resolving ability asks its controller, who left, the next player in turn order decides" $ do
    (after', _) <- shipped "liars-pendulum/liars-pendulum-draws-when-the-revealed-hand-proves-the-guess-wrong" >>= leavingAt (asked S.alice PromptKind.ChooseCardName) S.alice
    Spec.assertEqWith s "Bob, not Alice" (take 1 (fmap fst after')) [S.bob]
    Spec.assertBool s (Foldable.notElem S.alice (fmap fst after')) "nothing more of Alice"

  Spec.it s "CR 800.4d a player leaving as they pick a room brings no dungeon in" $ do
    (_, gs) <- shipped "initiative/cr-727-2-the-holder-s-own-upkeep-ventures-her-again-and-an-opponent-s-upkeep-does-not" >>= leavingAt (asked S.alice PromptKind.ChooseRoom) S.alice
    Spec.assertEqWith s "nothing of hers is left" (Map.keys (Map.filter ((== S.alice) . Object.owner) (GameState.objects gs))) []

  Spec.it s "CR 104.2a a player leaving who leaves one other there ends the game, that one asked nothing more" $ do
    (scenario, board) <- casting
    -- Alice's Unnerve goes on resolving once she has left (CR 608.2m).
    let gone = suspendedAt (discards S.bob) scenario board >>= \suspended -> leavingNext (discards S.bob) S.bob (suspended S.alice)
    (after', gs) <- maybe (Spec.assertFailure s "setup: Bob is asked again") (pure . playedOn) gone
    Spec.assertEqWith s "Carol wins" (GameState.result gs) (Just (Result.Won (pure S.carol)))
    Spec.assertEqWith s "asked nothing" after' []

  Spec.it s "CR 800.4a / 117.4 a player leaving as their own spell resolves takes it off the stack, the spell under it waiting on priority" $ do
    (scenario, board) <- staged (Encoding.encodeUtf8 (Text.pack voice))
    suspended <- maybe (Spec.assertFailure s "setup: Alice is asked a color") pure (suspendedAt (asked S.alice PromptKind.ChooseColor) scenario board)
    Spec.assertEqWith s "Shock on the stack yet" (fmap (Foldable.length . TurnRegisters.stack . GameState.turn) (nextPriority (suspended S.alice))) (Just 1)

  Spec.it s "CR 103.1 / 800.4k a starting player leaving before the first turn begins none, the next player's the first" $ do
    printings <- traverse (S.printingOf s registry) ["Grizzly Bears", "Forest"]
    let deck = Deck.fromCards (Map.fromList (fmap (\printing -> (printing, 5)) printings))
        matchup = fmap (\pid -> (pid, deck)) (S.alice NonEmpty.:| [S.bob, S.carol])
        begun = leavingNext (asked S.alice PromptKind.DeclareMulligan) S.alice (opened matchup) >>= nextPriority
    Spec.assertEqWith s "Alice has left" (begun >>= statusOf S.alice) conceded
    Spec.assertEqWith s "Bob's turn" (fmap (TurnRegisters.activePlayer . GameState.turn) begun) (Just S.bob)

  Spec.it s "CR 104.3a / 702.106a a player leaving as they name a card for a hidden agenda brings no deck to the game" $ do
    forest <- S.printingOf s registry "Forest"
    favor <- S.printingOf s registry "Brago's Favor"
    let deck = Deck.fromCards (Map.singleton forest 10)
        matchup = (S.alice, deck) NonEmpty.:| [(S.bob, deck {Deck.conspiracies = Map.singleton favor 1}), (S.carol, deck)]
        begun = leavingNext (asked S.bob PromptKind.ChooseCardName) S.bob (opened matchup) >>= nextPriority
    Spec.assertEqWith s "the game begins without him" (begun >>= statusOf S.bob) conceded
    Spec.assertEqWith s "nor anything of his" (fmap (Map.keys . Map.filter ((== S.bob) . Object.owner) . GameState.objects) begun) (Just [])

  Spec.it s "CR 104.3a / 603.3d a player leaving as another targets an ability that triggered leaves what resolved before it so" $ do
    (scenario, board) <- staged (Encoding.encodeUtf8 (Text.pack chupacabra))
    suspended <- maybe (Spec.assertFailure s "setup: Alice is asked a target") pure (suspendedAt (asked S.alice PromptKind.ChooseTargets) scenario board)
    case suspended S.carol of
      Program.Then prompted _ _ -> do
        Spec.assertEqWith s "Alice is asked next, no priority between" (AskedOf.deciderOf (Asked.prompt prompted), KindOf.promptKindOf (Asked.prompt prompted)) (Just S.alice, PromptKind.ChooseTargets)
        Spec.assertEqWith s "her creature on the battlefield" (named Zone.Battlefield S.alice (Asked.game prompted)) (["Ravenous Chupacabra"] <> replicate 4 "Swamp")
      Program.Return _ -> Spec.assertFailure s "the step is over"

  Spec.it s "CR 104.3a / 608.2c a player leaving at a later instruction of a sentence took the earlier part in it they had" $ do
    (after', gs) <- staged (Encoding.encodeUtf8 (Text.pack urzasGuilt)) >>= leavingAt (discards S.alice) S.carol
    let drew = do
          GameEvent.Drew x <- S.eventsOf gs
          pure (Drew.player x)
    Spec.assertEqWith s "each has drawn two" (List.sort drew) [S.alice, S.alice, S.bob, S.bob, S.carol, S.carol]
    Spec.assertEqWith s "the others are asked their discards" after' [(S.alice, PromptKind.ChooseDiscard), (S.bob, PromptKind.ChooseDiscard)]

  Spec.it s "CR 104.3a a player leaving at the position a game is played on from leaves it, the rest played on" $ do
    (scenario, _) <- shipped "send-in-the-pest-makes-each-opponent-discard-and-makes-a-lifegain-pest"
    let onward :: Answerer.Answerer (Asked.Asked GameState.GameState) (Except.ExceptT PlayerId.PlayerId m)
        onward = Answerer.MkAnswerer $ \prompted ->
          if AskedOf.deciderOf (Asked.prompt prompted) == Just S.bob
            then Except.throwE S.bob
            else pure (Scenario.quietAnswer (Asked.prompt prompted))
    -- Bob's discard is the timeline's third entry.
    ended <- Except.runExceptT (Scenario.branch (\_ _ -> pure ()) Except.catchE (Registry.hoist Trans.lift registry) 2 (const True) onward scenario)
    case ended of
      Right (Right gs) -> do
        Spec.assertEqWith s "Bob has left" (statusOf S.bob gs) conceded
        Spec.assertEqWith s "Carol has discarded" (named Zone.Graveyard S.carol gs) ["Shock"]
      Right (Left failure) -> Spec.assertFailure s (S.renderFailure failure)
      Left _ -> Spec.assertFailure s "left again"

  Spec.it s "CR 104.3a / 800.4 every question a player answers can have any player leave at it, who is asked nothing after" . Foldable.for_ sampled $ \name -> do
    found <- uncurry leavings <$> shipped name
    Spec.assertBool s (not (Foldable.null found)) ("setup: " <> name <> " asks a question")
    Spec.assertEqWith s name (Maybe.mapMaybe (\(kind, pid, wrong) -> fmap ((,,) kind pid) wrong) found) []

-- | Scenarios of three or more seats, between them asking most kinds of
-- question a game does.
sampled :: [String]
sampled =
  [ "allure-of-the-unknown-lets-only-the-opponent-who-exiled-the-card-cast-it",
    "aminatou-the-fateshifter-passes-each-player-s-permanents-one-seat-at-once",
    "archenemy/choose-your-demise-gives-the-pile-an-opponent-chooses-and-bottoms-the-other",
    "archenemy/you-live-only-because-i-will-it-gives-you-an-opponent-s-life-total",
    "archenemy/your-fate-is-thrice-sealed-puts-the-revealed-lands-onto-the-battlefield-and-the-rest-in-hand",
    "barrel-down-sokenzan-returns-two-mountains-and-deals-four-damage",
    "choking-miasma-kicked-counters-one-of-yours-before-shrinking-all",
    "collision-of-realms-reveals-only-for-players-who-shuffled-a-nontoken-creature",
    "command-bridge-enters-tapped-and-stays-when-you-tap-an-untapped-permanent",
    "cut-ribbons-deals-four-then-drains-each-opponent-for-x-from-the-graveyard",
    "deadly-cover-up-destroys-all-creatures-and-with-evidence-exiles-a-name-from-an-opponent-who",
    "departed-active-player-choice-passes-on",
    "departure/cr-800-4i-azula-still-counts-a-player-who-discarded-and-then-left",
    "entry-replacement/cr-614-4-bears-beside-an-elder-devouring-a-face-down-imposing-sovereign-enter-untapped",
    "esper-terra-copies-a-non-saga-then-adds-ten-mana-and-returns-as-terra-who-mills-for-an",
    "fieldmist-borderpost-taps-for-one-mana-of-either-of-its-colors",
    "game-of-chaos-ends-when-the-player-a-lost-flip-favoured-declines",
    "geths-summons-takes-a-creature-from-each-corrupted-opponents-graveyard",
    "gixs-command-returns-two-creature-cards-and-each-opponent-sacrifices-its-strongest",
    "glamorous-outlaw-entering-deals-two-to-each-opponent-and-scries-two",
    "hymn-of-the-faller-draws-once-without-void",
    "icebreaker-kraken-returns-three-snow-lands-to-return-itself-to-hand",
    "island-sanctuary-skips-a-draw-from-an-empty-library-and-alice-lives",
    "kindred-judgment-destroys-every-creature-not-of-the-chosen-type",
    "mana-source/cr-608-2d-stadium-vendors-names-alice-who-picks-the-colour",
    "midnight-crusader-shuttle/cr-701-55a-midnight-crusader-shuttle-s-defending-player-may-sacrifice-a-creature-instead",
    "sba-order/cr-101-4-the-active-player-makes-every-state-based-choice-before-the-next-player-makes-any",
    "ulamogs-despoiler-declined-enters-without-counters-and-leaves-exile-as-it-was",
    "vault-robber-taps-and-exiles-a-creature-card-for-a-treasure",
    "vraska-betrayals-sting-zero-draws-loses-one-life-and-proliferates"
  ]
