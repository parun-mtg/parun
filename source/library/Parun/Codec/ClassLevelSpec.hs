{-# LANGUAGE Safe #-}

module Parun.Codec.ClassLevelSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ClassLevel as ClassLevel
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ClassLevel as ClassLevel

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ClassLevel" $ do
  -- CR 717.2b: the level designation, as a class level bar prints its number.
  Spec.it s "MkClassLevel" $
    CommonSpec.assertCodec
      s
      ClassLevel.codec
      (ClassLevel.MkClassLevel 2)
      " 2 "

  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ClassLevel.codec

  -- The wrapped type is Natural, so a negative number is a decode failure rather
  -- than a wrapped negative going through a partial fromInteger.
  Spec.it s "rejects a negative number" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " -1 ") >>= Codec.decode ClassLevel.codec))
      "expected a decode failure"
