{-# LANGUAGE Safe #-}

-- | The command line of a command that takes no option but the usage's, such
-- as `parun schema`, or those and `--data`, such as `parun oracle`, loosely
-- parsed.
module Parun.CommandLine.Bare.Flag where

import qualified Control.Monad.Catch as Catch
import qualified Data.Foldable as Foldable
import qualified GHC.Stack as Stack
import qualified Parun.CommandLine as CommandLine
import qualified System.Console.GetOpt as GetOpt

-- | One flag on the command line.
data Flag
  = Data FilePath
  | Help Bool
  deriving (Eq, Show)

-- | The usage's options alone.
flags :: [GetOpt.OptDescr Flag]
flags =
  [ GetOpt.Option "h" ["help"] (GetOpt.NoArg $ Help True) "print this usage and exit",
    GetOpt.Option [] ["no-help"] (GetOpt.NoArg $ Help False) ""
  ]

-- | 'flags' and `--data`, for a command reading parun's data.
reading :: [GetOpt.OptDescr Flag]
reading = flags <> [CommandLine.dataOption Data]

-- | The usage, under these options, of the command of this name taking these
-- positional arguments.
usage :: [GetOpt.OptDescr Flag] -> String -> String -> String
usage options name positional = GetOpt.usageInfo (unwords $ ["usage: parun", name, "[OPTION...]"] <> filter (not . Foldable.null) [positional]) options

-- | The flags on a command line under these options, and its positional
-- arguments; throws at its first unknown option.
fromArguments :: (Stack.HasCallStack, Catch.MonadThrow m) => [GetOpt.OptDescr Flag] -> [String] -> m ([Flag], [String])
fromArguments = CommandLine.options
