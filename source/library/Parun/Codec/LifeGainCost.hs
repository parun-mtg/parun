{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.LifeGainCost where

import qualified Data.Text as Text
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.LifeGainCost as LifeGainCost
import qualified Parun.Types.PlayerRelation as PlayerRelation.Type

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec LifeGainCost.LifeGainCost
codec = Fields.objectWith printed $ do
  amount <- Fields.required "amount" Common.natural LifeGainCost.amount
  gainers <- Fields.required "gainers" PlayerRelation.codec LifeGainCost.gainers
  quantifier <- Fields.required "quantifier" Arm.enum LifeGainCost.quantifier
  pure LifeGainCost.MkLifeGainCost {LifeGainCost.amount = amount, LifeGainCost.gainers = gainers, LifeGainCost.quantifier = quantifier}

-- Unprinted: a cost having anyone but "an opponent" or "each other player"
-- gain life (MTGJSON AtomicCards, 2026-12-17, "gain(s) N life" in a cost or
-- after "rather than pay": Wall of Shards, Roar of Jukai and Invigorate print
-- the first, Reverent Silence and Skyshroud Cutter the second).
-- Parun.Engine.Cost.payPayable pays only these two.
printed :: LifeGainCost.LifeGainCost -> Either Text.Text LifeGainCost.LifeGainCost
printed cost = case (LifeGainCost.gainers cost, LifeGainCost.quantifier cost) of
  (PlayerRelation.Type.Opponent, GroupQuantifier.AnyMember) -> Right cost
  (PlayerRelation.Type.AnotherPlayer, GroupQuantifier.EachMember) -> Right cost
  _ -> Left (Text.pack "LifeGainCost: only an opponent (AnyMember) or each other player (EachMember) is printed and supported")
