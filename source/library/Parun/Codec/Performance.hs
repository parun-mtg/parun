{-# LANGUAGE Safe #-}

module Parun.Codec.Performance where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.ActivationRestriction as ActivationRestriction
import qualified Parun.Codec.Cost as Cost
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.Performance as Performance

-- | @restrictions@ is required, so that an action taken at any priority says so.
codec :: (Typeable.Typeable effect) => Codec.Codec effect -> Codec.Codec (Performance.Performance effect)
codec effect =
  Fields.object $
    Performance.MkPerformance
      <$> Fields.required "restrictions" (Common.list ActivationRestriction.codec) Performance.restrictions
      <*> Fields.defaulted "cost" free (Cost.codec Keyword.codec) Performance.cost
      <*> Fields.required "effects" (Common.seq effect) Performance.effects

-- | The cost of an action that prints none.
free :: Cost.Type.Cost keyword
free = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost []), Cost.Type.components = []}
