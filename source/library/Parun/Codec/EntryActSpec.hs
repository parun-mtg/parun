{-# LANGUAGE Safe #-}

module Parun.Codec.EntryActSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntryAct as EntryAct
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.EntryAct as EntryAct
import qualified Parun.Types.SacrificeCause as SacrificeCause

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryAct" $ do
  Spec.it s "Sacrifice" $
    Common.assertCodec s EntryAct.codec (EntryAct.Sacrifice SacrificeCause.Ordinary) " {\"type\":\"Sacrifice\",\"value\":\"Ordinary\"} "
  Spec.it s "RemoveCounters" $
    Common.assertCodec s EntryAct.codec EntryAct.RemoveCounters " {\"type\":\"RemoveCounters\"} "
  Spec.it s "has a schema" $ Common.assertHasSchema s EntryAct.codec
