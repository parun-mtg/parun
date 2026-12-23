{-# LANGUAGE Safe #-}

module Parun.Codec.ColorAmongSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ColorAmong as ColorAmong
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ColorAmong as ColorAmong
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.Filter as Filter

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ColorAmong" $ do
  Spec.it s "MkColorAmong, each color" $
    CommonSpec.assertCodec
      s
      ColorAmong.codec
      (ColorAmong.MkColorAmong (Filter.HasCardType CardType.Land) Nothing)
      " {\"among\":{\"type\":\"HasCardType\",\"value\":\"Land\"}} "
  Spec.it s "MkColorAmong, one color chosen" $
    CommonSpec.assertCodec
      s
      ColorAmong.codec
      (ColorAmong.MkColorAmong (Filter.HasCardType CardType.Land) (Just ColorSpread.OneColor))
      " {\"among\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"spread\":\"OneColor\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ColorAmong.codec
