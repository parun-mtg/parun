{-# LANGUAGE Safe #-}

module Parun.Codec.FilterPerspectiveSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.FilterPerspective as FilterPerspective
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.FilterPerspective as FilterPerspective
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourcePlayer as SourcePlayer

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.FilterPerspective" $ do
  Spec.it s "OfBound" $
    CommonSpec.assertCodec
      s
      FilterPerspective.codec
      (FilterPerspective.OfBound (SlotName.MkSlotName (Text.pack "thatPlayer")))
      " {\"type\":\"OfBound\",\"value\":\"thatPlayer\"} "
  Spec.it s "OfHolder" $
    CommonSpec.assertCodec
      s
      FilterPerspective.codec
      (FilterPerspective.OfHolder Holder.Owner)
      " {\"type\":\"OfHolder\",\"value\":\"Owner\"} "
  -- Captain Eberhart's "your opponents", of a caster who may be anyone.
  Spec.it s "NamedBySource" $
    CommonSpec.assertCodec
      s
      FilterPerspective.codec
      (FilterPerspective.NamedBySource SourcePlayer.Controller)
      " {\"type\":\"NamedBySource\",\"value\":{\"type\":\"Controller\"}} "
