{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.PlayersActCost where

import qualified Data.Text as Text
import qualified Parun.Codec.GroupQuantifier as GroupQuantifier
import qualified Parun.Codec.PlayerCostAction as PlayerCostAction
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.GroupQuantifier as GroupQuantifier.Type
import qualified Parun.Types.PlayerCostAction as PlayerCostAction.Type
import qualified Parun.Types.PlayerRelation as PlayerRelation.Type
import qualified Parun.Types.PlayersActCost as PlayersActCost

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec PlayersActCost.PlayersActCost
codec = Fields.objectWith printed $ do
  action <- Fields.required "action" PlayerCostAction.codec PlayersActCost.action
  players <- Fields.required "players" PlayerRelation.codec PlayersActCost.players
  quantifier <- Fields.required "quantifier" GroupQuantifier.codec PlayersActCost.quantifier
  pure PlayersActCost.MkPlayersActCost {PlayersActCost.action = action, PlayersActCost.players = players, PlayersActCost.quantifier = quantifier}

-- Unprinted: a cost having anyone but "an opponent" or "each other player"
-- gain life, or anyone but "an opponent" create a token (MTGJSON AtomicCards,
-- 2026-12-19, "gain(s) N life" or "create(s)" in a cost or after "rather than
-- pay": Wall of Shards, Roar of Jukai and Invigorate print the first, Reverent
-- Silence and Skyshroud Cutter the second, Varchild's War-Riders the third).
-- Parun.Engine.Cost.payPayable pays only these three.
printed :: PlayersActCost.PlayersActCost -> Either Text.Text PlayersActCost.PlayersActCost
printed cost = case (PlayersActCost.action cost, PlayersActCost.players cost, PlayersActCost.quantifier cost) of
  (_, PlayerRelation.Type.Opponent, GroupQuantifier.Type.AnyMember) -> Right cost
  (PlayerCostAction.Type.GainLife _, PlayerRelation.Type.AnotherPlayer, GroupQuantifier.Type.EachMember) -> Right cost
  _ -> Left (Text.pack "PlayersActCost: only an opponent (AnyMember), or each other player (EachMember) gaining life, is printed and supported")
