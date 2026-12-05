{-# LANGUAGE Safe #-}

module Parun.Exceptions.AssertionFailed where

import qualified Control.Exception as Exception
import qualified Data.Text as Text
import qualified GHC.Stack as Stack

-- | A test's assertion did not hold: its message, and the call stack it was
-- made from.
data AssertionFailed = MkAssertionFailed
  { message :: Text.Text,
    stack :: Stack.CallStack
  }
  deriving (Show)

instance Exception.Exception AssertionFailed where
  displayException e = Text.unpack (message e) <> "\n" <> Stack.prettyCallStack (stack e)
