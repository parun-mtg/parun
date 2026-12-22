{-# LANGUAGE Safe #-}

-- | What every subcommand's command line shares: reading its options,
-- checking its positional arguments, and refusing a bad one.
module Parun.CommandLine where

import qualified Control.Exception as Exception
import qualified Control.Monad as Monad
import qualified Control.Monad.Catch as Catch
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Exceptions.InvalidOption as InvalidOption
import qualified Parun.Exceptions.MissingArgument as MissingArgument
import qualified Parun.Exceptions.ShowHelp as ShowHelp
import qualified Parun.Exceptions.UnexpectedArgument as UnexpectedArgument
import qualified Parun.Exceptions.UnknownOption as UnknownOption
import qualified Parun.Extra.Exception as Exception.Extra
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.DataRoot as DataRoot
import qualified System.Console.GetOpt as GetOpt
import qualified System.Exit as Exit
import qualified System.IO as IO

-- | The options on a command line, in order, and its positional arguments;
-- throws at its first unknown option or option missing its argument.
options :: (Stack.HasCallStack, Catch.MonadThrow m) => [GetOpt.OptDescr f] -> [String] -> m ([f], [String])
options descriptions arguments = do
  let (fs, positional, unknown, problems) = GetOpt.getOpt' GetOpt.Permute descriptions arguments
  Foldable.traverse_ (Exception.Extra.throw . UnknownOption.MkUnknownOption) unknown
  Foldable.traverse_ (Exception.Extra.throw . InvalidOption.MkInvalidOption . List.dropWhileEnd Char.isSpace) problems
  pure (fs, positional)

-- | Checks positional arguments against the names of those required, in
-- order, and the most allowed, any number when 'Nothing': throws at the
-- first required one missing, else at the first extra one.
positionals :: (Stack.HasCallStack, Catch.MonadThrow m) => [String] -> Maybe Natural.Natural -> [String] -> m ()
positionals required most given = do
  Foldable.traverse_ (Exception.Extra.throw . MissingArgument.MkMissingArgument) . take 1 $ List.genericDrop (List.genericLength given :: Natural.Natural) required
  Foldable.traverse_ (Exception.Extra.throw . UnexpectedArgument.MkUnexpectedArgument) . take 1 $ foldMap (\x -> List.genericDrop x given) most

-- | `--data DIR`, the directory a command reads parun's data from, the same
-- on every command that reads it.
dataOption :: (FilePath -> f) -> GetOpt.OptDescr f
dataOption flag = GetOpt.Option [] ["data"] (GetOpt.ReqArg flag "DIR") "read cards, decks, formats and the rest from this directory; data in the working directory when absent"

-- | The data directory of a command line without `--data`.
defaultData :: DataRoot.DataRoot
defaultData = DataRoot.MkDataRoot "data"

-- | The config, once the data directory it names is found to be one, unless
-- it asks for the usage; else 'InvalidOption.InvalidOption' naming it, so a
-- mistyped `--data` stops before any file under it is read.
withData :: (Stack.HasCallStack) => (c -> Bool) -> (c -> DataRoot.DataRoot) -> c -> IO c
withData help dataRoot config = do
  let directory = DataRoot.unwrap (dataRoot config)
  present <- if help config then pure True else Directory.doesDirectoryExist directory
  config <$ Monad.unless present (Exception.Extra.throw (InvalidOption.MkInvalidOption ("not a data directory: " <> directory)))

-- | The value an option's argument parses as, or 'InvalidOption.InvalidOption'
-- saying `problem` where it parses as none.
orInvalid :: (Stack.HasCallStack, Catch.MonadThrow m) => String -> Maybe a -> m a
orInvalid problem = maybe (Exception.Extra.throw $ InvalidOption.MkInvalidOption problem) pure

-- | The config a command line asks for, or the exit 'refusals' makes of it
-- under this usage: its parse, and 'ShowHelp.ShowHelp' when the config asks
-- for the usage instead.
configured :: (Stack.HasCallStack) => String -> (c -> Bool) -> IO c -> IO c
configured usage help parse = Exception.catches (parse >>= \c -> c <$ Monad.when (help c) (Exception.Extra.throw ShowHelp.MkShowHelp)) (refusals usage)

-- | What a command line that asks for no run comes to: the usage on standard
-- output for 'ShowHelp.ShowHelp', and otherwise the problem and the usage on
-- standard error and a failed exit.
refusals :: String -> [Exception.Handler a]
refusals usage =
  let refuse :: (Exception.Exception e) => e -> IO a
      refuse e = do
        IO.hPutStrLn IO.stderr $ Exception.displayException e
        IO.hPutStr IO.stderr usage
        Exit.exitFailure
   in [ Exception.Handler $ \ShowHelp.MkShowHelp -> putStr usage >> Exit.exitSuccess,
        Exception.Handler $ \e -> refuse (e :: MissingArgument.MissingArgument),
        Exception.Handler $ \e -> refuse (e :: UnexpectedArgument.UnexpectedArgument),
        Exception.Handler $ \e -> refuse (e :: UnknownOption.UnknownOption),
        Exception.Handler $ \e -> refuse (e :: InvalidOption.InvalidOption)
      ]
