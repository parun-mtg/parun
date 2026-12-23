{-# LANGUAGE Safe #-}

module Parun.Play.Ab.ConfigSpec where

import qualified Control.Exception as Exception
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Either as Either
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.CommandLine.Completion as Completion
import qualified Parun.CommandLine.Completion.Reply as Reply
import qualified Parun.Play.Ab.Config as Config
import qualified Parun.Play.Ab.Flag as Flag
import qualified Parun.Play.Match.Config as Match.Config
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbOptions as AbOptions
import qualified Parun.Types.AbPool as AbPool
import qualified Parun.Types.MatchOptions as MatchOptions
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.SequentialTest as SequentialTest

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> n ()
spec s = Spec.describe s "Parun.Play.Ab.Config" $ do
  let parsed :: [String] -> Either String Config.Config
      parsed arguments = Bifunctor.first (\(Exception.SomeException e) -> Exception.displayException e) (Flag.fromArguments arguments >>= uncurry Config.fromFlags)
      bots = fmap (Match.Config.options . Config.match) . parsed

  Spec.it s "reads an experiment's own flags" $
    Spec.assertEq
      s
      (fmap Config.options (parsed ["--decks", "precon", "--batch", "4", "--max-batches", "9", "--p1", "0.6", "--alpha", "0.01", "--beta", "0.1", "--jobs", "3", "--limit", "60", "--out", "d", "x"]))
      (Right AbOptions.MkAbOptions {AbOptions.decks = AbPool.Precon, AbOptions.batch = Just 4, AbOptions.maxBatches = Just 9, AbOptions.test = SequentialTest.MkSequentialTest {SequentialTest.share = 0.6, SequentialTest.alpha = 0.01, SequentialTest.beta = 0.1}, AbOptions.jobs = 3, AbOptions.limit = 60, AbOptions.out = "d"})
  Spec.it s "both seats search, by parun match's flags" $
    Spec.assertEq
      s
      (fmap (\o -> (MatchOptions.searching o, MatchOptions.budgets o)) (bots ["--cutoff", "40", "--finals", "1=2", "x"]))
      (Right (Set.fromList [1, 2], Map.fromList [(1, MatchOptions.budget {SearchBudget.prompts = 40, SearchBudget.finals = 2}), (2, MatchOptions.budget {SearchBudget.prompts = 40})]))
  Spec.it s "a flag for one seat outlasts one for both that follows it" $
    Spec.assertEq
      s
      (fmap (fmap SearchBudget.finals . MatchOptions.budgets) (bots ["--finals", "1=2", "--finals", "0", "x"]))
      (Right (Map.fromList [(1, 2), (2, 0)]))
  Spec.it s "settles the games, seeds and seats itself" $
    Spec.assertEq
      s
      (fmap (\flag -> Either.fromLeft "accepted" (parsed ["--" <> flag, "1", "x"])) Flag.fixed)
      (fmap ("unknown option: --" <>) Flag.fixed)
  Spec.it s "needs one name a directory can take, unless asked for the usage" $ do
    Spec.assertEqWith s "refused" (fmap (Either.fromLeft "accepted" . parsed) [[], ["x", "y"], ["../x"], [""]]) ["missing argument: NAME", "unexpected argument: y", "not a name of letters, digits, - and _: ../x", "not a name of letters, digits, - and _: "]
    Spec.assertEqWith s "usage" (fmap Config.help (parsed ["--help"])) (Right True)
  Spec.it s "refuses each flag's bad argument in its own words" $
    Spec.assertEq
      s
      (fmap (\(flag, value) -> Either.fromLeft "accepted" (parsed [flag, value, "x"])) [("--decks", "legacy"), ("--batch", "0"), ("--max-batches", "0"), ("--jobs", "0"), ("--limit", "0"), ("--p1", "0.5"), ("--p1", "1"), ("--p1", "NaN"), ("--alpha", "0"), ("--beta", "0.5")])
      [ "not a pool of decks, pauper, precon or standard: legacy",
        "not a number of deals: 0",
        "not a number of batches: 0",
        "not a number of batches at once: 0",
        "not a number of seconds: 0",
        "not a share between 0.5 and 1: 0.5",
        "not a share between 0.5 and 1: 1",
        "not a share between 0.5 and 1: NaN",
        "not a chance between 0 and 0.5: 0",
        "not a chance between 0 and 0.5: 0.5"
      ]
  Spec.it s "completes a pool, and parun match's values" $ do
    let completed typed = Completion.complete [] [Config.command] (List.genericLength typed - 1) typed
    Spec.assertEq s (fmap completed [["ab", "--decks", "p"], ["ab", "--method", "1=t"]]) [Reply.MkCandidates ["pauper", "precon"], Reply.MkCandidates ["1=tree"]]
