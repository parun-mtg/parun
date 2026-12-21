{-# LANGUAGE Safe #-}

module Parun.Codec.CardAbilities where

import qualified Parun.Codec.AbilityKind as AbilityKind
import qualified Parun.Codec.ActivationRestriction as ActivationRestriction
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.LentCards as LentCards
import qualified Parun.Codec.LoyaltyKind as LoyaltyKind
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardAbilities as CardAbilities
import qualified Parun.Types.LentCards as LentCards.Type

-- | A bare object keyed by the record's field names; `from` defaults to exile,
-- `triggered` to false, `only` and `loyalty` to both kinds and `restrictions` to none.
codec :: Codec.Codec CardAbilities.CardAbilities
codec =
  Fields.object $
    CardAbilities.MkCardAbilities
      <$> Fields.defaulted "from" LentCards.Type.InExile LentCards.codec CardAbilities.from
      <*> Fields.required "cards" (Filter.codec Keyword.codec) CardAbilities.cards
      <*> Fields.defaulted "triggered" False Common.boolean CardAbilities.triggered
      <*> Fields.defaulted "only" Nothing (Common.maybe AbilityKind.codec) CardAbilities.only
      <*> Fields.defaulted "loyalty" Nothing (Common.maybe LoyaltyKind.codec) CardAbilities.loyalty
      <*> Fields.defaulted "restrictions" [] (Common.list ActivationRestriction.codec) CardAbilities.restrictions
