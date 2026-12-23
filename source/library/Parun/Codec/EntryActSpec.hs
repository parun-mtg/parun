{-# LANGUAGE Safe #-}

module Parun.Codec.EntryActSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntryAct as EntryAct
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EntryAct as EntryAct
import qualified Parun.Types.SacrificeCause as SacrificeCause

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryAct" $ do
  Spec.it s "Sacrifice" $
    CommonSpec.assertCodec s EntryAct.codec (EntryAct.Sacrifice SacrificeCause.Ordinary) " {\"type\":\"Sacrifice\",\"value\":\"Ordinary\"} "
  Spec.it s "RemoveCounters" $
    CommonSpec.assertCodec s EntryAct.codec EntryAct.RemoveCounters " {\"type\":\"RemoveCounters\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s EntryAct.codec
