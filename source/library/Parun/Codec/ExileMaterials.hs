{-# LANGUAGE Safe #-}

module Parun.Codec.ExileMaterials where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Filter as Filter
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ExileMaterials as ExileMaterials

-- | A bare object keyed by the record's field names,
-- Parun.Codec.MoveCardsFromGraveyard's shape. The keyword codec is a PARAMETER;
-- see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (ExileMaterials.ExileMaterials keyword)
codec keywordCodec =
  Fields.object $
    ExileMaterials.MkExileMaterials
      <$> Fields.required "count" Common.natural ExileMaterials.count
      <*> Fields.defaulted "orMore" False Common.boolean ExileMaterials.orMore
      <*> Fields.required "whichObjects" (Filter.codec keywordCodec) ExileMaterials.whichObjects
      <*> Fields.defaulted "oneEach" [] (Common.list (Filter.codec keywordCodec)) ExileMaterials.oneEach
