{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerIsDealtDamage where

import qualified Parun.Codec.Batching as Batching
import qualified Parun.Codec.DealtDamage as DealtDamage
import qualified Parun.Codec.PlayerScope as PlayerScope
import qualified Parun.Codec.TurnScope as TurnScope
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DealtDamage as DealtDamageType
import qualified Parun.Types.PlayerIsDealtDamage as PlayerIsDealtDamage
import qualified Parun.Types.PlayerRelation as PlayerRelationType
import qualified Parun.Types.PlayerScope as PlayerScopeType

-- | A bare object keyed by the record's field names. `dealt` is required; every
-- other field defaults to PlayerIsDealtDamage.watching's and writes no key.
codec :: Codec.Codec PlayerIsDealtDamage.PlayerIsDealtDamage
codec =
  let -- `dealt` is required, so the one given here is never read.
      defaults = PlayerIsDealtDamage.watching (DealtDamageType.MkDealtDamage (PlayerScopeType.Related PlayerRelationType.You) Nothing Nothing)
   in Fields.object $
        PlayerIsDealtDamage.MkPlayerIsDealtDamage
          <$> Fields.required "dealt" (DealtDamage.codec PlayerScope.codec) PlayerIsDealtDamage.dealt
          <*> Fields.defaulted "orTheirPlaneswalkers" False Common.boolean PlayerIsDealtDamage.orTheirPlaneswalkers
          <*> Fields.defaulted "batching" (PlayerIsDealtDamage.batching defaults) Batching.codec PlayerIsDealtDamage.batching
          <*> Fields.defaulted "scope" (PlayerIsDealtDamage.scope defaults) TurnScope.codec PlayerIsDealtDamage.scope
