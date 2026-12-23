{-# LANGUAGE Safe #-}

module Parun.Codec.DoesNotUntapNextSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.DoesNotUntapNext as DoesNotUntapNext
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DoesNotUntapNext as DoesNotUntapNext
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s =
  let target = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))
   in Spec.describe s "Parun.Codec.DoesNotUntapNext" $ do
        -- CR 611.2a: Telekinesis' "next two untap steps" writes its count.
        Spec.it s "MkDoesNotUntapNext, both keys" $
          CommonSpec.assertCodec
            s
            DoesNotUntapNext.codec
            (DoesNotUntapNext.MkDoesNotUntapNext target 2)
            " {\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"steps\":2} "
        -- Elvish Hunter's one step is the default, and is omitted.
        Spec.it s "MkDoesNotUntapNext, steps defaulted" $
          CommonSpec.assertCodec
            s
            DoesNotUntapNext.codec
            (DoesNotUntapNext.MkDoesNotUntapNext target 1)
            " {\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
        Spec.it s "has a schema" $ CommonSpec.assertHasSchema s DoesNotUntapNext.codec
