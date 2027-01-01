{-# LANGUAGE Safe #-}

module Parun.Codec.TransformTriggerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TransformTrigger as TransformTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TransformTrigger as TransformTrigger

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TransformTrigger" $ do
  Spec.it s "writes no key for the defaults" $
    CommonSpec.assertCodec s TransformTrigger.codec TransformTrigger.defaultValue " {} "
  -- Howlpack Piper's "transforms into Wildsong Howler", its own name.
  Spec.it s "round-trips a Self subject into itself" $
    CommonSpec.assertCodec
      s
      TransformTrigger.codec
      TransformTrigger.defaultValue {TransformTrigger.intoItself = True}
      " {\"intoItself\":true} "
  -- Cult of the Waxing Moon's bystander Filter. No printable value writes both
  -- keys: intoItself beside a Matching subject is unprinted
  -- (Parun.Types.TransformTrigger), and the case above carries it.
  Spec.it s "round-trips a Matching subject" $
    CommonSpec.assertCodec
      s
      TransformTrigger.codec
      TransformTrigger.defaultValue {TransformTrigger.permanent = ActingPermanent.Matching (Filter.Not (Filter.HasSubtype (Subtype.Listed ListedSubtype.Human)))}
      " {\"permanent\":{\"type\":\"Matching\",\"value\":{\"type\":\"Not\",\"value\":{\"type\":\"HasSubtype\",\"value\":\"Human\"}}}} "
