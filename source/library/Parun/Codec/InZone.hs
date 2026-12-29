{-# LANGUAGE Safe #-}

module Parun.Codec.InZone where

import qualified Data.Text as Text
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Zone as Zone

-- | The invariant Parun.Types.InZone states: a shared zone is undivided, so
-- "one player's share of the battlefield" names nothing, and the reference
-- beside such a zone can only be the whole table.
--
-- A card writing one means CONTROL or OWNERSHIP (CR 110.2, 108.3), which is a
-- Filter.HeldBy conjunct beside @PlayerRef.Relative AnyPlayer@. Undetected,
-- Parun.Engine.Count would slice the shared battlefield by OWNER and silently
-- answer a number (#161).
undividedShared :: InZone.InZone -> Either Text.Text InZone.InZone
undividedShared inZone
  | Zone.shared (InZone.zone inZone) && InZone.player inZone /= PlayerRef.Relative PlayerRelation.AnyPlayer =
      Left (Text.pack ("InZone: CR 400.1 makes " <> show (InZone.zone inZone) <> " shared by all players, so it cannot be scoped to " <> show (InZone.player inZone)))
  | otherwise = Right inZone

codec :: Codec.Codec InZone.InZone
codec =
  Fields.objectWith undividedShared $
    InZone.MkInZone
      <$> Fields.required "zone" Zone.codec InZone.zone
      <*> Fields.required "player" PlayerRef.codec InZone.player
