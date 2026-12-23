{-# LANGUAGE Safe #-}

module Parun.Play.AbSpec where

import qualified Control.Exception as Exception
import qualified Control.Monad as Monad
import qualified Data.ByteString as ByteString
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Play.Ab as Ab
import qualified Parun.Play.Key as Key
import qualified Parun.Play.Match as Match
import qualified Parun.Spec as Spec
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.AbDeal as AbDeal
import qualified Parun.Types.AbEnding as AbEnding
import qualified Parun.Types.AbPairing as AbPairing
import qualified System.Timeout as Timeout

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> n ()
spec s = Spec.describe s "Parun.Play.Ab" $ do
  let pairing = AbPairing.MkAbPairing {AbPairing.one = "a.txt", AbPairing.two = "b.txt"}
      deals = [AbDeal.MkAbDeal {AbDeal.pairing = pairing, AbDeal.number = 0, AbDeal.inOne = AbEnding.Drawn 3, AbDeal.inTwo = AbEnding.Drawn 4}]

  Spec.it s "plays a deal twice, the seats' bots exchanged the second time, at one number" $ do
    let game seats number = Left (Text.pack (show (Map.toList seats, number)))
    dealt <- Ab.duplicate 60 pairing (Map.fromList [(1, 'c'), (2, 'b')]) game 5
    Spec.assertEq s [AbDeal.inOne dealt, AbDeal.inTwo dealt] (fmap (AbEnding.Failed . Text.pack) ["([(1,'c'),(2,'b')],5)", "([(1,'b'),(2,'c')],5)"])

  Spec.it s "a game that stops, throws or outlasts its limit failed, and what kills the run is thrown on" $ do
    Spec.assertEqWith s "stopped" (Ab.endingOf (Left (Text.pack "end of input"))) (AbEnding.Failed (Text.pack "end of input"))
    thrown <- Ab.finished 60 (Exception.evaluate (error "engine"))
    case thrown of
      AbEnding.Failed reason -> Spec.assertBool s (Text.isInfixOf (Text.pack "engine") reason) "its reason kept"
      _ -> Spec.assertFailure s "a thrown game with a result"
    endless <- Timeout.timeout 20000000 . Ab.finished 1 $ Monad.forever Directory.getTemporaryDirectory
    Spec.assertEqWith s "endless, and within its limit" endless (Just (AbEnding.Failed (Text.pack "no result in 1 seconds")))
    killed <- Exception.try (Ab.finished 60 (Exception.throwIO Exception.UserInterrupt))
    Spec.assertEqWith s "killed" (either Just (const Nothing) killed) (Just Exception.UserInterrupt)

  Spec.it s "plays a batch once, reads it back after, and keeps nothing of one killed" $ do
    root <- Directory.getTemporaryDirectory
    let directory = root <> "/parun-ab-spec"
        path = directory <> "/batch-1.tsv"
        settings = Text.pack "settings"
        expected = fmap (\deal -> (AbDeal.pairing deal, AbDeal.number deal)) deals
        batch = Ab.kept path settings expected
    Exception.finally
      ( do
          Directory.removePathForcibly directory
          Directory.createDirectoryIfMissing True directory
          interrupted <- Exception.try (batch (Exception.throwIO Exception.UserInterrupt))
          Spec.assertEqWith s "killed" interrupted (Left Exception.UserInterrupt)
          left <- Directory.listDirectory directory
          Spec.assertEqWith s "nothing kept" left []
          first <- batch (pure deals)
          Spec.assertEqWith s "played" first (Right deals)
          again <- batch (Exception.throwIO Exception.UserInterrupt)
          Spec.assertEqWith s "read back, not played" again (Right deals)
          other <- Ab.kept path (Text.pack "others") expected (pure deals)
          Spec.assertBool s (Either.isLeft other) "other settings refused"
          ByteString.writeFile path ByteString.empty
          cut <- batch (pure deals)
          Spec.assertBool s (Either.isLeft cut) "a cut file refused"
      )
      (Directory.removePathForcibly directory)

  Spec.it s "answers batches played at once in order, and throws what one throws" $ do
    answered <- Ab.atOnce (fmap pure "abc")
    Spec.assertEqWith s "in order" answered "abc"
    threw <- Exception.try (Ab.atOnce [pure 'a', Exception.throwIO Exception.UserInterrupt])
    Spec.assertEqWith s "thrown" threw (Left Exception.UserInterrupt)

  Spec.it s "two names share no batch's key, and one name always has its own" $ do
    let keys name = fmap (Match.seedAt (Ab.experiment name)) (takeWhile (< 128) (iterate (+ 1) (0 :: Natural.Natural)))
        names = ["a", "b", "a2", "2a", "aa", "finals", "finals-2"]
    Spec.assertEqWith s "distinct" (Set.size (Set.fromList (fmap Key.toHex (Foldable.concatMap (\name -> Ab.experiment name : keys name) names)))) (129 * Foldable.length names)
    Spec.assertEqWith s "again" (Ab.experiment "finals") (Ab.experiment ("fin" <> "als"))

  Spec.it s "tells bots of the same settings alike" $
    Spec.assertEq s (fmap (Ab.alike . Map.fromList) [[(1, 'a'), (2, 'a')], [(1, 'a'), (2, 'b')]]) [True, False]
