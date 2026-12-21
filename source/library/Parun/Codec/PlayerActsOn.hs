{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerActsOn where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlayerActsOn as PlayerActsOn

-- | A bare object keyed by the record's field names. Both keys are required: the unrestricted
-- printed wording spells itself out as AnyPlayer and the trivial Filter rather
-- than leaving either out.
codec :: Codec.Codec PlayerActsOn.PlayerActsOn
codec =
  Fields.object $
    PlayerActsOn.MkPlayerActsOn
      <$> Fields.required "player" PlayerRelation.codec PlayerActsOn.player
      <*> Fields.required "filter" (Filter.codec Keyword.codec) PlayerActsOn.filter
