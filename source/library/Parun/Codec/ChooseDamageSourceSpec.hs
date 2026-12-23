{-# LANGUAGE Safe #-}

module Parun.Codec.ChooseDamageSourceSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChooseDamageSource as ChooseDamageSource
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChooseDamageSource as ChooseDamageSource
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChooseDamageSource" $ do
  Spec.it s "MkChooseDamageSource, a source you control (Desperate Gambit)" $
    CommonSpec.assertCodec
      s
      ChooseDamageSource.codec
      ( ChooseDamageSource.MkChooseDamageSource
          { ChooseDamageSource.filter = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You),
            ChooseDamageSource.slot = SlotName.MkSlotName (Text.pack "source")
          }
      )
      " {\"filter\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}},\"slot\":\"source\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ChooseDamageSource.codec
