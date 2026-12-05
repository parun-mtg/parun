{-# LANGUAGE Safe #-}

module Parun.Extra.Exception where

import qualified Control.Exception as Exception
import qualified Control.Monad.Catch as Catch
import qualified GHC.Stack as Stack

-- | Throws the exception with the caller's call stack, freezing it here so
-- the stack names the throw and no frame inside this helper.
throw :: (Stack.HasCallStack, Exception.Exception e, Catch.MonadThrow m) => e -> m a
throw e = Stack.withFrozenCallStack (Catch.throwM e)
