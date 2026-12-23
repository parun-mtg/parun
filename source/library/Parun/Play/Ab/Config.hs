{-# LANGUAGE Safe #-}

-- | What `parun ab`'s command line asks for, each flag's argument checked.
module Parun.Play.Ab.Config where

import qualified Control.Monad as Monad
import qualified Control.Monad.Catch as Catch
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.CommandLine as CommandLine
import qualified Parun.CommandLine.Completion.Command as Command
import qualified Parun.CommandLine.Completion.Value as Value
import qualified Parun.Play.Ab.Flag as Flag
import qualified Parun.Play.Ab.Pool as Pool
import qualified Parun.Play.Match.Config as Match.Config
import qualified Parun.Types.AbOptions as AbOptions
import qualified Parun.Types.MatchOptions as MatchOptions
import qualified Parun.Types.SequentialTest as SequentialTest
import qualified Text.Read as Read

-- | What is played, and `parun match`'s config: the bots, seat 1's the one
-- with the change, and as its one file the experiment's name.
data Config = MkConfig
  { options :: AbOptions.AbOptions,
    match :: Match.Config.Config
  }
  deriving (Eq, Show)

help :: Config -> Bool
help = Match.Config.help . match

-- | The config the flags ask for, both seats searching. A flag for both seats
-- is read before any for one ('Match.Config.oneSeat'), wherever it stands.
-- Throws at a flag whose argument is no good or a missing, extra or unusable
-- name.
fromFlags :: (Stack.HasCallStack, Catch.MonadThrow m) => [Flag.Flag] -> [String] -> m Config
fromFlags fs positional = do
  asked <- Foldable.foldlM applyFlag AbOptions.none fs
  let (own, shared) = List.partition Match.Config.oneSeat (Foldable.concatMap (\f -> case f of Flag.Match x -> [x]; _ -> []) fs)
  config <- Match.Config.fromFlags ["NAME"] (Just 1) (shared <> own) positional
  let bots = Match.Config.options config
  Monad.unless (Match.Config.help config) . Foldable.for_ positional $
    \name -> CommandLine.orInvalid ("not a name of letters, digits, - and _: " <> name) (Monad.guard (isName name))
  pure MkConfig {options = asked, match = config {Match.Config.options = bots {MatchOptions.searching = Set.fromList Match.Config.seats}}}

-- | Whether a name can be a directory's.
isName :: String -> Bool
isName name = not (Foldable.null name) && Foldable.all (\c -> Char.isAscii c && Char.isAlphaNum c || c == '-' || c == '_') name

applyFlag :: (Stack.HasCallStack, Catch.MonadThrow m) => AbOptions.AbOptions -> Flag.Flag -> m AbOptions.AbOptions
applyFlag o flag =
  let test = AbOptions.test o
      positive what s = CommandLine.orInvalid ("not a number of " <> what <> ": " <> s) (Monad.mfilter (> 0) (Read.readMaybe s))
      between low high what s = CommandLine.orInvalid ("not a " <> what <> ": " <> s) (Monad.mfilter (\x -> x > low && x < high) (Read.readMaybe s))
   in case flag of
        Flag.Alpha s -> between 0 0.5 "chance between 0 and 0.5" s >>= \x -> pure o {AbOptions.test = test {SequentialTest.alpha = x}}
        Flag.Batch s -> positive "deals" s >>= \n -> pure o {AbOptions.batch = Just n}
        Flag.Beta s -> between 0 0.5 "chance between 0 and 0.5" s >>= \x -> pure o {AbOptions.test = test {SequentialTest.beta = x}}
        Flag.Decks s -> CommandLine.orInvalid ("not a pool of decks, pauper, precon or standard: " <> s) (Pool.named s) >>= \pool -> pure o {AbOptions.decks = pool}
        Flag.Jobs s -> positive "batches at once" s >>= \n -> pure o {AbOptions.jobs = n}
        Flag.Limit s -> positive "seconds" s >>= \n -> pure o {AbOptions.limit = n}
        Flag.Match _ -> pure o
        Flag.MaxBatches s -> positive "batches" s >>= \n -> pure o {AbOptions.maxBatches = Just n}
        Flag.Out d -> pure o {AbOptions.out = d}
        Flag.Share s -> between 0.5 1 "share between 0.5 and 1" s >>= \x -> pure o {AbOptions.test = test {SequentialTest.share = x}}

-- | `parun ab` as tab completion sees it: `parun match`'s values, and its own.
command :: Command.Command
command =
  (Command.new "ab" Flag.flags)
    { Command.values = Command.values Match.Config.command <> [("decks", Value.MkChoices (fmap Pool.name [minBound .. maxBound])), ("out", Value.MkFiles)],
      Command.positionals = [Value.MkOpaque]
    }
