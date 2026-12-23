{-# LANGUAGE Safe #-}

module Parun.Codec.GroupQuantifierSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.GroupQuantifier as GroupQuantifier
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.Ties as Ties

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.GroupQuantifier" $ do
  Spec.it s "AnyMember" $ CommonSpec.assertCodec s GroupQuantifier.codec GroupQuantifier.AnyMember " \"AnyMember\" "
  Spec.it s "MostCommon, ties included" $ CommonSpec.assertCodec s GroupQuantifier.codec (GroupQuantifier.MostCommon Ties.TiesIncluded) " \"MostCommon\" "
  Spec.it s "MostCommon, ties excluded" $ CommonSpec.assertCodec s GroupQuantifier.codec (GroupQuantifier.MostCommon Ties.TiesExcluded) " \"UniquelyMostCommon\" "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s GroupQuantifier.codec
