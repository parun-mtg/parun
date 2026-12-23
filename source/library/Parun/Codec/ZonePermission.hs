{-# LANGUAGE Safe #-}

module Parun.Codec.ZonePermission where

import qualified Data.Foldable as Foldable
import qualified Data.Text as Text
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.CostComponent as CostComponent
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordFamily as KeywordFamily
import qualified Parun.Codec.PermissionCost as PermissionCost
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.WithCounters as WithCounters
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlayerRelation as PlayerRelation.Type
import qualified Parun.Types.Zone as Zone.Type
import qualified Parun.Types.ZonePermission as ZonePermission

codec :: Codec.Codec ZonePermission.ZonePermission
codec =
  Fields.objectWith printed $
    ZonePermission.MkZonePermission
      <$> Fields.required "from" Zone.codec ZonePermission.from
      <*> Fields.defaulted "condition" Nothing (Common.maybe Condition.codec) ZonePermission.condition
      <*> Fields.defaulted "using" Nothing (Common.maybe KeywordFamily.codec) ZonePermission.using
      <*> Fields.defaulted "additionalCosts" [] (Common.list (CostComponent.codec Keyword.codec)) ZonePermission.additionalCosts
      <*> Fields.defaulted "entersWith" Nothing (Common.maybe WithCounters.codec) ZonePermission.entersWith
      <*> Fields.defaulted "alternativeCost" Nothing (Common.maybe PermissionCost.codec) ZonePermission.alternativeCost
      <*> Fields.defaulted "exiledInstead" Nothing (Common.maybe PlayerRelation.codec) ZonePermission.exiledInstead

-- Unprinted: a zone other than a graveyard or exile, or exile beside a
-- condition, a family, a cost, an alternative cost, counters or an exile rider,
-- none of which the cast gate or pricing reads outside a graveyard; and an
-- exile rider watching any graveyard but "your" one, which a card's own
-- permission cannot mean (Glimpse the Cosmos).
-- Parun.Codec.CastingPermissionSpec's "rejects" cases prove the refusal.
printed :: ZonePermission.ZonePermission -> Either Text.Text ZonePermission.ZonePermission
printed permission = case ZonePermission.from permission of
  Zone.Type.Graveyard
    | Foldable.all (== PlayerRelation.Type.You) (ZonePermission.exiledInstead permission) -> Right permission
  Zone.Type.Exile
    | permission == ZonePermission.plain Zone.Type.Exile -> Right permission
  _ -> Left (Text.pack "CastFrom: a zone other than a graveyard or exile, exile beside a condition, family, cost, alternative cost, counters or exile rider, or an exile rider watching another graveyard than yours, is unprinted and not supported")
