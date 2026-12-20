{-# LANGUAGE ApplicativeDo #-}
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

-- | An object with named keys, Parun.Codec.CounterRestriction's shape. Untagged
-- for that codec's reason: Parun.Types.ActivationProhibition is a product with
-- no sum for a tag to discriminate.
--
-- "criteria" defaults to every activated ability, as
-- Parun.Codec.PlayerEffect's CantActivateAbilities does, which is what Arrest
-- prints.
--
-- "affected" is REQUIRED and "name" DEFAULTS to Nothing, the asymmetry that
-- codec argues: a missing affected set has no defensible default -- the empty
-- one disarms the prohibition and the full one widens it to the whole board.
codec :: Codec.Codec ActivationProhibition.ActivationProhibition
codec = Fields.object $ do
  affected <- Fields.required "affected" Affected.codec ActivationProhibition.affected
  criteria <- Fields.defaulted "criteria" Filter.everyActivation (ActivationCriteria.codec Keyword.codec) ActivationProhibition.criteria
  name <- Fields.defaulted "name" Nothing (Common.maybe AbilityName.codec) ActivationProhibition.name
  pure
    ActivationProhibition.MkActivationProhibition
      { ActivationProhibition.affected = affected,
        ActivationProhibition.criteria = criteria,
        ActivationProhibition.name = name
      }
