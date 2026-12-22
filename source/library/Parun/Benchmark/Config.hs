{-# LANGUAGE Safe #-}

-- | What `parun bench`'s command line asks for.
module Parun.Benchmark.Config where

import qualified Control.Monad.Catch as Catch
import qualified Data.Foldable as Foldable
import qualified Data.Text as Text
import qualified Parun.Benchmark.Flag as Flag
import qualified Parun.CommandLine as CommandLine
import qualified Parun.CommandLine.Completion.Command as Command
import qualified Parun.CommandLine.Completion.Value as Value
import qualified Parun.Types.DataRoot as DataRoot

-- | The substrings selecting benchmarks (any of them; every benchmark when
-- none), where to write the results, the data directory, and whether to
-- print the usage instead.
data Config = MkConfig
  { patterns :: [Text.Text],
    json :: Maybe FilePath,
    dataRoot :: DataRoot.DataRoot,
    help :: Bool
  }
  deriving (Eq, Show)

-- | The config of a command line with no flags.
initial :: Config
initial = MkConfig {patterns = [], json = Nothing, dataRoot = CommandLine.defaultData, help = False}

-- | The config the flags ask for, each in turn over 'initial'.
fromFlags :: (Catch.MonadThrow m) => [Flag.Flag] -> m Config
fromFlags = Foldable.foldlM applyFlag initial

applyFlag :: (Catch.MonadThrow m) => Config -> Flag.Flag -> m Config
applyFlag config flag = case flag of
  Flag.Data d -> pure config {dataRoot = DataRoot.MkDataRoot d}
  Flag.Help b -> pure config {help = b}
  Flag.Json file -> pure config {json = Just file}
  Flag.Pattern p -> pure config {patterns = patterns config <> [Text.pack p]}

-- | `parun bench` as tab completion sees it.
command :: Command.Command
command =
  (Command.new "bench" Flag.flags) {Command.values = [("data", Value.MkFiles), ("json", Value.MkFiles)]}
