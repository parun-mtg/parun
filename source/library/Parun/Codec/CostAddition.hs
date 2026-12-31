{-# LANGUAGE Safe #-}

module Parun.Codec.CostAddition where

import qualified Data.Text as Text
import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.AppliedReduction as AppliedReduction
import qualified Parun.Codec.CostComponent as CostComponent
import qualified Parun.Codec.CostScale as CostScale
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.WithCounters as WithCounters
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CostAddition as CostAddition
import qualified Parun.Types.CostScale as CostScale.Type

-- | A bare object keyed by the record's field names. @scale@ is DEFAULTED to
-- Once: a sentence with no "for each" in it (Brutal Suppression) adds its
-- components once, so only Drought's card file writes the key. @optional@ is
-- OMITTED for an owed cost, and @entersWith@ and @arms@ for an addition paying
-- off nothing of the kind; an owed cost carrying either is refused, since only
-- paying the optional addition earns it.
codec :: Codec.Codec CostAddition.CostAddition
codec =
  Fields.objectWith paidOnly $
    CostAddition.MkCostAddition
      <$> Fields.required "components" (Common.list (CostComponent.codec Keyword.codec)) CostAddition.components
      <*> Fields.defaulted "scale" CostScale.Type.Once CostScale.codec CostAddition.scale
      <*> Fields.defaulted "optional" Nothing (Common.maybe AppliedReduction.codec) CostAddition.optional
      <*> Fields.defaulted "entersWith" Nothing (Common.maybe WithCounters.codec) CostAddition.entersWith
      <*> Fields.defaulted "arms" Nothing (Common.maybe AbilityName.codec) CostAddition.arms

paidOnly :: CostAddition.CostAddition -> Either Text.Text CostAddition.CostAddition
paidOnly addition = case (CostAddition.optional addition, CostAddition.entersWith addition, CostAddition.arms addition) of
  (Nothing, Just _, _) -> Left (Text.pack "CostAddition: entersWith pays off an optional addition, and this one is owed")
  (Nothing, _, Just _) -> Left (Text.pack "CostAddition: arms pays off an optional addition, and this one is owed")
  _ -> Right addition
