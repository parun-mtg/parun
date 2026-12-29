{-# LANGUAGE Safe #-}

module Parun.Codec.ActivationProhibition where

import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.ActivationCriteria as ActivationCriteria
import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ActivationProhibition as ActivationProhibition

-- | An object with named keys. "criteria" defaults to every activated ability,
-- which is what Arrest prints. "affected" is REQUIRED: the empty set would
-- disarm the prohibition and the full one widen it to the whole board.
codec :: Codec.Codec ActivationProhibition.ActivationProhibition
codec =
  Fields.object $
    ActivationProhibition.MkActivationProhibition
      <$> Fields.required "affected" Affected.codec ActivationProhibition.affected
      <*> Fields.defaulted "criteria" Filter.everyActivation (ActivationCriteria.codec Keyword.codec) ActivationProhibition.criteria
      <*> Fields.defaulted "name" Nothing (Common.maybe AbilityName.codec) ActivationProhibition.name
