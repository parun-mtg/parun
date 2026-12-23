{-# LANGUAGE Safe #-}

module Parun.Codec.AttachTargetSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttachTarget as AttachTarget
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttachTarget as AttachTarget
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttachTarget" $ do
  -- CR 701.3: attach the slot's object to a permanent matching the filter.
  Spec.it s "MkAttachTarget, both keys" $
    CommonSpec.assertCodec
      s
      AttachTarget.codec
      ( AttachTarget.MkAttachTarget
          { AttachTarget.slot = SlotName.MkSlotName (Text.pack "target"),
            AttachTarget.filter = Filter.HasCardType CardType.Creature
          }
      )
      " {\"slot\":\"target\",\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AttachTarget.codec
