{-# LANGUAGE Safe #-}

-- | `parun ab`: whether a change to the search bot makes it play better, by a
-- sequential test over deals played twice, the change in each seat in turn.
module Parun.Play.Ab where

import qualified Control.Exception as Exception
import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.ByteString as ByteString
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Data.Text.Encoding as Encoding
import qualified Data.Text.IO as TextIO
import qualified Data.Traversable as Traversable
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural.Type
import qualified Parun.CommandLine as CommandLine
import qualified Parun.DeckList as DeckList
import qualified Parun.Extra.Concurrent as Concurrent
import qualified Parun.Extra.Encoding as Encoding.Extra
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.Ab.Config as Config
import qualified Parun.Play.Ab.Flag as Flag
import qualified Parun.Play.Ab.Pool as Pool
import qualified Parun.Play.Ab.Record as Record
import qualified Parun.Play.Ab.Report as Report
import qualified Parun.Play.Ab.Score as Score
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Generator as Generator
import qualified Parun.Play.Key as Key.Hex
import qualified Parun.Play.Match as Match
import qualified Parun.Play.Match.Config as Match.Config
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Registry as Registry
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.AbDeal as AbDeal
import qualified Parun.Types.AbEnding as AbEnding
import qualified Parun.Types.AbOptions as AbOptions
import qualified Parun.Types.AbPairing as AbPairing
import qualified Parun.Types.AbPool as AbPool
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Key as Key
import qualified Parun.Types.MatchOptions as MatchOptions
import qualified Parun.Types.Result as Result
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Weights as Weights
import qualified System.IO as IO
import qualified System.Timeout as Timeout

main :: (Stack.HasCallStack) => [String] -> IO ()
main arguments = do
  config <- CommandLine.configured Flag.usage Config.help (Flag.fromArguments arguments >>= uncurry Config.fromFlags >>= CommandLine.withData Config.help (Match.Config.dataRoot . Config.match))
  let options = Config.options config
      bots = Match.Config.options (Config.match config)
      dataRoot = Match.Config.dataRoot (Config.match config)
      (deals, most) = Bifunctor.bimap (\n -> Maybe.fromMaybe n (AbOptions.batch options)) (\n -> Maybe.fromMaybe n (AbOptions.maxBatches options)) (Pool.sizes (AbOptions.decks options))
  Foldable.for_ (Match.Config.files (Config.match config)) $ \name -> do
    registry <- Registry.loadDefault dataRoot
    searchers <- Command.orExit (fmap (Bifunctor.first pure) (Match.searchersOf bots))
    Monad.when (alike searchers) . Command.orExit . pure $ Left [Text.pack "the bots are alike, which would split every deal: give one of them a flag of its own, such as --finals 1=2"]
    prior <- Match.priorOf dataRoot registry bots
    pairings <- pairingsOf dataRoot registry (AbOptions.decks options)
    let directory = AbOptions.out options <> "/" <> name
        settings = Text.pack (show (name, Pool.name (AbOptions.decks options), deals, Map.toList searchers, MatchOptions.meta bots, MatchOptions.pool bots))
        batch index = do
          let key = Match.seedAt (experiment name) index
          drawn <- Command.orExit (pure (maybe (Left [Text.pack "no two decks to pair"]) Right (pairings key)))
          let numbered = zip (below 2) [fst drawn, snd drawn]
              expected = Foldable.concatMap (\(_, pairing) -> fmap ((,) pairing) (below deals)) numbered
          Command.orExit . kept (directory <> "/batch-" <> show (index + 1) <> ".tsv") settings expected $
            fmap Foldable.concat (Traversable.for numbered (\(n, pairing) -> dealsOf (AbOptions.limit options) dataRoot registry searchers prior (Match.seedAt key n) deals pairing))
        group indices = do
          say (Text.pack ("Playing batch " <> List.intercalate ", " (fmap (show . (+ 1)) indices) <> " of at most " <> show most <> "."))
          played <- fmap Foldable.concat (atOnce (fmap batch indices))
          played <$ say (Text.pack "These: " <> Report.tallies (Score.count played) <> Text.pack ".")
    IO.hSetBuffering IO.stdout IO.LineBuffering
    Directory.createDirectoryIfMissing True directory
    found <- Score.sequentially (AbOptions.test options) (AbOptions.jobs options) most group
    Foldable.traverse_ TextIO.putStrLn (Report.report (AbOptions.test options) (Text.pack name) found)

-- | A line on standard error, written whole: batches at once would mix theirs
-- otherwise, a handle without a buffer taking a text letter by letter.
say :: Text.Text -> IO ()
say line = ByteString.hPut IO.stderr (Encoding.encodeUtf8 (line <> Text.pack "\n"))

-- | The naturals below one, from 0.
below :: Natural.Type.Natural -> [Natural.Type.Natural]
below n = takeWhile (< n) (iterate (+ 1) 0)

-- | Whether both seats' bots play by the same settings.
alike :: (Eq a) => Map.Map Natural.Type.Natural a -> Bool
alike searchers = Map.lookup 1 searchers == Map.lookup 2 searchers

-- | The key an experiment's batches derive theirs from (Match.seedAt): made of
-- its name's length and each letter in turn (Generator.derive), so no two
-- names share one.
experiment :: String -> Key.Key
experiment name =
  let absorb :: Key.Key -> Int -> Key.Key
      absorb key = Generator.derive key . Natural.toWord64Saturating . Int.toNaturalSaturating
      zero = Key.UnsafeKey (Seq.replicate 8 0)
   in Foldable.foldl' absorb (absorb zero (Foldable.length name)) (fmap Char.ord name)

-- | The two pairings of the batch with a key, their files under the data
-- directory; Nothing with no two decks to pair.
pairingsOf :: DataRoot.DataRoot -> Registry.Registry Identity.Identity -> AbPool.AbPool -> IO (Key.Key -> Maybe (AbPairing.AbPairing, AbPairing.AbPairing))
pairingsOf dataRoot registry pool =
  let under path = DataRoot.unwrap dataRoot <> "/" <> path
      within pairing = AbPairing.MkAbPairing {AbPairing.one = under (AbPairing.one pairing), AbPairing.two = under (AbPairing.two pairing)}
      candidates directory = do
        files <- fmap (List.sort . filter Pool.isDeck) (Directory.listDirectory directory)
        Traversable.for files $ \file -> do
          let path = directory <> "/" <> file
          listed <- Command.orExit (Command.load registry path)
          pure Pool.MkCandidate {Pool.group = directory, Pool.path = path, Pool.size = Foldable.sum (Deck.cards (DeckList.deck listed))}
      drawing directories = fmap (\each key -> Pool.draw key (Foldable.concat each)) (traverse candidates directories)
   in case pool of
        AbPool.Pauper -> pure (const (Just (Bifunctor.bimap within within Pool.pauper)))
        AbPool.Precon -> drawing (fmap (\set -> under ("decks/sets/" <> set)) Pool.coreSets)
        AbPool.Standard -> do
          snapshots <- Directory.listDirectory (under "decks/standard")
          drawing (fmap (\snapshot -> under ("decks/standard/" <> snapshot)) (take 1 (List.sortBy (flip compare) snapshots)))

-- | A pairing's deals in a batch, from a key of their own, under the format its
-- lists name, as `parun match` plays them ('Match.game'): each said on standard
-- error, by the seed and game number that replay it there.
dealsOf :: Natural.Type.Natural -> DataRoot.DataRoot -> Registry.Registry Identity.Identity -> Map.Map Natural.Type.Natural (SearchBudget.SearchBudget, Weights.Weights) -> Sample.Prior -> Key.Key -> Natural.Type.Natural -> AbPairing.AbPairing -> IO [AbDeal.AbDeal]
dealsOf limit dataRoot registry searchers prior key deals pairing = do
  one <- Command.orExit (Command.load registry (AbPairing.one pairing))
  two <- Command.orExit (Command.load registry (AbPairing.two pairing))
  format <- Command.orExit (Command.settle dataRoot GameSettings.plain Nothing [(AbPairing.one pairing, one), (AbPairing.two pairing, two)])
  let decks = Match.both (DeckList.deck one, DeckList.deck two)
      game seats number = fst (Identity.runIdentity (Match.game registry format seats prior key number [] decks))
      called = Text.pack (AbPairing.one pairing <> " against " <> AbPairing.two pairing <> ", seed ") <> Key.Hex.toHex key
  say (called <> Text.pack ": started.")
  Traversable.for (below deals) $ \number -> do
    deal <- duplicate limit pairing searchers game number
    say (called <> Text.pack (", game " <> show (number + 1) <> ": ") <> Record.ending (AbDeal.inOne deal) <> Text.pack " with the change in seat 1, " <> Record.ending (AbDeal.inTwo deal) <> Text.pack " in seat 2.")
    pure deal

-- | The deal of this number, played with the change in seat 1 and again in
-- seat 2: `searchers` as given, and with its seats exchanged.
duplicate :: Natural.Type.Natural -> AbPairing.AbPairing -> Map.Map Natural.Type.Natural a -> (Map.Map Natural.Type.Natural a -> Natural.Type.Natural -> Either Text.Text (Result.Result, GameState.GameState)) -> Natural.Type.Natural -> IO AbDeal.AbDeal
duplicate limit pairing searchers game number = do
  let ending seats = finished limit (Exception.evaluate (endingOf (game seats number)))
  one <- ending searchers
  two <- ending (Map.mapKeys (\seat -> if seat == 1 then 2 else 1) searchers)
  pure AbDeal.MkAbDeal {AbDeal.pairing = pairing, AbDeal.number = number, AbDeal.inOne = one, AbDeal.inTwo = two}

-- | How a game being played ended: one that throws, or takes more than `limit`
-- seconds, failed. What kills the run, an interrupt or a full heap, is thrown on, so the batch is never kept.
finished :: Natural.Type.Natural -> IO AbEnding.AbEnding -> IO AbEnding.AbEnding
finished limit playing = do
  played <- Exception.try (Timeout.timeout (Natural.toIntSaturating (limit * 1000000)) playing)
  case played of
    Right (Just ending) -> pure ending
    Right Nothing -> pure (AbEnding.Failed (Text.pack ("no result in " <> show limit <> " seconds")))
    Left problem -> case Exception.fromException problem of
      Just (Exception.SomeAsyncException _) -> Exception.throwIO (problem :: Exception.SomeException)
      Nothing -> pure (AbEnding.Failed (Text.pack (Exception.displayException problem)))

-- | How a game ended; one that stopped without a result failed.
endingOf :: Either Text.Text (Result.Result, GameState.GameState) -> AbEnding.AbEnding
endingOf outcome = case outcome of
  Left reason -> AbEnding.Failed reason
  Right (result, gs) ->
    let turn = TurnRegisters.turnNumber (GameState.turn gs)
     in case result of
          Result.Won (winner :| []) -> AbEnding.Won winner turn
          Result.Won _ -> AbEnding.Failed (Text.pack "both seats won")
          Result.Drawn -> AbEnding.Drawn turn
          Result.TeamWon _ -> AbEnding.Failed (Text.pack "a team won a game without teams")

-- | The deals of the batch kept at `path`, or, with none there, those `play`
-- plays, kept there whole; or why the file there can't be used.
kept :: FilePath -> Text.Text -> [(AbPairing.AbPairing, Natural.Type.Natural)] -> IO [AbDeal.AbDeal] -> IO (Either [Text.Text] [AbDeal.AbDeal])
kept path settings expected play = do
  present <- Directory.doesFileExist path
  if present
    then do
      bytes <- ByteString.readFile path
      pure $ case Encoding.Extra.decodeUtf8 bytes of
        Left problem -> Left [Text.pack (path <> ": ") <> problem]
        Right contents -> Bifunctor.first (\problem -> [Text.pack (path <> ": ") <> problem <> Text.pack "; give the experiment another name, or delete its directory"]) (Record.parse settings expected contents)
    else do
      deals <- play
      -- Renamed into place, so a killed run leaves no part of a batch.
      let part = path <> ".part"
      ByteString.writeFile part (Encoding.encodeUtf8 (Record.render settings deals))
      Right deals <$ Directory.renameFile part path

-- | Runs each on a thread of its own, and answers them in order once all are
-- done; the first to throw throws here.
atOnce :: [IO a] -> IO [a]
atOnce actions = do
  results <- Concurrent.started (Foldable.length actions) (fmap Exception.try actions) >>= sequenceA
  traverse (either (\problem -> Exception.throwIO (problem :: Exception.SomeException)) pure) results
