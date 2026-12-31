{-# LANGUAGE Safe #-}

module Parun.Codec.ConjurePart where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.ConjureCards as ConjureCards
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ConjurePart as ConjurePart
import qualified Parun.Types.Quantity as Quantity.Type

-- | A bare object keyed by the record's field names, written inside
-- Parun.Codec.Conjure's "also" array, whose card codec it is handed. A count of
-- one writes no key, as there.
codec :: (Typeable.Typeable card) => Codec.Codec card -> Codec.Codec (ConjurePart.ConjurePart card)
codec cardCodec =
  Fields.object $
    ConjurePart.MkConjurePart
      <$> Fields.defaulted "quantity" (Quantity.Type.Literal 1) Quantity.codec ConjurePart.quantity
      <*> Fields.required "cards" (ConjureCards.codec cardCodec) ConjurePart.cards
