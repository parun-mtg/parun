{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}

-- | `parun play`: a game whose seats are each the search bot or, with --json,
-- a program speaking the line protocol on standard input and output.
module Parun.Play.Command where

import qualified Control.Exception as Exception
import qualified Control.Monad.Trans.Except as Except
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.ByteString as ByteString
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.IORef as IORef
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Text.Encoding as Encoding
import qualified Data.Text.IO as TextIO
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Codec.Scenario as Codec.Scenario
import qualified Parun.CommandLine as CommandLine
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.AskedOf as AskedOf
import qualified Parun.Engine.Commander.Designation as Designation
import qualified Parun.Engine.Driver as Driver
import qualified Parun.Engine.Game as Engine.Game
import qualified Parun.Engine.Restart as Restart
import qualified Parun.Exceptions.Conceded as Conceded
import qualified Parun.Exceptions.Leaving as Leaving
import qualified Parun.Extra.Clock as Clock
import qualified Parun.Extra.Encoding as Encoding.Extra
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Natural as Natural
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Legality as Legality
import qualified Parun.Play.Command.Config as Config
import qualified Parun.Play.Command.Flag as Flag
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Generator as Generator
import qualified Parun.Play.Key as Key
import qualified Parun.Play.Limited as Limited
import qualified Parun.Play.Opponent as Opponent
import qualified Parun.Play.Protocol as Protocol
import qualified Parun.Play.Record as Record
import qualified Parun.Play.Search as Search
import qualified Parun.Play.Search.Aim as Aim
import qualified Parun.Play.Search.Contest as Contest
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Play.Wording as Wording
import qualified Parun.Registry as Registry
import qualified Parun.Scenario as Scenario.Runner
import qualified Parun.Scenario.Puzzle as Puzzle
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Entrant as Entrant
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Format as Format
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Goal as Goal
import qualified Parun.Types.GraveyardOrder as GraveyardOrder
import qualified Parun.Types.Key as Key.Type
import qualified Parun.Types.Label as Label
import qualified Parun.Types.Legality as Legality.Type
import qualified Parun.Types.LegalityTable as LegalityTable
import qualified Parun.Types.Observer as Observer
import qualified Parun.Types.Pilot as Pilot
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Program as Program
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Request as Request
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Scenario as Scenario
import qualified Parun.Types.Sitting as Sitting
import qualified Parun.Types.Start as Start
import qualified Parun.Types.Timed as Timed
import qualified Parun.Types.TypeLine as TypeLine
import qualified System.Exit as Exit
import qualified System.IO as IO
import qualified Text.Read as Read

main :: (Stack.HasCallStack) => [String] -> IO ()
main arguments = do
  config <- CommandLine.configured Flag.usage Config.help (Flag.fromArguments arguments >>= uncurry Config.fromFlags >>= CommandLine.withData Config.help Config.dataRoot)
  Foldable.for_ (NonEmpty.nonEmpty (Config.decks config)) $ \paths -> do
    let options = Config.options config
        dataRoot = Config.dataRoot config
    registry <- Registry.loadDefault dataRoot
    lists <- traverse (orExit . load registry) paths
    format <- orExit (settle dataRoot GameSettings.plain (PlayOptions.format options) (NonEmpty.toList (NonEmpty.zip paths lists)))
    prior <- priorOf dataRoot registry options format
    play (Protocol.overLines exchange) options prior registry GameSettings.plain {GameSettings.format = format} (fmap DeckList.deck lists)

-- | A deck list file with no bad line, as `parun deck` reads it; or every
-- problem with it.
load :: Registry.Registry Identity.Identity -> FilePath -> IO (Either [Text.Text] DeckList.Listed)
load registry path = do
  bytes <- ByteString.readFile path
  pure $ case Encoding.Extra.decodeUtf8 bytes of
    Left problem -> Left [Text.pack (path <> ": ") <> problem]
    Right contents -> loadText registry path contents

-- | A deck list's text with no bad line, as 'load' reads a file, its
-- problems labelled `label`, a name no card has with the registry's nearest
-- (DeckList.nearest); or every problem with it.
loadText :: Registry.Registry Identity.Identity -> FilePath -> Text.Text -> Either [Text.Text] DeckList.Listed
loadText registry label contents =
  let near = DeckList.nearest (either (const []) (fmap (CardName.MkCardName . DeckList.written)) (Identity.runIdentity (Registry.cards registry)))
   in case Identity.runIdentity (DeckList.parse registry contents) of
        Left corpus -> Left [Text.pack (Exception.displayException corpus)]
        Right listed -> case DeckList.sound listed of
          Left problems -> Left (fmap (\p -> Text.pack (label <> ": ") <> DeckList.explain near p) problems)
          Right _ -> Right listed

