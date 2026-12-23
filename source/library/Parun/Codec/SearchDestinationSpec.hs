{-# LANGUAGE Safe #-}

module Parun.Codec.SearchDestinationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SearchDestination as SearchDestination
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.SearchDestination as SearchDestination

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SearchDestination" $ do
  Spec.it s "Battlefield" $
    CommonSpec.assertCodec
      s
      SearchDestination.codec
      SearchDestination.Battlefield
      " \"Battlefield\" "
  Spec.it s "BattlefieldTapped" $
    CommonSpec.assertCodec
      s
      SearchDestination.codec
      SearchDestination.BattlefieldTapped
      " \"BattlefieldTapped\" "
  Spec.it s "RevealThenHand" $
    CommonSpec.assertCodec
      s
      SearchDestination.codec
      SearchDestination.RevealThenHand
      " \"RevealThenHand\" "
  Spec.it s "Exile" $
    CommonSpec.assertCodec
      s
      SearchDestination.codec
      SearchDestination.Exile
      " \"Exile\" "
  Spec.it s "BattlefieldAttachedOrHand" $
    CommonSpec.assertCodec
      s
      SearchDestination.codec
      SearchDestination.BattlefieldAttachedOrHand
      " \"BattlefieldAttachedOrHand\" "
  Spec.it s "BattlefieldAttached" $
    CommonSpec.assertCodec
      s
      SearchDestination.codec
      SearchDestination.BattlefieldAttached
      " \"BattlefieldAttached\" "
  Spec.it s "Reveal" $
    CommonSpec.assertCodec
      s
      SearchDestination.codec
      SearchDestination.Reveal
      " \"Reveal\" "
  Spec.it s "Stay" $
    CommonSpec.assertCodec
      s
      SearchDestination.codec
      SearchDestination.Stay
      " \"Stay\" "
  Spec.it s "RevealThenTop" $
    CommonSpec.assertCodec
      s
      SearchDestination.codec
      SearchDestination.RevealThenTop
      " \"RevealThenTop\" "
  Spec.it s "Top" $
    CommonSpec.assertCodec
      s
      SearchDestination.codec
      (SearchDestination.Top 0)
      " \"Top\" "
  Spec.it s "Top beneath two cards" $
    CommonSpec.assertCodec
      s
      SearchDestination.codec
      (SearchDestination.Top 2)
      " { \"Beneath\": 2 } "
  Spec.it s "Hand" $
    CommonSpec.assertCodec
      s
      SearchDestination.codec
      SearchDestination.Hand
      " \"Hand\" "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s SearchDestination.codec
