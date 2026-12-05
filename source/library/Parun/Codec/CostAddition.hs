{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.CostAddition where

import qualified Parun.Codec.AppliedReduction as AppliedReduction
import qualified Parun.Codec.CostComponent as CostComponent
import qualified Parun.Codec.CostScale as CostScale
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CostAddition as CostAddition
import qualified Parun.Types.CostScale as CostScale.Type

-- | A bare object keyed by the record's field names. @scale@ is DEFAULTED to
-- Once: a sentence with no "for each" in it (Brutal Suppression) adds its
-- components once, so only Drought's card file writes the key. @optional@ is
-- OMITTED for an owed cost.
codec :: Codec.Codec CostAddition.CostAddition
codec = Fields.object $ do
  components <- Fields.required "components" (Common.list (CostComponent.codec Keyword.codec)) CostAddition.components
  scale <- Fields.defaulted "scale" CostScale.Type.Once CostScale.codec CostAddition.scale
  optional <- Fields.defaulted "optional" Nothing (Common.maybe AppliedReduction.codec) CostAddition.optional
  pure CostAddition.MkCostAddition {CostAddition.components = components, CostAddition.scale = scale, CostAddition.optional = optional}
