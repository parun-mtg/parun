{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- | What `parun test`'s command line asks for, each flag's argument checked.
module Parun.Test.Config where

import qualified Control.Monad.Catch as Catch
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.CommandLine as CommandLine
import qualified Parun.CommandLine.Completion.Command as Command
import qualified Parun.CommandLine.Completion.Value as Value
import qualified Parun.Exceptions.InvalidOption as InvalidOption
import qualified Parun.Extra.Exception as Exception.Extra
import qualified Parun.Play.Key as Key
import qualified Parun.Test.Flag as Flag
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Key as Key.Type
import qualified Text.Read as Read

-- | The substrings selecting cases (any of them; every case when none), the
-- per-case budget in microseconds, the shuffle's seed, where to write the
-- run's report, whether to list the selected cases instead of running them,
-- whether to stop at the first failure, the data directory the specs read,
-- and whether to print the usage instead.
data Config = MkConfig
  { patterns :: [Text.Text],
    timeout :: Maybe Natural.Natural,
    seed :: Maybe Key.Type.Key,
    json :: Maybe FilePath,
    list :: Bool,
    failFast :: Bool,
    dataRoot :: DataRoot.DataRoot,
    help :: Bool
  }
  deriving (Eq, Show)

-- | The config of a command line with no flags.
initial :: Config
initial = MkConfig {patterns = [], timeout = Nothing, seed = Nothing, json = Nothing, list = False, failFast = False, dataRoot = CommandLine.defaultData, help = False}

-- | The config the flags ask for, each in turn over 'initial'; throws at the
-- first whose argument is no good.
fromFlags :: (Stack.HasCallStack, Catch.MonadThrow m) => [Flag.Flag] -> m Config
fromFlags = Foldable.foldlM applyFlag initial

applyFlag :: (Stack.HasCallStack, Catch.MonadThrow m) => Config -> Flag.Flag -> m Config
applyFlag config flag =
  let invalid :: (Stack.HasCallStack, Catch.MonadThrow m1) => String -> m1 a
      invalid problem = Exception.Extra.throw $ InvalidOption.MkInvalidOption problem
   in case flag of
        Flag.Data d -> pure config {dataRoot = DataRoot.MkDataRoot d}
        Flag.FailFast b -> pure config {failFast = b}
        Flag.Help b -> pure config {help = b}
        Flag.Json file -> pure config {json = Just file}
        Flag.List b -> pure config {list = b}
        Flag.Pattern p -> pure config {patterns = patterns config <> [Text.pack p]}
        Flag.Seed k -> maybe (invalid $ "not a seed: " <> k) (\x -> pure config {seed = Just x}) . Key.fromHex $ Text.pack k
        Flag.Timeout d -> maybe (invalid $ "not a duration: " <> d) (\n -> pure config {timeout = Just n}) $ duration d

-- | A duration in microseconds: a count of seconds, or of the unit it ends in.
duration :: String -> Maybe Natural.Natural
duration s = do
  let (digits, unit) = span Char.isDigit s
  n <- Read.readMaybe digits
  scale <- case unit of
    "" -> Just 1000000
    "ms" -> Just 1000
    "s" -> Just 1000000
    "m" -> Just 60000000
    "h" -> Just 3600000000
    _ -> Nothing
  pure $ n * scale

-- | `parun test` as tab completion sees it.
command :: Command.Command
command =
  (Command.new "test" Flag.flags) {Command.values = [("data", Value.MkFiles), ("json", Value.MkFiles)]}
