{-# LANGUAGE Safe #-}

module Parun.Codec.AgainstExiledPile where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.ExiledPile as ExiledPile
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AgainstExiledPile as AgainstExiledPile
import qualified Parun.Types.Filter as Filter.Type

-- | A bare object keyed by the record's field names. The quantity codec is a
-- PARAMETER for Parun.Codec.AgainstSlot's reason. `filter` is omitted where every
-- card of the pile counts.
codec :: (Typeable.Typeable quantity) => Codec.Codec quantity -> Codec.Codec (AgainstExiledPile.AgainstExiledPile quantity)
codec quantityCodec =
  Fields.object $
    AgainstExiledPile.MkAgainstExiledPile
      <$> Fields.required "pile" ExiledPile.codec AgainstExiledPile.pile
      <*> Fields.defaulted "filter" (Filter.Type.And []) (Filter.codec Keyword.codec) AgainstExiledPile.filter
      <*> Fields.required "quantity" quantityCodec AgainstExiledPile.quantity
