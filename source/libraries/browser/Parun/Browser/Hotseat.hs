{-# LANGUAGE Safe #-}

-- | A game in the browser, dealt from decks or played on from a replay's
-- position: `parun play --json`'s game with every request line answered on
-- the page (Parun.Web.Question), ending on how it ended (Parun.Web.Ending).
module Parun.Browser.Hotseat where

import qualified Control.Applicative as Applicative
import qualified Control.Exception as Exception
import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.IORef as IORef
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Browser as Browser
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.AskedOf as AskedOf
import qualified Parun.Engine.Game as Engine.Game
import qualified Parun.Engine.PlayerView as PlayerView.Engine
import qualified Parun.Exceptions.Abandoned as Abandoned
import qualified Parun.Exceptions.Conceded as Conceded
import qualified Parun.Exceptions.Interrupted as Interrupted
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Exceptions.Leaving as Leaving
import qualified Parun.Exceptions.Unseated as Unseated
import qualified Parun.Extra.Clock as Clock
import qualified Parun.Extra.Exception as Exception.Extra
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.Advice as Advice
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Generator as Generator
import qualified Parun.Play.Key as Key
import qualified Parun.Play.Protocol as Protocol
import qualified Parun.Play.Record as Record
import qualified Parun.Play.Search.Aim as Aim
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Play.Series as Series
import qualified Parun.Play.Wording as Wording
import qualified Parun.Registry as Registry
import qualified Parun.Scenario as Scenario
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.FirstTurn as FirstTurn
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Key as Key.Type
import qualified Parun.Types.LegalityTable as LegalityTable
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.Observer as Observer
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Puzzle as Puzzle
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Request as Request
import qualified Parun.Types.Scenario as Scenario.Type
import qualified Parun.Types.Start as Start
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.BotSettings as BotSettings
import qualified Parun.Web.Breath as Breath
import qualified Parun.Web.Card as Web.Card
import qualified Parun.Web.Catalog as Catalog
import qualified Parun.Web.Change as Change
import qualified Parun.Web.Clock as Web.Clock
import qualified Parun.Web.DeckBrowser as DeckBrowser
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.History as History
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Lobby as Lobby
import qualified Parun.Web.Name as Name
import qualified Parun.Web.Puzzle as Web.Puzzle
import qualified Parun.Web.Question as Web.Question
import qualified Parun.Web.Screen as Screen
import qualified Parun.Web.Seat as Seat
import qualified Parun.Web.Seating as Seating
import qualified Parun.Web.Spectator as Spectator
import qualified Parun.Web.Stops as Stops
import qualified Parun.Web.Suggestion as Suggestion

-- | What asks the bot what it would do at the question pending
-- (Parun.Play.Advice).
data Advisor = MkAdvisor
  { standing :: IO Web.Question.Advice,
    becomes :: Web.Question.Advice -> IO (),
    -- | The bot's answer, or why it gives none, once it has thought, waiting
    -- on this at each step.
    consult :: IO () -> IO (Either Text.Text R.Reply)
  }

-- | No bot to ask: a guest's page.
unadvised :: Advisor
unadvised = MkAdvisor {standing = pure Web.Question.MkUnoffered, becomes = const (pure ()), consult = const (pure (Left Text.empty))}

-- | What the player chose on leaving a game for the home screen.
data Leave
  = -- | Back to the question pending.
    MkResume
  | -- | The game given up for another.
    MkAbandon
  deriving (Eq, Show)

-- | Where a game starts.
data Start
  = -- | Dealt from these decks, each a label and its list's text, seat 0's
    -- first, with these options (CR 800.2) under the format the lists'
    -- headers name (Command.game), as one of this match's games, if any,
    -- whose chooser chooses who plays first (CR 103.1).
    MkDealt (Maybe Series.Series) GameSettings.GameSettings (NonEmpty.NonEmpty (FilePath, Text.Text))
  | -- | Played on from this position of the scenario (Command.branch),
    -- until the goal of the puzzle it is, if one (Puzzle.played), is met or
    -- failed.
    MkBranched Scenario.Type.Scenario Natural.Type.Natural (Maybe Puzzle.Puzzle)

-- | A game from `start` on the page, shuffled by `seed`: the host's seat, where
-- `hosted` has it play one, answered there (Parun.Web.Question), else the
-- spectator's screen; each seat another browser plays heard over its link's
-- channel (Others); each in `locals` handed the screen first; each in `goldfish`
-- by Game.goldfish; every other by the search bot its slot in `bots` sets.
--
-- A seat out of time loses (Web.Clock.timed), and one conceding ends the game
-- where that decides it (Conceded.MkConceded) or else leaves it, the rest playing
-- on (Leaving.MkLeaving). A seat handed over is its new player's from its next
-- question. Leaving for the home screen goes through `leave`.
--
-- The game picks up after the steps in `stored`, each reply made again
-- (Protocol.resumed); one refused means the rules or cards have changed since,
-- and stops the game, saying so. Every step from there is given to `kept` with
-- the time banks, a reply refused and those since a concession question taken
-- back through `retract`; each clock as it starts to `keepRunning`; the seat
-- each prompt asks to `decides` first. Once over, `tell` is given each seat's and spectator's ending, and the
-- `others`, as it is ready to play, what they may do to it (Running).
game :: (Stack.HasCallStack) => Browser.Page Screen.Event -> Registry.Registry Identity.Identity -> [Either Text.Text Card.Card] -> IO (Either Text.Text LegalityTable.LegalityTable) -> IORef.IORef Stops.Stops -> Map.Map Int (Difficulty.Difficulty, Persona.Persona) -> Start -> Maybe Natural.Type.Natural -> Link.Host -> Set.Set PlayerId.PlayerId -> Others -> Map.Map PlayerId.PlayerId Link.Sitting -> Key.Type.Key -> [(Link.Step, Link.Banks)] -> Maybe Web.Clock.Kept -> (Link.Step -> Link.Banks -> IO ()) -> IO () -> (Web.Clock.Kept -> IO ()) -> (PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural -> Link.Banks -> IO ()) -> ((PlayerId.PlayerId -> Ending.Ending) -> (Viewpoint.Viewpoint -> Ending.Seen -> Ending.Ending) -> IO ()) -> (Web.Question.Away -> Maybe PlayerView.PlayerView -> IO Leave) -> IO (Either [Text.Text] (Ending.Played, Maybe PlayerId.PlayerId))
game page registry cards table levelRef bots start clock hosted goldfish others locals seed stored running kept retract keepRunning decides tell leave = do
  begun <- IORef.readIORef (seating others)
  let host = Link.hostSeat hosted
      people = Seating.people begun
      seatedNow = IORef.readIORef (seating others)
      count = case start of
        MkDealt _ _ seats -> Natural.length seats
        MkBranched scenario _ _ -> Natural.length (Scenario.seatsOf scenario)
      -- A puzzle's seats are never handed over, so its menu does not lead to
      -- the table's screen.
      puzzle = case start of
        MkDealt {} -> Nothing
        MkBranched _ _ solving -> solving
      started = (Lobby.playOptions bots count host (people <> goldfish)) {PlayOptions.goldfish = Set.map ((+ 1) . PlayerId.unwrap) goldfish, PlayOptions.first = maybe FirstTurn.Drawn (FirstTurn.ChosenBy . (+ 1) . PlayerId.unwrap) (match >>= Series.chooser)}
      match = case start of
        MkDealt series _ _ -> series
        MkBranched {} -> Nothing
  seatRef <- IORef.newIORef . (\s -> s {Seat.yours = Seat.yours s <> Map.keysSet (Map.filter (== Link.MkYours) locals), Seat.handed = Foldable.elem Link.MkHandedOver locals, Seat.hosting = Maybe.isNothing puzzle, Seat.goal = foldMap Web.Puzzle.goal puzzle, Seat.series = match, Seat.clocks = Web.Clock.resumed (Web.Clock.starting clock people) (fmap snd stored) (Set.toList (Link.botsAfter (fmap fst stored))) running}) . Seat.newSeat (Seating.naming begun) host Ending.unseen =<< IORef.readIORef levelRef
  -- The table as the host watches it, where it plays no seat, or none any
  -- longer (unseated), and the seat
  -- deciding there, with the game then and its depth.
  watchRef <- IORef.newIORef (fmap (\level -> (Spectator.new (Seating.naming begun) level True Ending.unseen) {Spectator.series = match}) (Link.hostSees hosted))
  latestRef <- IORef.newIORef Nothing
  -- Why the replies stored no longer make the game they were kept from.
  strayedRef <- IORef.newIORef Nothing
  keepingLevel levelRef seatRef . Exception.handle (\Abandoned.MkAbandonedGame -> maybe (Right (Ending.MkAbandoned, Nothing)) (Left . pure) <$> IORef.readIORef strayedRef) $ do
    -- The game's format, and how it is played from there: its outcome and
    -- the scenario a game dealt here replays as.
    ready <- case start of
      MkDealt _ settings seats -> do
        let listed = fmap (uncurry (Command.loadText registry)) seats
        case sequenceA listed of
          Left _ -> pure (Left (foldMap (Either.fromLeft []) listed))
          Right lists -> do
            settled <- Command.settle Browser.dataRoot settings Nothing (zip (fmap fst (NonEmpty.toList seats)) (NonEmpty.toList lists))
            pure . flip fmap settled $ \format -> (format, \send next keep watchers breathe playing pooled -> fmap (Bifunctor.bimap (fmap (Bifunctor.first Just)) (\recorded -> (Command.rendered recorded, Command.pickedIn recorded))) (Command.game (const (pure ())) (Text.pack "the web client") send next keep watchers breathe playing pooled registry settings {GameSettings.format = format} (fmap DeckList.deck lists) seed))
      MkBranched scenario at _ ->
        let format = case Scenario.Type.start scenario of
              Start.FromDecks settings _ _ _ -> GameSettings.format settings
              Start.FromBoard _ -> Nothing
         in pure (Right (format, \send next keep watchers breathe playing pooled -> fmap (\reached -> (reached, (Text.empty, Nothing))) (Command.branch send next keep watchers breathe playing pooled registry (fmap Puzzle.goal puzzle) scenario at seed)))
    prior <- either (pure . Left) (\(format, _) -> Command.pooled table format cards) ready
    case (,) <$> ready <*> prior of
      Left problems -> pure (Left problems)
      Right ((_, played), pooled) -> do
        storedRef <- IORef.newIORef (fmap fst stored)
        -- Whether the last request was answered with a reply kept.
        answeredRef <- IORef.newIORef False
        -- What each guest's seat was sent.
        guestsRef <- IORef.newIORef (Map.mapWithKey (\seat _ -> Link.opening (Seating.wiredNaming begun) (foldMap (pure . Change.MkHostSees) (Link.hostSees hosted)) (Just seat)) (Seating.remote begun))
        breathRef <- IORef.newIORef . Breath.new =<< Clock.getMonotonicTime
        concededRef <- IORef.newIORef Nothing
        -- The seats that left the game (leaveNow), or leave it at the next
        -- question they can (concedeHeard), each at the depth of the game it
        -- leaves, forgotten as that game ends (CR 730.1a: the main game
        -- outlasts a subgame).
        leftRef <- IORef.newIORef Map.empty
        -- The request pending, and the seats asked concession questions
        -- just before it (Command.concessionRun).
        pendingRef <- IORef.newIORef Nothing
        -- The depth of the game the last prompt was asked in.
        depthRef <- IORef.newIORef 0
        runRef <- IORef.newIORef ([], False)
        -- What the bot is asked at the prompt pending, how it answers, and
        -- its answer as a recording writes it.
        adviceRef <- IORef.newIORef Web.Question.MkUnoffered
        consultRef <- IORef.newIORef (const (pure (Left Text.empty)))
        disputedRef <- IORef.newIORef Nothing
        -- What the bot would keep in each seat here's place (Advice.followed).
        followedRef <- IORef.newIORef Map.empty
        -- The shortcut being proposed or reviewed (Change.repeating).
        shortcutRef <- IORef.newIORef Nothing
        let catalog = Browser.catalogOf registry
            -- Each seat a person plays on its clock, if timed, kept as
            -- it starts for a reload to charge.
            timed seat ask = Web.Clock.timed Clock.getMonotonicTime (Browser.within page) (Seat.clocks <$> IORef.readIORef seatRef) (\f -> IORef.modifyIORef' seatRef (\s -> s {Seat.clocks = f (Seat.clocks s)})) (expire seat) seat $ \request -> do
              at <- Clock.getMonotonicTime
              (epoch, _) <- Browser.clock
              Foldable.traverse_ keepRunning . Web.Clock.keeping at epoch . Seat.clocks =<< IORef.readIORef seatRef
              ask request
            banks = Web.Clock.banks <$> Clock.getMonotonicTime <*> (Seat.clocks <$> IORef.readIORef seatRef)
            keep reply = IORef.writeIORef answeredRef True >> keepStep (Link.MkReplied reply)
            keepStep step = do
              at <- Clock.getMonotonicTime
              IORef.readIORef seatRef >>= kept step . Web.Clock.allBanks at . Seat.clocks
            -- The options as they stand, each seat handed over before the
            -- next reply stored handed over again first.
            playing = do
              handed <- IORef.atomicModifyIORef' storedRef $ \left -> let (seats, rest) = Link.handovers left in (rest, seats)
              Foldable.for_ handed $ \(seat, taker) -> do
                link <- case taker of
                  Link.MkBot _ -> pure Nothing
                  Link.MkPerson _ -> Just <$> downLink others
                takeOver False seat taker link
              Seating.options started <$> seatedNow
            -- Each seat waiting to be handed over so, as the question after
            -- comes, none left to make again: the one before was its bot's
            -- to answer to the end.
            arriving = do
              left <- IORef.readIORef storedRef
              Monad.when (Foldable.null left) $ do
                due <- Seating.waiting <$> seatedNow
                Foldable.for_ due (\(seat, taker, link) -> takeOver True seat taker link)
            -- A seat another's from now on, over this link if a person's: at
            -- once, or where the game is being made again, or its bot is
            -- deciding, once the next question comes (arriving).
            hand seat taker link = do
              left <- IORef.readIORef storedRef
              asked <- pendingSeat
              now <- seatedNow
              if not (Foldable.null left) || Seating.deciding asked seat now
                then IORef.modifyIORef' (seating others) (\s -> s {Seating.waiting = Seating.waiting s <> [(seat, taker, link)]})
                else takeOver True seat taker link
            pendingSeat = fmap (Question.seat . Request.question) <$> IORef.readIORef pendingRef
            -- A seat's change of hands, told where it is made and not made
            -- again (`live`): a question its player was asked charged until
            -- then, a concession the seat had yet to make forgotten, the
            -- change kept, then everyone told, the player gone and the one
            -- come last.
            takeOver live seat taker link = do
              before <- seatedNow
              latest <- IORef.readIORef latestRef
              now <- banks
              at <- Clock.getMonotonicTime
              asked <- pendingSeat
              was <- maybe (pure Nothing) (formerly others) (Monad.guard live *> link)
              let person = case taker of
                    Link.MkBot _ -> Nothing
                    Link.MkPerson name -> Just name
                  change = maybe (Change.MkBotSeated seat) (\name -> Change.MkPlayerSeated seat (name >>= Name.onWire) (fst <$> was)) person
                  wired = Seating.wiredNaming before
                  stands = fmap (\(s, gs, depth) -> (s, gs, depth, now)) latest
              present' <- present others
              Monad.when (asked == Just seat) $ IORef.modifyIORef' seatRef (\s -> s {Seat.clocks = Web.Clock.stop at (Seat.clocks s)})
              IORef.modifyIORef' leftRef (Map.delete seat)
              IORef.modifyIORef' seatRef $ \s -> s {Seat.clocks = maybe (Web.Clock.setAside seat) (const (Web.Clock.takeUp clock seat)) person (Seat.clocks s)}
              Monad.when live (keepStep (Link.MkHanded seat taker))
              seen <- Map.findWithDefault Ending.unseen seat <$> IORef.readIORef guestsRef
              noted change
              let after = Seating.handed seat taker link before
                  called = Seating.naming after
              -- The one come last reads it in the log they start with.
              Monad.when (live && Maybe.isJust person) (announce others wired change)
              IORef.writeIORef (seating others) after
              IORef.modifyIORef' seatRef (\s -> s {Seat.names = called})
              IORef.modifyIORef' watchRef (fmap (\w -> w {Spectator.names = called}))
              case person of
                Nothing -> do
                  IORef.modifyIORef' guestsRef (Map.delete seat)
                  Monad.when live $ do
                    Foldable.for_ (Map.lookup seat (Seating.remote before)) $ \n -> dismiss others n (Link.removed (Just seat) seen) (asked == Just seat)
                    announce others wired change
                    Monad.when (asked == Just seat) (IORef.modifyIORef' breathRef (Breath.ask seat True at))
                  Monad.when (Set.member seat (Seating.here before)) (unseated seat)
                Just _ -> do
                  let joined = Ending.note wired change (Just seat) (maybe (Link.joining wired present' (Viewpoint.Seat seat) stands) (Link.seated wired seat stands . snd) was)
                  IORef.modifyIORef' guestsRef (Map.insert seat joined)
                  Monad.when live (Foldable.for_ link (\n -> welcome others seat n joined))
            -- The host watching from now on, its seat a bot's: everyone is
            -- told, those yet to rejoin a game made again too.
            unseated seat = do
              IORef.writeIORef watchRef . Just . Spectator.unseated seat =<< IORef.readIORef seatRef
              IORef.modifyIORef' seatRef (Seat.left seat)
              relevelled Viewpoint.Everything
            -- A change logged for each seat here, the host watching, and
            -- each guest.
            noted change = do
              now <- seatedNow
              let wired = Seating.wiredNaming now
              IORef.modifyIORef' seatRef (\s -> Foldable.foldr (Seat.note change) s (Seating.here now))
              IORef.modifyIORef' watchRef (fmap (Spectator.noted change))
              IORef.modifyIORef' guestsRef (Map.mapWithKey (Ending.note wired change . Just))
            -- A remote seat handed over from the screen its connection
            -- dropping shows (Rejoin), unless it was meanwhile.
            handOver seat n = do
              now <- seatedNow
              Monad.when (Map.lookup seat (Seating.remote now) == Just n) (takeOver True seat (Link.MkBot BotSettings.defaultBot) Nothing)
            -- A seat conceding where that decides the game ends it at once.
            concedeAs :: PlayerId.PlayerId -> IO a
            concedeAs seat = IORef.writeIORef concededRef (Just seat) >> Exception.Extra.throw (Conceded.MkConceded (PlayerId.unwrap seat))
            -- Leaving at a priority, a seat is asked its concession question
            -- again, and each asked after it (Command.rewinding), the replies
            -- kept since, its own among them, taken back for those made then
            -- ('departing'); at any other question, it leaves there, which is
            -- kept as a step of its own.
            leaveNow seat = do
              (run, _) <- IORef.readIORef runRef
              case dropWhile (/= seat) run of
                [] -> keepStep (Link.MkLeft seat)
                since -> Monad.replicateM_ (Foldable.length since) retract
              leaveAgain seat
            leaveAgain seat = do
              -- Its clock stops, an exchange given up answering nothing.
              at <- Clock.getMonotonicTime
              IORef.modifyIORef' seatRef (\s -> s {Seat.clocks = Web.Clock.stop at (Seat.clocks s)})
              leaves seat
              Exception.Extra.throw (Leaving.MkLeaving (PlayerId.unwrap seat))
            -- A seat conceding while `request` is pending leaves at once, but
            -- at a concession's own question (False), or before the game
            -- begins: asked then who plays first, it leaves the next seat to
            -- choose (Game.starter), and the game at its first question.
            concedeAt request seat
              | Web.Question.decisive request = concedeAs seat
              | Web.Question.leavable request = leaveNow seat
              | Maybe.isNothing (Request.view request) && seat == Question.seat (Request.question request) && count > 2 = leaveNow seat
              | otherwise = pure False
            -- The seat leaving the game the last prompt was asked in.
            leaves seat = IORef.readIORef depthRef >>= \depth -> IORef.modifyIORef' leftRef (Map.insert seat depth)
            -- A seat conceding while another decides, likewise, else
            -- leaving at the next question it can (`before`); once only.
            concedeHeard seat = do
              already <- Map.member seat <$> IORef.readIORef leftRef
              Monad.unless already $ do
                pending <- IORef.readIORef pendingRef
                left <- maybe (pure False) (\x -> concedeAt x seat) pending
                Monad.unless left (leaves seat)
            -- Each guest heard while another seat decides.
            hearingGuests = Browser.hearing page $ do
              now <- Seating.remote <$> seatedNow
              pure (Map.fromList (fmap (\(seat, n) -> (n, heeds others n >>= \said -> Monad.when said (concedeHeard seat))) (Map.toList now)))
            -- The request each prompt makes, the concession questions
            -- asked just before it, its depth, and the seats left a game
            -- since ended.
            watchPending =
              Observer.MkObserver
                { Observer.before = \asked -> Game.underneath $ do
                    IORef.writeIORef pendingRef (Protocol.requestFor asked)
                    IORef.modifyIORef' runRef (Command.concessionRun asked)
                    IORef.writeIORef depthRef (Protocol.depthOf asked)
                    IORef.modifyIORef' leftRef (Map.filter (<= Protocol.depthOf asked))
                    arriving
                    -- A seat that left here before the game was picked up
                    -- leaves again; one that conceded since leaves now.
                    left <- IORef.readIORef leftRef
                    live <- Foldable.null <$> IORef.readIORef storedRef
                    Monad.when (maybe False Web.Question.leavable (Protocol.requestFor asked)) $
                      if live
                        then Foldable.for_ (Foldable.find (\seat -> Map.lookup seat left == Just (Protocol.depthOf asked)) (Engine.Game.stillPlaying (Asked.game asked))) leaveNow
                        else leftBefore
                    -- The page given its turn at every prompt, whoever
                    -- answers it, judged against this one.
                    breathe,
                  Observer.after = \_ _ -> pure ()
                }
            -- Asked in a game against bots alone: not while another browser
            -- plays a seat or watches.
            advisor =
              MkAdvisor
                { standing = do
                    seats <- seatedNow
                    watchers <- present others
                    if Map.null (Seating.remote seats) && Foldable.null watchers && not (Map.null (PlayOptions.bots (Seating.options started seats))) then IORef.readIORef adviceRef else pure Web.Question.MkUnoffered,
                  becomes = IORef.writeIORef adviceRef,
                  consult = \resting -> IORef.readIORef consultRef >>= \ask -> ask resting
                }
            -- Each prompt put to the bot where the player asks, and the game
            -- so far saved once they answer one they say it gets wrong.
            watchAdvice underway =
              Observer.MkObserver
                { Observer.before = \asked -> Game.underneath $ do
                    IORef.writeIORef disputedRef Nothing
                    case AskedOf.deciderOf (Asked.prompt asked) of
                      Nothing -> IORef.writeIORef adviceRef Web.Question.MkUnoffered
                      Just seat -> do
                        IORef.writeIORef adviceRef Web.Question.MkOffered
                        IORef.writeIORef consultRef $ \resting -> do
                          memory <- Map.findWithDefault Sample.blank seat <$> Command.memoriesNow underway
                          followed <- Map.findWithDefault Aim.nothingKept seat <$> IORef.readIORef followedRef
                          key <- Key.fresh
                          thought <- Advice.advise (Registry.hoist (pure . Identity.runIdentity) registry) (BotSettings.botPlay BotSettings.defaultBot) pooled memory followed resting (Command.timed (PlayOptions.thinkLimit started)) (Generator.fromKey key) seat asked
                          Traversable.for thought $ \answer ->
                            Protocol.encodeAnswer (Asked.prompt asked) answer <$ IORef.writeIORef disputedRef (Just (Record.answerOf (Command.labelled underway) asked answer)),
                  Observer.after = \asked answer -> Game.underneath $ do
                    stood <- standing advisor
                    theirs <- IORef.readIORef disputedRef
                    case (stood, theirs) of
                      (Web.Question.MkAdvised _ True, Just wrong) -> do
                        played' <- Command.soFar underway
                        (epoch, ahead) <- Browser.clock
                        Browser.download (History.fileNamed "misplay" epoch ahead) (Command.rendered (Record.disputed wrong played'))
                      _ -> pure ()
                    IORef.writeIORef adviceRef Web.Question.MkUnoffered
                    IORef.writeIORef consultRef (const (pure (Left Text.empty)))
                    seats <- seatedNow
                    Foldable.for_ (Monad.mfilter (\x -> Set.member x (Seating.here seats)) (AskedOf.deciderOf (Asked.prompt asked))) $ \seat ->
                      IORef.modifyIORef' followedRef (\m -> Map.insert seat (Advice.followed asked answer (Map.findWithDefault Aim.nothingKept seat m)) m)
                }
            -- A shortcut told of once its terms are settled, ahead of the
            -- decision it leaves the game at, whose view its line sums up;
            -- not told again where the game is being made again.
            watchShortcut =
              Observer.MkObserver
                { Observer.before = \asked -> Monad.unless (Change.settling asked) . Game.underneath $ do
                    taken <- IORef.atomicModifyIORef' shortcutRef ((,) Nothing)
                    Foldable.for_ taken $ \change -> do
                      wired <- Seating.wiredNaming <$> seatedNow
                      left <- IORef.readIORef storedRef
                      noted change
                      Monad.when (Foldable.null left) (announce others wired change),
                  Observer.after = \asked answer -> Game.underneath (IORef.modifyIORef' shortcutRef (Change.repeating asked answer))
                }
            -- A seat leaving where the next step of the game being made
            -- again says one did.
            leftBefore = do
              due <- Link.nextLeft . snd . Link.handovers <$> IORef.readIORef storedRef
              Foldable.for_ (fst due) $ \seat -> do
                -- The seats handed over ahead of it first.
                Monad.void playing
                IORef.writeIORef storedRef (snd due)
                leaveAgain seat
            -- Out of time in a game of three or more or a subgame,
            -- likewise.
            expire seat request = Monad.unless (Web.Question.decisive request) (Monad.void (concedeAt request seat))
            -- A seat that left, asked its concession question again, answers
            -- it yes, off its clock; a guest, whose concession is heard at
            -- once, is asked it over no channel.
            departing live request = do
              left <- IORef.readIORef leftRef
              remotes <- Seating.remote <$> seatedNow
              let question = Request.question request
                  seat = Question.seat question
                  concession = Question.kind question == Text.pack "Concede"
              Monad.when (Maybe.isNothing (Request.view request)) leftBefore
              case () of
                _
                  | concession && Map.member seat left -> pure (Just (Right (R.Text (Text.pack "Concedes"))))
                  | concession && Map.member seat remotes -> pure (Just (Right (R.Text (Text.pack "Continues"))))
                  | otherwise -> live request
            onPage request =
              let seat = Question.seat (Request.question request)
                  -- Given up where the host gave the seat away meanwhile.
                  leaving' away shown = do
                    left <- leave away shown
                    now <- seatedNow
                    Monad.unless (Set.member seat (Seating.here now)) (Exception.Extra.throw Unseated.MkUnseated)
                    pure left
               in timed seat (Exception.handle (\Unseated.MkUnseated -> pure Nothing) . exchange catalog page advisor seatRef leaving' (Monad.void . concedeAt request)) request
            -- The page stays live while another browser's seat decides,
            -- and while the engine works; a guest conceding at its own
            -- question leaves at once.
            remoteConceded request seat = Nothing <$ (concedeAt request seat >>= \left -> Monad.unless left (leaves seat))
            -- Who answers is read at each request: the seat's exchange over
            -- the link it has then, which reads its channel, else the page.
            answered request = do
              let seat = Question.seat (Request.question request)
              now <- seatedNow
              maybe (onPage request) (\n -> elsewhere seat n request) (Map.lookup seat (Seating.remote now))
            elsewhere seat n = timed seat (\request -> Browser.deaf page n (awaiting page (waitingPage (const [seat])) (Link.seeing (sentTo seat) (remote others seat n (Map.findWithDefault Ending.unseen seat <$> IORef.readIORef guestsRef) banks (remoteConceded request seat) (handOver seat n)) request)))
            -- Kept only for a seat still its guest's.
            sentTo seat shown = do
              wired <- Seating.wiredNaming <$> seatedNow
              IORef.modifyIORef' guestsRef (Map.adjust (Ending.see wired shown) seat)
            next = do
              reply <- IORef.atomicModifyIORef' storedRef $ \left -> let (reply, rest) = Link.nextReply left in (rest, reply)
              Monad.when (Maybe.isJust reply) $ IORef.writeIORef answeredRef True
              pure reply
            -- A reply kept and then refused is taken back before the seat is
            -- asked again, so a game kept holds none.
            unrefused live request = do
              replied <- IORef.atomicModifyIORef' answeredRef ((,) False)
              Monad.when (replied && Maybe.isJust (Request.problem request)) retract
              live request
            -- What a seat sees as its reply is made again, and what a
            -- seat this page plays was asked.
            replayed request = do
              let seat = Question.seat (Request.question request)
              Foldable.for_ (Request.problem request) $ \problem -> do
                IORef.writeIORef strayedRef (Just (Text.pack "The game kept no longer replays, since the rules or cards have changed: " <> problem <> Text.pack "."))
                Exception.Extra.throw Abandoned.MkAbandonedGame
              remotes <- Seating.remote <$> seatedNow
              if Map.member seat remotes
                then Foldable.for_ (Request.view request) (sentTo seat)
                else do
                  Foldable.for_ (Request.view request) $ IORef.modifyIORef' seatRef . Seat.witness
                  IORef.modifyIORef' seatRef (Seat.keepAsked request)
            -- Each seat this page plays sees the game move on while
            -- another browser's seat decides (awaiting).
            movedOn seat gs depth = do
              seats <- seatedNow
              IORef.writeIORef latestRef (Just (seat, gs, depth))
              lookAgain
              moving seatRef breathRef (Set.toList (Seating.here seats)) (\s -> Map.member (PlayerId.unwrap s + 1) (PlayOptions.bots (Seating.options started seats))) seat gs depth
              wired <- Seating.wiredNaming <$> seatedNow
              IORef.modifyIORef' guestsRef (Map.mapWithKey (\guest seen -> if Set.member (Just guest) (Ending.summed seen) then Ending.see wired (PlayerView.Engine.viewFor (Viewpoint.Seat guest) gs) seen else seen))
              banks >>= decides seat gs depth
            -- The table the host watches as the last decision left it, at its
            -- level (CR 400.2).
            lookAgain = do
              latest <- IORef.readIORef latestRef
              Foldable.for_ latest $ \(seat, gs, depth) -> IORef.modifyIORef' watchRef . fmap $ \w ->
                let now = Spectator.moved seat (PlayerView.Engine.viewFor (Spectator.level w) gs) {PlayerView.priority = Nothing} depth (Spectator.clocks w) w
                 in -- Its log read now, so no game it was read from is held.
                    seq (Seq.length (Ending.loggedFor Nothing (Spectator.seen now))) now
            -- Every guest is told what the host sees now, whose log goes on
            -- from there.
            relevelled level = do
              latest <- IORef.readIORef latestRef
              called <- Seating.naming <$> seatedNow
              wired <- Seating.wiredNaming <$> seatedNow
              Foldable.for_ latest $ \(_, gs, _) -> IORef.modifyIORef' watchRef (fmap (\w -> w {Spectator.seen = Ending.caughtUp called (PlayerView.Engine.viewFor level gs) (Spectator.seen w)}))
              lookAgain
              let change = Change.MkHostSees level
              IORef.modifyIORef' guestsRef (Map.mapWithKey (Ending.note wired change . Just))
              announce others wired change
            -- The page while it is asked nothing: the table the host watches,
            -- else the board its seat sees, as it is at each use.
            waitingPage deciders =
              let shown = maybe (watcher catalog page seatRef leave concedeHeard deciders) (const (onlooking catalog page watched relevelled leave)) <$> IORef.readIORef watchRef
               in (shown >>= fst, \event -> shown >>= \(_, tap) -> tap event)
            -- Its clocks are those this page keeps.
            watched = (IORef.modifyIORef' watchRef . fmap, (\s -> fmap (\w -> w {Spectator.clocks = Seat.clocks s})) <$> IORef.readIORef seatRef <*> IORef.readIORef watchRef)
            breathe = IORef.readIORef watchRef >>= \watching -> breathing page waitingPage (Maybe.isJust watching) breathRef
        attach
          others
          MkRunning
            { logs = \change -> noted change >> Browser.tapping page (Screen.MkQuestion Web.Question.MkPrintedTexts),
              banksNow = banks,
              hands = \seat taker link -> hand seat taker link >> Browser.tapping page (Screen.MkQuestion Web.Question.MkPrintedTexts)
            }
        (reached, (scenario, picked)) <- hearingGuests (played (Protocol.resumed next replayed keep (unrefused (departing answered))) next keep (\underway -> [watchShortcut, Link.deciding movedOn, watchPending, watchAdvice underway]) breathe playing pooled)
        finished <- IORef.readIORef seatRef
        watching <- IORef.readIORef watchRef
        sent <- IORef.readIORef guestsRef
        conceded <- IORef.readIORef concededRef
        final <- seatedNow
        let called = Seating.naming final
            calledFor seat = if Map.member seat (Seating.remote final) then Seating.wiredNaming final else called
            outcome = reached >>= \(result, gs) -> maybe (Left (Text.pack "the game has no result")) (\x -> Right (x, gs)) result
            -- How a puzzle's goal came out, which a game stopped before its
            -- end has no result to say; one conceded is lost (leaving).
            judged = do
              solving <- puzzle
              Right end <- Just reached
              Web.Puzzle.ended called (Puzzle.goal solving) end
            -- A seat out of time, or conceding where that decides the
            -- game, ends it as it left.
            early = Monad.mplus (fmap (\seat -> (seat, Text.pack "ran out of time")) (Web.Clock.out (Seat.clocks finished))) (fmap (\seat -> (seat, Text.pack "conceded")) conceded)
            leaving naming reader = fmap (\(seat, why) -> Ending.leftEarly naming why (if seat == Command.idOf 1 then Command.idOf 2 else Command.idOf 1) seat reader) early
            said naming reader = maybe (either (\reason -> [Text.pack "The game stopped: " <> stopped reason <> Text.pack "."]) (\(result, gs) -> Wording.result naming reader result : Wording.departures naming reader gs) outcome) snd (leaving naming reader)
            -- A remote seat's exchange ends only when its channel closes.
            stopped reason = if not (Map.null (Seating.remote final)) && reason == Text.pack "end of input" then Text.pack "a player's connection closed" else reason
            -- Told to `reader`, or to no seat in particular, from what
            -- `viewpoint` was shown.
            endingOf naming reader = Link.ending naming (maybe (Ending.verdictOf reader outcome) fst (leaving naming reader)) (said naming reader) scenario
            endingAs reader seat = endingOf (calledFor seat) reader (Viewpoint.Seat seat) (Maybe.isNothing reader) outcome (Map.findWithDefault (Seat.sighted finished) seat sent)
            endingFor seat = endingAs (Just seat) seat
            -- Another person plays at this screen, so its ending takes
            -- no seat's side.
            shared = Foldable.elem Link.MkHandedOver locals
        tell endingFor (\viewpoint -> Link.withheld . endingOf (Seating.wiredNaming final) Nothing viewpoint False outcome)
        pure . Right . flip (,) picked . Ending.MkFinished . maybe id (\(verdict, why) ending -> ending {Ending.verdict = verdict, Ending.said = why}) judged $ case (watching, host) of
          (Nothing, Just seat) -> endingAs (if shared then Nothing else Just seat) seat
          _ -> endingOf called Nothing (maybe Viewpoint.Public Spectator.level watching) False outcome (maybe Ending.unseen Spectator.seen watching)

-- | The seats a game's host page does not play, as Parun.Browser.Shell keeps
-- them and its spectators: who plays each seat now, over which link.
data Others = MkOthers
  { seating :: IORef.IORef Seating.Seating,
    -- | A guest's seat's exchange over the link of this number
    -- (Parun.Web.Link.remote): given what the host sent that seat before the
    -- request pending, the time banks (Web.Clock.banks) as they read, what
    -- that seat conceding does and what handing it to a bot does.
    remote :: PlayerId.PlayerId -> Int -> IO Ending.Seen -> IO Link.Banks -> IO (Maybe (Either Text.Text R.Reply)) -> IO () -> Protocol.Exchange IO,
    -- | What the guest of this link says while another seat decides, read:
    -- whether they conceded.
    heeds :: Int -> IO Bool,
    -- | Who watches now and what they see.
    present :: IO [Change.Change],
    -- | Who the one of this link number was among the spectators, and what
    -- they have seen, where they took the seat offered them.
    formerly :: Int -> IO (Maybe (Natural.Type.Natural, Ending.Seen)),
    -- | A number for a link to a guest whose connection is down.
    downLink :: IO Int,
    -- | Tells the guest of this link this ending and lets it go, their
    -- question pending given up where one is.
    dismiss :: Int -> Ending.Ending -> Bool -> IO (),
    -- | Has the player come to this seat over this link play it, their log
    -- starting so.
    welcome :: PlayerId.PlayerId -> Int -> Ending.Seen -> IO (),
    -- | Tells every guest and spectator of a change, the seats called so
    -- until then.
    announce :: Naming.Naming -> Change.Change -> IO (),
    attach :: Running -> IO ()
  }

-- | What may be done to a game under way from outside it.
data Running = MkRunning
  { -- | Logs a change told of meanwhile to everyone here.
    logs :: Change.Change -> IO (),
    -- | The time banks as they read.
    banksNow :: IO Link.Banks,
    -- | Has someone else play this seat from now on, over this link if a
    -- person.
    hands :: PlayerId.PlayerId -> Link.Taker -> Maybe Int -> IO ()
  }

-- | The game come to `seat`'s decision, as it then is at this depth
-- (Link.deciding): each of `mine`, the seats this page plays, sees it stand
-- so, and `seat` is kept as asked for breathing, a search bot's if `bot`
-- names it.
moving :: IORef.IORef Seat.Seat -> IORef.IORef Breath.Breath -> [PlayerId.PlayerId] -> (PlayerId.PlayerId -> Bool) -> PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural -> IO ()
moving seatRef breathRef mine bot seat gs depth = do
  IORef.modifyIORef' seatRef (\s -> Foldable.foldr (\one -> Seat.stand one (PlayerView.Engine.viewFor (Viewpoint.Seat one) gs) depth) s mine)
  asked <- Clock.getMonotonicTime
  IORef.modifyIORef' breathRef (Breath.ask seat (bot seat) asked)

-- | Runs a game, then keeps the auto-pass level its seat ended on.
keepingLevel :: IORef.IORef Stops.Stops -> IORef.IORef Seat.Seat -> IO a -> IO a
keepingLevel levelRef seatRef run = Exception.finally run (IORef.readIORef seatRef >>= IORef.writeIORef levelRef . Seat.level)

-- | One request answered on the page, as values (Protocol.Exchange). A reply the
-- seat is never asked for, or auto's next source or its mana once the seat
-- chose auto for this payment, is given at once; else the question's form shows
-- until it answers, after a hand-off when the screen last faced a seat another
-- person plays (Web.Question.handsOver). A card tapped shows its text through
-- `catalog`, and the home screen is through `leave`, given the board the
-- question shows. Each tap made while the board was only watched is handled as
-- then (heedTaps). A concession (Web.Question.MkConceded) goes to `concede`,
-- the question left unanswered. The bot is asked what it would do through
-- `advisor`.
exchange :: (Stack.HasCallStack) => Catalog.Catalog InvalidCorpus.InvalidCorpus -> Browser.Page Screen.Event -> Advisor -> IORef.IORef Seat.Seat -> (Web.Question.Away -> Maybe PlayerView.PlayerView -> IO Leave) -> (PlayerId.PlayerId -> IO ()) -> Protocol.Exchange IO
exchange catalog page advisor seatRef leave concede request =
  let -- The taps made while the seat watched, handled as then (Seat.heed).
      heedWatched = Browser.flush page >>= heedTaps catalog page seatRef leave concede
      untilReady = Browser.next page >>= \(event, _) -> Monad.unless (event == Screen.MkQuestion Web.Question.MkReady) untilReady
      -- The screen last drawn carried onto the request (Web.Question.replaced).
      answer pending = do
        state <- IORef.readIORef seatRef
        held <- Browser.printed page
        let start = maybe Web.Question.blank {Web.Question.selected = Web.Question.initial pending} (\(old, screen) -> Web.Question.replaced old pending screen) (Seat.onScreen state)
        asking pending (Web.Question.selected start) (Seat.readOn held catalog pending state) (Web.Question.focus start) (Web.Question.query start)
      asking pending picked before focus typed = do
        state <- IORef.readIORef seatRef
        held <- Browser.printed page
        -- The printed texts may have come since it was read.
        let reading = Applicative.liftA2 (\r again -> again {Web.Card.choice = Web.Card.choice r}) before (before >>= \r -> Seat.readingOf held catalog pending (Web.Card.object r) (Web.Card.pinned r))
        shownClocks <- facesOf state
        stood <- standing advisor
        let asked = Question.seat (Request.question pending)
            texts = foldMap (Web.Card.written (Catalog.cardNamed catalog)) (Request.view pending)
            screen = Web.Question.MkScreen picked reading (Seat.loggedFor asked state) (Seat.freshOf asked state) focus (Seat.level state) texts (Seat.seatNamed asked state) shownClocks typed (Seat.hosting state) (Seat.goal state) (Seat.series state) (Seat.yieldsOf asked state) stood
        IORef.writeIORef seatRef state {Seat.onScreen = Just (Just pending, screen)}
        Browser.display page . fmap Screen.MkQuestion $ Web.Question.view (Seat.names state) pending screen
        -- Thought through, the question is drawn again, saying what of it.
        (event, value) <- if stood == Web.Question.MkThinking then (Screen.MkQuestion Web.Question.MkUnadvise, Text.empty) <$ ponder page advisor (Suggestion.worded (Seat.names state) texts pending) else Browser.next page
        case event of
          Screen.MkQuestion (Web.Question.MkRead object)
            | Just r <- Seat.readingOf held catalog pending object True -> askingPrinted page Screen.MkQuestion [Web.Question.MkRead object] >> asking pending picked (Just r) focus typed
          -- A preview shows only while no tapped sheet is open, and ends only
          -- itself, never the tapped sheet (the pointer leaving the tile for
          -- that sheet's scrim ends a preview).
          Screen.MkQuestion (Web.Question.MkPeek object)
            | maybe True (not . Web.Card.pinned) reading,
              Just r <- Seat.readingOf held catalog pending object False ->
                asking pending picked (Just r) focus typed
            | otherwise -> asking pending picked reading focus typed
          Screen.MkQuestion Web.Question.MkUnpeek
            | maybe False (not . Web.Card.pinned) reading -> asking pending picked Nothing focus typed
            | otherwise -> asking pending picked reading focus typed
          Screen.MkQuestion Web.Question.MkPrintedTexts -> asking pending picked reading focus typed
          Screen.MkQuestion (Web.Question.MkSwitch v) -> askingPrinted page Screen.MkQuestion [Web.Question.MkSwitch v] >> asking pending picked (fmap (\r -> r {Web.Card.choice = Just v}) reading) focus typed
          Screen.MkQuestion Web.Question.MkAdvise -> becomes advisor Web.Question.MkThinking >> asking pending picked before focus typed
          Screen.MkQuestion Web.Question.MkUnadvise -> asking pending picked before focus typed
          Screen.MkQuestion Web.Question.MkDispute -> do
            case stood of
              Web.Question.MkAdvised said wrong -> becomes advisor (Web.Question.MkAdvised said (not wrong))
              _ -> pure ()
            asking pending picked before focus typed
          -- The home screen or the table's runs here, the question waiting;
          -- giving the game up unwinds it (game).
          Screen.MkQuestion (Web.Question.MkAway away) -> do
            left <- leave away (Request.view pending)
            case left of
              MkResume -> asking pending picked reading focus typed
              MkAbandon -> Exception.Extra.throw Abandoned.MkAbandonedGame
          Screen.MkQuestion e -> case Web.Question.step (Seat.names state) pending picked e value of
            Web.Question.MkReplied answered -> do
              -- The card read closes, its action likely the answer.
              IORef.modifyIORef' seatRef (Seat.reread Nothing)
              Monad.when (e == Web.Question.MkAuto) . IORef.modifyIORef' seatRef $ \s -> s {Seat.paying = Map.insert asked pending (Seat.paying s)}
              case e of
                Web.Question.MkSkip stop -> IORef.modifyIORef' seatRef $ \s -> s {Seat.skipping = Map.insert asked stop (Seat.skipping s)}
                Web.Question.MkYielding seat kept -> IORef.modifyIORef' seatRef (Seat.yields seat kept)
                _ -> pure ()
              pure (Just answered)
            Web.Question.MkConceded -> do
              concedeAtOnce seatRef concede asked
              -- A guest's, which the host is told: it says what comes next
              -- (Browser.heeding), and nothing here is answered meanwhile.
              Browser.display page (message [Text.pack "You concede\x2026"])
              Monad.forever (Browser.next page)
            -- A pick made from the card's sheet leaves the sheet open.
            Web.Question.MkPicking now -> do
              case e of
                Web.Question.MkLevel l -> IORef.modifyIORef' seatRef $ \st -> st {Seat.level = l}
                Web.Question.MkYielding seat kept -> IORef.modifyIORef' seatRef (Seat.yields seat kept)
                _ -> pure ()
              asking pending now (if isToggle e then reading else Nothing) (focusAfter e focus) (if e == Web.Question.MkFilter then value else typed)
            Web.Question.MkRefused problem -> asking pending {Request.problem = Just problem} picked Nothing focus typed
          _ -> asking pending picked reading focus typed
      focusAfter e focus = case e of
        Web.Question.MkFocus g -> if focus == Just g then Nothing else Just g
        Web.Question.MkClear -> Nothing
        _ -> focus
      isToggle e = case e of
        Web.Question.MkToggle _ _ -> True
        Web.Question.MkFocus _ -> True
        _ -> False
   in do
        fmap (fmap Right) $ do
          Foldable.for_ (Request.view request) $ IORef.modifyIORef' seatRef . Seat.witness
          IORef.modifyIORef' seatRef (Seat.keepAsked request)
          state <- IORef.readIORef seatRef
          let seat = Question.seat $ Request.question request
              auto = if Map.member seat (Seat.paying state) || Stops.paysMana (Seat.level state) then Web.Question.paying (Map.lookup seat (Seat.paying state)) request else Nothing
              kind = Question.kind $ Request.question request
              -- The seat's own stop (Web.Question.passesFor).
              (skipped, kept) = maybe (Nothing, Nothing) (\x -> Web.Question.passesFor x request) (Map.lookup seat (Seat.skipping state))
              -- Auto's source question, kept for the mana its source then makes.
              paid
                | Maybe.isNothing auto = Map.delete seat
                | kind == Text.pack "ChooseManaSource" = Map.insert seat request
                | otherwise = id
          -- Asked anything, the seat is still in this game: one it conceded was
          -- a subgame (CR 730.1a).
          IORef.writeIORef seatRef state {Seat.paying = paid (Seat.paying state), Seat.skipping = Map.alter (const kept) seat (Seat.skipping state), Seat.conceding = Set.delete seat (Seat.conceding state)}
          let -- The board as it stands, while the seat is not asked: redrawn only
              -- when what it shows changed, not at every pass of priority, and
              -- only while the screen faces the seat, or one the same person plays,
              -- else what it last showed stays.
              watch reply = do
                heedWatched
                Foldable.for_ (Request.view request) $ \shown -> do
                  now <- IORef.readIORef seatRef
                  held <- Browser.printed page
                  let seen = shown {PlayerView.priority = Nothing}
                      facingNow = if Web.Question.handsOver (Seat.yours now) (Seat.facing now) seat then Seat.facing now else Just seat
                  shownClocks <- facesOf now
                  Monad.when (Seat.watched now /= Just seen) . Foldable.for_ (Web.Question.watching (Seat.names now) facingNow [] (Set.member seat (Seat.conceding now)) request (Seat.watchedScreen (Catalog.cardNamed catalog) seat now shownClocks shown) {Web.Question.reading = Seat.readOn held catalog request now}) $ \board -> do
                    IORef.writeIORef seatRef now {Seat.watched = Just seen}
                    Browser.display page (fmap Screen.MkQuestion board)
                pure (Just reply)
          case (Seat.automatic request state, auto, skipped) of
            (Just reply, _, _) -> watch reply
            (_, Just reply, _) -> watch reply
            (_, _, Just reply) -> watch reply
            _ -> do
              Monad.when (Web.Question.handsOver (Seat.yours state) (Seat.facing state) seat) $ do
                Browser.display page . fmap Screen.MkQuestion $ Web.Question.handOff (Seat.names state) request
                untilReady
                -- What the last person read or picked is theirs.
                IORef.modifyIORef' seatRef $ \s -> s {Seat.onScreen = Nothing}
              IORef.modifyIORef' seatRef $ \s -> s {Seat.facing = Just seat}
              -- A tap made while the board was only being watched is handled as
              -- then (Seat.heed), else dropped.
              heedWatched
              -- The question replaces the watched board, which is drawn afresh after.
              IORef.modifyIORef' seatRef $ \st -> st {Seat.watched = Nothing}
              reply <- answer request
              IORef.modifyIORef' seatRef $ \s -> s {Seat.onScreen = fmap (\(_, screen) -> (Nothing, screen)) (Seat.onScreen s)}
              -- Only what the seat decided itself, so the log's new entries and
              -- a turn begun since (Web.Question.turnBegun) outlast a pass made
              -- for it.
              IORef.modifyIORef' seatRef $ \s -> s {Seat.decided = Map.insert seat (Seq.length (Seat.loggedFor seat s)) (Seat.decided s)}
              pure reply

-- | Asks the bot what it would do, its answer worded by `say`. Any tap but a
-- preview's stops it, that tap then the screen's to take.
ponder :: (Stack.HasCallStack) => Browser.Page Screen.Event -> Advisor -> (R.Reply -> Text.Text) -> IO ()
ponder page advisor say = do
  sinceRef <- IORef.newIORef =<< Clock.getMonotonicTime
  let previewed (event, _) = case event of
        Screen.MkQuestion (Web.Question.MkPeek _) -> Just ()
        Screen.MkQuestion Web.Question.MkUnpeek -> Just ()
        Screen.MkQuestion Web.Question.MkPrintedTexts -> Just ()
        _ -> Nothing
      resting = do
        now <- Clock.getMonotonicTime
        since <- IORef.readIORef sinceRef
        Monad.when (now - since >= Breath.breath) $ do
          IORef.writeIORef sinceRef now
          Monad.void (Browser.takeQueued page previewed)
          tapped <- Browser.pending page
          Monad.when tapped (Exception.Extra.throw Interrupted.MkInterrupted)
  answered <- Exception.handle (\Interrupted.MkInterrupted -> pure Nothing) (Just <$> consult advisor resting)
  becomes advisor (maybe Web.Question.MkOffered (either Web.Question.MkUnadvised (\reply -> Web.Question.MkAdvised (say reply) False)) answered)

-- | Asks for the printed texts where one of these may show one
-- (Web.Question.showsPrinted;
-- Browser.askPrinted), their coming told by the screen's own event.
askingPrinted :: Browser.Page Screen.Event -> (Web.Question.Event -> Screen.Event) -> [Web.Question.Event] -> IO ()
askingPrinted page wrapped events = Monad.when (Foldable.any Web.Question.showsPrinted events) (Browser.askPrinted page (wrapped Web.Question.MkPrintedTexts))

-- | Seat `seat` conceding (Web.Question.MkConceded),
-- kept among those that conceded, then given to `concede`.
concedeAtOnce :: IORef.IORef Seat.Seat -> (PlayerId.PlayerId -> IO a) -> PlayerId.PlayerId -> IO a
concedeAtOnce seatRef concede seat = do
  IORef.modifyIORef' seatRef $ \s -> s {Seat.conceding = Set.insert seat (Seat.conceding s)}
  concede seat

-- | Every timed seat's clock as it reads now.
facesOf :: Seat.Seat -> IO [Web.Clock.Face]
facesOf state = do
  at <- Clock.getMonotonicTime
  (epoch, _) <- Browser.clock
  pure (Web.Clock.faces at epoch (Seat.clocks state))

-- | Runs `decide`, waiting on another browser's seat, the page meanwhile
-- live: drawn, and each tap handled (watcher, onlooking), then drawn again.
awaiting :: Browser.Page Screen.Event -> (IO (), (Screen.Event, Text.Text) -> IO ()) -> IO a -> IO a
awaiting page (draw, tap) decide = draw >> Browser.meanwhile page (\event -> tap event >> draw) decide

-- | The page showing a table watched from no seat, drawn and taking a tap
-- (Parun.Web.Spectator), its state changed and read through `held`: a card
-- tapped there shows its text through `catalog`, a level its host chooses is
-- given to `relevelled`, and the menu leaves for the home screen through
-- `leave`, giving the game up unwinding it.
onlooking :: (Stack.HasCallStack) => Catalog.Catalog InvalidCorpus.InvalidCorpus -> Browser.Page Screen.Event -> ((Spectator.Spectator -> Spectator.Spectator) -> IO (), IO (Maybe Spectator.Spectator)) -> (Viewpoint.Viewpoint -> IO ()) -> (Web.Question.Away -> Maybe PlayerView.PlayerView -> IO Leave) -> (IO (), (Screen.Event, Text.Text) -> IO ())
onlooking catalog page (change, held) relevelled leave =
  let readingOf = (\texts -> Spectator.readingOf texts catalog) <$> Browser.printed page
      draw = do
        -- The printed texts may have come since the card was read.
        reading <- readingOf
        change (Spectator.reread reading)
        at <- Clock.getMonotonicTime
        (epoch, _) <- Browser.clock
        held >>= Foldable.traverse_ (\state -> Browser.display page (fmap Screen.MkSpectator (Spectator.view (foldMap (Web.Card.written (Catalog.cardNamed catalog)) (Spectator.board state)) (Web.Clock.faces at epoch (Spectator.clocks state)) state)))
      tap (tapped, _) = case tapped of
        Screen.MkSpectator (Spectator.MkTable (Web.Question.MkAway away)) -> do
          left <- held >>= leave away . (>>= Spectator.board)
          Monad.when (left == MkAbandon) (Exception.Extra.throw Abandoned.MkAbandonedGame)
        Screen.MkSpectator event -> do
          askingPrinted
            page
            (Screen.MkSpectator . Spectator.MkTable)
            ( do
                Spectator.MkTable e <- [event]
                pure e
            )
          reading <- readingOf
          before <- fmap Spectator.level <$> held
          change (Spectator.update reading event)
          after <- fmap Spectator.level <$> held
          Monad.when (after /= before) (Foldable.traverse_ relevelled after)
        _ -> pure ()
   in (draw, tap)

-- | The page while the game waits on others, drawn and taking a tap: the board
-- the seat the screen faces sees (Seat.current), `deciders` naming the seats
-- the game waits on. A card tapped there shows its text through `catalog`, kept
-- as the screen last drawn's (Seat.reread), an auto-pass level tapped is kept,
-- the menu leaves for the home screen through `leave`, and a concession is
-- given to `concede` at once.
watcher :: (Stack.HasCallStack) => Catalog.Catalog InvalidCorpus.InvalidCorpus -> Browser.Page Screen.Event -> IORef.IORef Seat.Seat -> (Web.Question.Away -> Maybe PlayerView.PlayerView -> IO Leave) -> (PlayerId.PlayerId -> IO ()) -> (Seat.Seat -> [PlayerId.PlayerId]) -> (IO (), (Screen.Event, Text.Text) -> IO ())
watcher catalog page seatRef leave concede deciders =
  let draw = do
        state <- IORef.readIORef seatRef
        held <- Browser.printed page
        shownClocks <- facesOf state
        -- The board watched next is drawn afresh, over this one; its log
        -- is read.
        IORef.writeIORef seatRef (maybe id Seat.witness (Seat.current state >>= Request.view) state) {Seat.watched = Nothing}
        let board = do
              request <- Seat.current state
              shown <- Request.view request
              Web.Question.watching (Seat.names state) (Seat.facing state) (deciders state) (Foldable.any (\x -> Set.member x (Seat.conceding state)) (Seat.facing state)) request (Seat.watchedScreen (Catalog.cardNamed catalog) (Question.seat (Request.question request)) state shownClocks shown) {Web.Question.reading = Seat.readOn held catalog request state}
        Browser.display page (maybe (message [Text.pack (Web.Question.waitingOn (Seat.names state) (deciders state))]) (fmap Screen.MkQuestion) board)
      tap (event, _) = heedTaps catalog page seatRef leave concede [event]
   in (draw, tap)

-- | Taps made while the board was only watched, handled (Seat.heed): a
-- concession given to `concede` at once, and the home screen run through
-- `leave`, the game's channels held for it, giving the game up unwinding it
-- (game).
heedTaps :: (Stack.HasCallStack) => Catalog.Catalog InvalidCorpus.InvalidCorpus -> Browser.Page Screen.Event -> IORef.IORef Seat.Seat -> (Web.Question.Away -> Maybe PlayerView.PlayerView -> IO Leave) -> (PlayerId.PlayerId -> IO a) -> [Screen.Event] -> IO ()
heedTaps catalog page seatRef leave concede events = do
  let asked' = do
        Screen.MkQuestion e <- events
        pure e
  askingPrinted page Screen.MkQuestion asked'
  held <- Browser.printed page
  (after, asks) <-
    Seat.heed held catalog asked'
      <$> IORef.readIORef seatRef
  IORef.writeIORef seatRef after
  Foldable.for_ asks $ \asked -> case asked of
    Seat.MkConcedes seat -> Monad.void (concede seat)
    Seat.MkGoes away -> do
      left <- leave away (Seat.current after >>= Request.view)
      -- The screen left covered the board, which is drawn afresh.
      IORef.modifyIORef' seatRef (\s -> s {Seat.watched = Nothing})
      Monad.when (left == MkAbandon) (Exception.Extra.throw Abandoned.MkAbandonedGame)

-- | While the engine works, at every prompt and at each step of a search
-- bot's search (Search.search's breathe), the page given a turn once it is
-- due one (Breath.due): drawn (`waitingPage`) the first time it is due
-- waiting on a search bot (Breath.waiting), or at each turn where it
-- `watches` from no seat, so the game is seen to move; each tap taken
-- handled as while another browser's seat decides, and each guest heard
-- (Browser.hearNow).
breathing :: Browser.Page Screen.Event -> ((Seat.Seat -> [PlayerId.PlayerId]) -> (IO (), (Screen.Event, Text.Text) -> IO ())) -> Bool -> IORef.IORef Breath.Breath -> IO ()
breathing page waitingPage watches breathRef = do
  now <- Clock.getMonotonicTime
  b <- IORef.readIORef breathRef
  Monad.when (Breath.due now b) $ do
    IORef.writeIORef breathRef (Breath.taken now b)
    let (draw, tap) = waitingPage (const (Maybe.maybeToList (Breath.deciding b)))
    Browser.pause
    Browser.hearNow page
    Monad.when (watches || Breath.waiting now b) draw
    -- A tap shows the page busy until it is drawn again.
    Browser.drain page (\event -> tap event >> draw)

message :: [Text.Text] -> Html.Html msg
message said = Element.el "main" ["message"] [] (fmap (\t -> Element.el "p" [] [] [Html.text t]) said)

-- | While the registry builds and the game deals: the match-up, each seat's
-- deck by its name and list, and a spinner.
starting :: NonEmpty.NonEmpty (Text.Text, Text.Text) -> Html.Html msg
starting decks =
  Element.el
    "main"
    ["message", "starting"]
    []
    [ Element.el "div" ["spinner"] [Element.attr "aria-hidden" (Text.pack "true")] [],
      Element.el "p" [] [] [Element.string "Shuffling up\x2026"],
      Element.el "p" ["matchup-line"] [] (List.intersperse (Element.el "span" ["versus"] [] [Element.string " vs "]) (fmap (\deck -> Html.text (DeckBrowser.label (DeckBrowser.titleIn deck) (fst deck))) (NonEmpty.toList decks)))
    ]