-- | Every problem with a deck list's text, unlabelled, as a panel it is
-- pasted into shows them: a bad line, or a breach of the format its header
-- names ('settle'), among the data directory's formats; none for a deck that
-- can start a game.
check :: DataRoot.DataRoot -> Registry.Registry Identity.Identity -> Text.Text -> IO [Text.Text]
check dataRoot registry contents =
  let label = "deck"
   in fmap (unlabelled label) <$> case loadText registry label contents of
        Left problems -> pure problems
        Right listed -> Either.fromLeft [] <$> settle dataRoot GameSettings.plain Nothing [(label, listed)]

-- | A problem without the label 'loadText' or 'settle' put before it.
unlabelled :: FilePath -> Text.Text -> Text.Text
unlabelled label problem = Maybe.fromMaybe problem (Text.stripPrefix (Text.pack (label <> ": ")) problem)

-- | The format a game between these lists is under, by name: the one asked for,
-- else the one their headers name, checking every deck against it; or why the
-- game can't start, which it can't when two headers name different formats and
-- none is asked for (see
-- docs/decisions/the-format-of-a-game-whose-lists-headers-disagree.md). The
-- decks are judged for a game with `settings`' options (CR 800.2); its format
-- is the one found among the data directory's.
settle :: DataRoot.DataRoot -> GameSettings.GameSettings -> Maybe Text.Text -> [(FilePath, DeckList.Listed)] -> IO (Either [Text.Text] (Maybe Format.Format))
settle dataRoot = settleBy (Legality.named dataRoot) dataRoot

-- | 'settle', each format's check found by `lookUp`, as Parun.Legality.assess
-- takes it.
settleBy :: (Text.Text -> IO (Either Text.Text Legality.Checker)) -> DataRoot.DataRoot -> GameSettings.GameSettings -> Maybe Text.Text -> [(FilePath, DeckList.Listed)] -> IO (Either [Text.Text] (Maybe Format.Format))
settleBy lookUp dataRoot settings asked lists = case gameFormat asked lists of
  Left problem -> pure (Left [problem])
  Right name -> do
    violations <- refusals lookUp settings name lists
    if Foldable.null violations
      then fmap (maybe (Right Nothing) (Bifunctor.bimap pure Just)) (traverse (Legality.shipped dataRoot) name)
      else pure (Left violations)

-- | The name of the format a game between these lists is under: the one asked
-- for, else the one their headers name; or why there is none.
gameFormat :: Maybe Text.Text -> [(FilePath, DeckList.Listed)] -> Either Text.Text (Maybe Text.Text)
gameFormat asked lists =
  let headers = do
        (path, listed) <- lists
        Just (_, name) <- [DeckList.format listed]
        pure (path, name)
   in case (asked, headers) of
        (Just _, _) -> Right asked
        (Nothing, []) -> Right Nothing
        (Nothing, (_, named) : rest)
          | Foldable.all ((== named) . snd) rest -> Right (Just named)
          | otherwise -> Left (Text.intercalate (Text.pack ", ") (fmap (\(path, name) -> Text.pack (path <> " names ") <> name) headers) <> Text.pack "; name one with --format")

-- | Why the game can't start: a list's header names a format other than the
-- one asked for, or its deck breaks the rules or pool of the format asked for
-- or its header names, in a game with `settings`' options, naming every
-- violation of every deck as `parun deck` does; and, under a format, every
-- violation of the rules a game states of its decks together
-- (Parun.Legality.checkGame).
refusals :: (Text.Text -> IO (Either Text.Text Legality.Checker)) -> GameSettings.GameSettings -> Maybe Text.Text -> [(FilePath, DeckList.Listed)] -> IO [Text.Text]
refusals lookUp settings format lists = do
  reports <- traverse (\(path, listed) -> fmap (fmap (Text.pack (path <> ": ") <>) . snd) (Legality.report lookUp settings format Nothing listed)) lists
  let together = if Maybe.isJust format then fmap Legality.explain (Legality.checkGame settings (fmap (DeckList.deck . snd) lists)) else []
  pure (Foldable.concat reports <> together)

