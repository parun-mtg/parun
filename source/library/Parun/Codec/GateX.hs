{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.GateX where

import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.GateX as GateX
import qualified Parun.Types.Quantity as QuantityType
import qualified Parun.Types.SlotName as SlotNameType

-- | Tagged; @Chosen@'s @value@ is the slot and the optional @upTo@, keyed.
codec :: Codec.Codec GateX.GateX
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Defined" Quantity.codec GateX.Defined (\x -> case x of GateX.Defined q -> Just q; _ -> Nothing),
      Arm.payload "Chosen" chosen (uncurry GateX.Chosen) (\x -> case x of GateX.Chosen slot upTo -> Just (slot, upTo); _ -> Nothing)
    ]

-- | Chosen's two fields, keyed.
chosen :: Codec.Codec (SlotNameType.SlotName, Maybe QuantityType.Quantity)
chosen = Fields.object $ do
  slot <- Fields.required "slot" SlotName.codec fst
  upTo <- Fields.defaulted "upTo" Nothing (Common.maybe Quantity.codec) snd
  pure (slot, upTo)

tagOf :: GateX.GateX -> String
tagOf x = case x of
  GateX.Defined _ -> "Defined"
  GateX.Chosen _ _ -> "Chosen"
