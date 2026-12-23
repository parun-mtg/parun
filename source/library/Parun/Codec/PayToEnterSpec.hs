{-# LANGUAGE Safe #-}

module Parun.Codec.PayToEnterSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PayToEnter as PayToEnter
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PayToEnter as PayToEnter
import qualified Parun.Types.PayToEnterBy as PayToEnterBy
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PayToEnter" $ do
  Spec.it s "MkPayToEnter" $
    CommonSpec.assertCodec
      s
      PayToEnter.codec
      ( PayToEnter.MkPayToEnter
          { PayToEnter.count = 1,
            PayToEnter.filter = Filter.HasSubtype Subtype.Forest,
            PayToEnter.by = PayToEnterBy.Sacrificing
          }
      )
      " {\"by\":\"Sacrificing\",\"count\":1,\"filter\":{\"type\":\"HasSubtype\",\"value\":\"Forest\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PayToEnter.codec