-- | How `parun play`'s search bot deals what it cannot see: as 'inferring'
-- says, else from the game's `format`'s pool (Sample.pooled), since outside
-- tournament play an opponent's list is not known.
priorOf :: DataRoot.DataRoot -> Registry.Registry Identity.Identity -> PlayOptions.PlayOptions -> Maybe Format.Format -> IO Sample.Prior
priorOf dataRoot registry options format = Maybe.fromMaybe (poolIn dataRoot registry format) (inferring dataRoot registry (PlayOptions.meta options) (PlayOptions.pool options))

-- | The search bot dealing from the decks of the meta file at `meta`
-- (Sample.inferred), else from the pool of the format named `pool`
-- (Sample.pooled), the data directory's; Nothing when neither is given.
inferring :: DataRoot.DataRoot -> Registry.Registry Identity.Identity -> Maybe FilePath -> Maybe Text.Text -> Maybe (IO Sample.Prior)
inferring dataRoot registry meta pool = case (meta, pool) of
  (Just path, _) -> Just (Sample.inferred (foldMap (concealableAmong . fmap Just) (Identity.runIdentity (Registry.cards registry))) . fmap (fmap (DeckList.deck . snd)) <$> loadMeta registry path)
  (Nothing, Just name) -> Just (poolIn dataRoot registry . Just =<< orExit (fmap (Bifunctor.first pure) (Legality.shipped dataRoot name)))
  (Nothing, Nothing) -> Nothing

-- | The search bot dealing from `format`'s pool among the registry's cards,
-- by the data directory's legality table ('pooled'); or the problem on
-- standard error and a failed exit.
poolIn :: DataRoot.DataRoot -> Registry.Registry Identity.Identity -> Maybe Format.Format -> IO Sample.Prior
poolIn dataRoot registry format = do
  cards <- orExit (pure (Bifunctor.bimap (pure . Text.pack . Exception.displayException) (fmap Right) (Identity.runIdentity (Registry.cards registry))))
  orExit (pooled (Registry.loadLegalities (Registry.legalitiesPath dataRoot)) format cards)

-- | The search bot dealing from `format`'s pool among `cards` ('poolOf'), or
-- why it can't: the table unread, or no card in the pool.
pooled :: IO (Either Text.Text LegalityTable.LegalityTable) -> Maybe Format.Format -> [Either Text.Text Card.Card] -> IO (Either [Text.Text] Sample.Prior)
pooled table format cards = fmap (>>= maybe (Left [Text.pack "no card in the pool"]) Right . Sample.pooled (concealableAmong (fmap (either (const Nothing) Just) cards))) (poolOf table format cards)

-- | Each of `cards` that may lie face down in a command zone, a conspiracy with a
-- hidden agenda (CR 702.106a) or one that can be a commander by itself (CR
-- 903.3), in a format's pool or not: one face down in a game is there whatever
-- the pool says. Reads every card, once a game has one.
concealableAmong :: [Maybe Card.Card] -> [Printing.Printing]
concealableAmong =
  let concealable printing = Maybe.isJust (Sample.agendaNames printing) || Designation.soleCommander GameSettings.plain printing
   in filter concealable . fmap Printing.ofCard . filter (not . Card.synthetic) . Maybe.catMaybes

-- | Each of `cards` as a candidate of `format`'s pool (Sample.pooled): its
-- printing if it is in the pool, else Nothing, read only once asked. The pool
-- is the cards of the Oracle card reference legal or restricted in the
-- format's pool, every one where it has none or there is no format, but those
-- no deck holds: a nontraditional card (CR 108.2a), Attractions and
-- Contraptions among them (Engine.Game.isNontraditional), and a conspiracy
-- (CR 315.3). `table`, the legality table, is read only for a pool.
poolOf :: IO (Either Text.Text LegalityTable.LegalityTable) -> Maybe Format.Format -> [Either Text.Text Card.Card] -> IO (Either [Text.Text] (Seq.Seq (Maybe Printing.Printing)))
poolOf table format cards = do
  standing <- case Format.pool =<< format of
    Nothing -> pure (Right (const True))
    Just key -> fmap (fmap (\t card -> Foldable.elem (Legality.poolStanding t key (Printing.ofCard card)) [Just (Just Legality.Type.Legal), Just (Just Legality.Type.Restricted)])) table
  let library card = not (Card.synthetic card) && not (Engine.Game.isNontraditional card) && Foldable.all (Set.notMember CardType.Conspiracy . TypeLine.types . Face.typeLine) (Card.faces card)
      candidate legal = either (const Nothing) (\card -> if library card && legal card then Just (Printing.ofCard card) else Nothing)
  pure (either (Left . pure) (\legal -> Right (Seq.fromList (fmap (candidate legal) cards))) standing)

