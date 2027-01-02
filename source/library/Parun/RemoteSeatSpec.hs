{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Web.Link, Parun.Play.Protocol's bySeat and Parun.Web.Lobby's
-- invites and players here: games whose guests' seats are played from other
-- pages, each over its own channel held in memory, the agreement that starts
-- them, a game whose seats share the host's page, and a game on the
-- clocks (Parun.Web.Clock), a seat leaving a subgame at once, and a dropped
-- guest's seat handed to a bot.
module Parun.RemoteSeatSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.Except as Except
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.BotSpec as BotSpec
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.Driver as Driver
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game.Engine
import qualified Parun.Engine.PlayerView as PlayerView.Engine
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Extra.EqSpec as EqSpec
import qualified Parun.GameSpec as GameSpec
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Offer as Offer
import qualified Parun.Play.Protocol as Protocol
import qualified Parun.Play.Search as Search
import qualified Parun.Play.Search.Aim as Aim
import qualified Parun.Play.Search.Contest as Contest
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Play.Series as Series
import qualified Parun.Play.Sideboarding as Sideboarding
import qualified Parun.Play.Wording as Wording
import qualified Parun.PlayerViewSpec as PlayerViewSpec
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Departure as Departure
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Generator as Generator
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Looked as Looked
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Observer as Observer
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Playout as Playout
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Program as Program
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Request as Request
import qualified Parun.Types.Result as Result
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.SearchMethod as SearchMethod
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.Status as Status
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Weights as Weights
import qualified Parun.Types.Zone as Zone
import qualified Parun.Web.BotSettings as BotSettings
import qualified Parun.Web.Change as Change
import qualified Parun.Web.Clock as Clock
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Intermission as Intermission
import qualified Parun.Web.Level as Level
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Lobby as Lobby
import qualified Parun.Web.Log as Log
import qualified Parun.Web.Name as Name
import qualified Parun.Web.Onlookers as Onlookers
import qualified Parun.Web.Question as Question.Web
import qualified Parun.Web.Rejoin as Rejoin
import qualified Parun.Web.Seating as Seating
import qualified Parun.Web.Spectator as Spectator
import qualified Parun.Web.Table as Table

-- That a game some prompts of which are asked again (Command.rewinding) holds
-- on only to those it may ask again: whether to keep each is settled as it is
-- answered, not as a seat leaves.
keepingSpec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> n ()
keepingSpec s = Spec.describe s "RemoteSeat" $ do
  Spec.it s "settles at each prompt whether a fold keeps it" $ do
    let folded :: Either () Char
        folded = Program.foldProgramResuming (const EqSpec.unread) (\_ _ _ -> Right EqSpec.unread) const Left (maybe (Left ()) Right) (Program.prompt (Just 'a'))
    evaluated <- EqSpec.reaches folded
    Spec.assertBool s evaluated "the key"
  Spec.it s "settles at each prompt the concession questions before it" $ do
    evaluated <- EqSpec.reaches (Command.concessionRun (Asked.MkAsked [] () (Prompt.Concede S.alice)) ([], EqSpec.unread))
    Spec.assertBool s evaluated "whether the run was over"

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "RemoteSeat" $ do
  Spec.it s "a game with an invited player starts only once both players are ready, and a change of deck clears both" $ do
    let one = Text.pack "sets/a/one"
        two = Text.pack "sets/a/two"
        pick name = Lobby.update (Lobby.MkPick name) Text.empty
        picked = pick one (Lobby.withDecks (Seq.fromList [one, two]) Map.empty Map.empty Lobby.new)
        invited = Lobby.update (Lobby.MkAdd Lobby.MkInvited) Text.empty picked
        connected = Lobby.linked (Lobby.MkPlayer 0) (\invite -> invite {Lobby.connected = True}) invited
        chosen = Lobby.heard (Lobby.MkPlayer 0) (Link.MkHello Nothing (Just (Text.pack "20 Forest\n"))) connected
        hostReady = Lobby.update Lobby.MkReady Text.empty chosen
        guestReady = readying 0 chosen
        bothReady = readying 0 hostReady
        changed = pick two bothReady
        guestFlag = fmap Lobby.guestReady . Map.lookup 0 . Lobby.invites
    Spec.assertEqWith s "starts" (fmap Lobby.starts [invited, connected, chosen, hostReady, guestReady, bothReady, changed]) [False, False, False, False, False, True, False]
    Spec.assertEqWith s "the guest is shown who is ready" (fmap (fmap Link.ready . Lobby.placesFor uncoloured uncoloured (Just 0)) [hostReady, guestReady]) [[Just True, Just False], [Just False, Just True]]
    Spec.assertEqWith s "a change of deck clears every ready flag" (Lobby.ready changed, guestFlag changed) (False, Just False)

  Spec.it s "a game with two invited players starts only once all three are ready, and each guest is shown its own seat as its own" $ do
    let one = Text.pack "sets/a/one"
        two = Text.pack "sets/a/two"
        picked = Lobby.update (Lobby.MkPick one) Text.empty (Lobby.withDecks (Seq.fromList [one, two]) Map.empty Map.empty Lobby.new)
        invited = Lobby.update (Lobby.MkAdd Lobby.MkInvited) Text.empty (Lobby.update (Lobby.MkAdd Lobby.MkInvited) Text.empty picked)
        joined i = Lobby.heard (Lobby.MkPlayer i) (Link.MkHello Nothing (Just (Text.pack "20 Forest\n"))) . Lobby.linked (Lobby.MkPlayer i) (\invite -> invite {Lobby.connected = True})
        chosen = joined 1 (joined 0 invited)
        hostReady = Lobby.update Lobby.MkReady Text.empty chosen
        firstReady = readying 0 hostReady
        allReady = readying 1 firstReady
        dropped = Lobby.linked (Lobby.MkPlayer 1) (const (Lobby.newInvite 1)) allReady
        offered = Foldable.foldr (\i -> Lobby.linked (Lobby.MkPlayer i) (\invite -> invite {Lobby.link = Just (Text.pack ("https://example.test/#offer=" <> show i))})) invited [0, 1]
        shown = Html.toText (Lobby.view offered)
    Spec.assertBool s (Foldable.all (\i -> Text.isInfixOf (Text.pack ("id=\"invite-reply-" <> show i <> "\"")) shown && Text.isInfixOf (Text.pack ("#offer=" <> show i)) shown) [0 :: Int, 1]) "each invited seat has its own link and its own reply box"
    Spec.assertEqWith s "starts" (fmap Lobby.starts [invited, chosen, hostReady, firstReady, allReady, dropped]) [False, False, False, False, True, False]
    Spec.assertEqWith s "each guest is shown itself as You and the other as a player" (fmap (Link.placeLabels . (\i -> Lobby.placesFor uncoloured uncoloured (Just i) allReady)) [0, 1]) [[Text.pack "Player 1", Text.pack "You", Text.pack "Player 3"], [Text.pack "Player 1", Text.pack "Player 2", Text.pack "You"]]
    Spec.assertEqWith s "a guest dropping clears every ready flag" (Lobby.ready dropped, fmap Lobby.guestReady (Lobby.invites dropped)) (False, Map.fromList [(0, False), (1, False)])

  Spec.it s "a whole game in which the guest's seat is answered only through the remote exchange, and the guest sees only its own view" $ do
    matchup <- cut 7 <$> BotSpec.bears s registry
    wholeGame s matchup [S.bob]

  Spec.it s "a whole game with two guests, each answering only its own seat over its own channel, seeing only its own view and told which other seat decides" $ do
    matchup <- cut 7 <$> BotSpec.bears s registry
    wholeGame s (matchup <> pure (S.carol, snd (NonEmpty.head matchup))) [S.bob, S.carol]

  Spec.it s "a whole game of two guests whose host plays no seat: every request goes to a guest over its own channel, and none to the host's page" $ do
    matchup <- cut 7 <$> BotSpec.bears s registry
    wholeGame s matchup [S.alice, S.bob]

  Spec.it s "a whole game of two bots with the host watching: no request is written to its page, which sees both hands at each decision, and the game reaches a result" $ do
    matchup <- cut 8 <$> BotSpec.bears s registry
    let options = Lobby.playOptions (Map.fromList (fmap (\i -> (i, (Difficulty.MkEasy, Persona.MkBalanced))) [0, 1])) 2 Nothing Set.empty
        onPage request = State.modify' (\(w, seen', asked') -> (w, seen', request : asked')) >> pure (Just (Right (answer request)))
        level = Viewpoint.Everything
        handsIn = fmap (\seat -> (SeatView.player seat, List.genericLength (SeatView.hand seat) == SeatView.handSize seat)) . PlayerView.seats
        decides seat gs depth = State.modify' $ \(w, seen', asked') ->
          let next = Spectator.moved seat (PlayerView.Engine.viewFor level gs) depth Clock.none w
           in (next, foldMap (Set.fromList . handsIn) (Spectator.board next) <> seen', asked')
    (outcome, (watched, sawHands, onItsPage)) <- State.runStateT (Game.run Program.foldProgramM (S.fixtureRegistry []) GameSettings.plain Limits.standard [Link.deciding decides] (Map.fromList (fmap (\n -> (Command.idOf n, Command.answerer (S.fixtureRegistry []) onPage (pure Nothing) (const (pure ())) (pure Map.empty) Aim.unkept (pure ()) Contest.unhurried (pure options) Sample.known n)) [1, 2])) (S.seeded 1) Map.empty Nothing matchup) (Spectator.new Wording.unnamed level True Ending.unseen, Set.empty, [])
    Spec.assertBool s (case outcome of Right (Result.Won _, _) -> True; _ -> False) ("finished: " <> show (fmap fst outcome))
    Spec.assertEqWith s "nothing asked of the page" (fmap (Question.seat . Request.question) onItsPage) []
    Spec.assertEqWith s "a bot in each seat" (Map.keys (PlayOptions.bots options)) [1, 2]
    Spec.assertEqWith s "both hands, whole, at every decision" sawHands (Set.fromList [(S.alice, True), (S.bob, True)])
    let ending = Link.ending Wording.unnamed Ending.MkDrawn [] Text.empty level False outcome (Spectator.seen watched)
    Spec.assertBool s (Seq.length (Ending.witnessed ending) > Seq.length (Ending.loggedFor Nothing (Spectator.seen watched))) "the ending's log runs on past the last decision"

  Spec.it s "a whole game with a guest and a spectator at each level: each is told exactly its own level's view at every decision, whatever it says changes nothing, and it is told the ending with no side taken" $ do
    -- Two cards past an opening hand, so there is a library to hide and a
    -- draw to log.
    matchup <- cut 9 <$> BotSpec.bears s registry
    -- Each answers, concedes and says it is ready at each decision.
    let saying' = cycle [Link.MkAnswer (R.Text (Text.pack "Concedes")), Link.MkConcede, Link.MkReady True []]
        levels = fmap fst Level.levels
    (alone, _) <- State.runStateT (hosted [S.bob] matchup) unwired
    (outcome, wire) <- State.runStateT (hosted [S.bob] matchup) unwired {onlookers = Map.fromList (fmap (\level -> (level, onlooking (Just saying'))) levels)}
    Spec.assertEqWith s "the game ends as it does with nobody watching" outcome alone
    Spec.assertEqWith s "one at each level" (Map.keys (onlookers wire)) levels
    Foldable.for_ (Map.toList (onlookers wire)) $ \(level, shown) -> do
      let told = reverse (shownTo shown)
          at said = show level <> ": " <> said
          due = reverse (Maybe.catMaybes (Map.findWithDefault [] level (owed wire)))
          decisions = do
            Link.MkDeciding seat view depth _ <- told
            pure (seat, view, depth)
      Spec.assertEqWith s (at "sent nothing but the decisions, so no request") (Foldable.length told) (Foldable.length decisions)
      Spec.assertEqWith s (at "each decider, in order") (fmap NonEmpty.head (NonEmpty.group (fmap (\(seat, _, _) -> seat) decisions))) (fmap NonEmpty.head (NonEmpty.group (reverse (deciders wire))))
      Spec.assertEqWith s (at "its own view at each decision") decisions due
      Spec.assertBool s (Foldable.any (\(_, view, _) -> Foldable.any ((> 0) . SeatView.handSize) (PlayerView.seats view)) decisions) (at "cards in hand to hide")
      Spec.assertEqWith s (at "a log of what it was told, and nothing else") (Ending.loggedFor Nothing (shownSeen shown)) (Ending.loggedFor Nothing (Foldable.foldl' (\seen' (_, view, _) -> Ending.see Wording.unnamed view seen') Ending.unseen due))
      let ending = Link.withheld (Link.ending Wording.unnamed (Ending.verdictOf Nothing outcome) [Text.pack "over"] (Text.pack "{}") level False outcome (shownSeen shown))
      Spec.assertBool s (case Ending.verdict ending of Ending.MkWonBy _ -> True; _ -> False) (at "who won, not that the spectator did")
      Spec.assertEqWith s (at "no seat's, and the replay") (Ending.viewer ending, Ending.scenario ending) (Nothing, Text.pack "{}")
      Spec.assertEqWith s (at "the log opens before the first turn") (Seq.lookup 0 (Ending.witnessed ending)) (Just Log.MkPregame)
    Spec.assertBool s (Foldable.any (Foldable.any (\(_, view, _) -> Foldable.any (not . Foldable.null . SeatView.libraryNames) (PlayerView.seats view)) . Maybe.catMaybes) (Map.lookup Viewpoint.Everything (owed wire))) "setup: a library to name"
    -- CR 400.2: each hidden card's id at that decision, over every line.
    Spec.assertEqWith s "hands and libraries in the lines sent" (fmap (Set.map fst . leaked) (onlookers wire)) (Map.fromList [(Viewpoint.Public, Set.empty), (Viewpoint.EverySeat, Set.singleton Zone.Hand), (Viewpoint.Everything, Set.singleton Zone.Hand)])

  Spec.it s "a spectator whose channel closes mid-game is told nothing more, the others are, and the game finishes as it would have" $ do
    matchup <- cut 7 <$> BotSpec.bears s registry
    (alone, before) <- State.runStateT (hosted [S.bob] matchup) unwired
    (outcome, wire) <- State.runStateT (hosted [S.bob] matchup) unwired {onlookers = Map.fromList [(Viewpoint.Public, onlooking (Just (replicate 3 Link.MkConcede))), (Viewpoint.Everything, onlooking (Just (repeat Link.MkConcede)))]}
    let told level = maybe 0 (Foldable.length . shownTo) (Map.lookup level (onlookers wire))
    Spec.assertEqWith s "the same end" outcome alone
    Spec.assertEqWith s "the same questions, the host asked nothing about it" (asked wire, rejoins wire) (asked before, 0)
    Spec.assertBool s ((\n -> n > 0 && n <= 3) (told Viewpoint.Public)) "told only until it closed"
    Spec.assertBool s (told Viewpoint.Everything > 3) "the other told on"

  Spec.it s "each spectator's log holds only what that spectator was shown, and stays as it was while it is told nothing" $ do
    let hurt = S.threePlayerGame {GameState.players = Map.adjust (\p -> p {Player.life = 17}) S.alice (GameState.players S.threePlayerGame)}
        at gs = (S.alice, PlayerView.Engine.viewFor Viewpoint.Public gs, 0)
        see gs = Ending.see Wording.unnamed (PlayerView.Engine.viewFor Viewpoint.Public gs) Ending.unseen
        first = Link.witnessing Wording.unnamed (Map.fromList [('a', at S.threePlayerGame), ('b', at hurt)]) Map.empty
    Spec.assertBool s (see hurt /= see S.threePlayerGame) "setup: the two are shown different games"
    Spec.assertEqWith s "each its own" first (Map.fromList [('a', see S.threePlayerGame), ('b', see hurt)])
    Spec.assertEqWith s "one told nothing" (Map.lookup 'b' (Link.witnessing Wording.unnamed (Map.singleton 'a' (at hurt)) first)) (Just (see hurt))

  Spec.it s "a spectator let in part-way through a game is told the match-up and the game as it stands, then every decision, its log starting at the turn before and nothing older" $ do
    standings <- stoodAt . cut 9 <$> BotSpec.bears s registry
    let level = Viewpoint.EverySeat
        joinsAt = Foldable.length (takeWhile ((< 3) . turnAt) standings) + 2
        (before, from) = splitAt joinsAt standings
        admitted = foldStands before >> tabled (invitedAt level 7) >> tabled (Table.heard 7 (Link.MkHello Nothing Nothing))
        (state, sent) = played' (admitted >> foldStands from)
        (whole, _) = played' (tabled (invitedAt level 7) >> tabled (Table.heard 7 (Link.MkHello Nothing Nothing)) >> foldStands standings)
        views = fmap (\(seat, gs, depth, _) -> (seat, (PlayerView.Engine.viewFor level gs) {PlayerView.priority = Nothing}, depth)) (drop (joinsAt - 1) standings)
        logOf = foldMap (Foldable.toList . Ending.loggedFor Nothing) . Map.lookup 7 . Onlookers.seen
        begun entry = case entry of Log.MkTurn n _ -> Just n; _ -> Nothing
        unchanging = filter (\entry -> case entry of Log.MkChanged _ -> False; _ -> True)
        late = unchanging (logOf state)
    Spec.assertBool s (Foldable.length from > 3 && latestOf from > 3) "setup: the game goes on past the turn it joins in"
    case sentTo' 7 sent of
      Link.MkMatchup places options : Link.MkStart shown _ _ : rest -> do
        Spec.assertEqWith s "the match-up, and its level" (places, options, shown) (played, [], level)
        Spec.assertEqWith s "the game as it stands at once, then each decision" (decisionsIn rest) (fmap NonEmpty.head (NonEmpty.group views))
        Spec.assertEqWith s "nothing else" (Foldable.length rest) (Foldable.length (NonEmpty.group views))
      other -> Spec.assertFailure s ("opened with: " <> show (take 3 other))
    Spec.assertEqWith s "the first turn it reads" (take 1 (Maybe.mapMaybe begun late)) [latestOf before - 1]
    Spec.assertEqWith s "all that one who watched throughout reads from there on" late (List.dropWhile (\entry -> begun entry /= Just (latestOf before - 1)) (unchanging (logOf whole)))
    Spec.assertBool s (Foldable.length late > 4) "setup: something to read"

  -- CR 400.2: what a spectator was shown before is no reason to send it again.
  Spec.it s "CR 400.2 a spectator lowered from everything to public is sent no hidden card in any line after, its log and its ending's included" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    dealt <- stoodAt . cut 9 <$> BotSpec.bears s registry
    let standings = lookingOn piker dealt
        changesAt = Foldable.length (takeWhile ((< 3) . turnAt) standings) + 2
        (before, from) = splitAt changesAt standings
        joining' level = tabled (invitedAt level 7) >> tabled (Table.heard 7 (Link.MkHello Nothing Nothing))
        lowered = foldStands before >> State.modify' (fmap (const []))
        ends = State.get >>= Onlookers.end wire' Nothing (\level saw -> Ending.endingOf Ending.MkDrawn [] Text.empty (PlayerView.Engine.viewerOf level) False saw) . fst
        chooses level = tabled (Table.update (Table.MkInvites (Lobby.MkSees 7)) (Text.pack level))
        (state, sent) = played' (joining' Viewpoint.Everything >> lowered >> chooses "public" >> foldStands from >> ends)
        (_, kept') = played' (joining' Viewpoint.Everything >> lowered >> foldStands from >> ends)
        (public, _) = played' (joining' Viewpoint.Public >> foldStands standings)
        (everything, _) = played' (joining' Viewpoint.Everything >> foldStands standings)
        logOf = foldMap (Foldable.toList . Ending.loggedFor Nothing) . Map.lookup 7 . Onlookers.seen
        -- What only one who sees everything reads: the looks.
        events = Set.fromList . Maybe.mapMaybe (\entry -> case entry of Log.MkEvent _ text -> Just text; _ -> Nothing) . logOf
        secret = Set.toList (events everything Set.\\ events public)
        telling' = filter (\text -> Foldable.any (Text.isInfixOf text) (linesOf sent)) secret
        -- The games it was told of that are not as the public sees one.
        publicly = fmap (\(_, gs, _, _) -> (PlayerView.Engine.viewFor Viewpoint.Public gs) {PlayerView.priority = Nothing}) (drop (changesAt - 1) standings)
        beyond said = filter (\(_, view, _) -> Foldable.notElem view publicly) (decisionsIn said)
        linesOf = fmap (Link.encode build) . sentTo' 7
    Spec.assertBool s (not (Foldable.null (beyond (sentTo' 7 kept')))) "setup: and in the games it is told of"
    Spec.assertEqWith s "told its level first" (fmap (\message -> case message of Link.MkStart level _ _ -> Just level; _ -> Nothing) (take 1 (sentTo' 7 sent))) [Just Viewpoint.Public]
    Spec.assertBool s (Foldable.any (\message -> case message of Link.MkEnd _ _ -> True; _ -> False) (sentTo' 7 sent)) "told the ending"
    Spec.assertEqWith s "each game told as the public sees it" (beyond (sentTo' 7 sent)) []
    Spec.assertBool s (Foldable.length (decisionsIn (sentTo' 7 sent)) > 4) "told on"
    Spec.assertBool s (not (Foldable.null secret) && not (Foldable.null (filter (\text -> Foldable.any (Text.isInfixOf text) (linesOf kept')) secret))) "setup: hidden cards to log, which its ending tells one still shown everything"
    Spec.assertEqWith s "no hidden card's name in the log" telling' []
    Spec.assertEqWith s "and what the host will send next" (Onlookers.watching state) (Map.singleton 7 Viewpoint.Public)

  Spec.it s "a spectator raised keeps its log, reading every later event once and none before it again" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    standings <- lookingOn piker . stoodAt . cut 9 <$> BotSpec.bears s registry
    let joining' level = tabled (invitedAt level 7) >> tabled (Table.heard 7 (Link.MkHello Nothing Nothing))
        logOf = foldMap (Foldable.toList . Ending.loggedFor Nothing) . Map.lookup 7 . Onlookers.seen . fst
        shownTo' level = logOf . played' . (joining' level >>) . foldStands
        throughout = shownTo' Viewpoint.Everything standings
        decisionsBefore n = Foldable.length (takeWhile ((< n) . turnAt) standings)
        -- Raised at each decision of a turn, whatever was logged last there.
        points = [decisionsBefore 3 + 1 .. decisionsBefore 4]
    Spec.assertBool s (Foldable.length points > 4) "setup: a turn of decisions"
    Foldable.for_ points $ \point -> do
      let (before, from) = splitAt point standings
          raised = joining' Viewpoint.Public >> foldStands before >> tabled (Table.update (Table.MkInvites (Lobby.MkSees 7)) (Text.pack "everything"))
          public = shownTo' Viewpoint.Public before
          after = drop (Foldable.length public + 1) (logOf (played' (raised >> foldStands from)))
      Spec.assertEqWith s "what it had read, then the change" (logOf (played' raised)) (public <> [Log.MkChanged (Change.sentence Wording.unnamed (Change.MkSpectator 1 Nothing (Change.MkSees Viewpoint.Everything)))])
      Spec.assertEqWith s "then as one shown everything throughout" after (drop (Foldable.length (shownTo' Viewpoint.Everything before)) throughout)

  Spec.it s "CR 400.2 a spectator who takes a seat has read all the public has, up to the game as it stands, no hidden card, and reads none of it again from the seat" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    standings <- lookingOn piker . stoodAt . cut 9 <$> BotSpec.bears s registry
    let readBy at = Maybe.fromMaybe Ending.unseen . Map.lookup 7 . Onlookers.seen . fst . played' $ tabled (invitedAt Viewpoint.Public 7) >> tabled (Table.heard 7 (Link.MkHello Nothing Nothing)) >> foldStands (take at standings)
        logged seat = Foldable.toList . Ending.loggedFor seat
    Foldable.for_ (zip [1 .. Foldable.length standings] standings) $ \(at, now@(_, gs, _, _)) -> Foldable.for_ [S.alice, S.bob] $ \seat -> do
      -- What it last read a decision earlier; a seat that looked at a card
      -- has more to read of the same turn.
      let sat = Link.seated Wording.unnamed seat (Just now) (readBy (at - 1))
      Spec.assertEqWith s "as the public" (logged (Just seat) sat) (logged Nothing (readBy at))
      Spec.assertEqWith s "nothing again" (logged (Just seat) (Ending.see Wording.unnamed (PlayerView.Engine.viewFor (Viewpoint.Seat seat) gs) sat)) (logged (Just seat) sat)

  Spec.it s "a spectator removed is told the host ended their watching and nothing more, and every other spectator that they left" $ do
    standings <- stoodAt . cut 8 <$> BotSpec.bears s registry
    let (before, from) = splitAt 5 standings
        joining' n = tabled (invitedAt Viewpoint.Public n) >> tabled (Table.heard n (Link.MkHello (Just (Text.pack "Zoe")) Nothing))
        (state, sent) = played' (joining' 7 >> joining' 8 >> foldStands before >> State.modify' (fmap (const [])) >> tabled (Table.update (Table.MkInvites (Lobby.MkDropSpectator 7)) Text.empty) >> foldStands from)
    case sentTo' 7 sent of
      [Link.MkEnd ending _] -> Spec.assertEqWith s "why" (Ending.verdict ending, Ending.said ending, Ending.scenario ending) (Ending.MkStopped, [Text.pack "The host ended your watching."], Text.empty)
      other -> Spec.assertFailure s ("sent: " <> show (take 3 other))
    Spec.assertEqWith s "the other told, then on with the game" (take 1 (sentTo' 8 sent)) [Link.MkChanged (Change.MkSpectator 1 (Just (Text.pack "Zoe")) Change.MkLeft)]
    Spec.assertBool s (Foldable.length (sentTo' 8 sent) > 2) "each decision after"
    Spec.assertEqWith s "who is left" (Map.keys (Onlookers.seen state)) [8]

  -- The board here has nothing but hidden cards, so any name on it is a leak.
  Spec.it s "CR 400.2 no hidden card's name or id reaches any line a spectator is sent, and a game stopped short says neither why nor its replay" $ do
    gs <- PlayerViewSpec.started s registry
    let hidden = foldMap (\pid -> Game.Engine.zoneMembers Zone.Hand pid gs <> Game.Engine.zoneMembers Zone.Library pid gs) [S.alice, S.bob]
        names = Set.toList (Set.unions (fmap (\oid -> Projection.namesOf oid gs) hidden))
        sent viewpoint = State.execState (Link.telling (Map.singleton () (viewpoint, Link.MkChannel (\message -> State.modify' (<> [Link.encode build message])) (pure Nothing))) S.alice gs 0 Map.empty Map.empty) []
        named lines' = filter (\name -> Foldable.any (Text.isInfixOf (CardName.unwrap name)) lines') names
        ids lines' = filter (\oid -> Foldable.any (\key -> Foldable.any (Text.isInfixOf (Text.pack ("\"" <> key <> "\":" <> show (ObjectId.unwrap oid) <> ","))) lines') ["object", "card"]) hidden
        stopped = Link.withheld (Ending.endingOf Ending.MkStopped [Text.pack "The game stopped: Forest."] (Text.pack "{\"decks\":[]}") Nothing False Ending.unseen)
    Spec.assertEqWith s "one line" (Foldable.length (sent Viewpoint.Public)) 1
    Spec.assertEqWith s "no name" (named (sent Viewpoint.Public)) []
    Spec.assertEqWith s "no id" (ids (sent Viewpoint.Public)) []
    Spec.assertBool s (not (Foldable.null (named (sent Viewpoint.EverySeat))) && not (Foldable.null (ids (sent Viewpoint.EverySeat)))) "setup: a view above public names some"
    Spec.assertEqWith s "a game stopped" (Ending.said stopped, Ending.scenario stopped) ([Text.pack "The game stopped."], Text.empty)

  -- A seat deciding again on a board that moved on, which the whole games
  -- above never reach, every seat always passing (#9704).
  Spec.it s "a guest is told of a seat deciding again once the board its seat sees changes, and not while it stays the same" $ do
    let hurt = S.threePlayerGame {GameState.players = Map.adjust (\p -> p {Player.life = 17}) S.alice (GameState.players S.threePlayerGame)}
        channels :: Map.Map PlayerId.PlayerId (Viewpoint.Viewpoint, Link.Channel (State.State [(PlayerId.PlayerId, Link.Message)]))
        channels = Map.fromList (fmap (\g -> (g, (Viewpoint.Seat g, Link.MkChannel (\message -> State.modify' (<> [(g, message)])) (pure Nothing)))) [S.bob, S.carol])
        -- The clocks moving on alone tell no one again.
        banks :: Double -> Link.Banks
        banks n = Map.fromList [(S.bob, n), (S.carol, 60)]
        decisions = [(S.alice, S.threePlayerGame, banks 300), (S.alice, S.threePlayerGame, banks 290), (S.alice, hurt, banks 280), (S.bob, hurt, banks 270)]
        sent = State.execState (Foldable.foldlM (\last' (seat, gs, clocks) -> Link.telling channels seat gs 0 clocks last') Map.empty decisions) []
        told g seat gs n = (g, Link.MkDeciding seat ((PlayerView.Engine.viewFor (Viewpoint.Seat g) gs) {PlayerView.priority = Nothing}) 0 (banks n))
    Spec.assertEq s sent [told S.bob S.alice S.threePlayerGame 300, told S.carol S.alice S.threePlayerGame 300, told S.bob S.alice hurt 280, told S.carol S.alice hurt 280, told S.carol S.bob hurt 270]

  Spec.it s "a guest is sent the clocks with each request, read as it is sent, again once it rejoins" $ do
    let request = Request.MkRequest Nothing (Question.MkQuestion S.bob (Text.pack "PlayOrDraw") (R.Array [R.Text (Text.pack "Play"), R.Text (Text.pack "Draw")]) Nothing Nothing) Nothing 0
        -- Each read of the clocks finds Player 1's ten seconds lower; the
        -- channel closes before the first reply, which the second brings.
        clocks :: State.State (Double, [Link.Message]) Link.Banks
        clocks = State.state (\(n, sent') -> (Map.fromList [(S.alice, 300 - 10 * n), (S.bob, 60)], (n + 1, sent')))
        replies :: State.State (Double, [Link.Message]) (Maybe Link.Message)
        replies = State.state (\(n, sent') -> (if Foldable.any isAsk (drop 1 sent') then Just (Link.MkAnswer (R.Text (Text.pack "Play"))) else Nothing, (n, sent')))
        isAsk message = case message of
          Link.MkAsk {} -> True
          _ -> False
        wire = Link.MkChannel (\message -> State.modify' (fmap (<> [message]))) replies
        (answered, (_, sent)) = State.runState (Link.remote (pure Rejoin.MkBack) played Nothing (pure Ending.unseen) clocks (pure Nothing) (pure ()) wire request) (0, [])
    Spec.assertEqWith s "answered" answered (Just (Right (R.Text (Text.pack "Play"))))
    Spec.assertEqWith s "the clocks with each request" sent [Link.MkAsk request (Map.fromList [(S.alice, 300), (S.bob, 60)]), Link.MkMatchup played [], Link.MkStart (Viewpoint.Seat S.bob) Ending.unseen Nothing, Link.MkAsk request (Map.fromList [(S.alice, 290), (S.bob, 60)])]

  Spec.it s "CR 104.3a a guest conceding instead of replying ends the request as the host says" $ do
    let request = Request.MkRequest Nothing (Question.MkQuestion S.bob (Text.pack "PlayOrDraw") (R.Array [R.Text (Text.pack "Play"), R.Text (Text.pack "Draw")]) Nothing Nothing) Nothing 0
        wire :: Link.Channel (State.State [Link.Message])
        wire = Link.MkChannel (const (pure ())) (State.state (\heard -> (Maybe.listToMaybe heard, drop 1 heard)))
        answered = State.evalState (Link.remote (pure Rejoin.MkGivenUp) [] Nothing (pure Ending.unseen) (pure Map.empty) (pure (Just (Left (Text.pack "conceded")))) (pure ()) wire request)
    Spec.assertEqWith s "conceded" (answered [Link.MkReady True [], Link.MkConcede, Link.MkAnswer (R.Text (Text.pack "Play"))]) (Just (Left (Text.pack "conceded")))
    Spec.assertEqWith s "replied" (answered [Link.MkAnswer (R.Text (Text.pack "Play")), Link.MkConcede]) (Just (Right (R.Text (Text.pack "Play"))))

  Spec.it s "a whole game with a player on the host's screen: the lobby's options seat no bot there, and the screen is handed between the seats" $ do
    (outcome, inOrder, options) <- onOneScreen s registry
    let seats = fmap (Question.seat . Request.question) inOrder
        handed = fmap (Html.content . Question.Web.handOff Wording.unnamed) (handedOver (Set.singleton S.alice) inOrder)
    Spec.assertBool s (case outcome of Right (Result.Won _, _) -> True; _ -> False) ("finished: " <> show (fmap fst outcome))
    Spec.assertEqWith s "both seats asked on the one page" (ListUtils.nubOrd seats) [S.alice, S.bob]
    Spec.assertBool s (Foldable.any (Text.isPrefixOf (Text.pack "Pass the screen to Player 2 to ")) handed && Foldable.any (Text.isPrefixOf (Text.pack "Pass the screen to Player 1 to ")) handed) "handed each way, saying what is waiting"
    Spec.assertEqWith s "no bot seated" (PlayOptions.bots options) Map.empty

  Spec.it s "a whole goldfish game, both seats played by the one person at the screen: never handed over, each question naming its seat" $ do
    (outcome, inOrder, _) <- onOneScreen s registry
    let seats = fmap (Question.seat . Request.question) inOrder
        named seat = fmap (\request -> Html.content (Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.seatNamed = True})) (filter (\request -> Question.seat (Request.question request) == seat) inOrder)
    Spec.assertBool s (case outcome of Right (Result.Won _, _) -> True; _ -> False) ("finished: " <> show (fmap fst outcome))
    Spec.assertEqWith s "both seats asked on the one page" (ListUtils.nubOrd seats) [S.alice, S.bob]
    Spec.assertEqWith s "no hand-off" (Foldable.length (handedOver (Set.fromList [S.alice, S.bob]) inOrder)) 0
    Spec.assertBool s (Foldable.all (Text.isInfixOf (Text.pack "You're playing Player 2.")) (named S.bob) && Foldable.all (Text.isInfixOf (Text.pack "You're playing Player 1.")) (named S.alice)) "each question names its seat"

  Spec.it s "a whole game on the clocks: each seat charged only while it decides, and the game stopping as Player 2's runs out, lost to Player 1" $ do
    matchup <- cut 7 <$> BotSpec.bears s registry
    let options = Lobby.playOptions Map.empty 2 (Just S.alice) (Set.singleton S.bob)
        seatOf = Question.seat . Request.question
        -- Player 2 takes half a minute over each decision, Player 1 none.
        onScreen request = do
          Monad.when (seatOf request == S.bob) (State.modify' (\(at, clocks) -> (at + 30, clocks)))
          pure (Just (Right (answer request)))
        -- Waiting gives up once the deadline passed (Browser.within).
        within deadline decide = decide >>= \answered -> State.gets fst >>= \at -> pure (if at >= deadline then Nothing else Just answered)
        timed request = Clock.timed (State.gets fst) within (State.gets snd) (State.modify' . fmap) (const (pure ())) (seatOf request) onScreen request
    (outcome, (_, after)) <- State.runStateT (Game.run Program.foldProgramM (S.fixtureRegistry []) GameSettings.plain Limits.standard [] (Map.fromList (fmap (\n -> (Command.idOf n, Command.answerer (S.fixtureRegistry []) timed (pure Nothing) (const (pure ())) (pure Map.empty) Aim.unkept (pure ()) Contest.unhurried (pure options) Sample.known n)) [1, 2])) (S.seeded 1) Map.empty Nothing matchup) (0 :: Double, Clock.starting (Just 2) (Set.fromList [S.alice, S.bob]))
    Spec.assertEqWith s "the game stops" (fmap fst outcome) (Left (Text.pack "end of input"))
    Spec.assertEqWith s "Player 2 out of time" (Clock.out after) (Just S.bob)
    Spec.assertEqWith s "each seat charged its own time" (Clock.left after, Clock.running after) (Map.fromList [(S.alice, 120), (S.bob, 0)], Nothing)
    Spec.assertEqWith s "lost to Player 1" (fmap (fst . Ending.leftEarly Wording.unnamed (Text.pack "ran out of time") S.alice S.bob . Just) [S.alice, S.bob]) [Ending.MkWon, Ending.MkLost]

  Spec.it s "CR 104.3a / 800.4 a whole game of three on the clocks: Player 2's running out at its priority, or as it discards, takes it out of the game, which plays on to a result" . Foldable.for_ [("its priority", atPriority, 30), ("its discard", (== Text.pack "ChooseDiscard") . Question.kind . Request.question, 120)] $ \(where', slow, seconds) -> do
    -- A card past the opening hand, and one more, so each seat discards.
    matchup <- cut 9 <$> BotSpec.bears s registry
    let decks = NonEmpty.toList matchup <> [(S.carol, snd (NonEmpty.head matchup))]
        options = Lobby.playOptions Map.empty 3 (Just S.alice) (Set.fromList [S.bob, S.carol])
        seatOf = Question.seat . Request.question
        -- Player 2 takes half a minute over each priority, or two over a
        -- discard, the others none; a seat out of time at its priority answers its concession question, asked again
        -- (Command.rewinding), yes, off the clock.
        onScreen request = do
          Monad.when (seatOf request == S.bob && slow request) (Trans.lift (State.modify' (\(at, clocks) -> (at + seconds, clocks))))
          pure (Just (Right (answer request)))
        within deadline decide = decide >>= \answered -> Trans.lift (State.gets fst) >>= \at -> pure (if at >= deadline then Nothing else Just answered)
        -- Out of time, the seat leaves (Leaving.MkLeaving).
        expire request = Monad.when (Question.Web.leavable request) (Except.throwE (seatOf request))
        timed request = do
          out <- Trans.lift (State.gets ((== Just 0) . Map.lookup (seatOf request) . Clock.left . snd))
          if out && Question.kind (Request.question request) == Text.pack "Concede"
            then pure (Just (Right (R.Text (Text.pack "Concedes"))))
            else Clock.timed (Trans.lift (State.gets fst)) within (Trans.lift (State.gets snd)) (Trans.lift . State.modify' . fmap) expire (seatOf request) onScreen request
    let (outcome, (_, after)) = State.runState (Except.runExceptT (Game.run (Command.rewinding (\_ _ -> pure ()) Except.catchE) (S.fixtureRegistry []) GameSettings.plain Limits.standard [] (Map.fromList (fmap (\n -> (Command.idOf n, Command.answerer (S.fixtureRegistry []) timed (pure Nothing) (const (pure ())) (pure Map.empty) Aim.unkept (pure ()) Contest.unhurried (pure options) Sample.known n)) [1, 2, 3])) (S.seeded 1) Map.empty Nothing (NonEmpty.fromList decks))) (0 :: Double, Clock.starting (Just 2) (Set.fromList [S.alice, S.bob, S.carol]))
    case outcome of
      Right (Right (Result.Won (winner :| []), gs)) -> do
        Spec.assertBool s (winner /= S.bob) (where' <> ": a seat still playing wins")
        Spec.assertEqWith s (where' <> ": Player 2 left the game, conceding") (fmap Player.status (Map.lookup S.bob (GameState.players gs))) (Just (Status.Departed Departure.Conceded))
      _ -> Spec.assertBool s False (where' <> ": the game plays on to a winner: " <> show (fmap (fmap fst) outcome))
    Spec.assertEqWith s (where' <> ": no seat kept as out of time, so none stops the game") (Clock.out after) Nothing
    Spec.assertEqWith s (where' <> ": Player 2's time spent") (Map.lookup S.bob (Clock.left after)) (Just 0)

  Spec.it s "CR 104.3a / 800.4 a seat conceding a game of three while another holds priority leaves it at once, the holder asked again, the others playing on to a result" $ do
    -- A second round of turns: Player 3 concedes past turn 1.
    matchup <- cut 8 <$> BotSpec.bears s registry
    let decks = NonEmpty.toList matchup <> [(S.carol, snd (NonEmpty.head matchup))]
        options = Lobby.playOptions Map.empty 3 (Just S.alice) (Set.fromList [S.bob, S.carol])
        seatOf = Question.seat . Request.question
        kindOf = Text.unpack . Question.kind . Request.question
        turnOf = maybe 0 PlayerView.turn . Request.view
        -- Player 3 concedes while Player 1 decides at its priority past turn
        -- 1, that exchange given up (Leaving.MkLeaving), and answers its
        -- concession question, asked again (Command.rewinding), yes; every
        -- request after is logged.
        exchange request = do
          (gone, logged) <- Trans.lift State.get
          case gone of
            Nothing
              | seatOf request == S.alice,
                atPriority request,
                turnOf request > 1 -> do
                  Trans.lift (State.put (Just (turnOf request), logged))
                  Except.throwE S.carol
            Just _
              | seatOf request == S.carol,
                kindOf request == "Concede" ->
                  Trans.lift (State.put (gone, logged <> [(seatOf request, kindOf request, turnOf request)])) >> pure (Just (Right (R.Text (Text.pack "Concedes"))))
            _ -> do
              Monad.when (Maybe.isJust gone) (Trans.lift (State.put (gone, logged <> [(seatOf request, kindOf request, turnOf request)])))
              pure (Just (Right (answer request)))
        (outcome, (left, after)) = State.runState (Except.runExceptT (Game.run (Command.rewinding (\_ _ -> pure ()) Except.catchE) (S.fixtureRegistry []) GameSettings.plain Limits.standard [] (Map.fromList (fmap (\n -> (Command.idOf n, Command.answerer (S.fixtureRegistry []) exchange (pure Nothing) (const (pure ())) (pure Map.empty) Aim.unkept (pure ()) Contest.unhurried (pure options) Sample.known n)) [1, 2, 3])) (S.seeded 1) Map.empty Nothing (NonEmpty.fromList decks))) (Nothing, [])
        actions = do
          (seat, "ChooseAction", turn) <- after
          pure (seat, turn)
    case outcome of
      Right (Right (Result.Won (winner :| []), gs)) -> do
        Spec.assertBool s (winner /= S.carol) "a seat still playing wins"
        Spec.assertEqWith s "Player 3 left the game, conceding" (fmap Player.status (Map.lookup S.carol (GameState.players gs))) (Just (Status.Departed Departure.Conceded))
      _ -> Spec.assertBool s False ("the game plays on to a winner: " <> show (fmap (fmap fst) outcome))
    Spec.assertEqWith
      s
      "Player 3 is asked its concession question again, and nothing after"
      (fmap (\(seat, kind, _) -> (seat, kind)) (filter (\(seat, _, _) -> seat == S.carol) after))
      [(S.carol, "Concede")]
    Spec.assertEqWith s "Player 1's priority is asked again, in the turn Player 3 left in" (take 1 actions) (fmap ((,) S.alice) (Maybe.maybeToList left))
    Spec.assertBool s (Foldable.elem S.bob (fmap fst actions)) "Player 2 plays on"

  Spec.it s "CR 104.3a / 730.1a in a Shahrazad subgame of a game of two, the seat without priority conceding leaves the subgame at once, losing it, and the main game resumes with both seats" $ do
    printings <- traverse (S.printingOf s registry) ["Plains", "Mountain", "Shahrazad"]
    let seatOf = Question.seat . Request.question
        other seat = if seat == S.alice then S.bob else S.alice
        -- At the subgame's first priority, the seat not holding it concedes,
        -- that exchange given up (Leaving.MkLeaving), and answers its
        -- concession question, asked again (Command.rewinding), yes.
        exchange request = do
          (leaving, _) <- Trans.lift State.get
          case leaving of
            Nothing
              | atPriority request -> do
                  Trans.lift (State.modify' (\(_, entries) -> (Just (other (seatOf request)), entries)))
                  Except.throwE (other (seatOf request))
            Just leaver
              | seatOf request == leaver,
                Question.kind (Request.question request) == Text.pack "Concede" ->
                  pure (Just (Right (R.Text (Text.pack "Concedes"))))
            _ -> pure (Just (Right (answer request)))
        (outcome, (gone, logged)) = shahrazadSubgame printings exchange Nothing
    case (outcome, gone) of
      (Right (Right gs), Just leaver) -> leftTheSubgame s leaver gs logged
      _ -> Spec.assertBool s False ("the main game's step plays out after a seat left the subgame: " <> show (fmap Monad.void outcome, gone))

  Spec.it s "CR 730.1a in a Shahrazad subgame of a game of two, a seat out of time at its priority leaves the subgame at once, losing it, and the main game resumes with both seats" $ do
    printings <- traverse (S.printingOf s registry) ["Plains", "Mountain", "Shahrazad"]
    let seatOf = Question.seat . Request.question
        -- Player 2 takes half a minute over each priority, Player 1 none; a
        -- seat out of time answers its concession question, asked again
        -- (Command.rewinding), yes, off the clock.
        onScreen request = do
          Monad.when (seatOf request == S.bob && atPriority request) (Trans.lift (State.modify' (\((at, banks), entries) -> ((at + 30, banks), entries))))
          pure (Just (Right (answer request)))
        within deadline decide = decide >>= \answered -> Trans.lift (State.gets (fst . fst)) >>= \at -> pure (if at >= deadline then Nothing else Just answered)
        -- Out of time at its priority, the seat leaves (Leaving.MkLeaving).
        expire request = Monad.when (atPriority request) (Except.throwE (seatOf request))
        exchange request = do
          out <- (== Just 0) . Map.lookup (seatOf request) . Clock.left <$> Trans.lift (State.gets (snd . fst))
          if out && Question.kind (Request.question request) == Text.pack "Concede"
            then pure (Just (Right (R.Text (Text.pack "Concedes"))))
            else Clock.timed (Trans.lift (State.gets (fst . fst))) within (Trans.lift (State.gets (snd . fst))) (\f -> Trans.lift (State.modify' (\((at, banks), entries) -> ((at, f banks), entries)))) expire (seatOf request) onScreen request
        (outcome, ((_, clocks), logged)) = shahrazadSubgame printings exchange (0 :: Double, Clock.starting (Just 1) (Set.fromList [S.alice, S.bob]))
    case outcome of
      Right (Right gs) -> leftTheSubgame s S.bob gs logged
      _ -> Spec.assertBool s False ("the main game's step plays out after a seat left the subgame: " <> show (fmap Monad.void outcome))
    Spec.assertEqWith s "Player 2's time spent, and no seat kept as out of time" (Map.lookup S.bob (Clock.left clocks), Clock.out clocks) (Just 0, Nothing)

  Spec.it s "a guest whose connection drops mid-game rejoins, is sent the match-up, its seat and the request again, and the game finishes" $ do
    -- A second round of turns: the guest rejoins past turn 1.
    matchup <- cut 8 <$> BotSpec.bears s registry
    (outcome, wire) <- State.runStateT (hosted [S.bob] matchup) unwired {dropping = Map.singleton S.bob 40}
    Spec.assertEqWith s "finished" (Monad.void outcome) (Right ())
    Spec.assertEqWith s "rejoined once" (rejoins wire) 1
    let firstTurn = fmap fst . Maybe.listToMaybe
    -- The guest's page reloaded as it rejoined and starts its log from what
    -- its seat was sent (#9669): the whole game, each entry once.
    let own = Map.findWithDefault Ending.unseen S.bob (pageSeen wire)
    Spec.assertEqWith s "the rejoined guest's log opens before the first turn" (Seq.lookup 0 (Ending.loggedFor (Just S.bob) own)) (Just Log.MkPregame)
    Spec.assertEqWith s "the rejoined guest's log is everything its seat was sent" (Ending.loggedFor (Just S.bob) own) (Ending.loggedFor (Just S.bob) (Map.findWithDefault Ending.unseen S.bob (hostSeen wire)))
    case sentAgain wire of
      [Link.MkMatchup again _, Link.MkStart viewpoint before _] -> do
        Spec.assertEqWith s "the guest is sent the match-up, then its seat, again" (again, viewpoint) (played, Viewpoint.Seat S.bob)
        Spec.assertBool s (fmap fst (Seq.lookup (Seq.length (Ending.sampledLives before) - 1) (Ending.sampledLives before)) > Just 1) "setup: the guest rejoins past turn 1"
      other -> Spec.assertBool s False ("the guest is sent again: " <> show other)
    -- The host's ending holds the game from its start (#9663).
    told <- State.execStateT (Link.send (channel S.bob) (Link.MkEnd (Link.ending Wording.unnamed Ending.MkLost [] Text.empty (Viewpoint.Seat S.bob) False outcome (Map.findWithDefault Ending.unseen S.bob (hostSeen wire))) Nothing)) wire
    case Map.lookup S.bob (ended told) of
      Just (Link.MkEnded ending _) -> do
        Spec.assertEqWith s "the guest's life chart starts on turn 1" (firstTurn (Ending.trail ending)) (Just 1)
        Spec.assertEqWith s "the guest's log opens before the first turn" (Seq.lookup 0 (Ending.witnessed ending)) (Just Log.MkPregame)
      other -> Spec.assertBool s False ("the guest is told no ending: " <> show other)

  Spec.it s "CR 100.4 / 103.1 a whole best-of-three match with a guest who sideboards between its games, dropping and rejoining as they do: they are told its score from their side, and play on with the deck they left" $ do
    let mine = Text.pack "4 Grizzly Bears\n3 Forest\n\nSideboard\n1 Forest\n"
        swapped = Text.pack "3 Grizzly Bears\n4 Forest\n\nSideboard\n1 Grizzly Bears\n"
    games <- wholeMatch s registry (const swapped) (Link.MkDealt ((Text.pack "Host", mine) :| [(Text.pack "Guest", mine)]) Nothing [] [0] Map.empty GameSettings.plain Nothing (Just (Series.new [mine, mine])) Nothing)
    Spec.assertEqWith s "the decks of each game" (fmap (\(lists, _, _) -> lists) games) [[mine, mine], [mine, swapped]]
    Foldable.for_ (zip games ["Best of three: Player 1 leads 1-0.", "Player 1 wins the match 2-0"]) $ \((_, shown, _), said) ->
      Spec.assertBool s (Text.isInfixOf (Text.pack said) shown) (Text.unpack shown)
    let request = Link.MkSideboards (Series.told (Series.after Nothing (Series.MkWonBy S.alice) (Series.new []))) (Just (mine, mine))
    Spec.assertEqWith s "what the guest was sent, dropping at the first request" (fmap (\(_, _, sent) -> sent) games) [[request, Link.MkMatchup played [], request], []]

  Spec.it s "the match-up a game's guests are told again names every seat and none of its decks, each deck chosen, the bot's drawn, and coloured" $ do
    let seat name = (Text.pack name, Text.pack "20 Forest\n")
        seats = seat "sets/a/one" :| [(Text.pack "sets/a/two", Text.pack "Name: Kamahl's Temper\n20 Forest\n"), seat "sets/a/three"]
        rematched = Lobby.rematch Nothing seats (Map.singleton 1 1) Set.empty Set.empty Map.empty (0, Map.empty)
        -- Decks this browser holds are coloured by name, a guest's by its list.
        named name = Map.findWithDefault Set.empty name (Map.fromList [(Text.pack "sets/a/one", Set.singleton Color.White), (Text.pack "sets/a/two", Set.singleton Color.Blue), (Text.pack "sets/a/three", Set.singleton Color.Black)])
        listed contents = if contents == Text.pack "20 Forest\n" then Set.singleton Color.Green else Set.empty
        told = Lobby.placesFor named listed (Just 1) rematched
    Spec.assertEqWith s "every seat named" (zip (Link.placeLabels told) (fmap Link.bot told)) [(Text.pack "Player 1", False), (Text.pack "Player 2", True), (Text.pack "You", False)]
    Spec.assertEqWith s "every deck chosen, the bot's among them" (fmap Link.deck told) [Link.MkChosen, Link.MkChosen, Link.MkChosen]
    Spec.assertEqWith s "every deck coloured, the guest's by its list" (fmap Link.colours told) (fmap Set.singleton [Color.White, Color.Blue, Color.Green])

  Spec.it s "a game picked up from its seed and the replies so far asks what the game played through asked, and ends the same" $ do
    matchup <- cut 7 <$> BotSpec.bears s registry
    let replayed whole k = State.runStateT (resumedGame matchup) (MkResumed (take k whole) 0 [] [] [])
    (outcome, whole) <- replayed [] 0
    let replies = reverse (kept whole)
        k = div (Foldable.length replies) 2
    (again, resumed) <- replayed replies k
    Spec.assertBool s (k > 0) "the game asks something"
    Spec.assertEqWith s "ends the same" (fmap fst again) (fmap fst outcome)
    Spec.assertEqWith s "the requests made again are seen, not asked" (replays resumed) k
    Spec.assertEqWith s "asks what the game played through asked after them" (reverse (live resumed)) (drop k (reverse (live whole)))
    Spec.assertEqWith s "keeps only the replies made after them" (take k replies <> reverse (kept resumed)) replies

  Spec.it s "a game against the search bot picked up from its seed and the replies so far, the bot's among them, searches none of the bot's decisions made before, and ends the same" $ do
    matchup <- cut 7 <$> BotSpec.bears s registry
    let replayed whole k = State.runStateT (againstSearch matchup) (MkResumed (take k whole) 0 [] [] [])
    (outcome, whole) <- replayed [] 0
    let replies = reverse (kept whole)
        k = div (Foldable.length replies) 2
    (again, resumed) <- replayed replies k
    Spec.assertBool s (Foldable.any (< k) (searches whole)) "the bot decides before the replies stored run out"
    Spec.assertEqWith s "ends the same" (fmap fst again) (fmap fst outcome)
    Spec.assertEqWith
      s
      "searches only the bot's decisions after them"
      (reverse (searches resumed))
      (fmap (\n -> n - k) (reverse (filter (\n -> n >= k) (searches whole))))
    Spec.assertEqWith s "keeps only the replies made after them, the bot's among them" (take k replies <> reverse (kept resumed)) replies

  Spec.it s "a guest dropping at its own question whose seat is handed to a bot: the bot answers that same question and every later one, the dropped page sent nothing more but that, the seat no longer timed, and the game reaches a result" $ do
    matchup <- threeSeats 8 <$> BotSpec.bears s registry
    let (outcome, table) = handedTable dropping' [] matchup
        (earlier, later) = List.break (isHanded . fst) (made table)
        -- The seat and kind of each prompt, by how many replies were made
        -- before it.
        dropped = do
          (n, seat, kind) <- prompts table
          Monad.guard (n == Foldable.length earlier)
          pure (seat, kind)
        times = fmap (Map.lookup S.bob . snd) later
    case outcome of
      Right (Right (Result.Won _, _)) -> pure ()
      _ -> Spec.assertBool s False ("finished: " <> show (fmap (fmap fst) outcome))
    Spec.assertEqWith s "dropped at its priority" dropped [(S.bob, "ChooseAction")]
    case later of
      (Link.MkHanded seat how, _) : (Link.MkReplied reply, _) : _ -> do
        Spec.assertEqWith s "handed over to the default bot" (seat, how) (S.bob, Link.MkBot BotSettings.defaultBot)
        case Maybe.listToMaybe (reverse (filter isAsked (sentTo 1 table))) of
          Just (Link.MkAsk request _) -> do
            -- The page passes at every priority decision.
            let bots = do
                  (n, who, kind) <- prompts table
                  Monad.guard (who == S.bob && kind == "ChooseAction" && n > Foldable.length earlier)
                  (Link.MkReplied made', _) : _ <- [drop n (made table)]
                  pure made'
            Spec.assertBool s (Foldable.any (/= answer request) (reply : bots)) "the bot's answers to it and after, where the page passes"
          other -> Spec.assertBool s False ("the last the dropped page is sent is that question: " <> show other)
      _ -> Spec.assertBool s False ("the handover and an answer kept: " <> show (fmap fst later))
    Spec.assertBool s (Foldable.any (\(n, seat, _) -> seat == S.bob && n > Foldable.length earlier) (prompts table)) "the bot is asked again"
    Spec.assertBool s (not (Foldable.null (sentTo 2 table)) && Foldable.length (sentTo 2 table) > Foldable.length (filter isHanded (fmap fst (made table)))) "the other guest plays on"
    Spec.assertEqWith s "off the clocks" (Map.member S.bob (Clock.left (tableClocks table))) False
    Spec.assertBool s (Foldable.all (Foldable.any (\left -> left > 0 && left < 600)) times && Foldable.length (ListUtils.nubOrd times) == 1) ("its time left kept as it dropped: " <> show (take 3 times))

  Spec.it s "a game picked up from its lines, a seat handed to a bot among them, asks what the game played through asked, and ends the same" $ do
    matchup <- threeSeats 8 <$> BotSpec.bears s registry
    -- The second time, the seat drops as a reply of its own is refused.
    Foldable.for_ [False, True] $ \stumbles -> do
      let script = dropping' {drops = Just stumbles}
          (outcome, whole) = handedTable script [] matchup
      sameAgain s matchup script outcome whole [1, 2]

  Spec.it s "CR 104.3a / 800.4 a seat conceding at the priority a bot was handed keeps the handover as its replies are taken back, and the game picked up from its lines ends the same" $ do
    matchup <- threeSeats 8 <$> BotSpec.bears s registry
    let script = dropping' {concedes = Just S.carol}
        (outcome, whole) = handedTable script [] matchup
        around = fmap fst (List.dropWhile (not . isHanded . fst) (made whole))
    case outcome of
      Right (Right (Result.Won (winner :| []), gs)) -> do
        Spec.assertBool s (winner /= S.carol) "a seat still playing wins"
        Spec.assertEqWith s "Player 3 left the game, conceding" (fmap Player.status (Map.lookup S.carol (GameState.players gs))) (Just (Status.Departed Departure.Conceded))
      _ -> Spec.assertBool s False ("finished: " <> show (fmap (fmap fst) outcome))
    Spec.assertEqWith s "the handover kept, before the concession" (take 2 around) [Link.MkHanded S.bob (Link.MkBot BotSettings.defaultBot), Link.MkReplied (R.Text (Text.pack "Concedes"))]
    sameAgain s matchup script outcome whole [2, 3]

  Spec.it s "a bot's seat, or the goldfish's, taken part-way through: a question the bot is deciding is its own still, every later one the new player's, sent the match-up under their name, the game as their seat alone sees it, and no card it cannot see" $ do
    matchup <- threeSeats 9 <$> BotSpec.bears s registry
    Foldable.for_ [MkByBot, MkByGoldfish] $ \by -> do
      let plain = MkScript by Nothing [] Nothing
          (_, alone) = handedTable plain [] matchup
          at text = show by <> ": " <> text
          -- Half-way through, a priority of the bot's own; of the goldfish,
          -- which does not search, another's just after one of its own.
          asked' = do
            ((_, before, _), (n, who, kind)) <- zip (prompts alone) (drop 1 (prompts alone))
            Monad.guard (if by == MkByBot then who == S.carol && kind == "ChooseAction" else before == S.carol && who /= S.carol)
            pure n
          when' = asked' !! div (Foldable.length asked') 2
          script = plain {swaps = [MkSwap when' S.carol (Link.MkPerson (Name.listed (Text.pack "Zoe")))]}
          (outcome, table) = handedTable script [] matchup
          seat = Viewpoint.Seat S.carol
          theirs = sentTo 3 table
          asks = Foldable.length . filter isAsked
          later = filter (\(n, who, _) -> who == S.carol && n > when') (prompts table)
      Spec.assertEqWith s (at "the bot's answer to it, then the change kept, or the change at once") (fmap isHanded (take 2 (drop when' (fmap fst (made table))))) [by /= MkByBot, by == MkByBot]
      Spec.assertEqWith s (at "each later question asked of the new player") (asks theirs) (Foldable.length later)
      Spec.assertBool s (Foldable.length later > 2) (at "setup: there are some")
      -- CR 400.2: each hidden card's id as the game stood at each line.
      Spec.assertEqWith s (at "other hands and libraries in the lines sent") (Set.filter ((== 3) . fst) (unseenSent table)) Set.empty
      Spec.assertBool s (Foldable.any ((== 3) . fst) (ownSent table)) (at "setup: their own hand")
      case (theirs, Map.lookup 3 (joinedAt table)) of
        (Link.MkMatchup places options : Link.MkStart level saw _ : rest, Just (decider, gs, depth, clocks)) -> do
          Spec.assertEqWith s (at "the match-up, their seat theirs, under their name") (zip3 (fmap Link.who places) (fmap Link.yours places) (fmap Link.bot places), options) ([(Nothing, False, False), (Just (Text.pack "Noah"), False, False), (Just (Text.pack "Zoe"), True, False)], [])
          Spec.assertEqWith s (at "the seat") level seat
          Spec.assertBool s (decider /= S.carol) (at "setup: another decides as they come")
          Spec.assertEqWith s (at "the game as the seat sees it") (take 1 rest) [Link.MkDeciding decider ((PlayerView.Engine.viewFor seat gs) {PlayerView.priority = Nothing}) depth clocks]
          let entries = Foldable.toList (Ending.loggedFor (Just S.carol) saw)
              turn = PlayerView.turn (PlayerView.Engine.viewFor seat gs)
              begun = Maybe.mapMaybe (\entry -> case entry of Log.MkTurn n _ -> Just n; _ -> Nothing) entries
          Spec.assertEqWith s (at "read from the turn before") (take 1 begun) [turn - 1]
          Spec.assertEqWith s (at "the last of it that they came") (take 1 (reverse entries)) [Log.MkChanged (Text.pack "Zoe now plays Player 3's seat.")]
        _ -> Spec.assertFailure s (at ("opened with: " <> show (take 2 theirs)))
      Spec.assertEqWith s (at "the other guest told once") (filter isChange (sentTo 1 table)) [Link.MkChanged (Change.MkPlayerSeated S.carol (Just (Text.pack "Zoe")) Nothing)]
      Spec.assertBool s (either (const False) (either (const False) (const True)) outcome) (at "finished")
      sameAgain s matchup script outcome table [0, 1, 2]

  Spec.it s "a connected guest whose seat the host gives to a bot is told so and nothing after, as it is asked or as another is, the bot answering from there on, and the other guest is told once" $ do
    matchup <- threeSeats 8 <$> BotSpec.bears s registry
    let plain = MkScript MkInvited Nothing [] Nothing
        (_, alone) = handedTable plain [] matchup
        first who = Foldable.foldr const 0 (Maybe.mapMaybe (\(n, seat, kind) -> n <$ Monad.guard (seat == who && kind == "ChooseAction")) (prompts alone))
    Foldable.for_ [S.bob, S.alice, S.carol] $ \deciding' -> do
      let script = plain {swaps = [MkSwap (first deciding') S.bob (Link.MkBot BotSettings.defaultBot)]}
          (outcome, table) = handedTable script [] matchup
          at text = show deciding' <> " asked: " <> text
          (before, after) = List.splitAt (first deciding') (made table)
          ending = case reverse (sentTo 1 table) of
            Link.MkEnd e _ : rest -> Just (Ending.said e, take 1 (filter (const True) (fmap isAsked rest)))
            _ -> Nothing
      Spec.assertEqWith s (at "told last, the question it was asked before it") ending (Just ([Text.pack "The host gave your seat to a bot."], [deciding' == S.bob]))
      Spec.assertEqWith s (at "kept next") (fmap fst (take 1 after)) [Link.MkHanded S.bob (Link.MkBot BotSettings.defaultBot)]
      Spec.assertEqWith s (at "the rest as before it") (fmap fst before) (fmap fst (take (first deciding') (made alone)))
      Spec.assertBool s (Foldable.any (\(n, seat, _) -> seat == S.bob && n > first deciding') (prompts table)) (at "the bot asked again")
      Spec.assertEqWith s (at "the other guest told once") (filter isChange (sentTo 2 table)) [Link.MkChanged (Change.MkBotSeated S.bob)]
      Spec.assertEqWith s (at "off the clocks") (Map.member S.bob (Clock.left (tableClocks table))) False
      sameAgain s matchup script outcome table [0, 1]

  Spec.it s "the host's own seat given to a bot, at its own question or as a guest decides: the bot answers from there on, the host's page is asked nothing more, also once picked up from its lines, and each guest is told once of the bot and of what the host sees" $ do
    matchup <- threeSeats 8 <$> BotSpec.bears s registry
    let plain = MkScript MkInvited Nothing [] Nothing
        (_, alone) = handedTable plain [] matchup
        first who = Foldable.foldr const 0 (Maybe.mapMaybe (\(n, seat, kind) -> n <$ Monad.guard (seat == who && kind == "ChooseAction")) (prompts alone))
        bot = Link.MkHanded S.alice (Link.MkBot BotSettings.defaultBot)
    Foldable.for_ [S.alice, S.bob] $ \deciding' -> do
      let when' = first deciding'
          script = plain {swaps = [MkSwap when' S.alice (Link.MkBot BotSettings.defaultBot)]}
          (outcome, table) = handedTable script [] matchup
          at text = show deciding' <> " asked: " <> text
          (_, again) = handedTable plain (fmap fst (take (when' + 1) (made table))) matchup
      Spec.assertBool s (either (const False) (either (const False) (const True)) outcome) (at "finished")
      Spec.assertEqWith s (at "kept next") (fmap fst (take 1 (drop when' (made table)))) [bot]
      Spec.assertBool s (Foldable.any ((> when') . fst) (pageAsked alone)) (at "setup: the page would have been")
      Spec.assertEqWith s (at "the page asked after") (filter ((> when') . fst) (pageAsked table)) []
      Spec.assertBool s (Foldable.any (\(n, seat, _) -> seat == S.alice && n > when') (prompts table)) (at "the bot asked again")
      Spec.assertEqWith s (at "each guest told once") (fmap (\n -> filter isChange (sentTo n table)) [1, 2]) (replicate 2 [Link.MkChanged (Change.MkBotSeated S.alice), Link.MkChanged (Change.MkHostSees Viewpoint.Everything)])
      Spec.assertEqWith s (at "no card a guest cannot see") (unseenSent table) Set.empty
      Spec.assertEqWith s (at "picked up: no seat of the host's, its page asked nothing") (Seating.here (seatedAs again), pageAsked again) (Set.empty, [])
      sameAgain s matchup script outcome table [0, 1, 2]

  Spec.it s "someone new takes the seat the host gave to a bot: they play it, told the host watches and what it sees, and the host's page is asked nothing" $ do
    matchup <- threeSeats 8 <$> BotSpec.bears s registry
    let script = MkScript MkByBot Nothing [MkSwap 12 S.alice (Link.MkBot BotSettings.defaultBot), MkSwap 16 S.alice (Link.MkPerson (Name.listed (Text.pack "Zoe")))] Nothing
        (outcome, table) = handedTable script [] matchup
        opened = do
          Link.MkStart level saw _ <- sentTo 3 table
          pure (level, Foldable.elem (Log.MkChanged (Text.pack "The host is watching and sees: Everything.")) (Ending.loggedFor (Just S.alice) saw))
    Spec.assertBool s (either (const False) (either (const False) (const True)) outcome) "finished"
    Spec.assertEqWith s "the seat, the host's watching logged" opened [(Viewpoint.Seat S.alice, True)]
    Spec.assertBool s (Foldable.any isAsked (sentTo 3 table)) "the new player asked"
    Spec.assertEqWith s "the page asked after" (filter ((> 12) . fst) (pageAsked table)) []
    Spec.assertEqWith s "no card one cannot see" (unseenSent table) Set.empty
    sameAgain s matchup script outcome table [0, 1, 6]

  Spec.it s "a spectator who takes the bot's seat offered plays it to the end over the channel they watch on, from the log they have: at once, or once the bot has answered what it was asked; sent no other's hand or library, as a spectator or since, and everyone told once" $ do
    matchup <- threeSeats 8 <$> BotSpec.bears s registry
    let script = MkScript MkByBot Nothing [] Nothing
        zoe = Name.listed (Text.pack "Zoe")
        seated = Link.MkChanged (Change.MkPlayerSeated S.carol (Just (Text.pack "Zoe")) (Just 1))
        startsSeat message = case message of Link.MkStart {} -> True; _ -> False
    Foldable.for_ [Nothing, Just S.carol] $ \during -> do
      let (outcome, table) = talkedTable [MkTalk 8 Nothing proposes, MkTalk 12 during (says S.carol True), MkTalk 13 Nothing (says S.carol True)] script [] matchup
          at text = maybe "at once: " (const "once decided: ") during <> text
          (before, after) = List.break startsSeat (sentTo 3 table)
      Spec.assertBool s (either (const False) (either (const False) (const True)) outcome) (at "finished")
      Spec.assertEqWith s (at "kept, once") (filter isHanded (fmap fst (made table))) [Link.MkHanded S.carol (Link.MkPerson zoe)]
      Spec.assertEqWith s (at "offered once") (filter (\m -> case m of Link.MkOffer _ -> True; _ -> False) (sentTo 3 table)) [Link.MkOffer (Just S.carol)]
      Spec.assertEqWith s (at "the match-up last before it, their seat theirs") (fmap (\m -> case m of Link.MkMatchup places _ -> fmap Link.yours places; _ -> []) (take 1 (reverse before))) [[False, False, True]]
      -- What her page logged as it watched.
      let watched = Foldable.foldl' (\saw m -> case m of Link.MkDeciding _ shown _ _ -> Ending.see (Name.wiredNaming [Nothing, Name.listed (Text.pack "Noah"), Nothing]) shown saw; _ -> saw) Ending.unseen before
          logged = Foldable.toList (Ending.loggedFor Nothing watched)
          starts = do
            Link.MkStart level saw _ <- take 1 after
            pure (level, take (Foldable.length logged) (Foldable.toList (Ending.loggedFor (Just S.carol) saw)))
      Spec.assertBool s (Foldable.length logged > 5) (at "setup: she watched a while")
      Spec.assertEqWith s (at "the seat, from the log she had") starts [(Viewpoint.Seat S.carol, logged)]
      Spec.assertBool s (Foldable.any isAsked after) (at "asked over the same channel")
      Spec.assertBool s (not (Foldable.any isAsked before)) (at "asked nothing before")
      Spec.assertEqWith s (at "no card she, or a guest, cannot see") (unseenSent table) Set.empty
      Spec.assertBool s (Foldable.any ((== 3) . fst) (ownSent table)) (at "her own hand sent")
      Spec.assertEqWith s (at "told once") (filter isChange (sentTo 1 table)) [seated]
      Spec.assertEqWith s (at "no spectator") (Map.keys (Table.spectators (Onlookers.table (telling table)))) []
      sameAgain s matchup script outcome table [1, 2, 6]

  Spec.it s "one who took a seat the game ended before giving them is told the ending, as they last saw it" $ do
    let sits = tabled (invitedAt Viewpoint.Public 7) >> tabled (Table.heard 7 (Link.MkHello Nothing Nothing)) >> tabled (Table.update (Table.MkProposesSeat S.bob 7) Text.empty) >> tabled (Table.heard 7 (Link.MkTakes S.bob True))
        ends = Onlookers.end wire' Nothing (\level saw -> (Link.removed Nothing saw) {Ending.said = [Text.pack (show level)]})
        (_, sent) = played' (sits >> State.gets fst >>= ends)
    Spec.assertEq s (Maybe.mapMaybe (\m -> case m of Link.MkEnd ending _ -> Just (Ending.said ending); _ -> Nothing) (sentTo' 7 sent)) [[Text.pack (show Viewpoint.Public)]]

  Spec.it s "a bot's seat offered stays the bot's where the spectator says no, or a yes comes late, to no offer or another seat's, or once they were shown more, though shown less again" $ do
    matchup <- threeSeats 8 <$> BotSpec.bears s registry
    let withdraws = Table.update (Table.MkWithdraws S.carol) Text.empty
        yes = says S.carol True
        sequenced = zipWith (\n act -> MkTalk n Nothing act) [8 ..]
        offers table = do
          Link.MkOffer seat <- sentTo 3 table
          pure seat
        cases =
          [ ("said no", [proposes, says S.carol False, yes], [Just S.carol]),
            ("never offered", [yes], []),
            ("another seat's", [proposes, says S.bob True], [Just S.carol]),
            ("taken back", [proposes, withdraws, yes], [Just S.carol, Nothing]),
            ("shown more since", [proposes, showsHer "hands", yes, showsHer "public", yes], [Just S.carol, Nothing]),
            ("shown more before", [showsHer "everything", showsHer "public", proposes, yes], [])
          ]
    Foldable.for_ cases $ \(name, acts, told) -> do
      let (outcome, table) = talkedTable (sequenced acts) (MkScript MkByBot Nothing [] Nothing) [] matchup
          at text = name <> ": " <> text
      Spec.assertBool s (either (const False) (either (const False) (const True)) outcome) (at "finished")
      Spec.assertEqWith s (at "all of it done") (Foldable.length (toSay table)) 0
      Spec.assertEqWith s (at "the bot's still") (Seating.remote (seatedAs table), filter isHanded (fmap fst (made table))) (Map.singleton S.bob 1, [])
      Spec.assertEqWith s (at "offered") (offers table) told
      Spec.assertBool s (not (Foldable.any isAsked (sentTo 3 table))) (at "asked nothing")

  Spec.it s "a seat that goes from a guest to a bot and to someone new keeps its time, and one nobody played has all of it; picked up from its lines before, between or after, the game asks the same and ends the same" $ do
    matchup <- threeSeats 8 <$> BotSpec.bears s registry
    let zoe = Link.MkPerson (Name.listed (Text.pack "Zoe"))
        plain = MkScript MkByBot Nothing [] Nothing
        (_, alone) = handedTable plain [] matchup
        bobs = Maybe.mapMaybe (\(n, seat, kind) -> n <$ Monad.guard (seat == S.bob && kind == "ChooseAction")) (prompts alone)
        begins = bobs !! 1
        script = plain {swaps = [MkSwap begins S.bob (Link.MkBot BotSettings.defaultBot), MkSwap (begins + 4) S.bob zoe, MkSwap (begins + 6) S.carol (Link.MkPerson Nothing)]}
        (outcome, whole) = handedTable script [] matchup
        changes = filter (isHanded . fst) (made whole)
        handedAt = Foldable.length (takeWhile (not . isHanded . fst) (made whole))
        backAt = Foldable.length (List.dropWhileEnd (not . isHanded . fst) (made whole))
        timeOf seat = Map.lookup seat . snd
    Spec.assertEqWith s "each change" (fmap fst changes) [Link.MkHanded S.bob (Link.MkBot BotSettings.defaultBot), Link.MkHanded S.bob zoe, Link.MkHanded S.carol (Link.MkPerson Nothing)]
    Spec.assertBool s (Foldable.any (maybe False (< 600) . timeOf S.bob) (take 1 changes)) "setup: the first player used some time"
    Spec.assertEqWith s "the time left, taken up" (fmap (timeOf S.bob) (take 1 (drop 1 changes))) (fmap (timeOf S.bob) (take 1 changes))
    Spec.assertEqWith s "all of it" (fmap (timeOf S.carol) (drop 2 changes)) [Just 600]
    Spec.assertBool s (Foldable.any isAsked (sentTo 3 whole) && Foldable.any isAsked (sentTo 4 whole)) "each new player asked"
    Spec.assertEqWith s "no card one cannot see" (unseenSent whole) Set.empty
    sameAgain s matchup script outcome whole [negate 2, 0, 1, 3, backAt - handedAt, backAt - handedAt + 2]

  Spec.it s "a guest's seat given to a bot as it is asked, and to someone new before the bot has answered: the bot answers that question, and the new player the next" $ do
    matchup <- threeSeats 8 <$> BotSpec.bears s registry
    let plain = MkScript MkInvited Nothing [] Nothing
        (_, alone) = handedTable plain [] matchup
        at' = Foldable.foldr const 0 (Maybe.mapMaybe (\(n, seat, kind) -> n <$ Monad.guard (seat == S.bob && kind == "ChooseAction")) (prompts alone))
        script = plain {swaps = [MkSwap at' S.bob (Link.MkBot BotSettings.defaultBot), MkSwap at' S.bob (Link.MkPerson Nothing)]}
        (outcome, table) = handedTable script [] matchup
    Spec.assertBool s (either (const False) (either (const False) (const True)) outcome) ("finished: " <> show (fmap (fmap fst) outcome))
    Spec.assertEqWith s "the bot's answer between the two" (fmap isHanded (take 3 (drop at' (fmap fst (made table))))) [True, False, True]
    Spec.assertBool s (Foldable.any isAsked (sentTo 3 table)) "the new player asked"
    sameAgain s matchup script outcome table [0, 1, 2, 3]

  Spec.it s "CR 104.3a / 800.4 a person who took a bot's seat over concedes, the others playing on" $ do
    matchup <- threeSeats 8 <$> BotSpec.bears s registry
    let script = MkScript MkByBot Nothing [MkSwap 12 S.carol (Link.MkPerson Nothing)] (Just S.carol)
        (outcome, whole) = handedTable script [] matchup
    case outcome of
      Right (Right (Result.Won (winner :| []), gs)) -> do
        Spec.assertBool s (winner /= S.carol) "a seat still playing wins"
        Spec.assertEqWith s "Player 3 left the game, conceding" (fmap Player.status (Map.lookup S.carol (GameState.players gs))) (Just (Status.Departed Departure.Conceded))
      _ -> Spec.assertBool s False ("finished: " <> show (fmap (fmap fst) outcome))
    sameAgain s matchup script outcome whole [4, 6]

-- Every game of a match Alice hosts and Bob plays from his own page, each
-- played whole, Bob leaving his deck as `swap` has it between them, his
-- connection dropping the first time he is asked to and he rejoining: each
-- game's lists, what Bob's page then says of the match, and what he was sent
-- before the next.
wholeMatch :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> (Text.Text -> Text.Text) -> Link.Dealt -> m [([Text.Text], Text.Text, [Link.Message])]
wholeMatch s registry swap dealt = do
  matchup <- Traversable.for (NonEmpty.zip (S.alice :| [S.bob]) (Link.seats dealt)) $ \(pid, (_, list)) -> do
    listed <- DeckList.parse registry list
    either (Spec.assertFailure s . show) (pure . (,) pid) (either (const (Left [])) DeckList.sound listed)
  (outcome, wire) <- State.runStateT (hosted [S.bob] matchup) unwired
  won <- case outcome of
    Right (Result.Won (winner :| []), _) -> pure winner
    _ -> Spec.assertFailure s ("finished: " <> show (fmap fst outcome))
  let ending = Link.ending Wording.unnamed (if won == S.bob then Ending.MkWon else Ending.MkLost) [] Text.empty (Viewpoint.Seat S.bob) False outcome (Map.findWithDefault Ending.unseen S.bob (hostSeen wire))
      counted = Ending.counted (Link.series dealt) ending
  told <- State.execStateT (Link.send (channel S.bob) (Link.MkEnd ending counted)) wire
  let lists = fmap snd (NonEmpty.toList (Link.seats dealt))
      shown = case Map.lookup S.bob (ended told) of
        Just (Link.MkEnded own match) -> Html.toText (Ending.view Wording.unnamed match Ending.MkGoingOn False own)
        _ -> Text.empty
      -- Bob's page, asked to sideboard: whether it is connected, and
      -- everything it was sent.
      guest :: (Monad l) => Link.Channel (State.StateT (Bool, [Link.Message]) l)
      guest = Link.MkChannel (\message -> State.modify' (fmap (<> foldMap pure (Link.decode (Link.encode build message))))) $ do
        (there, sent) <- State.get
        pure $ case reverse sent of
          Link.MkSideboards _ (Just (_, current)) : _ | there -> Just (Link.MkSideboarded (swap current))
          _ -> Nothing
      judge sent = case Intermission.listsOf S.bob dealt of
        Just (first, current) -> Sideboarding.judged (const (pure ([], []))) ([], []) (Sideboarding.open Set.empty first current) sent
        Nothing -> pure (Left [])
      waiting state = case Intermission.ready (Set.fromList [S.alice, S.bob]) state of
        Just next -> pure (Just next)
        Nothing -> do
          said <- Link.receive guest
          (there, _) <- State.get
          case said of
            Just message -> do
              heard <- Intermission.heard judge S.bob message state
              case heard of
                Intermission.MkLeft -> pure Nothing
                Intermission.MkAnswered after replies -> Foldable.traverse_ (Link.send guest) replies >> if Foldable.null replies then waiting after else pure Nothing
            Nothing
              | there -> pure Nothing
              | otherwise -> do
                  State.modify' (\(_, sent) -> (True, sent))
                  Foldable.traverse_ (Link.send guest) (Intermission.rejoined played S.bob state)
                  waiting state
  if Ending.goesOn counted
    then do
      let between = Intermission.new dealt {Link.series = counted}
          current = maybe Text.empty snd (Intermission.listsOf S.alice dealt)
      (next, (_, sent)) <- State.runStateT (Foldable.traverse_ (Link.send guest) (Intermission.request S.bob between) >> waiting (Intermission.done S.alice current between)) (False, [])
      rest <- maybe (Spec.assertFailure s "the match stopped between its games") (wholeMatch s registry swap) next
      pure ((lists, shown, sent) : rest)
    else pure [(lists, shown, [])]

-- A game between these seats, every seat in `guests` played from its own
-- page over its own channel and the rest from the host's: it finishes, each
-- page answers only its own seat and is sent only its own seat's view, each
-- guest is told of every other seat as the seat asked changes to it, and
-- each guest is told how it ended.
wholeGame :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck) -> [PlayerId.PlayerId] -> m ()
wholeGame s matchup guests = do
  (outcome, wire) <- State.runStateT (hosted guests matchup) unwired
  case outcome of
    Right (Result.Won _, _) -> do
      let endingOf g = Link.ending Wording.unnamed Ending.MkStopped [Text.pack "over"] Text.empty (Viewpoint.Seat g) False outcome (Map.findWithDefault Ending.unseen g (hostSeen wire))
      told <- State.execStateT (Foldable.for_ guests $ \g -> Link.send (channel g) (Link.MkEnd (endingOf g) Nothing)) wire
      Spec.assertEqWith s "each guest is told how it ended" (ended told) (Map.fromList (fmap (\g -> (g, Link.MkEnded (endingOf g) Nothing)) guests))
      -- The game ends on something no request follows: a guest's ending
      -- shows it only as its end's view does (#9658).
      Foldable.for_ guests $ \g -> do
        let own = Ending.loggedFor (Just g) (Map.findWithDefault Ending.unseen g (pageSeen wire))
            (before, after) = Seq.splitAt (Seq.length own) (Ending.witnessed (endingOf g))
        Spec.assertEqWith s ("guest " <> show g <> " is told the log its page kept") before own
        Spec.assertBool s (Foldable.any (\entry -> case entry of Log.MkEvent _ _ -> True; Log.MkMana _ _ -> True; Log.MkDeed {} -> True; Log.MkChanged _ -> True; Log.MkTurn {} -> False; Log.MkPregame -> False) after) ("guest " <> show g <> " is told what happened after its last request: " <> show after)
    _ -> Spec.assertBool s False ("finished: " <> show (fmap fst outcome))
  let host = do
        (pid, _) <- NonEmpty.toList matchup
        Monad.guard (Foldable.notElem pid guests)
        pure pid
      askedOf which = Map.findWithDefault [] which (asked wire)
  Spec.assertBool s (Foldable.null (askedOf hostPage) == Foldable.null host && Foldable.all ((\x -> Foldable.elem x host) . fst) (askedOf hostPage)) "the host's page answers only its own seat, if any"
  Foldable.for_ guests $ \g -> do
    Spec.assertBool s (not (Foldable.null (askedOf (Just g))) && Foldable.all ((== g) . fst) (askedOf (Just g))) ("guest " <> show g <> "'s page answers only its own seat")
    Spec.assertEqWith s ("guest " <> show g <> " is sent only its own seat's view") (ListUtils.nubOrd (Maybe.mapMaybe snd (askedOf (Just g)))) [g]
    let collapsed :: [PlayerId.PlayerId] -> [PlayerId.PlayerId]
        collapsed = fmap NonEmpty.head . NonEmpty.group
        changes = collapsed (reverse (deciders wire))
        heard = reverse (Map.findWithDefault [] g (waitedOn wire))
        toldOf = fmap (\(seat, _, _) -> seat) heard
    Spec.assertBool s (not (Foldable.null heard)) ("guest " <> show g <> " is told whom the game waits on")
    Spec.assertEqWith s ("guest " <> show g <> " is told of each other seat as the seat asked changes to it") (collapsed toldOf) (collapsed (filter (/= g) changes))
    Spec.assertEqWith
      s
      ("guest " <> show g <> " is told of every other seat")
      (Set.fromList toldOf)
      ( Set.fromList
          (fmap fst (filter (\(pid, _) -> pid /= g) (NonEmpty.toList matchup)))
      )
    -- Not the board of the last request it was asked, which the game has
    -- moved on from (#9704).
    Spec.assertEqWith s ("guest " <> show g <> " is told the game as its seat sees it at each decision it was not shown") heard (reverse (Maybe.catMaybes (Map.findWithDefault [] (Viewpoint.Seat g) (owed wire))))

-- A whole game with both seats answered on one page, every request in
-- the order asked, and the lobby's options for it.
onOneScreen :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (Either Text.Text (Result.Result, GameState.GameState), [Request.Request], PlayOptions.PlayOptions)
onOneScreen s registry = do
  matchup <- cut 7 <$> BotSpec.bears s registry
  let options = Lobby.playOptions (Map.singleton 0 (Difficulty.MkEasy, Persona.MkBalanced)) 2 (Just S.alice) (Set.singleton S.bob)
      onScreen request = State.modify' (request :) >> pure (Just (Right (answer request)))
  (outcome, requests) <- State.runStateT (Game.run Program.foldProgramM (S.fixtureRegistry []) GameSettings.plain Limits.standard [] (Map.fromList (fmap (\n -> (Command.idOf n, Command.answerer (S.fixtureRegistry []) onScreen (pure Nothing) (const (pure ())) (pure Map.empty) Aim.unkept (pure ()) Contest.unhurried (pure options) Sample.known n)) [1, 2])) (S.seeded 1) Map.empty Nothing matchup) []
  pure (outcome, reverse requests, options)

-- The requests of these, in order, before which the screen is handed
-- over, the person at it playing `yours` (Question.Web.handsOver).
handedOver :: Set.Set PlayerId.PlayerId -> [Request.Request] -> [Request.Request]
handedOver yours requests = fmap snd (filter (\(before, request) -> Question.Web.handsOver yours (Just before) (Question.seat (Request.question request))) (zip (fmap (Question.seat . Request.question) requests) (drop 1 requests)))

-- Every page and the channels between them. The lists are latest first.
--
-- `inbox` is what the host has yet to read from each guest. `asked` is the seat
-- of each request a page answered and whose view it carried, under Nothing for
-- the host's page. `dropping` is how many more lines a guest's channel carries
-- before it drops once. `sentAgain` is each match-up and seat a guest was sent
-- again. `owed` is each decision's seat and board as each guest's seat sees it,
-- and each level's, Nothing at its own, a repeat dropped. `pageSeen` is what
-- each seat's page saw, a guest's only since it last rejoined, as a page
-- reloaded would; `hostSeen` is what the host saw it sent.
data Wire = MkWire
  { inbox :: Map.Map PlayerId.PlayerId [Text.Text],
    asked :: Map.Map (Maybe PlayerId.PlayerId) [(PlayerId.PlayerId, Maybe PlayerId.PlayerId)],
    ended :: Map.Map PlayerId.PlayerId Link.Heard,
    dropping :: Map.Map PlayerId.PlayerId Int,
    rejoins :: Int,
    sentAgain :: [Link.Message],
    lastTold :: Map.Map Viewpoint.Viewpoint Link.Told,
    waitedOn :: Map.Map PlayerId.PlayerId [Link.Told],
    deciders :: [PlayerId.PlayerId],
    owed :: Map.Map Viewpoint.Viewpoint [Maybe Link.Told],
    pageSeen :: Map.Map PlayerId.PlayerId Ending.Seen,
    hostSeen :: Map.Map PlayerId.PlayerId Ending.Seen,
    noted :: Map.Map PlayerId.PlayerId [Change.Change],
    onlookers :: Map.Map Viewpoint.Viewpoint Watching
  }

-- The host's end of a spectator's channel: what the page says from here, its
-- closing once that runs out (or still there, where it goes on saying
-- nothing), every message sent it, latest first, what the host saw it
-- shown, and each card in a hand or a library whose id was in the line that
-- sent a decision, with its zone then.
data Watching = MkWatching
  { saying :: Maybe [Link.Message],
    shownTo :: [Link.Message],
    shownSeen :: Ending.Seen,
    leaked :: Set.Set (Zone.Zone, ObjectId.ObjectId)
  }

-- A spectator whose page says this (Watching), told nothing yet.
onlooking :: Maybe [Link.Message] -> Watching
onlooking said = MkWatching said [] Ending.unseen Set.empty

-- Nothing sent and nobody watching.
unwired :: Wire
unwired = MkWire Map.empty Map.empty Map.empty Map.empty 0 [] Map.empty Map.empty [] Map.empty Map.empty Map.empty Map.empty Map.empty

build :: Text.Text
build = Text.pack "test"

-- The host's game: every seat over the line protocol, each guest's requests
-- sent over its channel and every other seat's to the host's page, each
-- guest told whose decision the game waits on. A guest whose channel drops
-- rejoins the first time, and not again.
hosted :: (Monad m) => [PlayerId.PlayerId] -> NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck) -> State.StateT Wire m (Either Text.Text (Result.Result, GameState.GameState))
hosted guests matchup =
  let decides seat gs depth = do
        let owing viewpoint = if viewpoint == Viewpoint.Seat seat then Nothing else Just (seat, (PlayerView.Engine.viewFor viewpoint gs) {PlayerView.priority = Nothing}, depth)
            owe viewpoint due = if take 1 due == [owing viewpoint] then due else owing viewpoint : due
            viewpoints = fmap Viewpoint.Seat guests <> fmap fst Level.levels
        State.modify' (\w -> w {deciders = seat : deciders w, owed = Foldable.foldr (\v -> Map.alter (Just . owe v . Maybe.fromMaybe []) v) (owed w) viewpoints})
        levels <- State.gets (Map.keys . onlookers)
        there <- Monad.filterM (Link.stillThere . spectator) levels
        State.modify' (\w -> w {onlookers = Map.mapWithKey (\level x -> if Foldable.elem level there then x else x {saying = Nothing}) (onlookers w)})
        let listeners :: (Monad n) => Map.Map Viewpoint.Viewpoint (Viewpoint.Viewpoint, Link.Channel (State.StateT Wire n))
            listeners = Map.fromList (fmap (\g -> (Viewpoint.Seat g, (Viewpoint.Seat g, channel g))) guests <> fmap (\level -> (level, (level, spectator level))) there)
        before <- State.gets (fmap (Foldable.length . shownTo) . onlookers)
        now <- State.gets lastTold >>= Link.telling listeners seat gs depth Map.empty
        let hidden = Foldable.concatMap (\zone -> fmap ((,) zone) (Foldable.concatMap (\pid -> Game.Engine.zoneMembers zone pid gs) (Map.keys (GameState.players gs)))) [Zone.Hand, Zone.Library]
            holds line (_, oid) = Foldable.any (\field -> Text.isInfixOf (Text.pack ("\"" <> field <> "\":" <> show (ObjectId.unwrap oid) <> ",")) line) ["object", "card"]
            leaking level x =
              let news = take (Foldable.length (shownTo x) - Map.findWithDefault 0 level before) (shownTo x)
               in x {leaked = Foldable.foldl' (\found message -> found <> Set.fromList (filter (holds (Link.encode build message)) hidden)) (leaked x) news}
        State.modify' $ \w ->
          let logs = Link.witnessing Wording.unnamed (Map.intersection now (onlookers w)) (fmap shownSeen (onlookers w))
           in w {lastTold = now, onlookers = Map.mapWithKey (\level x -> leaking level x {shownSeen = Map.findWithDefault (shownSeen x) level logs}) (onlookers w)}
   in Game.run Program.foldProgramM (S.fixtureRegistry []) GameSettings.plain Limits.standard [Link.deciding decides] (Map.fromList (fmap (\(pid, _) -> (pid, Game.wired (S.fixtureRegistry []) Game.unanswered (Protocol.bySeat (Map.fromList (fmap (\g -> (g, Link.seeing (\shown -> State.modify' (\w -> w {hostSeen = seenBy shown (hostSeen w)})) (Link.remote (rejoined g) played Nothing (Map.findWithDefault Ending.unseen g . hostSeen <$> State.get) (pure Map.empty) (pure Nothing) (pure ()) (channel g)))) guests)) (page hostPage)))) (NonEmpty.toList matchup))) (S.seeded 1) Map.empty Nothing matchup

-- The game at each decision of a whole one that no one watches, passed
-- through as every page here does.
stoodAt :: NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck) -> [Link.Standing]
stoodAt matchup =
  let decides seat gs depth = State.modify' ((seat, gs, depth, Map.empty) :)
   in reverse (State.execState (Game.run Program.foldProgramM (S.fixtureRegistry []) GameSettings.plain Limits.standard [Link.deciding decides] (Map.fromList (fmap (\(pid, _) -> (pid, Game.wired (S.fixtureRegistry []) Game.unanswered (pure . Just . Right . answer))) (NonEmpty.toList matchup))) (S.seeded 1) Map.empty Nothing matchup) [])

-- The same, each turn beginning with Alice looking at a card in her hand,
-- which only she and one shown every hand see.
lookingOn :: Printing.Printing -> [Link.Standing] -> [Link.Standing]
lookingOn piker =
  let looking gs =
        let (oid, placed) = S.addObjectIn Zone.Hand piker S.alice gs
            look = LoggedEvent.MkLoggedEvent {LoggedEvent.group = EventGroup.first, LoggedEvent.event = GameEvent.Looked Looked.MkLooked {Looked.player = S.alice, Looked.card = oid, Looked.characteristics = Projection.project oid placed, Looked.audience = Set.singleton S.alice}, LoggedEvent.audience = Nothing}
         in gs {GameState.turn = (GameState.turn gs) {TurnRegisters.events = Seq.insertAt 1 look (TurnRegisters.events (GameState.turn gs))}}
   in fmap (\(seat, gs, depth, clocks) -> (seat, looking gs, depth, clocks))

latestOf :: [Link.Standing] -> Natural.Natural
latestOf = Foldable.foldl' max 0 . fmap turnAt

turnAt :: Link.Standing -> Natural.Natural
turnAt (_, gs, _, _) = PlayerView.turn (PlayerView.Engine.viewFor Viewpoint.Public gs)

-- The host's side of a game's spectators, and each line sent one, read back,
-- by its link's number, latest first.
type Watched = State.State (Onlookers.Onlookers, [(Int, Link.Message)])

played' :: Watched a -> (Onlookers.Onlookers, [(Int, Link.Message)])
played' run = State.execState run (Onlookers.new Wording.unnamed Nothing Nothing (Table.new 0 Map.empty), [])

-- Each decision among these messages.
decisionsIn :: [Link.Message] -> [Link.Told]
decisionsIn = Maybe.mapMaybe (\message -> case message of Link.MkDeciding seat view depth _ -> Just (seat, view, depth); _ -> Nothing)

sentTo' :: Int -> [(Int, Link.Message)] -> [Link.Message]
sentTo' n = reverse . fmap snd . filter ((== n) . fst)

wire' :: Int -> Link.Channel Watched
wire' n = Link.MkChannel (\message -> State.modify' (fmap (Foldable.toList (fmap ((,) n) (Link.decode (Link.encode build message))) <>))) (pure Nothing)

onlooked :: (Onlookers.Onlookers -> Watched Onlookers.Onlookers) -> Watched ()
onlooked act = State.gets fst >>= act >>= \next -> State.modify' (\(_, sent) -> (next, sent))

-- The game told as it stands at each of these.
foldStands :: [Link.Standing] -> Watched ()
foldStands = Foldable.traverse_ (onlooked . Onlookers.stand Wording.unnamed wire' Map.empty)

-- The table changed, and all it asks done.
tabled :: (Table.Table -> (Table.Table, [Table.Ask])) -> Watched ()
tabled change = onlooked (\state -> Onlookers.act Wording.unnamed wire' played Map.empty (change (Onlookers.table state)) state)

-- One more spectator invited, on this link, at this level.
invitedAt :: Viewpoint.Viewpoint -> Int -> Table.Table -> (Table.Table, [Table.Ask])
invitedAt level n table =
  let (added, asks) = Table.update (Table.MkInvites Lobby.MkAddSpectator) Text.empty table {Table.nextLink = n}
   in (Table.adjust n (\invite -> invite {Lobby.sees = level}) added, asks)

-- Bears for three, each deck cut to this many cards.
threeSeats :: Natural.Natural -> NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck) -> NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck)
threeSeats n matchup = cut n (matchup <> pure (S.carol, snd (NonEmpty.head matchup)))

-- A game whose seats change hands, as the host's page keeps it
-- (Parun.Browser.Hotseat.game).
--
-- `toMake` is the steps kept to make again. `unseenSent` is each card in a hand
-- or a library whose id was in a line sent to a link whose seat does not see
-- it, `ownSent` one whose seat does. `joinedAt` is the game as it stood when
-- someone new came, by link. `prompts` and `pageAsked` are keyed by how many
-- steps were made before the prompt. `concessions` is the seats asked
-- concession questions just before the prompt pending (Command.concessionRun).
data Table = MkTable
  { toMake :: [Link.Step],
    made :: [(Link.Step, Link.Banks)],
    seatedAs :: Seating.Seating,
    telling :: Onlookers.Onlookers,
    downLinks :: Set.Set Int,
    sentOut :: [(Int, Link.Message)],
    unseenSent :: Set.Set (Int, ObjectId.ObjectId),
    ownSent :: Set.Set (Int, ObjectId.ObjectId),
    joinedAt :: Map.Map Int Link.Standing,
    guestSeen :: Map.Map PlayerId.PlayerId Ending.Seen,
    prompts :: [(Int, PlayerId.PlayerId, String)],
    pageAsked :: [(Int, PlayerId.PlayerId)],
    tableTime :: Double,
    tableClocks :: Clock.Clocks,
    concessions :: ([PlayerId.PlayerId], Bool),
    conceded :: Maybe PlayerId.PlayerId,
    toSwap :: [Swap],
    toSay :: [Talk]
  }

type Tabled = Except.ExceptT PlayerId.PlayerId (State.State Table)

-- The seat the host has someone else play once so many steps are made.
data Swap = MkSwap Int PlayerId.PlayerId Link.Taker

-- What the host does at the Table screen, or a spectator says, once so many
-- steps are made: as any question comes, or while this seat's bot decides.
data Talk = MkTalk Int (Maybe PlayerId.PlayerId) (Table.Table -> (Table.Table, [Table.Ask]))

-- The host offers Carol's seat to the spectator of link 3, Zoe; and what she
-- answers of this seat.
proposes :: Table.Table -> (Table.Table, [Table.Ask])
proposes = Table.update (Table.MkProposesSeat S.carol 3) Text.empty

says :: PlayerId.PlayerId -> Bool -> Table.Table -> (Table.Table, [Table.Ask])
says seat yes = Table.heard 3 (Link.MkTakes seat yes)

-- The host shows Zoe this level, by its value in the menu.
showsHer :: String -> Table.Table -> (Table.Table, [Table.Ask])
showsHer level = Table.update (Table.MkInvites (Lobby.MkSees 3)) (Text.pack level)

-- What happens at the table: who plays Carol's seat at the start; whether
-- Bob's channel closes at his first priority with more to do than pass, or,
-- where that is True, as he is asked it again, an answer of his refused; the
-- seats that change hands; and who concedes after the first that does.
data Script = MkScript
  { third :: Third,
    drops :: Maybe Bool,
    swaps :: [Swap],
    concedes :: Maybe PlayerId.PlayerId
  }

data Third = MkInvited | MkByBot | MkByGoldfish
  deriving (Eq, Show)

-- Bob and Carol guests, and Bob dropping.
dropping' :: Script
dropping' = MkScript MkInvited (Just False) [] Nothing

isHanded :: Link.Step -> Bool
isHanded step = case step of
  Link.MkHanded _ _ -> True
  Link.MkReplied _ -> False
  Link.MkLeft _ -> False

-- What the link of this number was sent: Bob's is 1, Carol's 2, and 3 on
-- those of whoever comes during the game.
sentTo :: Int -> Table -> [Link.Message]
sentTo n = fmap snd . filter ((== n) . fst) . sentOut

-- Alice hosts, each player on ten minutes and taking a second over each
-- answer, the steps `start` made again first. A seat whose guest drops goes
-- to a bot.
handedTable :: Script -> [Link.Step] -> NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck) -> (Either PlayerId.PlayerId (Either Text.Text (Result.Result, GameState.GameState)), Table)
handedTable = talkedTable []

-- 'handedTable', where `talks` has something done at the Table screen, with
-- Zoe watching from the start over link 3, at public.
talkedTable :: [Talk] -> Script -> [Link.Step] -> NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck) -> (Either PlayerId.PlayerId (Either Text.Text (Result.Result, GameState.GameState)), Table)
talkedTable talks script start matchup =
  let table :: (Table -> a) -> Tabled a
      table = Trans.lift . State.gets
      change :: (Table -> Table) -> Tabled ()
      change = Trans.lift . State.modify'
      seatOf = Question.seat . Request.question
      began = Seating.new [Nothing, Name.listed (Text.pack "Noah"), Nothing] (Set.singleton S.alice) (Map.fromList ((S.bob, 1) : (Monad.guard (third script == MkInvited) *> [(S.carol, 2)])))
      record step banks = change (\t -> t {made = made t <> [(step, banks)]})
      keep step = table (\t -> Clock.allBanks (tableTime t) (tableClocks t)) >>= record step
      next = do
        (reply, rest) <- table (Link.nextReply . toMake)
        change (\t -> t {toMake = rest})
        Foldable.for_ reply (\r -> record (Link.MkReplied r) Map.empty)
        pure reply
      wire n = Link.MkChannel (post n) (heardFrom n)
      -- A line sent, and the cards of hands and libraries in it.
      post n message = do
        standing' <- table (Onlookers.standing . telling)
        seat <- table (fmap fst . Foldable.find ((== n) . snd) . Map.toList . Seating.remote . seatedAs)
        let line = Link.encode build message
            holds oid = Foldable.any (\field -> Text.isInfixOf (Text.pack ("\"" <> field <> "\":" <> show (ObjectId.unwrap oid) <> ",")) line) ["object", "card"]
            cardsOf gs pids zone = filter holds (Foldable.concatMap (\pid -> Game.Engine.zoneMembers zone pid gs) pids)
            marks found = Set.fromList (fmap ((,) n) found)
            sorted = case standing' of
              Just (_, gs, _, _) ->
                let everyone = Map.keys (GameState.players gs)
                    apart = filter ((/= seat) . Just) everyone
                 in (cardsOf gs apart Zone.Hand <> cardsOf gs everyone Zone.Library, cardsOf gs (Maybe.maybeToList seat) Zone.Hand)
              Nothing -> ([], [])
        change (\t -> t {sentOut = sentOut t <> [(n, message)], unseenSent = unseenSent t <> marks (fst sorted), ownSent = ownSent t <> marks (snd sorted)})
      -- What the guest of a link says to what it was last sent: nothing,
      -- its channel closed, where it is down, let go meanwhile, or dropping.
      heardFrom n = do
        closed <- table (Set.member n . downLinks)
        asked' <- table (Maybe.listToMaybe . reverse . sentTo n)
        case asked' of
          Just (Link.MkAsk request _) | not closed -> do
            swapping (seatOf request) True
            -- And another, the host's Table screen still open.
            swapping (seatOf request) True
            gone <- table (Set.member n . downLinks)
            pure $ case drops script of
              _ | gone -> Nothing
              Just stumbles | n == 1, busy request -> if stumbles && Maybe.isNothing (Request.problem request) then Just (Link.MkAnswer R.Null) else Nothing
              _ -> Just (Link.MkAnswer (answer request))
          _ -> pure Nothing
      -- Bob's priority with more to do than pass.
      busy request = seatOf request == S.bob && atPriority request && Maybe.isNothing (Offer.onlyPass (Question.offer (Request.question request)))
      -- The seats due to change hands as this one is asked, its guest's own
      -- while it is `answering`, a bot's as it searches, any other's before;
      -- a bot's whose own question it is waits for its answer.
      swapping pending answering = do
        said <- table (\t -> (toMake t, toSay t, Foldable.length (made t)))
        case said of
          ([], MkTalk n during act : rest, count)
            | n <= count,
              maybe (not answering) (\seat -> answering && seat == pending) during -> do
                change (\t -> t {toSay = rest})
                seating <- table seatedAs
                now <- table (\t -> Clock.banks (tableTime t) (tableClocks t))
                done@(_, asks) <- table (act . Onlookers.table . telling)
                hosting' (Onlookers.act (Seating.wiredNaming seating) wire (Seating.places Nothing seating threePlaces) now done)
                Foldable.for_ asks $ \ask -> case ask of
                  Table.MkTells what -> Foldable.for_ (Map.elems (Seating.remote seating)) (\k -> post k (Link.MkChanged what))
                  Table.MkSits k seat name -> hand pending seat (Link.MkPerson name) (Just k)
                  _ -> pure ()
          _ -> pure ()
        due <- table (\t -> (toMake t, toSwap t, Foldable.length (made t), seatedAs t))
        case due of
          ([], MkSwap n seat taker : rest, count, seating)
            | n <= count,
              answering == (seat == pending && Set.notMember (PlayerId.unwrap seat + 1) (PlayOptions.goldfish (Seating.options started seating))) -> do
                change (\t -> t {toSwap = rest})
                link <- case taker of
                  Link.MkBot _ -> pure Nothing
                  Link.MkPerson _ -> Just <$> allotted
                hand pending seat taker link
          _ -> pure ()
      hand pending seat taker link = do
        seating <- table seatedAs
        if Seating.deciding (Just pending) seat seating
          then change (\t -> t {seatedAs = (seatedAs t) {Seating.waiting = [(seat, taker, link)]}})
          else takeOver True seat taker link
      allotted = do
        n <- table (Table.nextLink . Onlookers.table . telling)
        change (\t -> t {telling = (telling t) {Onlookers.table = (Onlookers.table (telling t)) {Table.nextLink = n + 1}}})
        pure n
      hosting' act = table telling >>= act >>= \after -> change (\t -> t {telling = after})
      takeOver fresh seat taker link = do
        before <- table seatedAs
        now <- table (\t -> Clock.banks (tableTime t) (tableClocks t))
        standing' <- table (Onlookers.stoodWith now . telling)
        saw <- table (Map.findWithDefault Ending.unseen seat . guestSeen)
        let named = Seating.wiredNaming before
            after = Seating.handed seat taker link before
            others = Map.withoutKeys (Seating.remote before) (Set.singleton seat)
            told what = Foldable.for_ (Map.elems others) (\n -> post n (Link.MkChanged what))
        change (\t -> t {tableClocks = Clock.stop (tableTime t) (tableClocks t)})
        case taker of
          Link.MkBot _ -> do
            change (\t -> t {tableClocks = Clock.setAside seat (tableClocks t)})
            Monad.when fresh $ do
              Foldable.for_ (Map.lookup seat (Seating.remote before)) $ \n -> post n (Link.MkEnd (Link.removed (Just seat) saw) Nothing) >> change (\t -> t {downLinks = Set.insert n (downLinks t)})
              told (Change.MkBotSeated seat)
            change (\t -> t {seatedAs = after, guestSeen = Map.delete seat (guestSeen t)})
            -- The host's own: it watches from here on.
            Monad.when (Set.member seat (Seating.here before)) $ do
              let sees' = Change.MkHostSees Viewpoint.Everything
              Monad.when fresh (told sees')
              hosting' (Onlookers.tell (Seating.wiredNaming after) wire sees')
          Link.MkPerson name -> do
            was <- table (\t -> Monad.guard fresh *> link >>= \n -> Onlookers.formerly n (telling t))
            let what = Change.MkPlayerSeated seat (name >>= Name.onWire) (fst <$> was)
            present <- table (Onlookers.present . telling)
            let joined = Ending.note named what (Just seat) (maybe (Link.joining named present (Viewpoint.Seat seat) standing') (Link.seated named seat standing' . snd) was)
            change (\t -> t {tableClocks = Clock.takeUp (Just 10) seat (tableClocks t)})
            Monad.when fresh (told what)
            change (\t -> t {seatedAs = after, guestSeen = Map.insert seat joined (guestSeen t)})
            Foldable.for_ link $ \n ->
              if fresh
                then do
                  Foldable.for_ standing' (\standing'' -> change (\t -> t {joinedAt = Map.insert n standing'' (joinedAt t)}))
                  hosting' (Onlookers.welcome (Seating.wiredNaming after) wire (Seating.places (Just seat) after threePlaces) now seat n joined)
                else change (\t -> t {downLinks = Set.insert n (downLinks t)})
        if fresh then keep (Link.MkHanded seat taker) else record (Link.MkHanded seat taker) Map.empty
      playing = do
        (handed, rest) <- table (Link.handovers . toMake)
        change (\t -> t {toMake = rest})
        Foldable.for_ handed $ \(seat, taker) -> do
          link <- case taker of
            Link.MkBot _ -> pure Nothing
            Link.MkPerson _ -> Just <$> allotted
          takeOver False seat taker link
          change (\t -> t {toSwap = drop 1 (toSwap t)})
        table (Seating.options started . seatedAs)
      arriving = do
        (left, due) <- table (\t -> (toMake t, Seating.waiting (seatedAs t)))
        Monad.when (Foldable.null left) (Foldable.for_ due (\(seat, taker, link) -> takeOver True seat taker link))
      started = (Lobby.playOptions Map.empty 3 (Just S.alice) (Seating.people began <> Set.fromList (Monad.guard (third script == MkByGoldfish) *> [S.carol]))) {PlayOptions.goldfish = Set.fromList (Monad.guard (third script == MkByGoldfish) *> [3])}
      onClock ask request = Clock.timed (table tableTime) (\_ act -> fmap Just act) (table tableClocks) (\f -> change (\t -> t {tableClocks = f (tableClocks t)})) (const (pure ())) (seatOf request) (\r -> change (\t -> t {tableTime = tableTime t + 1}) >> ask r) request
      -- One picked up again is connected at once, one that dropped or was let
      -- go is not.
      rejoins' seat n = do
        theirs <- table ((== Just n) . Map.lookup seat . Seating.remote . seatedAs)
        closed <- table (Set.member n . downLinks)
        if theirs && closed then Rejoin.MkBack <$ change (\t -> t {downLinks = Set.delete n (downLinks t)}) else pure Rejoin.MkHandedOver
      handOver seat n = do
        theirs <- table ((== Just n) . Map.lookup seat . Seating.remote . seatedAs)
        Monad.when theirs (takeOver True seat (Link.MkBot BotSettings.defaultBot) Nothing)
      sees seat shown = change (\t -> t {guestSeen = Map.adjust (Ending.see (Seating.wiredNaming (seatedAs t)) shown) seat (guestSeen t)})
      asking request = do
        gone <- table conceded
        seating <- table seatedAs
        let seat = seatOf request
        if gone == Just seat && Question.kind (Request.question request) == Text.pack "Concede"
          then pure (Just (Right (R.Text (Text.pack "Concedes"))))
          else case Map.lookup seat (Seating.remote seating) of
            Just n -> onClock (Link.seeing (sees seat) (Link.remote (rejoins' seat n) (Seating.places (Just seat) seating threePlaces) Nothing (table (Map.findWithDefault Ending.unseen seat . guestSeen)) (pure Map.empty) (pure Nothing) (handOver seat n) (wire n))) request
            -- The host's page, its question left where its seat is given away.
            Nothing -> flip onClock request $ \r -> do
              change (\t -> t {pageAsked = pageAsked t <> [(Foldable.length (made t), seat)]})
              swapping seat True
              still <- table (Set.member seat . Seating.here . seatedAs)
              pure (if still then Just (Right (answer r)) else Nothing)
      -- A seat leaving as the page takes its replies since its concession
      -- question back (Parun.Browser.Hotseat's leaveNow, page.js's keepGame).
      thinking = do
        pending <- table (fmap (\(_, seat, _) -> seat) . Maybe.listToMaybe . reverse . prompts)
        Foldable.for_ pending (\seat -> swapping seat True)
        breathe
      breathe = Foldable.for_ (concedes script) $ \seat -> do
        now <- table (\t -> Maybe.isNothing (conceded t) && Foldable.any (isHanded . fst) (made t) && Foldable.null (toMake t) && Foldable.null (toSwap t) && Foldable.null (Seating.waiting (seatedAs t)))
        Monad.when now $ do
          (run, _) <- table concessions
          change (\t -> t {conceded = Just seat, made = Foldable.foldr (const retracted) (made t) (List.dropWhile (/= seat) run)})
          Except.throwE seat
      retracted steps = case List.span (isHanded . fst) (reverse steps) of
        (handovers, _ : earlier) -> reverse earlier <> reverse handovers
        (_, []) -> steps
      stands seat gs depth = do
        seating <- table seatedAs
        now <- table (\t -> Clock.banks (tableTime t) (tableClocks t))
        hosting' (Onlookers.stand (Seating.wiredNaming seating) wire (Map.fromList (fmap (\(g, n) -> (n, (g, wire n))) (Map.toList (Seating.remote seating)))) (seat, gs, depth, now))
      watching =
        Observer.MkObserver
          { Observer.before = \prompted -> Game.underneath $ do
              change (\t -> t {concessions = Command.concessionRun prompted (concessions t)})
              Foldable.for_ (Protocol.requestFor prompted) $ \request -> do
                change (\t -> t {prompts = prompts t <> [(Foldable.length (made t), seatOf request, Text.unpack (Question.kind (Request.question request)))]})
                arriving
                swapping (seatOf request) False
                -- Where no bot's search breathes.
                botless <- table (Map.null . PlayOptions.bots . Seating.options started . seatedAs)
                Monad.when (botless && atPriority request) breathe,
            Observer.after = \_ _ -> pure ()
          }
      exchange = Protocol.resumed next (\request -> Foldable.for_ (Request.view request) (sees (seatOf request))) (keep . Link.MkReplied) asking
      seats = Map.fromList (fmap (\n -> (Command.idOf n, Command.answerer (S.fixtureRegistry []) exchange next (keep . Link.MkReplied) (pure Map.empty) Aim.unkept thinking Contest.unhurried playing Sample.known n)) [1, 2, 3])
   in State.runState
        (Except.runExceptT (Game.run (Command.rewinding (\_ _ -> pure ()) Except.catchE) (S.fixtureRegistry []) GameSettings.plain Limits.standard [Link.deciding stands, watching] seats (S.seeded 1) Map.empty Nothing matchup))
        MkTable
          { toMake = start,
            made = [],
            seatedAs = began,
            telling = Onlookers.new Wording.unnamed Nothing Nothing (if Foldable.null talks then Table.new 3 Map.empty else Table.new 4 (Map.singleton 3 (Lobby.newInvite 3) {Lobby.connected = True, Lobby.guestName = Name.listed (Text.pack "Zoe")})),
            downLinks = Set.empty,
            sentOut = [],
            unseenSent = Set.empty,
            ownSent = Set.empty,
            joinedAt = Map.empty,
            guestSeen = Ending.unseen <$ Seating.remote began,
            prompts = [],
            pageAsked = [],
            tableTime = 0,
            tableClocks = Clock.starting (Just 10) (Seating.people began),
            concessions = ([], False),
            conceded = Nothing,
            toSwap = swaps script,
            toSay = talks
          }

-- Each seat as the lobby had it.
threePlaces :: [Link.Place]
threePlaces = fmap (\ready -> Link.MkPlace Nothing False Nothing Link.MkChosen ready False Set.empty) [Just True, Just True, Nothing]

-- The game picked up from its lines as `whole` kept them, once with each of
-- `counts`, how many of them there were from the first handover on: it asks what
-- the game asked after them, makes the same steps and ends the same.
sameAgain :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck) -> Script -> Either PlayerId.PlayerId (Either Text.Text (Result.Result, GameState.GameState)) -> Table -> [Int] -> m ()
sameAgain s matchup script outcome whole counts = do
  let steps = fmap fst (made whole)
      handedAt = Foldable.length (takeWhile (not . isHanded) steps)
      game stepped = Link.MkSaved (Generator.key (S.seeded 1)) (Link.MkLobby (Link.MkDealt (pure (Text.pack "one", Text.empty)) Nothing [] [] Map.empty GameSettings.plain Nothing Nothing Nothing)) Map.empty stepped Nothing
      after k = List.dropWhile (\(n, _, _) -> n < k) . prompts
  Spec.assertBool s (Foldable.length steps > handedAt + 1) "setup: the seat is handed over, and another answers"
  Foldable.for_ (fmap (handedAt +) counts) $ \k -> do
    lines' <- either (Spec.assertFailure s . Text.unpack) pure (Link.unsaved build (Link.saved build (game (take k (made whole)))))
    let (again, resumed) = handedTable script {drops = Nothing, concedes = Nothing} (fmap fst (Link.steps lines')) matchup
    Spec.assertEqWith s "asks what the game played through asked after them" (after (k + 1) resumed) (after (k + 1) whole)
    Spec.assertEqWith s "makes the same steps" (fmap fst (made resumed)) steps
    Spec.assertEqWith s "ends the same" (fmap (fmap fst) again) (fmap (fmap fst) outcome)

isChange :: Link.Message -> Bool
isChange message = case message of
  Link.MkChanged _ -> True
  _ -> False

isAsked :: Link.Message -> Bool
isAsked message = case message of
  Link.MkAsk _ _ -> True
  _ -> False

-- Each deck cut to this many cards, its printings in turn. A game every seat
-- passes through ends once a seat draws from an empty library (CR 704.5b), so
-- seven cards, none left past the opening hand, end it in its first round of
-- turns, and eight in its second; its length is a whole game's cost.
cut :: Natural.Natural -> NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck) -> NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck)
cut n = fmap (fmap (Deck.fromCards . Map.fromListWith (+) . fmap (\printing -> (printing, 1)) . List.genericTake n . cycle . Map.keys . Deck.cards))

-- No deck's colours known.
uncoloured :: Text.Text -> Set.Set Color.Color
uncoloured = const Set.empty

-- The match-up a rejoining guest is told.
played :: [Link.Place]
played = [Link.MkPlace Nothing False Nothing Link.MkChosen (Just True) False Set.empty, Link.MkPlace Nothing True Nothing Link.MkChosen (Just True) False Set.empty]

-- A guest rejoining, which connects the first time and not again, its page
-- reloaded.
rejoined :: (Monad m) => PlayerId.PlayerId -> State.StateT Wire m Rejoin.Outcome
rejoined g = do
  State.modify' (\w -> w {rejoins = rejoins w + 1, pageSeen = Map.delete g (pageSeen w)})
  (\w -> if rejoins w <= 1 then Rejoin.MkBack else Rejoin.MkGivenUp) <$> State.get

-- A game the host's page plays every seat of, picked up after the replies
-- stored (Protocol.resumed): the requests seen while they last, and each
-- one asked and reply kept after; and before each search the bot made, how
-- many replies were kept.
data Resumed = MkResumed
  { stored :: [R.Reply],
    replays :: Int,
    live :: [Request.Request],
    kept :: [R.Reply],
    searches :: [Int]
  }

resumedGame :: (Monad m) => NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck) -> State.StateT Resumed m (Either Text.Text (Result.Result, GameState.GameState))
resumedGame matchup = Game.run Program.foldProgramM (S.fixtureRegistry []) GameSettings.plain Limits.standard [] (Map.fromList (fmap (\(pid, _) -> (pid, Game.wired (S.fixtureRegistry []) Game.unanswered resuming)) (NonEmpty.toList matchup))) (S.seeded 1) Map.empty Nothing matchup

-- resumedGame with Bob's seat the search bot ('searching'), its answers
-- stored and kept alongside the page's (Game.remembered).
againstSearch :: (Monad m) => NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck) -> State.StateT Resumed m (Either Text.Text (Result.Result, GameState.GameState))
againstSearch matchup =
  let seat pid = if pid == S.bob then Game.remembered nextStored (\reply -> State.modify' (\r -> r {kept = reply : kept r})) searching else Game.wired (S.fixtureRegistry []) Game.unanswered resuming
   in Game.run Program.foldProgramM (S.fixtureRegistry []) GameSettings.plain Limits.standard [] (Map.fromList (fmap (\(pid, _) -> (pid, seat pid)) (NonEmpty.toList matchup))) (S.seeded 1) Map.empty Nothing matchup

-- The search bot, at 2 samples cut off after 14 prompts, noting each search.
searching :: (Monad m) => Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play (State.StateT Resumed m))
searching =
  let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 14, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = SearchMethod.Flat}
   in Answerer.MkAnswerer $ \prompted -> do
        Monad.when (Maybe.isJust (Protocol.requestFor prompted)) $ Game.underneath (State.modify' (\r -> r {searches = Foldable.length (kept r) : searches r}))
        Answerer.unwrap (Search.search (S.fixtureRegistry []) budget Weights.neutral Sample.known (pure []) (pure Sample.blank) Aim.unkept (pure ()) Contest.unhurried) prompted

-- Each request answered from the replies stored, then by a page that passes.
resuming :: (Monad m) => Protocol.Exchange (State.StateT Resumed m)
resuming =
  let asking request = State.modify' (\r -> r {live = request : live r}) >> pure (Just (Right (answer request)))
   in Protocol.resumed nextStored (const (State.modify' (\r -> r {replays = replays r + 1}))) (\reply -> State.modify' (\r -> r {kept = reply : kept r})) asking

-- The host's page, as `asked` keys it.
hostPage :: Maybe PlayerId.PlayerId
hostPage = Nothing

-- The host's end of this guest's channel: each message rendered and read
-- back as a line, answered at once by the guest's page (Link.guest), whose
-- reply waits for the host to read.
channel :: (Monad m) => PlayerId.PlayerId -> Link.Channel (State.StateT Wire m)
channel g =
  let send message = case Link.decode (Link.encode build message) of
        Left _ -> pure ()
        -- A reloaded page starts from what its seat has seen (Guest.play).
        Right again@(Link.MkStart _ seen' _) -> State.modify' (\w -> w {sentAgain = sentAgain w <> [again], pageSeen = Map.insert g seen' (pageSeen w)})
        Right again@(Link.MkMatchup _ _) -> State.modify' (\w -> w {sentAgain = sentAgain w <> [again]})
        Right line -> do
          heard <- Link.guest (const (page (Just g))) line
          case heard of
            Link.MkReply reply -> State.modify' (\w -> w {inbox = Map.insertWith (flip (<>)) g [Link.encode build reply] (inbox w)})
            Link.MkEnded {} -> State.modify' (\w -> w {ended = Map.insert g heard (ended w)})
            Link.MkWaitingOn seat shown depth _ -> State.modify' (\w -> w {waitedOn = Map.insertWith (<>) g [(seat, shown, depth)] (waitedOn w)})
            Link.MkNoted change -> State.modify' (\w -> w {noted = Map.insertWith (flip (<>)) g [change] (noted w)})
            Link.MkSeating _ -> pure ()
            Link.MkShown _ _ -> pure ()
            Link.MkOffered _ -> pure ()
            Link.MkIgnored -> pure ()
   in Link.MkChannel send (received g)

-- The host's end of the channel of the spectator at this level (Watching), each message
-- rendered and read back as a line. A page still there says a last thing
-- over and over.
spectator :: (Monad m) => Viewpoint.Viewpoint -> Link.Channel (State.StateT Wire m)
spectator level =
  let changing f = State.modify' (\w -> w {onlookers = Map.adjust f level (onlookers w)})
      send message = case Link.decode (Link.encode build message) of
        Left _ -> pure ()
        Right line -> changing (\x -> x {shownTo = line : shownTo x})
      receive :: (Monad n) => State.StateT Wire n (Maybe Link.Message)
      receive = do
        said <- State.gets (Map.lookup level . onlookers Monad.>=> saying)
        case said of
          Just (message : rest) -> do
            State.modify' (\w -> w {onlookers = Map.adjust (\x -> x {saying = Just rest}) level (onlookers w)})
            pure (either (const Nothing) Just (Link.decode (Link.encode build message)))
          _ -> pure Nothing
   in Link.MkChannel send receive

-- The next line this guest's page sent, read; Nothing once there is none,
-- and once the channel drops, which loses the line unread.
received :: (Monad m) => PlayerId.PlayerId -> State.StateT Wire m (Maybe Link.Message)
received g = do
  w <- State.get
  case (Map.findWithDefault [] g (inbox w), Map.lookup g (dropping w)) of
    (_ : _, Just 0) -> State.put w {inbox = Map.delete g (inbox w), dropping = Map.delete g (dropping w)} >> pure Nothing
    (line : rest, left) -> State.put w {inbox = Map.insert g rest (inbox w), dropping = maybe (dropping w) (\n -> Map.insert g (n - 1) (dropping w)) left} >> pure (either (const Nothing) Just (Link.decode line))
    ([], _) -> pure Nothing

-- A page's own exchange, each request it answers recorded under it.
page :: (Monad m) => Maybe PlayerId.PlayerId -> Protocol.Exchange (State.StateT Wire m)
page which request = State.modify' (\w -> w {asked = Map.insertWith (flip (<>)) which [seen request] (asked w), pageSeen = maybe id seenBy (Request.view request) (pageSeen w)}) >> pure (Just (Right (answer request)))

-- What each seat saw, with this view seen by its seat.
seenBy :: PlayerView.PlayerView -> Map.Map PlayerId.PlayerId Ending.Seen -> Map.Map PlayerId.PlayerId Ending.Seen
seenBy shown = maybe id (Map.alter (Just . Ending.see Wording.unnamed shown . Maybe.fromMaybe Ending.unseen)) (PlayerView.viewer shown)

seen :: Request.Request -> (PlayerId.PlayerId, Maybe PlayerId.PlayerId)
seen request = (Question.seat (Request.question request), Request.view request >>= PlayerView.viewer)

-- Passes, keeps, declines and discards the first cards offered, as a page
-- whose player does nothing else would.
answer :: Request.Request -> R.Reply
answer request =
  let question = Request.question request
      offer = Question.offer question
      field key = case offer of
        R.Object pairs -> lookup (Text.pack key) pairs
        _ -> Nothing
   in case Text.unpack (Question.kind question) of
        "Concede" -> R.Text (Text.pack "Continues")
        "DeclareMulligan" -> R.Text (Text.pack "Keep")
        "ChooseAction" -> case offer of
          R.Array actions -> maybe R.Null (R.Number . toInteger) (List.elemIndex (R.Object [(Text.pack "action", R.Text (Text.pack "Pass"))]) actions)
          _ -> R.Null
        "ChooseDiscard" -> case (field "from", field "count") of
          (Just (R.Array from), Just (R.Number count)) -> R.Array (List.genericTake count from)
          _ -> R.Null
        _ -> R.Null

-- The next reply stored, taken.
nextStored :: (Monad m) => State.StateT Resumed m (Maybe R.Reply)
nextStored = State.state $ \r -> case stored r of
  reply : rest -> (Just reply, r {stored = rest})
  [] -> (Nothing, r)

-- | CR 730.1a: alice casts Shahrazad off two Plains in a game of two, each
-- library twenty Mountains, and the main game's step played out
-- (Engine.priorityLoop): each main-game question answered as GameSpec's
-- subgameAnswer does, each subgame question a seat is asked through
-- `exchange` (Game.wired), a seat leaving (Except.throwE) taken back to its
-- concession question (Command.rewinding), and every request, at every
-- depth, logged after `start`'s first part as seat, kind and depth.
shahrazadSubgame :: (Stack.HasCallStack) => [Printing.Printing] -> Protocol.Exchange (Except.ExceptT PlayerId.PlayerId (State.State (c, [(PlayerId.PlayerId, String, Natural.Natural)]))) -> c -> (Either PlayerId.PlayerId (Either Text.Text GameState.GameState), (c, [(PlayerId.PlayerId, String, Natural.Natural)]))
shahrazadSubgame printings exchange start =
  let (plains, mountain, shahrazad) = case printings of
        [p, m, sh] -> (p, m, sh)
        _ -> error "shahrazadSubgame: Plains, Mountain and Shahrazad"
      g0 = GameSpec.addManyG mountain 20 S.alice (GameSpec.addManyG mountain 20 S.bob (Setup.emptyGame S.bothPlayers))
      g1 = S.landsFor plains S.alice 2 (GameSpec.poolToLibraryG S.bob (GameSpec.poolToLibraryG S.alice g0))
      (_, g2) = S.addHandCard shahrazad S.alice g1
      gStart = g2 {GameState.turn = (GameState.turn g2) {TurnRegisters.activePlayer = S.alice, TurnRegisters.phase = Phase.PrecombatMain, TurnRegisters.priority = Just S.alice}}
      seat = Answerer.MkAnswerer $ \prompted ->
        if Foldable.null (Asked.enclosing prompted)
          then pure (GameSpec.subgameAnswer (Asked.prompt prompted))
          else Answerer.unwrap (Game.wired (S.fixtureRegistry []) Game.unanswered exchange) prompted
      logging request =
        let question = Request.question request
         in Game.underneath (Trans.lift (State.modify' (fmap (<> [(Question.seat question, Text.unpack (Question.kind question), Request.depth request)]))))
      answered = Driver.ask [Observer.MkObserver {Observer.before = \prompted -> Foldable.for_ (Protocol.requestFor prompted) logging, Observer.after = \_ _ -> pure ()}] (Game.consulting (S.fixtureRegistry []) (Map.fromList [(S.alice, seat), (S.bob, seat)]))
   in State.runState (Except.runExceptT (Game.playing (S.seeded 1) (fmap snd (Command.rewinding (\_ _ -> pure ()) Except.catchE answered (State.runStateT Engine.priorityLoop gStart))))) (start, [])

-- | The checks the two Shahrazad cases share: `leaver` left the subgame at
-- once, asked its concession question again and nothing after in the
-- subgame, lost it and half its life (Shahrazad), and the main game resumed
-- with both seats still in it, each given priority.
leftTheSubgame :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> PlayerId.PlayerId -> GameState.GameState -> [(PlayerId.PlayerId, String, Natural.Natural)] -> m ()
leftTheSubgame s leaver gs logged = do
  let inSubgame (_, _, depth) = depth > 0
      priorities = do
        (i, (_, "ChooseAction", depth)) <- zip [1 :: Int ..] logged
        Monad.guard (depth > 0)
        pure i
      afterLast = drop (maybe 0 NonEmpty.last (NonEmpty.nonEmpty priorities)) logged
      winner = if leaver == S.alice then S.bob else S.alice
  Spec.assertBool s (not (Foldable.null priorities)) "setup: the subgame reached a priority"
  Spec.assertEqWith s "after the last subgame priority asked, the leaver is asked its concession question again, then the subgame ends" (takeWhile inSubgame afterLast) [(leaver, "Concede", 1)]
  Spec.assertEqWith s "Shahrazad: the leaver lost the subgame, and half its life" (S.lifeOf leaver gs, S.lifeOf winner gs) (Just 10, Just 20)
  Spec.assertEqWith s "CR 730.1a: both seats are still in the main game" (fmap Player.status (Map.lookup S.alice (GameState.players gs)), fmap Player.status (Map.lookup S.bob (GameState.players gs))) (Just Status.Playing, Just Status.Playing)
  Spec.assertEqWith
    s
    "the main game resumed, each seat given priority"
    ( Set.fromList
        ( do
            (seat, "ChooseAction", 0) <- dropWhile inSubgame afterLast
            pure seat
        )
    )
    (Set.fromList [S.alice, S.bob])

-- The lobby once this invited player says they are ready under the options
-- they were last told.
readying :: Int -> Lobby.Lobby -> Lobby.Lobby
readying i lobby = Lobby.heard (Lobby.MkPlayer i) (Link.MkReady True (Lobby.told (Lobby.MkPlayer i) lobby)) lobby

-- | Whether a request is a priority, a seat's own (CR 724.6), as it leaves
-- which it is asked its concession question again (Command.rewinding).
atPriority :: Request.Request -> Bool
atPriority request = Question.kind (Request.question request) == Text.pack "ChooseAction" && Maybe.isNothing (Question.for (Request.question request))
