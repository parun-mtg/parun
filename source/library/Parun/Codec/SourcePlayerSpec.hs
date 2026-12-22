{-# LANGUAGE Safe #-}

module Parun.Codec.SourcePlayerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SourcePlayer as SourcePlayer
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.SourcePlayer as SourcePlayer

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SourcePlayer" $ do
  Spec.it s "Enchanted" $
    Common.assertCodec
      s
      SourcePlayer.codec
      SourcePlayer.Enchanted
      " {\"type\":\"Enchanted\"} "
  Spec.it s "HostController" $
    Common.assertCodec
      s
      SourcePlayer.codec
      SourcePlayer.HostController
      " {\"type\":\"HostController\"} "
  Spec.it s "Chosen" $
    Common.assertCodec
      s
      SourcePlayer.codec
      SourcePlayer.Chosen
      " {\"type\":\"Chosen\"} "
  Spec.it s "LastChoseWord" $
    Common.assertCodec
      s
      SourcePlayer.codec
      (SourcePlayer.LastChoseWord 2)
      " {\"type\":\"LastChoseWord\",\"value\":2} "
  Spec.it s "Defending" $
    Common.assertCodec
      s
      SourcePlayer.codec
      SourcePlayer.Defending
      " {\"type\":\"Defending\"} "
  Spec.it s "AttackedThisTurn" $
    Common.assertCodec
      s
      SourcePlayer.codec
      SourcePlayer.AttackedThisTurn
      " {\"type\":\"AttackedThisTurn\"} "
  Spec.it s "has a schema" $
    Common.assertHasSchema s SourcePlayer.codec