-- | `parun play`'s game ('game'), its result said, its seed drawn where none
-- is given and said, and its scenario saved where asked.
play :: (Stack.HasCallStack) => Protocol.Exchange IO -> PlayOptions.PlayOptions -> Sample.Prior -> Registry.Registry Identity.Identity -> GameSettings.GameSettings -> NonEmpty.NonEmpty Deck.Deck -> IO ()
play send options prior registry settings decks = do
  IO.hSetBuffering IO.stdout IO.LineBuffering
  seed <- maybe Key.fresh pure (PlayOptions.seed options)
  (outcome, recorded) <- game (TextIO.hPutStrLn IO.stderr) (Text.pack "parun play") send (pure Nothing) (const (pure ())) [] (pure ()) (pure options) prior registry settings decks seed
  Foldable.for_ (PlayOptions.save options) (\x -> save x recorded)
  case outcome of
    Right (result, _) -> (if PlayOptions.json options then TextIO.hPutStrLn IO.stderr else TextIO.putStrLn) (Wording.result Wording.unnamed Nothing result)
    Left reason -> TextIO.hPutStrLn IO.stderr (Text.pack "Stopped: " <> reason <> Text.pack ".")
  TextIO.hPutStrLn IO.stderr (Text.pack "Seed " <> Key.toHex seed <> Text.pack ".")

