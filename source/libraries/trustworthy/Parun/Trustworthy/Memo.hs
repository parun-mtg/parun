{-# LANGUAGE Trustworthy #-}
{-# OPTIONS_GHC -fno-cse -fno-full-laziness -Wwarn #-}

-- EXPERIMENT (#10815), never merged: memoizes projection on a game state's
-- heap identity, to measure the most sharing a state's projection could
-- save. Breaks the Safe Haskell rule (docs/adding-a-module.md).
module Parun.Trustworthy.Memo
  ( Table,
    newTable,
    unsafeNewTable,
    memoState,
    memoStateKey,
    report,
  )
where

import qualified Control.Concurrent as Concurrent
import qualified Control.Monad as Monad
import qualified Data.IORef as IORef
import qualified Data.IntMap.Strict as IntMap
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified GHC.Exts as Exts
import qualified GHC.StableName as StableName
import qualified System.Environment as Environment
import qualified System.IO as IO
import qualified System.IO.Unsafe as Unsafe
import qualified Unsafe.Coerce as Coerce

-- | Entries kept per capability.
{-# NOINLINE depth #-}
depth :: Int
depth = Unsafe.unsafePerformIO (maybe 8 read <$> Environment.lookupEnv "PARUN_MEMO_DEPTH")

data Counters = MkCounters
  { hits :: !(IORef.IORef Int),
    misses :: !(IORef.IORef Int),
    states :: !(IORef.IORef Int)
  }

data Table k a = MkTable
  { name :: String,
    caches :: IntMap.IntMap (IORef.IORef [(StableName.StableName Exts.Any, Entry k a)]),
    counters :: Counters
  }

data Entry k a = MkEntry (IORef.IORef (Map.Map k a))

{-# NOINLINE statsOn #-}
statsOn :: Bool
statsOn = Unsafe.unsafePerformIO (maybe False (const True) <$> Environment.lookupEnv "PARUN_MEMO_STATS")

{-# NOINLINE registry #-}
registry :: IORef.IORef [(String, Counters)]
registry = Unsafe.unsafePerformIO (IORef.newIORef [])

{-# NOINLINE capabilities #-}
capabilities :: Int
capabilities = 64

newTable :: String -> IO (Table k a)
newTable n = do
  cs <- Monad.forM [0 .. capabilities - 1] $ \i -> (,) i <$> IORef.newIORef []
  c <- MkCounters <$> IORef.newIORef 0 <*> IORef.newIORef 0 <*> IORef.newIORef 0
  IORef.atomicModifyIORef' registry (\r -> ((n, c) : r, ()))
  pure MkTable {name = n, caches = IntMap.fromList cs, counters = c}

{-# NOINLINE unsafeNewTable #-}
unsafeNewTable :: String -> Table k a
unsafeNewTable n = Unsafe.unsafePerformIO (newTable n)

bump :: (Counters -> IORef.IORef Int) -> Table k a -> IO ()
bump field t = Monad.when statsOn (IORef.atomicModifyIORef' (field (counters t)) (\x -> (x + 1, ())))

{-# NOINLINE memoState #-}
memoState :: Table () a -> (s -> a) -> s -> a
memoState t f s = memoStateKey t (\() -> f) () s

{-# NOINLINE memoStateKey #-}
memoStateKey :: (Ord k) => Table k a -> (k -> s -> a) -> k -> s -> a
memoStateKey t f k s = Unsafe.unsafePerformIO $ do
  key <- s `seq` StableName.makeStableName (Coerce.unsafeCoerce s :: Exts.Any)
  (cap, _) <- Concurrent.threadCapability =<< Concurrent.myThreadId
  let ref = caches t IntMap.! (cap `mod` capabilities)
  entries <- IORef.readIORef ref
  entry <- case List.lookup key entries of
    Just e -> pure e
    Nothing -> do
      bump states t
      e <- MkEntry <$> IORef.newIORef Map.empty
      IORef.writeIORef ref (take depth ((key, e) : entries))
      pure e
  let MkEntry values = entry
  m <- IORef.readIORef values
  case Map.lookup k m of
    Just v -> v <$ bump hits t
    Nothing -> do
      bump misses t
      let v = f k s
      IORef.writeIORef values (Map.insert k v m)
      pure v

report :: IO ()
report = Monad.when statsOn $ do
  r <- IORef.readIORef registry
  Monad.forM_ (List.sortOn fst r) $ \(n, c) -> do
    h <- IORef.readIORef (hits c)
    m <- IORef.readIORef (misses c)
    s <- IORef.readIORef (states c)
    let ratio a b = if b == 0 then 0 else fromIntegral a / fromIntegral b :: Double
    IO.hPutStrLn IO.stderr $
      "memo "
        <> n
        <> ": hits "
        <> show h
        <> ", misses "
        <> show m
        <> ", states "
        <> show s
        <> ", calls/state "
        <> show (ratio (h + m) s)
        <> ", hit rate "
        <> show (ratio h (h + m))
