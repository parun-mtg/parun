{-# LANGUAGE Safe #-}

module Parun.Codec.CastingPermission where

import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.CostComponent as CostComponent
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordFamily as KeywordFamily
import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.Codec.PermissionCost as PermissionCost
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.WithCounters as WithCounters
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.PlayerRelation as PlayerRelation.Type
import qualified Parun.Types.Zone as Zone.Type

codec :: Codec.Codec CastingPermission.CastingPermission
codec =
  let castFrom =
        Fields.objectWith printedZone $
          (,,,,,,)
            <$> Fields.required "from" Zone.codec (\(z, _, _, _, _, _, _) -> z)
            <*> Fields.defaulted "condition" Nothing (Common.maybe Condition.codec) (\(_, k, _, _, _, _, _) -> k)
            <*> Fields.defaulted "using" Nothing (Common.maybe KeywordFamily.codec) (\(_, _, f, _, _, _, _) -> f)
            <*> Fields.defaulted "additionalCosts" [] (Common.list (CostComponent.codec Keyword.codec)) (\(_, _, _, c, _, _, _) -> c)
            <*> Fields.defaulted "entersWith" Nothing (Common.maybe WithCounters.codec) (\(_, _, _, _, w, _, _) -> w)
            <*> Fields.defaulted "alternativeCost" Nothing (Common.maybe PermissionCost.codec) (\(_, _, _, _, _, a, _) -> a)
            <*> Fields.defaulted "exiledInstead" Nothing (Common.maybe PlayerRelation.codec) (\(_, _, _, _, _, _, e) -> e)
      flash =
        Fields.object $
          (,,,,)
            <$> Fields.defaulted "condition" Nothing (Common.maybe Condition.codec) (\(c, _, _, _, _) -> c)
            <*> Fields.defaulted "additionalMana" Nothing (Common.maybe ManaCost.codec) (\(_, m, _, _, _) -> m)
            <*> Fields.defaulted "additionalCosts" [] (Common.list (CostComponent.codec Keyword.codec)) (\(_, _, k, _, _) -> k)
            <*> Fields.defaulted "outsideSorceryTiming" Nothing (Common.maybe AbilityName.codec) (\(_, _, _, a, _) -> a)
            <*> Fields.defaulted "alternativeCost" Nothing (Common.maybe PermissionCost.codec) (\(_, _, _, _, p) -> p)
   in Arm.tagged
        tagOf
        [ Arm.nullary "CastFromLibraryWhileSearching" CastingPermission.CastFromLibraryWhileSearching,
          Arm.payload "CastFrom" castFrom (\(z, k, f, c, w, a, e) -> CastingPermission.CastFrom z k f c w a e) (\x -> case x of CastingPermission.CastFrom z k f c w a e -> Just (z, k, f, c, w, a, e); _ -> Nothing),
          Arm.nullary "PlayFromGraveyard" CastingPermission.PlayFromGraveyard,
          Arm.payload "CastAsThoughItHadFlash" flash (\(c, m, k, a, p) -> CastingPermission.CastAsThoughItHadFlash c m k a p) (\x -> case x of CastingPermission.CastAsThoughItHadFlash c m k a p -> Just (c, m, k, a, p); _ -> Nothing)
        ]

tagOf :: CastingPermission.CastingPermission -> String
tagOf x = case x of
  CastingPermission.CastFromLibraryWhileSearching {} -> "CastFromLibraryWhileSearching"
  CastingPermission.CastFrom {} -> "CastFrom"
  CastingPermission.PlayFromGraveyard {} -> "PlayFromGraveyard"
  CastingPermission.CastAsThoughItHadFlash {} -> "CastAsThoughItHadFlash"

-- Unprinted: a CastFrom naming a zone other than a graveyard or exile, or exile
-- beside a condition, a family, a cost, an alternative cost, counters or an
-- exile rider, none of which the cast gate or pricing reads outside a graveyard;
-- and an exile rider watching any graveyard but "your" one, which a card's own
-- permission cannot mean (Glimpse the Cosmos).
-- Parun.Codec.CastingPermissionSpec's "rejects" cases prove the refusal.
printedZone ::
  (Zone.Type.Zone, Maybe a, Maybe b, [c], Maybe d, Maybe e, Maybe PlayerRelation.Type.PlayerRelation) ->
  Either Text.Text (Zone.Type.Zone, Maybe a, Maybe b, [c], Maybe d, Maybe e, Maybe PlayerRelation.Type.PlayerRelation)
printedZone permission@(zone, condition, family, costs, entersWith, alternative, exiled) = case zone of
  Zone.Type.Graveyard
    | Foldable.all (== PlayerRelation.Type.You) exiled -> Right permission
  Zone.Type.Exile
    | Maybe.isNothing condition && Maybe.isNothing family && Foldable.null costs && Maybe.isNothing entersWith && Maybe.isNothing alternative && Maybe.isNothing exiled -> Right permission
  _ -> Left (Text.pack "CastFrom: a zone other than a graveyard or exile, exile beside a condition, family, cost, alternative cost, counters or exile rider, or an exile rider watching another graveyard than yours, is unprinted and not supported")
