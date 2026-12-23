{-# LANGUAGE Safe #-}

module Parun.Codec.TappedToPaySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TappedToPay as TappedToPay
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.TappedToPay as TappedToPay

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TappedToPay" $ do
  Spec.it s "MkTappedToPay, every key" $
    CommonSpec.assertCodec
      s
      TappedToPay.codec
      ( TappedToPay.MkTappedToPay
          { TappedToPay.permanent = ObjectId.MkObjectId 7,
            TappedToPay.source = ObjectId.MkObjectId 9,
            TappedToPay.keyword = Just KeywordFamily.Teamwork
          }
      )
      " {\"keyword\":\"Teamwork\",\"permanent\":7,\"source\":9} "
  Spec.it s "MkTappedToPay, no keyword" $
    CommonSpec.assertCodec
      s
      TappedToPay.codec
      ( TappedToPay.MkTappedToPay
          { TappedToPay.permanent = ObjectId.MkObjectId 7,
            TappedToPay.source = ObjectId.MkObjectId 9,
            TappedToPay.keyword = Nothing
          }
      )
      " {\"permanent\":7,\"source\":9} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s TappedToPay.codec
