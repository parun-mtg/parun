{-# LANGUAGE Safe #-}

module Parun.Extra.EqSpec where

import qualified Control.Exception as Exception
import qualified GHC.Stack as Stack
import qualified Parun.Extra.Eq as Eq
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> n ()
spec s = Spec.describe s "Parun.Extra.Eq" $ do
  Spec.describe s "whole" $ do
    Spec.it s "is the value" $ do
      Spec.assertEq s (Eq.whole [Just 'a', Nothing]) [Just 'a', Nothing]

    Spec.it s "evaluates what the value holds" $ do
      evaluated <- reaches (Eq.whole [Just 'a', Just unread])
      Spec.assertBool s evaluated "the last character"

-- | A value that throws once evaluated.
unread :: a
unread = errorWithoutStackTrace "unread"

-- | Whether evaluating this value, no further than its outermost constructor,
-- evaluates the 'unread' it holds.
reaches :: a -> IO Bool
reaches x = either (== Exception.ErrorCall "unread") (const False) <$> Exception.try (Exception.evaluate x)
