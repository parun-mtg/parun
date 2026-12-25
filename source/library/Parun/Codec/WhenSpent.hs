{-# LANGUAGE Safe #-}

module Parun.Codec.WhenSpent where

import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.Duration as Duration
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.WhenSpent as WhenSpent

-- | The filter and the ability are required: every printing names the spells it
-- watches, and the ability is the whole point. Few state a duration.
codec :: Codec.Codec WhenSpent.WhenSpent
codec =
  Fields.object $
    WhenSpent.MkWhenSpent
      <$> Fields.required "casts" (Filter.codec Keyword.codec) WhenSpent.casts
      <*> Fields.required "ability" AbilityName.codec WhenSpent.ability
      <*> Fields.defaulted "duration" Nothing (Common.maybe Duration.codec) WhenSpent.duration
