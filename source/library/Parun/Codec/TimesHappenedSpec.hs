{-# LANGUAGE Safe #-}

module Parun.Codec.TimesHappenedSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TimesHappened as TimesHappened
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.Happening as Happening
import qualified Parun.Types.TimesHappened as TimesHappened
import qualified Parun.Types.WhichTurn as WhichTurn

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TimesHappened" $ do
  Spec.it s "this turn omits the turn" $
    Common.assertCodec
      s
      TimesHappened.codec
      (TimesHappened.MkTimesHappened {TimesHappened.happening = Happening.BecameTapped, TimesHappened.turn = WhichTurn.ThisTurn})
      " {\"happening\":{\"type\":\"BecameTapped\"}} "
  Spec.it s "this game" $
    Common.assertCodec
      s
      TimesHappened.codec
      (TimesHappened.MkTimesHappened {TimesHappened.happening = Happening.Mutated, TimesHappened.turn = WhichTurn.ThisGame})
      " {\"happening\":{\"type\":\"Mutated\"},\"turn\":\"ThisGame\"} "
  Spec.it s "has a schema" $ Common.assertHasSchema s TimesHappened.codec
