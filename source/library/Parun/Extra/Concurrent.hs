{-# LANGUAGE Safe #-}

module Parun.Extra.Concurrent where

import qualified Control.Concurrent as Concurrent
import qualified Control.Exception as Exception
import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.IORef as IORef
import qualified Data.Traversable as Traversable

-- | How many threads run at once: the runtime's -N.
capabilities :: IO Int
capabilities = Concurrent.getNumCapabilities

-- | Starts the actions, taken in order by this many threads, and answers what
-- waits for each: its result, or what it threw.
started :: Int -> [IO a] -> IO [IO a]
started threads actions = do
  jobs <- Traversable.for actions $ \action -> fmap ((,) action) Concurrent.newEmptyMVar
  queue <- IORef.newIORef jobs
  let worker = do
        next <- IORef.atomicModifyIORef' queue $ \q -> case q of
          [] -> ([], Nothing)
          job : rest -> (rest, Just job)
        Foldable.for_ next $ \(action, done) -> do
          Exception.try action >>= Concurrent.putMVar done
          worker
  Monad.replicateM_ (max 1 threads) (Concurrent.forkIO worker)
  pure (fmap (\(_, done) -> Concurrent.readMVar done >>= either (\problem -> Exception.throwIO (problem :: Exception.SomeException)) pure) jobs)
