{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.CastFromZone where

import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Codec.CostComponent as CostComponent
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.InZone as InZone
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ManaSpending as ManaSpending
import qualified Parun.Codec.PermissionCost as PermissionCost
import qualified Parun.Codec.PermissionLimit as PermissionLimit
import qualified Parun.Codec.PermissionPool as PermissionPool
import qualified Parun.Codec.PermissionVerb as PermissionVerb
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.WithCounters as WithCounters
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.InZone as InZone.Type
import qualified Parun.Types.ManaSpending as ManaSpending.Type
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PermissionPool as PermissionPool
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayerRelation as PlayerRelation.Type
import qualified Parun.Types.Zone as Zone

-- | A bare object keyed by the record's field names. The zone reference is
-- Parun.Codec.InZone's, so CR 400.1's shared/per-player invariant is enforced here
-- too: a permission naming "the battlefield's owner" never decodes.
--
-- The limit DEFAULTS to Unlimited, which is the permission every card that
-- prints no budget grants (Future Sight, Garruk's Horde, Sen Triplets), and the
-- verb to Cast, which is what a permission naming no land play grants. The pool
-- defaults to the whole zone, the additional costs to none, the spending to
-- mana as produced, and the alternative cost, the entry counters and the added creature types to
-- none, the exile rider to absent, and outside the game to unopened.
--
-- The zone defaults to none, which only a permission opening outside the game
-- may write (Wish): one opening neither opens nothing, and is refused.
--
-- Unprinted: a permission to cast cards as an Adventure, and an exile rider
-- watching any graveyard but "your" or "a" one (an opponent's, say). Each is
-- refused, and Parun.Codec.CastFromZoneSpec's "rejects casting as an
-- Adventure" and "rejects an exile rider watching an opponent's graveyard"
-- prove the refusals.
--
-- A top-card pool outside a graveyard is refused too: pileCandidates in
-- Parun.Engine.Cast narrows a library to its top card for every permission.
codec :: Codec.Codec CastFromZone.CastFromZone
codec = Fields.objectWith verbIsPrinted $ do
  from <- Fields.defaulted "from" Nothing (Common.maybe InZone.codec) CastFromZone.from
  matching <- Fields.required "matching" (Filter.codec Keyword.codec) CastFromZone.matching
  limit <- Fields.defaulted "limit" PermissionLimit.Unlimited PermissionLimit.codec CastFromZone.limit
  verb <- Fields.defaulted "verb" PermissionVerb.Cast PermissionVerb.codec CastFromZone.verb
  pool <- Fields.defaulted "pool" PermissionPool.EveryCard PermissionPool.codec CastFromZone.pool
  additionalCosts <- Fields.defaulted "additionalCosts" [] (Common.list (CostComponent.codec Keyword.codec)) CastFromZone.additionalCosts
  reduction <- Fields.defaulted "reduction" 0 Common.natural CastFromZone.reduction
  spending <- Fields.defaulted "spending" ManaSpending.Type.AsProduced ManaSpending.codec CastFromZone.spending
  alternativeCost <- Fields.defaulted "alternativeCost" Nothing (Common.maybe PermissionCost.codec) CastFromZone.alternativeCost
  entersWith <- Fields.defaulted "entersWith" Nothing (Common.maybe WithCounters.codec) CastFromZone.entersWith
  exiledInstead <- Fields.defaulted "exiledInstead" Nothing (Common.maybe PlayerRelation.codec) CastFromZone.exiledInstead
  amount <- Fields.defaulted "amount" Nothing (Common.maybe Quantity.codec) CastFromZone.amount
  creatureTypes <- Fields.defaulted "creatureTypes" Set.empty (Common.set Subtype.codec) CastFromZone.creatureTypes
  outsideTheGame <- Fields.defaulted "outsideTheGame" False Common.boolean CastFromZone.outsideTheGame
  asThoughYours <- Fields.defaulted "asThoughYours" False Common.boolean CastFromZone.asThoughYours
  pure CastFromZone.MkCastFromZone {CastFromZone.from = from, CastFromZone.matching = matching, CastFromZone.limit = limit, CastFromZone.verb = verb, CastFromZone.pool = pool, CastFromZone.additionalCosts = additionalCosts, CastFromZone.reduction = reduction, CastFromZone.spending = spending, CastFromZone.alternativeCost = alternativeCost, CastFromZone.entersWith = entersWith, CastFromZone.exiledInstead = exiledInstead, CastFromZone.amount = amount, CastFromZone.creatureTypes = creatureTypes, CastFromZone.outsideTheGame = outsideTheGame, CastFromZone.asThoughYours = asThoughYours}

verbIsPrinted :: CastFromZone.CastFromZone -> Either Text.Text CastFromZone.CastFromZone
verbIsPrinted grant
  | CastFromZone.verb grant == PermissionVerb.CastAsAdventure = Left (Text.pack "CastFromZone: casting as an Adventure is unprinted and not supported")
  | CastFromZone.verb grant == PermissionVerb.PlayLand = Left (Text.pack "CastFromZone: a permission to play lands alone from a zone is PlayerEffect.PlayLandsFrom")
  | Maybe.isNothing (CastFromZone.from grant) && not (CastFromZone.outsideTheGame grant) = Left (Text.pack "CastFromZone: a permission opening no zone must open outside the game")
  | CastFromZone.asThoughYours grant && fmap InZone.Type.zone (CastFromZone.from grant) /= Just Zone.Graveyard = Left (Text.pack "CastFromZone: \"as though those cards were in your graveyard\" is unprinted outside a graveyard")
  | not (all (\relation -> elem relation [PlayerRelation.Type.You, PlayerRelation.Type.AnyPlayer]) (CastFromZone.exiledInstead grant)) = Left (Text.pack "CastFromZone: an exile rider watching a graveyard other than \"your\" or \"a\" graveyard is unprinted and not supported")
  | CastFromZone.pool grant == PermissionPool.TopCard && fmap InZone.Type.zone (CastFromZone.from grant) /= Just Zone.Graveyard = Left (Text.pack "CastFromZone: a top-card pool is a graveyard's; a library permission is narrowed to its top card already")
  | otherwise = Right grant
