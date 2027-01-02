{-# LANGUAGE Safe #-}

module Parun.Codec.CastFromZone where

import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Codec.CostComponent as CostComponent
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.InZone as InZone
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ManaSpecification as ManaSpecification
import qualified Parun.Codec.ManaSpending as ManaSpending
import qualified Parun.Codec.PermissionCost as PermissionCost
import qualified Parun.Codec.PermissionLimit as PermissionLimit
import qualified Parun.Codec.PermissionPool as PermissionPool
import qualified Parun.Codec.PermissionVerb as PermissionVerb
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.TapState as TapState
import qualified Parun.Codec.WithCounters as WithCounters
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.InZone as InZone.Type
import qualified Parun.Types.ManaSpecification as ManaSpecification.Type
import qualified Parun.Types.ManaSpending as ManaSpending.Type
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PermissionPool as PermissionPool
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayerRelation as PlayerRelation.Type
import qualified Parun.Types.TapState as TapState.Type
import qualified Parun.Types.Zone as Zone

-- | A bare object keyed by the record's field names. The zone reference is
-- Parun.Codec.InZone's, so a permission naming "the battlefield's owner" never
-- decodes (CR 400.1).
--
-- Each default is what a card printing nothing about that key grants. The zone
-- defaults to none, which only a permission opening outside the game may write
-- (Wish): one opening neither opens nothing, and is refused.
--
-- Unprinted: a permission to cast cards as an Adventure, and an exile rider
-- watching any graveyard but "your" or "a" one (an opponent's, say). Each is
-- refused, and Parun.Codec.CastFromZoneSpec's "rejects casting as an Adventure"
-- and "rejects an exile rider watching an opponent's graveyard" prove the
-- refusals.
--
-- A top-card pool outside a graveyard is refused too: pileCandidates in
-- Parun.Engine.Cast narrows a library to its top card for every permission.
codec :: Codec.Codec CastFromZone.CastFromZone
codec =
  Fields.objectWith verbIsPrinted $
    CastFromZone.MkCastFromZone
      <$> Fields.defaulted "from" Nothing (Common.maybe InZone.codec) CastFromZone.from
      <*> Fields.required "matching" (Filter.codec Keyword.codec) CastFromZone.matching
      <*> Fields.defaulted "limit" PermissionLimit.Unlimited PermissionLimit.codec CastFromZone.limit
      <*> Fields.defaulted "verb" PermissionVerb.Cast PermissionVerb.codec CastFromZone.verb
      <*> Fields.defaulted "pool" PermissionPool.EveryCard PermissionPool.codec CastFromZone.pool
      <*> Fields.defaulted "additionalCosts" [] (Common.list (CostComponent.codec Keyword.codec)) CastFromZone.additionalCosts
      <*> Fields.defaulted "reduction" 0 Common.natural CastFromZone.reduction
      <*> Fields.defaulted "spending" ManaSpending.Type.AsProduced ManaSpending.codec CastFromZone.spending
      <*> Fields.defaulted "alternativeCost" Nothing (Common.maybe PermissionCost.codec) CastFromZone.alternativeCost
      <*> Fields.defaulted "entersWith" Nothing (Common.maybe WithCounters.codec) CastFromZone.entersWith
      <*> Fields.defaulted "spellEnters" TapState.Type.Untapped TapState.codec CastFromZone.spellEnters
      <*> Fields.defaulted "exiledInstead" Nothing (Common.maybe PlayerRelation.codec) CastFromZone.exiledInstead
      <*> Fields.defaulted "amount" Nothing (Common.maybe Quantity.codec) CastFromZone.amount
      <*> Fields.defaulted "creatureTypes" Set.empty (Common.set Subtype.codec) CastFromZone.creatureTypes
      <*> Fields.defaulted "outsideTheGame" False Common.boolean CastFromZone.outsideTheGame
      <*> Fields.defaulted "asThoughYours" False Common.boolean CastFromZone.asThoughYours
      <*> Fields.defaulted "spendOnly" Nothing (Common.maybe ManaSpecification.codec) CastFromZone.spendOnly
      <*> Fields.defaulted "intoCommanderGames" False Common.boolean CastFromZone.intoCommanderGames

verbIsPrinted :: CastFromZone.CastFromZone -> Either Text.Text CastFromZone.CastFromZone
verbIsPrinted grant
  | CastFromZone.verb grant == PermissionVerb.CastAsAdventure = Left (Text.pack "CastFromZone: casting as an Adventure is unprinted and not supported")
  | CastFromZone.verb grant == PermissionVerb.PlayLand = Left (Text.pack "CastFromZone: a permission to play lands alone from a zone is PlayerEffect.PlayLandsFrom")
  | Maybe.isNothing (CastFromZone.from grant) && not (CastFromZone.outsideTheGame grant) = Left (Text.pack "CastFromZone: a permission opening no zone must open outside the game")
  | CastFromZone.intoCommanderGames grant && not (CastFromZone.outsideTheGame grant) = Left (Text.pack "CastFromZone: only a permission opening outside the game reaches into a Commander game from there")
  | CastFromZone.asThoughYours grant && fmap InZone.Type.zone (CastFromZone.from grant) /= Just Zone.Graveyard = Left (Text.pack "CastFromZone: \"as though those cards were in your graveyard\" is unprinted outside a graveyard")
  | not (Foldable.all (\relation -> Foldable.elem relation [PlayerRelation.Type.You, PlayerRelation.Type.AnyPlayer]) (CastFromZone.exiledInstead grant)) = Left (Text.pack "CastFromZone: an exile rider watching a graveyard other than \"your\" or \"a\" graveyard is unprinted and not supported")
  | CastFromZone.spendOnly grant == Just ManaSpecification.Type.ChosenColor = Left (Text.pack "CastFromZone: spending only mana of a chosen color under a permission is unprinted and not supported")
  | CastFromZone.pool grant == PermissionPool.TopCard && fmap InZone.Type.zone (CastFromZone.from grant) /= Just Zone.Graveyard = Left (Text.pack "CastFromZone: a top-card pool is a graveyard's; a library permission is narrowed to its top card already")
  | otherwise = Right grant
