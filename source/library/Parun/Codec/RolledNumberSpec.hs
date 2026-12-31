{-# LANGUAGE Safe #-}

module Parun.Codec.RolledNumberSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RolledNumber as RolledNumber
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RolledNumber as RolledNumber

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RolledNumber" $ do
  Spec.it s "Stated" $
    CommonSpec.assertCodec
      s
      RolledNumber.codec
      (RolledNumber.Stated 6)
      " {\"type\":\"Stated\",\"value\":6} "
  Spec.it s "Highest" $
    CommonSpec.assertCodec
      s
      RolledNumber.codec
      RolledNumber.Highest
      " {\"type\":\"Highest\"} "
  Spec.it s "Unread" $
    CommonSpec.assertCodec
      s
      RolledNumber.codec
      RolledNumber.Unread
      " {\"type\":\"Unread\"} "
