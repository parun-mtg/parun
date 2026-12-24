{-# LANGUAGE Safe #-}

module Parun.CommandLine.Read.ConfigSpec where

import qualified Control.Exception as Exception
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.CommandLine.Read.Config as Config
import qualified Parun.CommandLine.Read.Flag as Flag
import qualified Parun.Spec as Spec
import qualified Parun.Types.DataRoot as DataRoot

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> n ()
spec s =
  let configured :: [Flag.Flag] -> [String] -> Either String Config.Config
      configured fs = Bifunctor.first (\(Exception.SomeException e) -> Exception.displayException e) . Config.fromFlags fs
   in Spec.describe s "Parun.CommandLine.Read.Config" $ do
        Spec.describe s "fromFlags" $ do
          Spec.it s "reads the file, then the names, in order" $
            Spec.assertEq s (configured [] ["c.json", "Shock", "@names.txt"]) (Right Config.MkConfig {Config.candidates = Just "c.json", Config.out = Nothing, Config.set = Nothing, Config.sharing = True, Config.names = fmap Text.pack ["Shock", "@names.txt"], Config.dataRoot = DataRoot.MkDataRoot "data", Config.help = False})
          Spec.it s "reads where to write and the set" $
            Spec.assertEq s (fmap (\c -> (Config.out c, Config.set c)) $ configured [Flag.Out "dir", Flag.Set "LEA"] ["c.json"]) (Right (Just "dir", Just (Text.pack "LEA")))
          Spec.it s "reads the data directory, data when absent" $
            Spec.assertEq s (fmap (fmap Config.dataRoot) [configured [] ["c.json"], configured [Flag.Data "elsewhere"] ["c.json"]]) [Right (DataRoot.MkDataRoot "data"), Right (DataRoot.MkDataRoot "elsewhere")]
          Spec.it s "reads whether to list what shares a wording, done when absent" $
            Spec.assertEq s (fmap (fmap Config.sharing) [configured [] ["c.json"], configured [Flag.Sharing False] ["c.json"], configured [Flag.Sharing False, Flag.Sharing True] ["c.json"]]) [Right True, Right False, Right True]
          Spec.it s "lets a later flag undo an earlier one" $
            Spec.assertEq s (fmap Config.help $ configured [Flag.Help True, Flag.Help False] ["c.json"]) (Right False)
          Spec.it s "needs no file when asked for the usage" $
            Spec.assertEq s (configured [Flag.Help True] []) (Right Config.initial {Config.help = True})
          Spec.it s "refuses a missing file" $
            Spec.assertEq s (configured [Flag.Set "LEA"] []) (Left "missing argument: CANDIDATES")
