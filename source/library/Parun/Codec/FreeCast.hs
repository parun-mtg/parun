{-# LANGUAGE Safe #-}

module Parun.Codec.FreeCast where

import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Codec.CostComponent as CostComponent
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PermissionCost as PermissionCost
import qualified Parun.Codec.PermissionLimit as PermissionLimit
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.TurnOrdinal as TurnOrdinal
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.FreeCast as FreeCast
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionLimit as PermissionLimit

-- | A bare object keyed by the record's field names. "price" defaults to an empty mana cost, {0};
-- "instead" to [], a grant paying nothing beside it. "amount" defaults to Nothing,
-- Parun.Codec.AffectedUnless's posture: almost no grant compares against a
-- computed number. "from" defaults to Nothing, no zone named;
-- "onlyNth" to Nothing, no "first"; "limit" to Unlimited, no budget;
-- "asThoughFlash" to False, the window untouched.
--
-- Refused ('Fields.objectWith''s check): `onlyNth` beside `amount`, since the
-- earlier casts it counts are matched with no amount framed -- Scryfall
-- o:"first" o:"without paying" o:"each turn", 2026-11-14, finds no such grant.
codec :: Codec.Codec FreeCast.FreeCast
codec =
  let check grant
        | Maybe.isJust (FreeCast.amount grant) && Maybe.isJust (FreeCast.onlyNth grant) = Left (Text.pack "FreeCast: onlyNth beside amount has no printing")
        | otherwise = Right grant
   in Fields.objectWith check $
        FreeCast.MkFreeCast
          <$> Fields.required "spells" (Filter.codec Keyword.codec) FreeCast.spells
          <*> Fields.defaulted "price" (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost [])) PermissionCost.codec FreeCast.price
          <*> Fields.defaulted "instead" [] (Common.list (CostComponent.codec Keyword.codec)) FreeCast.instead
          <*> Fields.defaulted "amount" Nothing (Common.maybe Quantity.codec) FreeCast.amount
          <*> Fields.defaulted "from" Nothing (Common.maybe Zone.codec) FreeCast.from
          <*> Fields.defaulted "onlyNth" Nothing (Common.maybe TurnOrdinal.codec) FreeCast.onlyNth
          <*> Fields.defaulted "limit" PermissionLimit.Unlimited PermissionLimit.codec FreeCast.limit
          <*> Fields.defaulted "asThoughFlash" False Common.boolean FreeCast.asThoughFlash