-- | A game played with `client` among the decks, seat 1's first, who plays
-- first told through `report` and logged, under `settings`' options and
-- format (CR 800.2, 100.2), from the generator keyed by `seed`: its result
-- and final state, or why it stopped first (Game.run), and the scenario it
-- replays as, up to where it stopped, naming who played each seat ('pilots').
--
-- With --json, each line protocol request goes out through `send` and its reply
-- comes back. Each bot seat deals what it cannot see by `prior`, and its answer
-- is taken from `stored` while it has one, and otherwise given to `kept`
-- ('answerer'), its search waiting on `breathe` at each step and timed by
-- 'timed' at the think limit. `watchers` see every prompt too. `playing` reads
-- the options as they stand, whose bots alone may change during the game
-- ('answerer').
game :: (Text.Text -> IO ()) -> Text.Text -> Protocol.Exchange IO -> IO (Maybe R.Reply) -> (R.Reply -> IO ()) -> [Observer.Observer (Game.Play IO)] -> IO () -> IO PlayOptions.PlayOptions -> Sample.Prior -> Registry.Registry Identity.Identity -> GameSettings.GameSettings -> NonEmpty.NonEmpty Deck.Deck -> Key.Type.Key -> IO (Either Text.Text (Result.Result, GameState.GameState), Scenario.Scenario)
game report client send stored kept watchers breathe playing prior registry settings decks seed = do
  options <- playing
  let reference :: Registry.Registry IO
      reference = Registry.hoist (pure . Identity.runIdentity) registry
  let count = Natural.length decks
      numbers = NonEmpty.zipWith const (NonEmpty.iterate (+ 1) 1) decks
      ask chooser among = Exception.handle (\(Leaving.MkLeaving _) -> pure (Left ())) . fmap (Right . fmap ((+ 1) . PlayerId.unwrap)) $ Protocol.playOrDraw (untilBots playing send) (idOf chooser) (fmap idOf among)
  (starter, generator) <- State.runStateT (Game.starter report ask numbers playing) (Generator.fromKey seed)
  let orders = Map.fromList (fmap (\n -> (idOf n, GraveyardOrder.Matters)) (Set.toList (PlayOptions.arrangesGraveyard options)))
      record = saved registry (Text.pack "Played with " <> client <> Text.pack ", seed " <> Key.toHex seed <> Text.pack ".") settings orders (starter >>= fmap idOf . snd)
      sat = Record.seated (pilots count options)
  case starter of
    -- No seat chose who plays first: the game never began.
    Nothing -> pure (Left (Text.pack "end of input"), record (seated 1 decks) sat Seq.empty)
    Just (first, picked) -> do
      memories <- IORef.newIORef Map.empty
      aims <- IORef.newIORef Map.empty
      -- The options as the last answer was given under: read again here, a
      -- seat due to be handed over would be before its time.
      answeredUnder <- IORef.newIORef options
      let matchup = seated first (fmap (Identity.runIdentity . Limited.stocked registry (GameSettings.format settings)) decks)
          seats = Map.fromList (fmap (\n -> (idOf n, answerer reference send stored kept (IORef.readIORef memories) (Aim.keptBy (IORef.readIORef aims) (IORef.modifyIORef' aims) (idOf n)) breathe (timed (PlayOptions.thinkLimit options)) noting prior n)) (NonEmpty.toList numbers))
          noting = playing >>= \now -> now <$ IORef.writeIORef answeredUnder now
      entries <- IORef.newIORef Seq.empty
      sittings <- IORef.newIORef sat
      -- The game and depth the pending prompt was asked at.
      pending <- IORef.newIORef Nothing
      let enter entry = do
            now <- IORef.readIORef answeredUnder
            before <- IORef.readIORef entries
            IORef.modifyIORef' sittings (Record.reseated (Natural.length before) (pilots count now))
            IORef.writeIORef entries $! before |> entry
          observers = [Record.recording (labels count) (Game.underneath . enter), Sample.remembering (IORef.modifyIORef' memories), asking (\_ gs depth -> Game.underneath (IORef.writeIORef pending (Just (gs, depth))))] <> watchers
          interrupted e@(Exception.ExceptionWithContext _ inner) = case inner of
            Exception.UserInterrupt -> pure (Left (Text.pack "interrupted"))
            _ -> Exception.rethrowIO e
          leftAt gs depth pid = enter (Record.conceding (labels count) gs depth pid)
          noted :: Asked.Asked GameState.GameState r -> PlayerId.PlayerId -> IO ()
          noted asked = leftAt (Asked.game asked) (Protocol.depthOf asked)
          conceded (Conceded.MkConceded n) = do
            let pid = PlayerId.MkPlayerId n
            asked <- IORef.readIORef pending
            Foldable.for_ asked $ \(gs, depth) -> leftAt gs depth pid
            pure (Left (Text.pack "conceded"))
      outcome <- Exception.catches (Game.run (rewinding noted leavingIO) reference settings (PlayOptions.limits options) observers seats generator orders (fmap idOf picked) matchup) [Exception.Handler interrupted, Exception.Handler conceded]
      timeline <- IORef.readIORef entries
      played <- IORef.readIORef sittings
      pure (outcome, record matchup played timeline)

-- | The scenario played on from its stop at `at` (Scenario.branch), past
-- the timeline's end no further than its end, from the generator keyed by
-- `seed`, every later question put to the seats as 'game' puts them: its
-- result and final state, or why it stopped first: the scenario failing
-- before the stop, the game running out of steps first, or a concession
-- that decides it (Conceded.MkConceded). It stops too once `goal`, if any, is
-- met or failed (Puzzle.judge), the result Nothing if the game had none.
branch :: Protocol.Exchange IO -> IO (Maybe R.Reply) -> (R.Reply -> IO ()) -> [Observer.Observer (Game.Play IO)] -> IO () -> IO PlayOptions.PlayOptions -> Sample.Prior -> Registry.Registry Identity.Identity -> Maybe Goal.Goal -> Scenario.Scenario -> Natural.Type.Natural -> Key.Type.Key -> IO (Either Text.Text (Maybe Result.Result, GameState.GameState))
branch send stored kept watchers breathe playing prior registry goal scenario at seed = do
  options <- playing
  let reference :: Registry.Registry IO
      reference = Registry.hoist (pure . Identity.runIdentity) registry
  memories <- IORef.newIORef Map.empty
  aims <- IORef.newIORef Map.empty
  let seats = Map.fromList (fmap (\n -> (idOf n, answerer reference send stored kept (IORef.readIORef memories) (Aim.keptBy (IORef.readIORef aims) (IORef.modifyIORef' aims) (idOf n)) breathe (timed (PlayOptions.thinkLimit options)) playing prior n)) [1 .. Natural.length (Scenario.Runner.seatsOf scenario)])
      observers = Sample.remembering (IORef.modifyIORef' memories) : watchers
      onward = Answerer.MkAnswerer (Driver.ask observers (Game.consulting reference seats))
      stop = min (Natural.length (Scenario.timeline scenario)) at
      decided gs = Maybe.isJust (goal >>= \x -> Puzzle.judge x Puzzle.solver gs)
      conceded (Conceded.MkConceded _) = pure (Left (Text.pack "conceded"))
  outcome <- Exception.catch (Game.playing (Generator.fromKey seed) (Scenario.Runner.branch (playCatching leavingIO) (Game.reference reference) stop decided onward scenario)) conceded
  pure $ case outcome of
    Left reason -> Left reason
    Right (Left failure) -> Left (Text.pack "the scenario failed before the position: " <> Scenario.Runner.render failure)
    Right (Right gs)
      | Maybe.isJust (GameState.result gs) || decided gs -> Right (GameState.result gs, gs)
      | otherwise -> Left (Text.pack "the game ran out of steps")

-- | Each prompt answered once, but for a seat leaving, which `catchLeaving`
-- catches (Leaving.MkLeaving in IO). At a priority, it is asked again the
-- concession question asked of it just before (Engine.priorityDecision asks
-- every still-playing seat's right before each priority), in the main game or a
-- subgame (CR 730.1a), whose program is the main game's suspended
-- (Engine.playSubgame), the game standing still since, so leaving then is
-- leaving as it was asked. At any other question a seat answers it leaves there
-- (Restart.leaving), `noted` told. Leaving at one of chance stops play.
rewinding :: (Monad m) => (forall r. Asked.Asked GameState.GameState r -> PlayerId.PlayerId -> m ()) -> (forall b. m b -> (PlayerId.PlayerId -> m b) -> m b) -> Driver.Fold (Game.Play m)
rewinding noted catchLeaving = Program.foldProgramResuming Restart.conceding (\pid asked again -> Restart.leaving pid asked again <$ Game.underneath (noted asked pid)) (playCatching catchLeaving) (const (Game.stop (Text.pack "a player left the game at a question of chance")))

-- | `run` moved on by the prompt `asked`: the seats asked concession
-- questions one after another, in order, up to the prompt
-- pending, and whether one other than those follows them. Leaving at that
-- prompt, a seat is asked its own again ('rewinding'), and each after it.
concessionRun :: Asked.Asked g r -> ([PlayerId.PlayerId], Bool) -> ([PlayerId.PlayerId], Bool)
concessionRun asked (run, closed) =
  let now = case Restart.conceding asked of
        Just pid -> if closed then [pid] else run <> [pid]
        Nothing -> if closed then [] else run
   in -- Evaluated at each prompt: put off, it would hold one run for each.
      seq now (now, Maybe.isNothing (Restart.conceding asked))

-- | A seat leaving caught in play, the generator as the play started.
playCatching :: (forall c. m c -> (PlayerId.PlayerId -> m c) -> m c) -> Game.Play m b -> (PlayerId.PlayerId -> Game.Play m b) -> Game.Play m b
playCatching catchLeaving = State.liftCatch (\run caught -> Except.ExceptT (catchLeaving (Except.runExceptT run) (Except.runExceptT . caught)))

-- | A seat leaving in IO (Leaving.MkLeaving), caught.
leavingIO :: IO b -> (PlayerId.PlayerId -> IO b) -> IO b
leavingIO act handler = Exception.catch act (\(Leaving.MkLeaving n) -> handler (PlayerId.MkPlayerId n))

-- | Each prompt's deciding seat, if it has one (AskedOf.deciderOf), given to
-- `asked` before it is answered, whoever answers it, with the game then and
-- its depth (Protocol.depthOf).
asking :: (Monad m) => (Maybe PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural -> m ()) -> Observer.Observer m
asking asked =
  Observer.MkObserver
    { Observer.before = \prompt -> asked (AskedOf.deciderOf (Asked.prompt prompt)) (Asked.game prompt) (Protocol.depthOf prompt),
      Observer.after = \_ _ -> pure ()
    }

-- | Who answers seat `n`, read from `playing`, the options as they stand, at
-- each prompt. The search bot, if it is a bot's: at its seat's budget and
-- weights, dealing what it cannot see by `prior`, remembering what its seat's
-- memory in `memories` holds, keeping its line in `aim`, waiting on `breathe`
-- at each step and timed by `clock` (Search.search), its answers taken from
-- `stored` and given to `kept` (Game.remembered). The goldfish, if it is the
-- goldfish's, its answers kept likewise. Otherwise `send`, a prompt pending
-- as the seat becomes a bot's ('untilBots') answered by the bot, which
-- RemoteSeatSpec's seat handed over proves.
answerer :: (Monad m) => Registry.Registry m -> Protocol.Exchange m -> m (Maybe R.Reply) -> (R.Reply -> m ()) -> m (Map.Map PlayerId.PlayerId Sample.Memory) -> Aim.Aim m -> m () -> Contest.Clock m -> m PlayOptions.PlayOptions -> Sample.Prior -> Natural.Type.Natural -> Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play m)
answerer registry send stored kept memories aim breathe clock playing prior n =
  let searching (budget, weights) = Game.remembered stored kept (Search.search registry budget weights prior (pure []) (Game.underneath (fmap (Map.findWithDefault Sample.blank (idOf n)) memories)) aim (Game.underneath breathe) clock)
      -- The seat's bot, or `other` where it has none now.
      orBot other = Answerer.MkAnswerer $ \asked -> do
        options <- Game.underneath playing
        Answerer.unwrap (maybe (other options) searching (Map.lookup n (PlayOptions.bots options))) asked
      person = Game.wired registry (orBot (const Game.unanswered)) (untilBots playing send)
   in orBot (\options -> if Set.member n (PlayOptions.goldfish options) then Game.remembered stored kept (Game.goldfish registry) else person)

-- | Who plays each of so many seats under these options, as 'answerer' reads
-- them.
pilots :: Natural.Type.Natural -> PlayOptions.PlayOptions -> Map.Map PlayerId.PlayerId Pilot.Pilot
pilots count options =
  let pilot n = case Map.lookup n (PlayOptions.bots options) of
        Just how -> Pilot.Search (Opponent.described how)
        Nothing
          | Set.member n (PlayOptions.goldfish options) -> Pilot.Goldfish
          | otherwise -> Pilot.Person
   in Map.fromList (fmap (\n -> (idOf n, pilot n)) [1 .. count])

-- | `send` until the seat asked is a bot's, `playing` reading the options as
-- they stand, its input then ended: a request it is asked again, a reply of
-- its own refused, is the bot's to answer.
untilBots :: (Monad m) => m PlayOptions.PlayOptions -> Protocol.Exchange m -> Protocol.Exchange m
untilBots playing send request = do
  options <- playing
  if Map.member (PlayerId.unwrap (Question.seat (Request.question request)) + 1) (PlayOptions.bots options) then pure Nothing else send request

-- | A decision's clock running out once `limit` milliseconds have passed
-- since it started; at 0, never.
timed :: Natural.Type.Natural -> Contest.Clock IO
timed limit
  | limit == 0 = Contest.unhurried
  | otherwise = do
      start <- Game.underneath Clock.getMonotonicTimeNSec
      pure (Game.underneath (fmap (\now -> toInteger (now - start) >= toInteger limit * 1000000) Clock.getMonotonicTimeNSec))

idOf :: Natural.Type.Natural -> PlayerId.PlayerId
idOf n = PlayerId.MkPlayerId (n - 1)

-- | Every seat with its deck, numbered from 1 in turn order, the seat
-- numbered `first` at the head, which plays first (Game.run).
seated :: Natural.Type.Natural -> NonEmpty.NonEmpty Deck.Deck -> NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck)
seated first decks =
  let numbered = NonEmpty.zip (NonEmpty.iterate (+ 1) (1 :: Natural.Type.Natural)) decks
      (before, from) = NonEmpty.break ((== first) . fst) numbered
   in fmap (Bifunctor.first idOf) (Maybe.fromMaybe numbered (NonEmpty.nonEmpty (from <> before)))

-- | The decks of the meta file at `path`, each with its share and its path as
-- the file names it, or exits saying why it holds none.
loadMeta :: Registry.Registry Identity.Identity -> FilePath -> IO (NonEmpty.NonEmpty (Natural.Type.Natural, (Text.Text, DeckList.Listed)))
loadMeta registry path = do
  meta <- orExit (readMeta path)
  traverse (\(share, name) -> (,) share . (,) name <$> orExit (load registry (relativeTo path (Text.unpack name)))) meta

-- | The meta file at `path`, or why it holds none.
readMeta :: FilePath -> IO (Either [Text.Text] (NonEmpty.NonEmpty (Natural.Type.Natural, Text.Text)))
readMeta path = do
  bytes <- ByteString.readFile path
  pure $ case Encoding.Extra.decodeUtf8 bytes of
    Left problem -> Left [Text.pack (path <> ": ") <> problem]
    Right contents -> case parseMeta contents of
      Left problems -> Left (fmap (Text.pack (path <> ": ") <>) problems)
      Right meta -> Right meta

-- | A meta file's decks, each with its share: one deck list's path a line,
-- after a share (a positive whole number) and a space, or alone for a share
-- of 1. A blank line and one starting `#` say nothing. Or every bad line.
parseMeta :: Text.Text -> Either [Text.Text] (NonEmpty.NonEmpty (Natural.Type.Natural, Text.Text))
parseMeta contents =
  let entry :: (Natural.Type.Natural, Text.Text) -> Either Text.Text (Maybe (Natural.Type.Natural, Text.Text))
      entry (number, line) =
        let stripped = Text.strip line
            (first, rest) = Text.break (== ' ') stripped
            path = Text.strip rest
         in case Read.readMaybe (Text.unpack first) of
              _ | Text.null stripped || Text.isPrefixOf (Text.pack "#") stripped -> Right Nothing
              Just 0 | not (Text.null path) -> Left (Text.pack ("line " <> show number <> ": a share of 0"))
              Just share | not (Text.null path) -> Right (Just (share, path))
              _ -> Right (Just (1, stripped))
      parsed :: ([Text.Text], [Maybe (Natural.Type.Natural, Text.Text)])
      parsed = Either.partitionEithers (fmap entry (zip [1 ..] (Text.lines contents)))
      (problems, entries) = parsed
   in case (problems, NonEmpty.nonEmpty (Maybe.catMaybes entries)) of
        ([], Just meta) -> Right meta
        ([], Nothing) -> Left [Text.pack "no deck"]
        _ -> Left problems

-- | `path` read from the directory holding `meta`, unless it is absolute.
relativeTo :: FilePath -> FilePath -> FilePath
relativeTo meta path = case (path, List.dropWhileEnd (/= '/') meta) of
  ('/' : _, _) -> path
  (_, directory) -> directory <> path

-- | Each of so many seats' label in a saved game.
labels :: Natural.Type.Natural -> Map.Map PlayerId.PlayerId Label.Label
labels count = Map.fromList (fmap (\n -> (idOf n, Label.MkLabel (Text.pack ("player" <> show n)))) [1 .. count])

-- | The seat a saved game names as picked at random to choose who played
-- first, if one was.
pickedIn :: Scenario.Scenario -> Maybe PlayerId.PlayerId
pickedIn scenario = case Scenario.start scenario of
  Start.FromDecks _ entrants _ (Just picked) -> PlayerId.MkPlayerId . Int.toNaturalSaturating <$> List.elemIndex picked (fmap Entrant.name (NonEmpty.toList entrants))
  _ -> Nothing

-- | The scenario a game played from this matchup under `settings`, each seat at
-- its graveyard order in `orders`, the seat `picked` at random to choose the
-- starting player named, if one was (CR 103.1), each seat played by its
-- `sittings`, latest first, and its answers' entries recorded in `timeline`,
-- replays as.
saved :: Registry.Registry m -> Text.Text -> GameSettings.GameSettings -> Map.Map PlayerId.PlayerId GraveyardOrder.GraveyardOrder -> Maybe PlayerId.PlayerId -> NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck) -> Map.Map PlayerId.PlayerId (NonEmpty.NonEmpty Sitting.Sitting) -> Seq.Seq Timed.Timed -> Scenario.Scenario
saved registry description settings orders picked matchup = Record.scenario registry description settings picked (fmap (\(pid, deck) -> (pid, Record.labelOf (labels (Natural.length matchup)) pid, Map.findWithDefault GraveyardOrder.Indifferent pid orders, deck)) matchup)

-- | Writes a scenario to `path`.
save :: FilePath -> Scenario.Scenario -> IO ()
save path scenario = do
  ByteString.writeFile path (Encoding.encodeUtf8 (rendered scenario))
  IO.hPutStrLn IO.stderr ("Saved " <> path <> ".")

-- | A scenario as its file holds it.
rendered :: Scenario.Scenario -> Text.Text
rendered scenario = Common.render (Codec.encode Codec.Scenario.codec scenario) <> Text.pack "\n"

-- | One request line out on standard output, its reply line back; Nothing at
-- the end of input.
exchange :: Text.Text -> IO (Maybe Text.Text)
exchange line = do
  TextIO.putStrLn line
  IO.hFlush IO.stdout
  done <- IO.isEOF
  if done then pure Nothing else fmap Just TextIO.getLine

-- | The answer, or its problems on standard error and a failed exit.
orExit :: IO (Either [Text.Text] a) -> IO a
orExit action = action >>= either (\problems -> Foldable.traverse_ (TextIO.hPutStrLn IO.stderr) problems >> Exit.exitFailure) pure
