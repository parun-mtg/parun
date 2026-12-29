{-# LANGUAGE Safe #-}

module Parun.Codec.CantAttackPlayer where

import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.AttackTargetKind as AttackTargetKind
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.PlayerScope as PlayerScope
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CantAttackPlayer as CantAttackPlayer

-- | Parun.Codec.CantBeBlockedBy's shape with the second key naming players
-- instead of blockers, plus CR 508.1c's "unless" gate.
--
-- "kinds" is required rather than defaulted to OfPlayer alone: which of CR
-- 506.3's kinds a printing names is the sentence itself.
--
-- "defenders" and not a second "affected", so a card file can't bar the
-- restricted creatures from themselves.
codec :: Codec.Codec CantAttackPlayer.CantAttackPlayer
codec =
  Fields.object $
    CantAttackPlayer.MkCantAttackPlayer
      <$> Fields.required "affected" Affected.codec CantAttackPlayer.affected
      <*> Fields.required "defenders" PlayerScope.codec CantAttackPlayer.defenders
      <*> Fields.required "kinds" (Common.set AttackTargetKind.codec) CantAttackPlayer.kinds
      <*> Fields.defaulted "unless" Nothing (Common.maybe Condition.codec) CantAttackPlayer.unless
      <*> Fields.defaulted "name" Nothing (Common.maybe AbilityName.codec) CantAttackPlayer.name
