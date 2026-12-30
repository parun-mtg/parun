{-# LANGUAGE Safe #-}

module Parun.CommandLineSpec where

import qualified Control.Exception as Exception
import qualified Data.Bifunctor as Bifunctor
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.CommandLine as CommandLine
import qualified Parun.Spec as Spec
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.DataRoot as DataRoot
import qualified System.Console.GetOpt as GetOpt

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> n ()
spec s =
  let parsed :: [String] -> Either String ([String], [String])
      parsed = Bifunctor.first shown . CommandLine.options [GetOpt.Option "x" [] (GetOpt.ReqArg id "N") "", GetOpt.Option [] ["why"] (GetOpt.ReqArg id "N") ""]
      checked :: [String] -> Maybe Natural.Natural -> [String] -> Either String ()
      checked required most = Bifunctor.first shown . CommandLine.positionals required most
      found :: (Bool, DataRoot.DataRoot) -> IO (Either String (Bool, DataRoot.DataRoot))
      found = fmap (Bifunctor.first shown) . Exception.try . CommandLine.withData fst snd
      shown (Exception.SomeException e) = Exception.displayException e
   in Spec.describe s "Parun.CommandLine" $ do
        Spec.describe s "options" $ do
          Spec.it s "reads each option, in order, and the positional arguments among them" $
            Spec.assertEq s (parsed ["a", "-x", "1", "b", "--why=2", "--", "-c"]) (Right (["1", "2"], ["a", "b", "-c"]))
          Spec.it s "reads nothing from nothing" $
            Spec.assertEq s (parsed []) (Right ([], []))
          Spec.it s "names an unknown option" $
            Spec.assertEq s (parsed ["--zed"]) (Left "unknown option: --zed")
          Spec.it s "refuses an option missing its argument" $
            Spec.assertEq s (parsed ["--why"]) (Left "option `--why' requires an argument N")

        Spec.describe s "positionals" $ do
          Spec.it s "takes the arguments required, and up to the most allowed" $
            Spec.assertEq s (fmap (checked ["A"] (Just 2)) [["a"], ["a", "b"]]) [Right (), Right ()]
          Spec.it s "names the first argument missing" $
            Spec.assertEq s (checked ["A", "B"] Nothing ["a"]) (Left "missing argument: B")
          Spec.it s "refuses the first extra argument" $
            Spec.assertEq s (checked [] (Just 1) ["a", "b", "c"]) (Left "unexpected argument: b")
          Spec.it s "takes any number of arguments when no most is given" $
            Spec.assertEq s (checked [] Nothing ["a", "b", "c"]) (Right ())

        Spec.describe s "withData" $ do
          Spec.it s "takes a config whose data directory is one" $ do
            present <- Directory.getTemporaryDirectory
            result <- found (False, DataRoot.MkDataRoot present)
            Spec.assertEq s result (Right (False, DataRoot.MkDataRoot present))
          Spec.it s "refuses a config whose data directory is missing, naming it" $ do
            missing <- fmap (<> "/parun-no-such-data") Directory.getTemporaryDirectory
            result <- found (False, DataRoot.MkDataRoot missing)
            Spec.assertEq s result (Left ("not a data directory: " <> missing))
          Spec.it s "takes a missing directory when the usage is asked for" $ do
            missing <- fmap (<> "/parun-no-such-data") Directory.getTemporaryDirectory
            result <- found (True, DataRoot.MkDataRoot missing)
            Spec.assertEq s result (Right (True, DataRoot.MkDataRoot missing))
