{-# LANGUAGE Safe #-}

-- | `parun ab`'s command line, loosely parsed: each flag with its argument as
-- given, checked only as 'Parun.Play.Ab.Config.fromFlags' reads it.
module Parun.Play.Ab.Flag where

import qualified Control.Monad.Catch as Catch
import qualified Data.Foldable as Foldable
import qualified GHC.Stack as Stack
import qualified Parun.CommandLine as CommandLine
import qualified Parun.Play.Match.Flag as Match.Flag
import qualified System.Console.GetOpt as GetOpt

-- | One flag on the command line, its argument as given.
data Flag
  = Alpha String
  | Batch String
  | Beta String
  | Decks String
  | Jobs String
  | Limit String
  | -- | One of `parun match`'s.
    Match Match.Flag.Flag
  | MaxBatches String
  | Out FilePath
  | Share String
  deriving (Eq, Show)

flags :: [GetOpt.OptDescr Flag]
flags =
  fmap (fmap Match) (filter (\(GetOpt.Option _ long _ _) -> Foldable.all (\x -> Foldable.notElem x fixed) long) Match.Flag.flags)
    <> [ GetOpt.Option [] ["decks"] (GetOpt.ReqArg Decks "POOL") "the decks played: pauper (two fixed pairings), or two pairings a batch drawn from precon (the core sets' preconstructed decks) or standard (data/decks/standard's newest snapshot); pauper when absent",
         GetOpt.Option [] ["batch"] (GetOpt.ReqArg Batch "N") "the deals of each of a batch's two pairings, each deal two games; 20 of pauper and 10 of the others when absent",
         GetOpt.Option [] ["max-batches"] (GetOpt.ReqArg MaxBatches "N") "the batches after which the test gives up, undecided; 15 of pauper and 30 of the others when absent",
         GetOpt.Option [] ["p1"] (GetOpt.ReqArg Share "SHARE") "the share of the deals that count a better change wins, above 0.5; 0.7 when absent",
         GetOpt.Option [] ["alpha"] (GetOpt.ReqArg Alpha "CHANCE") "the chance of calling a change that wins half better; 0.05 when absent",
         GetOpt.Option [] ["beta"] (GetOpt.ReqArg Beta "CHANCE") "the chance of calling a change that wins SHARE not better; 0.05 when absent",
         GetOpt.Option [] ["jobs"] (GetOpt.ReqArg Jobs "N") "the batches played at once, the test looking after each such group; 1 when absent",
         GetOpt.Option [] ["limit"] (GetOpt.ReqArg Limit "SECONDS") "the time a game may take, by the clock, before it counts as failed and its deal is left out; 7200 when absent",
         GetOpt.Option [] ["out"] (GetOpt.ReqArg Out "DIR") "keep each finished batch under this directory, in one named for the experiment, and pick up from those there; _scratch/ab when absent"
       ]

-- | `parun match`'s flags that an experiment settles itself: its games, their
-- seeds and who plays them.
fixed :: [String]
fixed = ["seed", "games", "search", "save", "positions"]

usage :: String
usage =
  GetOpt.usageInfo
    ( unlines
        [ "usage: parun ab [OPTION...] NAME",
          "",
          "Whether a change to the search bot makes it play better. SEAT 1 is the bot with",
          "the change and SEAT 2 the bot without it, and they play each deal twice, once in",
          "each other's seats. NAME seeds the deals: the same name plays the same ones."
        ]
    )
    flags

-- | The flags on a command line, and its positional arguments; throws at its
-- first unknown option or option missing its argument.
fromArguments :: (Stack.HasCallStack, Catch.MonadThrow m) => [String] -> m ([Flag], [String])
fromArguments = CommandLine.options flags
