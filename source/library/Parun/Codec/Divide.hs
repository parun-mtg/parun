{-# LANGUAGE Safe #-}

module Parun.Codec.Divide where

import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Divide as Divide
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity

-- | The chooser is ELIDED when it is CR 608.2c's default, you, and the fewest when it
-- is CR 107.1c's "any number", none.
codec :: Codec.Codec Divide.Divide
codec =
  Fields.object $
    Divide.MkDivide
      <$> Fields.required "quantity" Quantity.codec Divide.quantity
      <*> Fields.required "among" ObjectRef.codec Divide.among
      <*> Fields.defaulted "chooser" (PlayerRef.Relative PlayerRelation.You) PlayerRef.codec Divide.chooser
      <*> Fields.defaulted "fewest" (Quantity.Literal 0) Quantity.codec Divide.fewest
      <*> Fields.required "slot" SlotName.codec Divide.slot
