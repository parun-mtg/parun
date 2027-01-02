{-# LANGUAGE Safe #-}

module Parun.Codec.Augment where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Cost as Cost
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Augment as Augment

-- | The keyword codec is a PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (Augment.Augment keyword)
codec keywordCodec =
  Fields.object $
    Augment.MkAugment
      <$> Fields.required "cost" (Cost.codec keywordCodec) Augment.cost
      <*> Fields.defaulted "instantSpeed" False Common.boolean Augment.instantSpeed
