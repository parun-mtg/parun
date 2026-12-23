{-# LANGUAGE Safe #-}

module Parun.Codec.CreatePart where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CreatePart as CreatePart

-- | A bare object keyed by the record's field names, written inside
-- Parun.Codec.Create's "also" array, whose card codec it is handed.
codec :: (Typeable.Typeable card) => Codec.Codec card -> Codec.Codec (CreatePart.CreatePart card)
codec cardCodec =
  Fields.object $
    CreatePart.MkCreatePart
      <$> Fields.required "quantity" Quantity.codec CreatePart.quantity
      <*> Fields.required "card" cardCodec CreatePart.card
