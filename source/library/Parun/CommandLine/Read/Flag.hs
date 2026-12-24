{-# LANGUAGE Safe #-}

-- | `parun read`'s command line, loosely parsed: each flag with its
-- argument as given, read by 'Parun.CommandLine.Read.Config.fromFlags'.
module Parun.CommandLine.Read.Flag where

import qualified Control.Monad.Catch as Catch
import qualified GHC.Stack as Stack
import qualified Parun.CommandLine as CommandLine
import qualified System.Console.GetOpt as GetOpt

-- | One flag on the command line, its argument as given.
data Flag
  = Data FilePath
  | Help Bool
  | Out FilePath
  | Set String
  | Sharing Bool
  deriving (Eq, Show)

flags :: [GetOpt.OptDescr Flag]
flags =
  [ GetOpt.Option "h" ["help"] (GetOpt.NoArg $ Help True) "print this usage and exit",
    GetOpt.Option [] ["no-help"] (GetOpt.NoArg $ Help False) "",
    CommandLine.dataOption Data,
    GetOpt.Option [] ["out"] (GetOpt.ReqArg Out "DIR") "write every card accepted to this directory, the pool's included; into the pool, never overwriting, when absent",
    GetOpt.Option [] ["set"] (GetOpt.ReqArg Set "CODE") "read every card CANDIDATES says this set printed, beside those named",
    GetOpt.Option [] ["sharing"] (GetOpt.NoArg $ Sharing True) "list each accepted card's abilities, each marked new or with the pool cards sharing its wording; the default",
    GetOpt.Option [] ["no-sharing"] (GetOpt.NoArg $ Sharing False) "list the accepted cards by name alone, without wording the whole pool"
  ]

usage :: String
usage = GetOpt.usageInfo "usage: parun read [OPTION...] CANDIDATES [--] [NAME | @FILE...]\nA name beginning with - goes after the --." flags

-- | The flags on a command line, and its positional arguments; throws at its
-- first unknown option or option missing its argument.
fromArguments :: (Stack.HasCallStack, Catch.MonadThrow m) => [String] -> m ([Flag], [String])
fromArguments = CommandLine.options flags
