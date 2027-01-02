{-# LANGUAGE Safe #-}

module Parun.Codec.DealDamage where

import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Codec.DamagePart as DamagePart
import qualified Parun.Codec.ExcessDestination as ExcessDestination
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DealDamage as DealDamage

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by Parun.Codec.Effect's DealDamage arm.
--
-- A sweep of @dealers@ binds each under @dealer@'s name, so it is refused
-- without one.
--
-- Unprinted: a sweep beside @excess@ or @excessTally@, which several dealers
-- would misread, and @excess@ beside @unpreventable@ or @psychic@, whose
-- redirected half Parun.Engine.Damage.splitExcess builds without the flag. All
-- are refused, and Parun.Codec.DealDamageSpec's "rejects dealers beside
-- excess", "rejects unpreventable beside excess" and "rejects psychic beside
-- excess" prove the refusals.
codec :: Codec.Codec DealDamage.DealDamage
codec =
  Fields.objectWith sweepIsNamed $
    DealDamage.MkDealDamage
      <$> Fields.required "parts" (Common.seq DamagePart.codec) DealDamage.parts
      <*> Fields.defaulted "dealer" Nothing (Common.maybe SlotName.codec) DealDamage.dealer
      <*> Fields.defaulted "dealers" Nothing (Common.maybe ObjectRef.codec) DealDamage.dealers
      -- Defaulted to Nothing, so every card that deals damage without saying where
      -- the excess goes -- which is every one of them but Flame Spill -- keeps
      -- parsing unchanged.
      <*> Fields.defaulted "excess" Nothing (Common.maybe ExcessDestination.codec) DealDamage.excess
      <*> Fields.defaulted "tally" Nothing (Common.maybe SlotName.codec) DealDamage.tally
      <*> Fields.defaulted "damaged" Nothing (Common.maybe SlotName.codec) DealDamage.damaged
      <*> Fields.defaulted "excessTally" Nothing (Common.maybe SlotName.codec) DealDamage.excessTally
      <*> Fields.defaulted "unpreventable" False Common.boolean DealDamage.unpreventable
      <*> Fields.defaulted "psychic" False Common.boolean DealDamage.psychic

sweepIsNamed :: DealDamage.DealDamage -> Either Text.Text DealDamage.DealDamage
sweepIsNamed damage
  | Maybe.isJust (DealDamage.dealers damage) && Maybe.isNothing (DealDamage.dealer damage) = Left (Text.pack "DealDamage: dealers needs a dealer to bind each one under")
  | Maybe.isJust (DealDamage.dealers damage) && (Maybe.isJust (DealDamage.excess damage) || Maybe.isJust (DealDamage.excessTally damage)) = Left (Text.pack "DealDamage: dealers beside excess or excessTally is unprinted and not supported")
  | DealDamage.unpreventable damage && Maybe.isJust (DealDamage.excess damage) = Left (Text.pack "DealDamage: unpreventable beside excess is unprinted and not supported")
  | DealDamage.psychic damage && Maybe.isJust (DealDamage.excess damage) = Left (Text.pack "DealDamage: psychic beside excess is unprinted and not supported")
  | otherwise = Right damage
