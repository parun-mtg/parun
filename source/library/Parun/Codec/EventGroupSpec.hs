{-# LANGUAGE Safe #-}

module Parun.Codec.EventGroupSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EventGroup as EventGroup
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EventGroup as EventGroup

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EventGroup" $ do
  Spec.it s "the first group" $
    CommonSpec.assertCodec s EventGroup.codec EventGroup.first " 0 "
  -- CR 608.2f's groups are minted in order, and the ordering is what makes the
  -- log's "non-decreasing along the log" invariant checkable.
  Spec.it s "the group after it" $
    CommonSpec.assertCodec s EventGroup.codec (EventGroup.next EventGroup.first) " 1 "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s EventGroup.codec
