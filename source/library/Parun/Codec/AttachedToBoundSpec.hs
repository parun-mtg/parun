{-# LANGUAGE Safe #-}

module Parun.Codec.AttachedToBoundSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttachedToBound as AttachedToBound
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttachedToBound as AttachedToBound
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttachedToBound" $ do
  -- CR 303.4b: the host is a slot and the attachments a Filter, both required;
  -- the battlefield is the default zone.
  Spec.it s "MkAttachedToBound, both keys" $
    CommonSpec.assertCodec
      s
      AttachedToBound.codec
      ( AttachedToBound.MkAttachedToBound
          { AttachedToBound.slot = SlotName.MkSlotName (Text.pack "target"),
            AttachedToBound.filter = Filter.HasSubtype (Subtype.Listed ListedSubtype.Equipment),
            AttachedToBound.zone = Zone.Battlefield
          }
      )
      " {\"slot\":\"target\",\"filter\":{\"type\":\"HasSubtype\",\"value\":\"Equipment\"}} "
  -- CR 400.7f: the graveyard is written.
  Spec.it s "MkAttachedToBound, in the graveyard" $
    CommonSpec.assertCodec
      s
      AttachedToBound.codec
      ( AttachedToBound.MkAttachedToBound
          { AttachedToBound.slot = SlotName.MkSlotName (Text.pack "target"),
            AttachedToBound.filter = Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura),
            AttachedToBound.zone = Zone.Graveyard
          }
      )
      " {\"slot\":\"target\",\"filter\":{\"type\":\"HasSubtype\",\"value\":\"Aura\"},\"zone\":\"Graveyard\"} "
  Spec.it s "refuses any other zone" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " {\"slot\":\"target\",\"filter\":{\"type\":\"HasSubtype\",\"value\":\"Aura\"},\"zone\":\"Exile\"} ") >>= Codec.decode AttachedToBound.codec))
      "expected a decode failure"
