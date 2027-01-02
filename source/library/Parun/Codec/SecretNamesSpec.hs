{-# LANGUAGE Safe #-}

module Parun.Codec.SecretNamesSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SecretNames as SecretNames
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.SecretNames as SecretNames

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SecretNames" $ do
  Spec.it s "MkSecretNames" $
    CommonSpec.assertCodec
      s
      SecretNames.codec
      (SecretNames.MkSecretNames 5 (Filter.HasCardType CardType.Creature))
      " {\"count\":5,\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
