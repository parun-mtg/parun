{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

module Parun.Test.RunnerSpec where

import qualified Control.Concurrent as Concurrent
import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.Writer as Writer
import qualified Data.Foldable as Foldable
import qualified Data.IORef as IORef
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Extra.Clock as Clock
import qualified Parun.Extra.Exception as Exception.Extra
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Play.Key as Key
import qualified Parun.Spec as Spec
import qualified Parun.Test.Config as Config
import qualified Parun.Test.Display as Display
import qualified Parun.Test.Runner as Runner
import qualified Parun.Types.Key as Key.Type
import qualified System.Mem as Mem
import qualified System.Mem.Weak as Weak

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> n ()
spec s =
  let -- Keeps each failure's line, as the runner prints it.
      failuresInto :: IORef.IORef [Text.Text] -> Runner.Result -> IO ()
      failuresInto sink result = Foldable.for_ (Runner.failure result) $ \m -> IORef.atomicModifyIORef' sink $ \ls -> (Runner.failureLine (Runner.title result) m : ls, ())
      collect :: Writer.WriterT (Seq.Seq Runner.Case) IO () -> IO (Seq.Seq Runner.Case)
      collect = Writer.execWriterT
      r :: Spec.Spec IO (Writer.WriterT (Seq.Seq Runner.Case) IO)
      r = Runner.runner
      -- The key whose hexadecimal digits are 63 zeros and this one.
      key :: Integer -> Key.Type.Key
      key n = Maybe.fromJust . Key.fromHex . Text.pack $ replicate 63 '0' <> show n
      nine = replicate 63 '0' <> "9"
   in Spec.describe s "Parun.Test.Runner" $ do
        Spec.describe s "runner" $ do
          Spec.it s "joins a case's groups and name with dots" $ do
            cases <- collect $ Spec.describe r "a" (Spec.describe r "b" (Spec.it r "c" (pure ())) >> Spec.it r "d" (pure ()))
            Spec.assertEq s (fmap Runner.name $ Foldable.toList cases) [Text.pack "a.b.c", Text.pack "a.d"]

        Spec.describe s "selected" $ do
          let options ps = Config.initial {Config.patterns = fmap Text.pack ps}
              named = Runner.MkCase {Runner.path = fmap Text.pack ["Engine", "Trigger", "fires once"], Runner.action = pure ()}
          Spec.it s "matches a substring spanning groups" $
            Spec.assertBool s (Runner.selected (options ["Trigger.fires"]) named) "missed Trigger.fires"
          Spec.it s "matches when any pattern does" $
            Spec.assertBool s (Runner.selected (options ["Combat", "once"]) named) "missed once"
          Spec.it s "misses when no pattern does" $
            Spec.assertBool s (not $ Runner.selected (options ["Combat", "twice"]) named) "matched neither"
          Spec.it s "is case-sensitive" $
            Spec.assertBool s (not $ Runner.selected (options ["engine"]) named) "matched engine"

        Spec.describe s "ordered" $ do
          let options = Config.initial
              cases = Seq.fromList $ fmap (\i -> Runner.MkCase {Runner.path = [Text.pack $ show i], Runner.action = pure ()}) [1 .. 20 :: Integer]
              names seed = fmap Runner.name $ Runner.ordered options (key seed) cases
          Spec.it s "gives one seed one order" $
            Spec.assertEq s (names 1) (names 1)
          Spec.it s "gives two seeds different orders of the same cases" $ do
            Spec.assertNe s (names 1) (names 2)
            Spec.assertEq s (Seq.sort . Seq.fromList $ names 1) (Seq.sort . Seq.fromList $ names 2)
          Spec.it s "drops the cases no pattern selects" $
            Spec.assertEq s (Seq.sort . Seq.fromList . fmap Runner.name $ Runner.ordered options {Config.patterns = [Text.pack "1"]} (key 1) cases) (Seq.fromList $ fmap Text.pack ["1", "10", "11", "12", "13", "14", "15", "16", "17", "18", "19"])

        Spec.describe s "run" $ do
          Spec.it s "counts each kind of failure and reports it with its path" $ do
            cases <- collect . Spec.describe r "g" $ do
              Spec.it r "passes" $ pure ()
              Spec.it r "asserts" $ Spec.assertFailure r "boom"
              Spec.it r "throws" $ Exception.Extra.throw (userError "bang")
              Spec.it r "hangs" $ Concurrent.threadDelay 10000000
            sink <- IORef.newIORef []
            ran <- Runner.run (failuresInto sink) Config.initial {Config.timeout = Just 10000} (Foldable.toList cases)
            Spec.assertEq s (Runner.summarize ran) Runner.MkSummary {Runner.total = 4, Runner.failures = 3}
            reported <- IORef.readIORef sink
            Spec.assertEq s (Seq.sort . Seq.fromList $ fmap (Text.takeWhile (/= ':')) reported) (Seq.fromList $ fmap Text.pack ["FAIL g.asserts", "FAIL g.hangs", "FAIL g.throws"])
            Spec.assertBool s (Foldable.any (Text.isPrefixOf $ Text.pack "FAIL g.hangs: timed out") reported) "no timeout line"
            Spec.assertBool s (Foldable.any (Text.isPrefixOf $ Text.pack "FAIL g.throws: user error (bang)") reported) "no exception line"
          Spec.it s "carries an assertion's call stack into its failure line" $ do
            cases <- collect . Spec.it r "asserts" $ Spec.assertFailure r "boom"
            sink <- IORef.newIORef []
            _ <- Runner.run (failuresInto sink) Config.initial (Foldable.toList cases)
            reported <- IORef.readIORef sink
            case reported of
              [l] -> do
                Spec.assertBool s (Text.isPrefixOf (Text.pack "FAIL asserts: boom\n  CallStack") l) $ "unexpected line: " <> Text.unpack l
                Spec.assertBool s (Text.isInfixOf (Text.pack "Parun/Test/RunnerSpec.hs") $ Text.Extra.replace (pure '\\') (Text.pack "/") l) $ "no call site: " <> Text.unpack l
              _ -> Spec.assertFailure s $ "expected one line, got " <> show reported
          Spec.it s "leaves out the frames inside Parun.Spec" $ do
            cases <- collect . Spec.it r "asserts" $ Spec.assertEq r 'a' 'b'
            sink <- IORef.newIORef []
            _ <- Runner.run (failuresInto sink) Config.initial (Foldable.toList cases)
            reported <- fmap (Text.Extra.replace (pure '\\') (Text.pack "/")) <$> IORef.readIORef sink
            Spec.assertBool s (Foldable.any (Text.isInfixOf $ Text.pack "Parun/Test/RunnerSpec.hs") reported && not (Foldable.any (Text.isInfixOf $ Text.pack "Parun/Spec.hs") reported)) $ "unexpected frames: " <> show reported
          Spec.it s "starts no case after a failure under --fail-fast" $ do
            cases <- collect $ do
              Spec.it r "fails" $ Spec.assertFailure r "boom"
              Foldable.for_ [1 .. 50 :: Int] $ \i -> Spec.it r (show i) $ Concurrent.threadDelay 20000
            ran <- Runner.run (const $ pure ()) Config.initial {Config.failFast = True} (Foldable.toList cases)
            Spec.assertBool s (Foldable.any ((== Text.pack "fails") . Runner.title) ran && Foldable.length ran < 51) $ "ran " <> show (Foldable.length ran) <> " cases"
          Spec.it s "answers each case with its path, its failure and how long it ran" $ do
            cases <- collect . Spec.describe r "g" $ do
              Spec.it r "quick" $ pure ()
              Spec.it r "slow" $ Concurrent.threadDelay 50000 >> Spec.assertFailure r "boom"
            ran <- Runner.run (const $ pure ()) Config.initial (Foldable.toList cases)
            let named n = filter ((== Text.pack n) . Runner.title) ran
            Spec.assertEq s (fmap Runner.failure $ named "g.quick") [Nothing]
            Spec.assertBool s (Foldable.all (maybe False (Text.isPrefixOf $ Text.pack "boom") . Runner.failure) (named "g.slow") && Foldable.length (named "g.slow") == 1) $ "no failure: " <> show ran
            Spec.assertBool s (Foldable.all ((>= 50000000) . Runner.nanoseconds) $ named "g.slow") $ "too quick: " <> show ran
          Spec.it s "lets go of a case it has run, though its result is kept" $ do
            (weak, ran) <- do
              held <- IORef.newIORef 'a'
              weak <- IORef.mkWeakIORef held $ pure ()
              ran <- Runner.run (const $ pure ()) Config.initial [Runner.MkCase {Runner.path = [Text.pack "holds"], Runner.action = Monad.void $ IORef.readIORef held}]
              pure (weak, ran)
            Mem.performMajorGC
            left <- Weak.deRefWeak weak
            Spec.assertBool s (Maybe.isNothing left) "still held"
            Spec.assertEq s (fmap Runner.title ran) [Text.pack "holds"]

        Spec.describe s "assertEqWith" $ do
          Spec.it s "names the actual value and the expected one on lines of their own" $ do
            cases <- collect . Spec.it r "asserts" $ Spec.assertEqWith r "label" 'a' 'b'
            ran <- Runner.run (const $ pure ()) Config.initial (Foldable.toList cases)
            Spec.assertEq s (fmap (fmap (Text.takeWhile (/= 'C')) . Runner.failure) ran) [Just $ Text.pack "label: expected actual == expected\n  actual:   'a'\n  expected: 'b'\n"]

        Spec.describe s "shown" $ do
          let passed = Runner.MkResult (Text.pack "g.a") Nothing 5
              failed = Runner.MkResult (Text.pack "g.b") (Just $ Text.pack "boom") 5
              plain = Display.MkDisplay {Display.live = False, Display.annotated = False}
              terminal = plain {Display.live = True}
              written display results = do
                sink <- IORef.newIORef []
                started <- Clock.getMonotonicTimeNSec
                screen <- IORef.newIORef Runner.MkScreen {Runner.counted = Runner.MkSummary 0 0, Runner.drawnAt = 0, Runner.width = 0}
                Foldable.traverse_ (Runner.shown (\t -> IORef.modifyIORef' sink (t :)) display (Natural.length results) started screen) results
                reverse <$> IORef.readIORef sink
          Spec.it s "prints only failures when not at a terminal" $ do
            writes <- written plain [passed, failed, passed]
            Spec.assertEq s writes [Text.pack "FAIL g.b: boom\n"]
          Spec.it s "at a terminal, blanks the progress line for a failure and redraws it beneath" $ do
            writes <- written terminal [passed, failed]
            Spec.assertEq s writes $ fmap Text.pack ["\r1/2 run, 0 failed, 0:00", "\r" <> fmap (const ' ') "1/2 run, 0 failed, 0:00" <> "\r", "FAIL g.b: boom\n", "\r2/2 run, 1 failed, 0:00"]
          Spec.it s "at a terminal, draws the last case however soon it lands" $ do
            writes <- written terminal [passed, passed, passed]
            Spec.assertEq s (fmap snd (List.unsnoc writes)) (Just (Text.pack "\r3/3 run, 0 failed, 0:00"))
          Spec.it s "under GitHub Actions, annotates a failure after its line" $ do
            writes <- written plain {Display.annotated = True} [passed, failed]
            Spec.assertEq s writes $ fmap Text.pack ["FAIL g.b: boom\n", "::error title=g.b::boom\n"]

        Spec.describe s "annotation" $ do
          Spec.it s "escapes the title's and message's specials" $
            Spec.assertEq s (Runner.annotation (Text.pack "g.a: 1, 2") (Text.pack "50%\r\nCallStack")) (Text.pack "::error title=g.a%3A 1%2C 2::50%25%0D%0ACallStack")

        Spec.describe s "progressLine" $ do
          Spec.it s "counts the cases and failures and pads the seconds" $
            Spec.assertEq s (Runner.progressLine 30898 Runner.MkSummary {Runner.total = 12034, Runner.failures = 1} 125000000000) (Text.pack "12034/30898 run, 1 failed, 2:05")

        Spec.describe s "reportCodec" $ do
          Spec.it s "writes the seed and each case, a failure only where there is one" $
            Spec.assertEq
              s
              (Common.render $ Codec.encode Runner.reportCodec Runner.MkReport {Runner.shuffled = Text.pack "07", Runner.results = [Runner.MkResult (Text.pack "g.a") Nothing 5, Runner.MkResult (Text.pack "g.b") (Just $ Text.pack "boom") 900]})
              (Text.pack "{\"seed\":\"07\",\"cases\":[{\"name\":\"g.a\",\"nanoseconds\":5},{\"name\":\"g.b\",\"failure\":\"boom\",\"nanoseconds\":900}]}")

        Spec.describe s "rerunLine" $ do
          Spec.it s "has nothing to rerun when every case passed" $
            Spec.assertEq s (Runner.rerunLine [Runner.MkResult (Text.pack "g.a") Nothing 5]) Nothing
          Spec.it s "names each failure once, sorted and quoted for the shell" $
            Spec.assertEq s (Runner.rerunLine [Runner.MkResult (Text.pack "g.z") (Just $ Text.pack "boom") 5, Runner.MkResult (Text.pack "g.a") Nothing 5, Runner.MkResult (Text.pack "g.Ayula's") (Just $ Text.pack "boom") 5]) (Just $ Text.pack "Rerun the failures with: cabal run parun-test-suite -- -p 'g.Ayula'\\''s' -p 'g.z'")

        Spec.describe s "summaryLine" $ do
          Spec.it s "names the seed in a pass" $
            Spec.assertEq s (Runner.summaryLine (key 9) Runner.MkSummary {Runner.total = 3, Runner.failures = 0}) (Text.pack ("Passed all 3 tests with seed " <> nine <> "."))
          Spec.it s "names the seed in a failure" $
            Spec.assertEq s (Runner.summaryLine (key 9) Runner.MkSummary {Runner.total = 3, Runner.failures = 2}) (Text.pack ("Failed 2 of 3 tests with seed " <> nine <> "."))
          Spec.it s "tells an empty selection apart from a pass" $ do
            Spec.assertEq s (Runner.summaryLine (key 9) Runner.MkSummary {Runner.total = 0, Runner.failures = 0}) $ Text.pack ("Matched no tests with seed " <> nine <> ".")
            Spec.assertBool s (not $ Runner.succeeded Runner.MkSummary {Runner.total = 0, Runner.failures = 0}) "an empty selection succeeded"
