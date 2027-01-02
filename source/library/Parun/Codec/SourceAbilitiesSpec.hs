{-# LANGUAGE Safe #-}

module Parun.Codec.SourceAbilitiesSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.SourceAbilities as SourceAbilities
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourceAbilities as SourceAbilities

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SourceAbilities" $ do
  Spec.it s "Below" $
    CommonSpec.assertCodec
      s
      SourceAbilities.codec
      (SourceAbilities.Below (Set.singleton Keyword.Flash))
      " {\"type\":\"Below\",\"value\":[{\"type\":\"Flash\"}]} "
  Spec.it s "SharedBy" $
    CommonSpec.assertCodec
      s
      SourceAbilities.codec
      (SourceAbilities.SharedBy (SlotName.MkSlotName (Text.pack "thatTargetingObject")))
      " {\"type\":\"SharedBy\",\"value\":\"thatTargetingObject\"} "
