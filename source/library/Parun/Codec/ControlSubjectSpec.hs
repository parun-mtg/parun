{-# LANGUAGE Safe #-}

module Parun.Codec.ControlSubjectSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ControlSubject as ControlSubject
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControlSubject as ControlSubject
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerActsOn as PlayerActsOn
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ControlSubject" $ do
  Spec.it s "Self" $
    CommonSpec.assertCodec s ControlSubject.codec ControlSubject.Self " {\"type\":\"Self\"} "
  Spec.it s "Bound" $
    CommonSpec.assertCodec s ControlSubject.codec (ControlSubject.Bound (SlotName.MkSlotName (Text.pack "target"))) " {\"type\":\"Bound\",\"value\":\"target\"} "
  Spec.it s "Matching" $
    CommonSpec.assertCodec
      s
      ControlSubject.codec
      (ControlSubject.Matching (PlayerActsOn.MkPlayerActsOn PlayerRelation.Opponent (Filter.And [])))
      " {\"type\":\"Matching\",\"value\":{\"player\":\"Opponent\",\"filter\":{\"type\":\"And\",\"value\":[]}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ControlSubject.codec
