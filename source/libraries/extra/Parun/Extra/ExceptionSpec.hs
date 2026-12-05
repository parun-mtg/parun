{-# LANGUAGE Safe #-}

module Parun.Extra.ExceptionSpec where

import qualified Control.Exception as Exception
import qualified GHC.Stack as Stack
import qualified Parun.Extra.Exception as Exception.Extra
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Applicative m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Extra.Exception" $ do
  Spec.describe s "throw" $ do
    Spec.it s "throws the exception" $ do
      Spec.assertEq s (either Exception.fromException (const Nothing) (Exception.Extra.throw Exception.DivideByZero :: Either Exception.SomeException ())) $ Just Exception.DivideByZero
