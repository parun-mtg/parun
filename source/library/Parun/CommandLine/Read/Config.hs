{-# LANGUAGE Safe #-}

-- | What `parun read`'s command line asks for.
module Parun.CommandLine.Read.Config where

import qualified Control.Monad as Monad
import qualified Control.Monad.Catch as Catch
import qualified Data.Foldable as Foldable
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.CommandLine as CommandLine
import qualified Parun.CommandLine.Completion.Command as Command
import qualified Parun.CommandLine.Completion.Value as Value
import qualified Parun.CommandLine.Read.Flag as Flag
import qualified Parun.Types.DataRoot as DataRoot

-- | The candidates file (absent only when the usage is asked for), where to
-- write the cards accepted, the set whose cards to read, whether to say which
-- pool cards share an accepted ability's wording, the names and @FILEs naming
-- the other cards, the data directory, and whether to print the usage instead.
data Config = MkConfig
  { candidates :: Maybe FilePath,
    out :: Maybe FilePath,
    set :: Maybe Text.Text,
    sharing :: Bool,
    names :: [Text.Text],
    dataRoot :: DataRoot.DataRoot,
    help :: Bool
  }
  deriving (Eq, Show)

-- | The config of a command line with no flags and no argument.
initial :: Config
initial = MkConfig {candidates = Nothing, out = Nothing, set = Nothing, sharing = True, names = [], dataRoot = CommandLine.defaultData, help = False}

-- | The config the flags ask for, each in turn over 'initial', reading the
-- file and then the names from the positional arguments; throws when the file
-- is missing.
fromFlags :: (Stack.HasCallStack, Catch.MonadThrow m) => [Flag.Flag] -> [String] -> m Config
fromFlags fs positional = do
  config <- Foldable.foldlM applyFlag initial fs
  Monad.unless (help config) $ CommandLine.positionals ["CANDIDATES"] Nothing positional
  pure $ case positional of
    file : rest -> config {candidates = Just file, names = fmap Text.pack rest}
    _ -> config

applyFlag :: (Catch.MonadThrow m) => Config -> Flag.Flag -> m Config
applyFlag config flag = case flag of
  Flag.Data d -> pure config {dataRoot = DataRoot.MkDataRoot d}
  Flag.Help b -> pure config {help = b}
  Flag.Out d -> pure config {out = Just d}
  Flag.Set c -> pure config {set = Just $ Text.pack c}
  Flag.Sharing b -> pure config {sharing = b}

-- | `parun read` as tab completion sees it.
command :: Command.Command
command =
  (Command.new "read" Flag.flags) {Command.values = [("data", Value.MkFiles), ("out", Value.MkFiles)], Command.positionals = [Value.MkFiles], Command.rest = Just (Value.MkPrefixed "@" Value.MkFiles)}
