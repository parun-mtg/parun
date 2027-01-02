{-# LANGUAGE Safe #-}

module Parun.Codec.LevelUp where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Cost as Cost
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.LevelUp as LevelUp

-- | A bare object keyed by the record's field names, @splitSecond@ defaulted.
-- The keyword codec is a PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (LevelUp.LevelUp keyword)
codec keywordCodec =
  Fields.object $
    LevelUp.MkLevelUp
      <$> Fields.required "cost" (Cost.codec keywordCodec) LevelUp.cost
      <*> Fields.defaulted "splitSecond" False Common.boolean LevelUp.splitSecond
