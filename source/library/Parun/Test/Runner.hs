{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- | A test runner on boot libraries alone. It collects the cases a
-- 'Spec.Spec' registers, shuffles them, runs them on a pool of one worker per
-- capability, prints each failure as it lands, and ends with one summary line.
-- At a terminal it also keeps a line counting the cases run, redrawn in place
-- beneath the failures, and under GitHub Actions it also writes each failure as
-- an error annotation.
module Parun.Test.Runner where

import qualified Control.Concurrent as Concurrent
import qualified Control.Exception as Exception
import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Control.Monad.Trans.Writer as Writer
import qualified Data.ByteString as ByteString
import qualified Data.Foldable as Foldable
import qualified Data.IORef as IORef
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Data.Text.Encoding as Encoding
import qualified Data.Text.IO as TextIO
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural.Type
import qualified Parun.CommandLine as CommandLine
import qualified Parun.Exceptions.AssertionFailed as AssertionFailed
import qualified Parun.Extra.Clock as Clock
import qualified Parun.Extra.Exception as Exception.Extra
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Extra.Word64 as Word64
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Play.Generator as Generator
import qualified Parun.Play.Key as Key
import qualified Parun.Spec as Spec
import qualified Parun.Test.Config as Config
import qualified Parun.Test.Context as Context
import qualified Parun.Test.Display as Display
import qualified Parun.Test.Flag as Flag
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Key as Key.Type
import qualified System.Environment as Environment
import qualified System.Exit as Exit
import qualified System.IO as IO
import qualified System.Timeout as Timeout

-- | One registered case: its group names, outermost first, then its own.
data Case = MkCase
  { path :: [Text.Text],
    action :: IO ()
  }

-- | What a case came to; a failure carries its message.
data Outcome
  = Passed
  | Failed Text.Text
  deriving (Eq, Show)

-- | One case as it ran: its dotted path, why it failed if it did, and how long
-- it took.
data Result = MkResult
  { title :: Text.Text,
    failure :: Maybe Text.Text,
    nanoseconds :: Natural.Type.Natural
  }
  deriving (Eq, Show)

-- | A whole run for a tool to read: the seed that ordered it, in hexadecimal,
-- and every case in the order it finished.
data Report = MkReport
  { shuffled :: Text.Text,
    results :: [Result]
  }
  deriving (Eq, Show)

resultCodec :: Codec.Codec Result
resultCodec =
  Fields.object $
    MkResult
      <$> Fields.required "name" Common.text title
      <*> Fields.defaulted "failure" Nothing (Common.maybe Common.text) failure
      <*> Fields.required "nanoseconds" Common.natural nanoseconds

reportCodec :: Codec.Codec Report
reportCodec =
  Fields.object $
    MkReport
      <$> Fields.required "seed" Common.text shuffled
      <*> Fields.required "cases" (Common.list resultCodec) results

-- | How many cases ran, and how many of them failed.
data Summary = MkSummary
  { total :: Natural.Type.Natural,
    failures :: Natural.Type.Natural
  }
  deriving (Eq, Show)

-- | What the terminal holds beneath the failures so far: the cases counted,
-- when the progress line was last drawn, and how wide it was.
data Screen = MkScreen
  { counted :: Summary,
    drawnAt :: Word.Word64,
    width :: Int
  }
  deriving (Eq, Show)

-- | Registers each case under the groups around it, their names packed once and
-- its own at once, since every name is held until its case runs; a failed
-- assertion throws 'AssertionFailed.AssertionFailed' with its call stack.
runner :: (Monad n) => Spec.Spec IO (Writer.WriterT (Seq.Seq Case) n)
runner =
  Spec.MkSpec
    { Spec.assertFailure = \m -> Exception.Extra.throw $ AssertionFailed.MkAssertionFailed (Text.pack m) Stack.callStack,
      Spec.describe = \s -> let t = Text.pack s in Writer.censor (fmap (\c -> c {path = t : path c})),
      Spec.it = \s a -> let t = Text.pack s in t `seq` Writer.tell (Seq.singleton MkCase {path = [t], action = a})
    }

-- | Parses the command line, collects the cases from the data directory it
-- names, runs the selected ones and exits with the outcome.
main :: (Stack.HasCallStack) => (DataRoot.DataRoot -> IO (Seq.Seq Case)) -> IO ()
main collect = do
  arguments <- Environment.getArgs
  context <- Exception.catches (Flag.fromArguments arguments >>= Config.fromFlags >>= CommandLine.withData Config.help Config.dataRoot >>= Context.fromConfig) (CommandLine.refusals Flag.usage)
  IO.hSetBuffering IO.stdout IO.LineBuffering
  let options = Context.config context
      s = Context.key context
  cases <- collect (Config.dataRoot options)
  Monad.when (Config.list options) $ do
    Foldable.traverse_ (TextIO.putStrLn . name) . filter (selected options) $ Foldable.toList cases
    Exit.exitSuccess
  let todo = ordered options s cases
  started <- Clock.getMonotonicTimeNSec
  screen <- IORef.newIORef MkScreen {counted = MkSummary {total = 0, failures = 0}, drawnAt = 0, width = 0}
  lock <- Concurrent.newMVar ()
  let write t = TextIO.putStr t >> IO.hFlush IO.stdout
  -- Counted now: unevaluated, it would keep every case, and all each computed,
  -- until the run ends.
  count <- Exception.evaluate $ Natural.length todo
  ran <- run (Concurrent.withMVar lock . const . shown write (Context.display context) count started screen) options todo
  Monad.when (Display.live $ Context.display context) $ IORef.readIORef screen >>= write . erased . width
  Foldable.for_ (Config.json options) $ \file ->
    ByteString.writeFile file . Encoding.encodeUtf8 . Common.render $ Codec.encode reportCodec MkReport {shuffled = Key.toHex s, results = ran}
  let summary = summarize ran
  Foldable.for_ (rerunLine ran) TextIO.putStrLn
  TextIO.putStrLn $ summaryLine s summary
  Monad.unless (succeeded summary) Exit.exitFailure

-- | A case's path as a pattern sees it: its names joined by dots.
name :: Case -> Text.Text
name c = Text.intercalate (Text.pack ".") $ path c

selected :: Config.Config -> Case -> Bool
selected options c = Foldable.null (Config.patterns options) || Foldable.any (\p -> Text.isInfixOf p $ name c) (Config.patterns options)

-- | Runs the cases, each under the budget if there is one, handing each to
-- @report@ as it finishes, and answers every case as it ran, in the order they
-- finished. Under 'Config.failFast', a failure empties the queue.
run :: (Result -> IO ()) -> Config.Config -> [Case] -> IO [Result]
run report options cases = do
  queue <- IORef.newIORef cases
  finished <- IORef.newIORef []
  let worker = do
        next <- IORef.atomicModifyIORef' queue $ \q -> case q of
          [] -> ([], Nothing)
          c : rest -> (rest, Just c)
        case next of
          Nothing -> pure ()
          Just c -> do
            -- Evaluated so that the result does not keep the case.
            t <- Exception.evaluate $ name c
            before <- Clock.getMonotonicTimeNSec
            outcome <- runCase (Config.timeout options) c
            after <- Clock.getMonotonicTimeNSec
            let f = failed outcome
                result = MkResult {title = t, failure = f, nanoseconds = Word64.toNatural after - Word64.toNatural before}
            IORef.atomicModifyIORef' finished $ \rs -> (result : rs, ())
            report result
            Monad.when (Config.failFast options && Maybe.isJust f) $ IORef.atomicWriteIORef queue []
            worker
  workers <- Concurrent.getNumCapabilities
  dones <- Monad.replicateM workers $ do
    done <- Concurrent.newEmptyMVar
    Monad.void . Concurrent.forkIO $ Exception.finally worker (Concurrent.putMVar done ())
    pure done
  Foldable.traverse_ Concurrent.takeMVar dones
  fmap reverse $ IORef.readIORef finished

-- | A failure's message.
failed :: Outcome -> Maybe Text.Text
failed outcome = case outcome of
  Passed -> Nothing
  Failed m -> Just m

summarize :: [Result] -> Summary
summarize ran = MkSummary {total = Natural.length ran, failures = Natural.length $ Maybe.mapMaybe failure ran}

-- | The selected cases, in the order the seed shuffles them into.
ordered :: Config.Config -> Key.Type.Key -> Seq.Seq Case -> [Case]
ordered options s cases = State.evalState (Generator.shuffle . filter (selected options) $ Foldable.toList cases) $ Generator.fromKey s

-- | Runs one case under the budget, if there is one. Any exception fails it
-- with its own message, not the context GHC wraps it in, and so does a message
-- that throws while it is rendered.
runCase :: Maybe Natural.Type.Natural -> Case -> IO Outcome
runCase limit c = do
  result <- Exception.try $ case limit of
    Nothing -> fmap Just $ action c
    Just us -> Timeout.timeout (Natural.toIntSaturating us) $ action c
  case result of
    Right (Just ()) -> pure Passed
    Right Nothing -> pure $ Failed (Text.pack "timed out")
    Left (Exception.SomeException e) -> do
      rendered <- Exception.try . Exception.evaluate . Text.pack $ Exception.displayException e
      pure $ Failed (either unrendered id rendered)

unrendered :: Exception.SomeException -> Text.Text
unrendered _ = Text.pack "threw an exception whose message also threw"

-- | A failure's path and message, the message's later lines indented.
failureLine :: Text.Text -> Text.Text -> Text.Text
failureLine t m = Text.intercalate (Text.pack "\n  ") $ Text.lines (Text.pack "FAIL " <> t <> Text.pack ": " <> m)

-- | Shows a finished case, one of @count@, through @write@: its failure in
-- full, as an annotation too when 'Display.annotated', and when 'Display.live' the progress
-- line beneath, redrawn in place with a
-- carriage return after a failure, at the last case, and otherwise at most
-- every tenth of a second. The caller holds the lock.
shown :: (Text.Text -> IO ()) -> Display.Display -> Natural.Type.Natural -> Word.Word64 -> IORef.IORef Screen -> Result -> IO ()
shown write how count started screen result = do
  now <- Clock.getMonotonicTimeNSec
  before <- IORef.readIORef screen
  let tally = MkSummary {total = total (counted before) + 1, failures = failures (counted before) + maybe 0 (const 1) (failure result)}
      due = Maybe.isJust (failure result) || now - drawnAt before >= 100000000 || total tally == count
  Foldable.for_ (failure result) $ \m -> do
    Monad.when (Display.live how) . write . erased $ width before
    write $ failureLine (title result) m <> Text.pack "\n"
    Monad.when (Display.annotated how) . write $ annotation (title result) m <> Text.pack "\n"
  if Display.live how && due
    then do
      let line = progressLine count tally . Word64.toNatural $ now - started
      write $ Text.pack "\r" <> Text.justifyLeft (width before) ' ' line
      IORef.writeIORef screen MkScreen {counted = tally, drawnAt = now, width = Text.length line}
    else IORef.writeIORef screen before {counted = tally}

-- | A failure as a GitHub Actions workflow command, which the run's page
-- shows as an error annotation on the run's summary.
annotation :: Text.Text -> Text.Text -> Text.Text
annotation t m =
  let escaped :: Text.Text -> Text.Text
      escaped = Text.Extra.replace (pure '\n') (Text.pack "%0A") . Text.Extra.replace (pure '\r') (Text.pack "%0D") . Text.Extra.replace (pure '%') (Text.pack "%25")
      property :: Text.Text -> Text.Text
      property = Text.Extra.replace (pure ',') (Text.pack "%2C") . Text.Extra.replace (pure ':') (Text.pack "%3A") . escaped
   in Text.pack "::error title=" <> property t <> Text.pack "::" <> escaped m

-- | Blanks a progress line this wide, leaving the cursor at its start.
erased :: Int -> Text.Text
erased w = Text.pack "\r" <> Text.replicate w (Text.pack " ") <> Text.pack "\r"

-- | The progress line: the cases run of @count@, the failures among them, and
-- the minutes and seconds since the first started.
progressLine :: Natural.Type.Natural -> Summary -> Natural.Type.Natural -> Text.Text
progressLine count tally elapsed =
  let (minutes, seconds) = divMod (div elapsed 1000000000) 60
   in Text.pack (show (total tally) <> "/" <> show count <> " run, " <> show (failures tally) <> " failed, " <> show minutes <> ":" <> (if seconds < 10 then "0" else "") <> show seconds)

-- | A command running only the cases that failed, one pattern each, when any
-- did.
rerunLine :: [Result] -> Maybe Text.Text
rerunLine ran =
  let quoted :: Text.Text -> Text.Text
      quoted t = Text.pack "'" <> Text.Extra.replace (pure '\'') (Text.pack "'\\''") t <> Text.pack "'"
   in case List.sort
        (fmap title (filter (Maybe.isJust . failure) ran)) of
        [] -> Nothing
        failing -> Just . Text.unwords $ Text.pack "Rerun the failures with: cabal run parun-test-suite --" : foldMap (\t -> [Text.pack "-p", quoted t]) failing

succeeded :: Summary -> Bool
succeeded summary = total summary > 0 && failures summary == 0

-- | The last line of a run. An empty selection is neither a pass nor a
-- failure, so it reads differently from both.
summaryLine :: Key.Type.Key -> Summary -> Text.Text
summaryLine s summary
  | total summary == 0 = Text.pack "Matched no tests with seed " <> Key.toHex s <> Text.pack "."
  | failures summary == 0 = Text.pack ("Passed all " <> show (total summary) <> " tests with seed ") <> Key.toHex s <> Text.pack "."
  | otherwise = Text.pack ("Failed " <> show (failures summary) <> " of " <> show (total summary) <> " tests with seed ") <> Key.toHex s <> Text.pack "."
