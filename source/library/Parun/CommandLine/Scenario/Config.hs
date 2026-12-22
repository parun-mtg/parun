{-# LANGUAGE Safe #-}

-- | What `parun scenario`'s command line asks for.
module Parun.CommandLine.Scenario.Config where

import qualified Control.Monad as Monad
import qualified Control.Monad.Catch as Catch
import qualified Data.Foldable as Foldable
import qualified GHC.Stack as Stack
import qualified Parun.CommandLine as CommandLine
import qualified Parun.CommandLine.Completion.Command as Command
import qualified Parun.CommandLine.Completion.Value as Value
import qualified Parun.CommandLine.Scenario.Flag as Flag
import qualified Parun.Types.DataRoot as DataRoot

-- | Whether to perturb each scenario that runs clean, the scenario files, in
-- order (none only when the usage is asked for), the data directory, and
-- whether to print the usage instead.
data Config = MkConfig
  { perturb :: Bool,
    files :: [FilePath],
    dataRoot :: DataRoot.DataRoot,
    help :: Bool
  }
  deriving (Eq, Show)

-- | The config of a command line with no flags and no file.
initial :: Config
initial = MkConfig {perturb = False, files = [], dataRoot = CommandLine.defaultData, help = False}

-- | The config the flags ask for, each in turn over 'initial', reading the
-- files from the positional arguments; throws when there is none.
fromFlags :: (Stack.HasCallStack, Catch.MonadThrow m) => [Flag.Flag] -> [String] -> m Config
fromFlags fs positional = do
  config <- Foldable.foldlM applyFlag initial fs
  Monad.unless (help config) $ CommandLine.positionals ["FILE"] Nothing positional
  pure config {files = positional}

applyFlag :: (Catch.MonadThrow m) => Config -> Flag.Flag -> m Config
applyFlag config flag = case flag of
  Flag.Data d -> pure config {dataRoot = DataRoot.MkDataRoot d}
  Flag.Help b -> pure config {help = b}
  Flag.Perturb b -> pure config {perturb = b}

-- | `parun scenario` as tab completion sees it.
command :: Command.Command
command =
  (Command.new "scenario" Flag.flags) {Command.values = [("data", Value.MkFiles)], Command.rest = Just Value.MkFiles}
