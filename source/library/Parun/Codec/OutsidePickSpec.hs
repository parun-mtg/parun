{-# LANGUAGE Safe #-}

module Parun.Codec.OutsidePickSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.OutsidePick as OutsidePick
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.OutsidePick as OutsidePick
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.OutsidePick" $ do
  Spec.it s "MkOutsidePick" $
    CommonSpec.assertCodec
      s
      OutsidePick.codec
      (OutsidePick.MkOutsidePick PlayerRelation.Opponent 1)
      " {\"chooser\":\"Opponent\",\"count\":1} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s OutsidePick.codec
