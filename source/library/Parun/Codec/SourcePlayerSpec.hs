{-# LANGUAGE Safe #-}

module Parun.Codec.SourcePlayerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SourcePlayer as SourcePlayer
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.SourcePlayer as SourcePlayer

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SourcePlayer" $ do
  Spec.it s "Enchanted" $
    CommonSpec.assertCodec
      s
      SourcePlayer.codec
      SourcePlayer.Enchanted
      " {\"type\":\"Enchanted\"} "
  Spec.it s "HostController" $
    CommonSpec.assertCodec
      s
      SourcePlayer.codec
      SourcePlayer.HostController
      " {\"type\":\"HostController\"} "
  Spec.it s "Chosen" $
    CommonSpec.assertCodec
      s
      SourcePlayer.codec
      SourcePlayer.Chosen
      " {\"type\":\"Chosen\"} "
  Spec.it s "LastChoseWord" $
    CommonSpec.assertCodec
      s
      SourcePlayer.codec
      (SourcePlayer.LastChoseWord 2)
      " {\"type\":\"LastChoseWord\",\"value\":2} "
  Spec.it s "Defending" $
    CommonSpec.assertCodec
      s
      SourcePlayer.codec
      SourcePlayer.Defending
      " {\"type\":\"Defending\"} "
  Spec.it s "Attacking" $
    CommonSpec.assertCodec
      s
      SourcePlayer.codec
      SourcePlayer.Attacking
      " {\"type\":\"Attacking\"} "
  Spec.it s "AttackedThisTurn" $
    CommonSpec.assertCodec
      s
      SourcePlayer.codec
      SourcePlayer.AttackedThisTurn
      " {\"type\":\"AttackedThisTurn\"} "
  Spec.it s "Owner" $
    CommonSpec.assertCodec
      s
      SourcePlayer.codec
      SourcePlayer.Owner
      " {\"type\":\"Owner\"} "
  Spec.it s "Controller" $
    CommonSpec.assertCodec
      s
      SourcePlayer.codec
      SourcePlayer.Controller
      " {\"type\":\"Controller\"} "
