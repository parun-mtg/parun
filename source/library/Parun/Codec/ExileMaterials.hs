{-# LANGUAGE Safe #-}

module Parun.Codec.ExileMaterials where

import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Trait as Trait
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ExileMaterials as ExileMaterials

-- | A bare object keyed by the record's field names,
-- Parun.Codec.MoveCardsFromGraveyard's shape. The keyword codec is a PARAMETER;
-- see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (ExileMaterials.ExileMaterials keyword)
codec keywordCodec =
  Fields.objectWith printed $
    ExileMaterials.MkExileMaterials
      <$> Fields.required "count" Common.natural ExileMaterials.count
      <*> Fields.defaulted "orMore" False Common.boolean ExileMaterials.orMore
      <*> Fields.required "whichObjects" (Filter.codec keywordCodec) ExileMaterials.whichObjects
      <*> Fields.defaulted "oneEach" [] (Common.list (Filter.codec keywordCodec)) ExileMaterials.oneEach
      <*> Fields.optional "sharing" Trait.codec ExileMaterials.sharing

-- Unprinted: materials sharing a trait that also meet a list one to one.
printed :: ExileMaterials.ExileMaterials keyword -> Either Text.Text (ExileMaterials.ExileMaterials keyword)
printed materials
  | Maybe.isJust (ExileMaterials.sharing materials) && not (Foldable.null (ExileMaterials.oneEach materials)) = Left (Text.pack "ExileMaterials: sharing beside oneEach is unprinted and not supported")
  | otherwise = Right materials
