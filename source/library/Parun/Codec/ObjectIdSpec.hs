{-# LANGUAGE Safe #-}

module Parun.Codec.ObjectIdSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectId as ObjectId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ObjectId" $ do
  Spec.it s "MkObjectId" $
    CommonSpec.assertCodec
      s
      ObjectId.codec
      (ObjectId.MkObjectId 7)
      " 7 "

  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ObjectId.codec

  -- The wrapped type is Natural, so a negative number is a decode failure
  -- rather than a wrapped negative going through a partial fromInteger.
  Spec.it s "rejects a negative number" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " -1 ") >>= Codec.decode ObjectId.codec))
      "expected a decode failure"
