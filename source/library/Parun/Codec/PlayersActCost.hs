{-# LANGUAGE Safe #-}

module Parun.Codec.PlayersActCost where

import qualified Data.Text as Text
import qualified Parun.Codec.GroupQuantifier as GroupQuantifier
import qualified Parun.Codec.PlayerCostAction as PlayerCostAction
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.GroupQuantifier as GroupQuantifier.Type
import qualified Parun.Types.PlayerCostAction as PlayerCostAction.Type
import qualified Parun.Types.PlayerRef as PlayerRef.Type
import qualified Parun.Types.PlayerRelation as PlayerRelation.Type
import qualified Parun.Types.PlayersActCost as PlayersActCost

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec PlayersActCost.PlayersActCost
codec =
  Fields.objectWith printed $
    PlayersActCost.MkPlayersActCost
      <$> Fields.required "action" PlayerCostAction.codec PlayersActCost.action
      <*> Fields.required "players" PlayerRef.codec PlayersActCost.players
      <*> Fields.required "quantifier" GroupQuantifier.codec PlayersActCost.quantifier

-- Unprinted: a cost having anyone but "an opponent" or "each other player" gain
-- life, anyone but "an opponent" create a token, or anyone but "target
-- opponent" or the resolving controller draw (MTGJSON AtomicCards, 2026-12-25
-- and, for the others, 2026-12-19).
printed :: PlayersActCost.PlayersActCost -> Either Text.Text PlayersActCost.PlayersActCost
printed cost = case (PlayersActCost.action cost, PlayersActCost.players cost, PlayersActCost.quantifier cost) of
  (PlayerCostAction.Type.GainLife _, PlayerRef.Type.Relative PlayerRelation.Type.Opponent, GroupQuantifier.Type.AnyMember) -> Right cost
  (PlayerCostAction.Type.GainLife _, PlayerRef.Type.Relative PlayerRelation.Type.AnotherPlayer, GroupQuantifier.Type.EachMember) -> Right cost
  (PlayerCostAction.Type.CreateToken _, PlayerRef.Type.Relative PlayerRelation.Type.Opponent, GroupQuantifier.Type.AnyMember) -> Right cost
  (PlayerCostAction.Type.DrawCards _, PlayerRef.Type.InSlot _, GroupQuantifier.Type.EachMember) -> Right cost
  _ -> Left (Text.pack "PlayersActCost: only an opponent (AnyMember) gaining life or creating a token, each other player (EachMember) gaining life, or a slot's player (EachMember) drawing, is printed and supported")
