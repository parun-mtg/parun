{-# LANGUAGE Safe #-}

module Parun.Extra.ConcurrentSpec where

import qualified Control.Concurrent as Concurrent
import qualified Control.Exception as Exception
import qualified Parun.Extra.Concurrent as Extra
import qualified Parun.Spec as Spec

spec :: (Monad n) => Spec.Spec IO n -> n ()
spec s = Spec.describe s "Parun.Extra.Concurrent" $ do
  Spec.describe s "started" $ do
    Spec.it s "answers in the order given, whichever finishes first" $ do
      second <- Concurrent.newEmptyMVar
      waits <- Extra.started 2 ['a' <$ Concurrent.takeMVar second, 'b' <$ Concurrent.putMVar second ()]
      answered <- sequenceA waits
      Spec.assertEq s answered "ab"
    Spec.it s "runs more actions than it has threads" $ do
      answered <- Extra.started 2 (fmap pure [1 .. 100 :: Int]) >>= sequenceA
      Spec.assertEq s answered [1 .. 100]
    Spec.it s "runs no more at once than it has threads" $ do
      running <- Concurrent.newMVar (0 :: Int)
      let action = do
            now <- Concurrent.modifyMVar running (\n -> pure (n + 1, n + 1))
            Concurrent.threadDelay 1000
            now <$ Concurrent.modifyMVar_ running (pure . subtract 1)
      seen <- Extra.started 2 (replicate 20 action) >>= sequenceA
      Spec.assertEq s (filter (> 2) seen) []
    Spec.it s "throws what an action threw where it is waited for, the rest still run" $ do
      waits <- Extra.started 1 [Exception.throwIO Exception.UserInterrupt, pure 'b']
      outcomes <- traverse Exception.try waits
      Spec.assertEq s outcomes [Left Exception.UserInterrupt, Right 'b']
