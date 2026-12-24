{-# LANGUAGE Safe #-}

module Parun.CommandLine.Read.FlagSpec where

import qualified Control.Exception as Exception
import qualified Data.Bifunctor as Bifunctor
import qualified GHC.Stack as Stack
import qualified Parun.CommandLine.Read.Flag as Flag
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> n ()
spec s =
  let parsed :: [String] -> Either String ([Flag.Flag], [String])
      parsed = Bifunctor.first (\(Exception.SomeException e) -> Exception.displayException e) . Flag.fromArguments
   in Spec.describe s "Parun.CommandLine.Read.Flag" $ do
        Spec.describe s "fromArguments" $ do
          Spec.it s "reads each flag, in order, its argument as given, anywhere among the positionals" $
            Spec.assertEq s (parsed ["c.json", "--set", "LEA", "Shock", "--out=dir", "--data", "d", "-h", "--no-help", "--no-sharing", "--sharing", "@names.txt"]) (Right ([Flag.Set "LEA", Flag.Out "dir", Flag.Data "d", Flag.Help True, Flag.Help False, Flag.Sharing False, Flag.Sharing True], ["c.json", "Shock", "@names.txt"]))
          Spec.it s "reads a name beginning with - after a --" $
            Spec.assertEq s (parsed ["c.json", "--", "-Odd Name"]) (Right ([], ["c.json", "-Odd Name"]))
          Spec.it s "reads nothing from nothing" $
            Spec.assertEq s (parsed []) (Right ([], []))
          Spec.it s "names a mistyped flag rather than reading it as names" $
            Spec.assertEq s (parsed ["c.json", "--sets", "LEA"]) (Left "unknown option: --sets")
          Spec.it s "refuses an option missing its argument" $
            Spec.assertEq s (parsed ["c.json", "--out"]) (Left "option `--out' requires an argument DIR")
