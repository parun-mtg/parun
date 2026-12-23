{-# LANGUAGE Safe #-}

module Parun.Codec.DefendersAreSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.DefendersAre as DefendersAre
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DefendersAre as DefendersAre.Type
import qualified Parun.Types.Label as Label.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DefendersAre" $ do
  Spec.it s "in order" $
    CommonSpec.assertCodec
      s
      DefendersAre.codec
      (DefendersAre.Type.MkDefendersAre (fmap (Label.Type.MkLabel . Text.pack) ["carol", "bob"]))
      " {\"players\":[\"carol\",\"bob\"]} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s DefendersAre.codec
