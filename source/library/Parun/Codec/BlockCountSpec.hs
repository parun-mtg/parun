{-# LANGUAGE Safe #-}

module Parun.Codec.BlockCountSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.BlockCount as BlockCount
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BlockCount as BlockCount
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Filter as Filter

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BlockCount" $ do
  Spec.it s "Once" $
    CommonSpec.assertCodec s BlockCount.codec BlockCount.Once " {\"type\":\"Once\"} "
  -- Loyal Sentry's "blocks a creature".
  Spec.it s "EachCreature" $
    CommonSpec.assertCodec
      s
      BlockCount.codec
      (BlockCount.EachCreature (Filter.And []))
      " {\"type\":\"EachCreature\",\"value\":{\"type\":\"And\",\"value\":[]}} "
  -- Lairwatch Giant's "two or more creatures": any creature writes no key.
  Spec.it s "AtLeast, any creature" $
    CommonSpec.assertCodec
      s
      BlockCount.codec
      (BlockCount.AtLeast 2 (Filter.And []))
      " {\"type\":\"AtLeast\",\"value\":{\"floor\":2}} "
  -- Serra Inquisitors' "one or more black creatures".
  Spec.it s "AtLeast, a Filter" $
    CommonSpec.assertCodec
      s
      BlockCount.codec
      (BlockCount.AtLeast 1 (Filter.HasColor Color.Black))
      " {\"type\":\"AtLeast\",\"value\":{\"floor\":1,\"others\":{\"type\":\"HasColor\",\"value\":\"Black\"}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s BlockCount.codec
