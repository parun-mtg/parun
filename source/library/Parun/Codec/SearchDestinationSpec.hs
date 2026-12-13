{-# LANGUAGE Safe #-}

module Parun.Codec.SearchDestinationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SearchDestination as SearchDestination
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.SearchDestination as SearchDestination

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SearchDestination" $ do
  Spec.it s "Battlefield" $
    Common.assertCodec
      s
      SearchDestination.codec
      SearchDestination.Battlefield
      " \"Battlefield\" "
  Spec.it s "BattlefieldTapped" $
    Common.assertCodec
      s
      SearchDestination.codec
      SearchDestination.BattlefieldTapped
      " \"BattlefieldTapped\" "
  Spec.it s "RevealThenHand" $
    Common.assertCodec
      s
      SearchDestination.codec
      SearchDestination.RevealThenHand
      " \"RevealThenHand\" "
  Spec.it s "Exile" $
    Common.assertCodec
      s
      SearchDestination.codec
      SearchDestination.Exile
      " \"Exile\" "
  Spec.it s "BattlefieldAttachedOrHand" $
    Common.assertCodec
      s
      SearchDestination.codec
      SearchDestination.BattlefieldAttachedOrHand
      " \"BattlefieldAttachedOrHand\" "
  Spec.it s "BattlefieldAttached" $
    Common.assertCodec
      s
      SearchDestination.codec
      SearchDestination.BattlefieldAttached
      " \"BattlefieldAttached\" "
  Spec.it s "Reveal" $
    Common.assertCodec
      s
      SearchDestination.codec
      SearchDestination.Reveal
      " \"Reveal\" "
  Spec.it s "Stay" $
    Common.assertCodec
      s
      SearchDestination.codec
      SearchDestination.Stay
      " \"Stay\" "
  Spec.it s "RevealThenTop" $
    Common.assertCodec
      s
      SearchDestination.codec
      SearchDestination.RevealThenTop
      " \"RevealThenTop\" "
  Spec.it s "Top" $
    Common.assertCodec
      s
      SearchDestination.codec
      (SearchDestination.Top 0)
      " \"Top\" "
  Spec.it s "Top beneath two cards" $
    Common.assertCodec
      s
      SearchDestination.codec
      (SearchDestination.Top 2)
      " { \"Beneath\": 2 } "
  Spec.it s "Hand" $
    Common.assertCodec
      s
      SearchDestination.codec
      SearchDestination.Hand
      " \"Hand\" "
  Spec.it s "has a schema" $
    Common.assertHasSchema s SearchDestination.codec
