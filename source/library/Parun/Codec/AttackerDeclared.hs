{-# LANGUAGE Safe #-}

module Parun.Codec.AttackerDeclared where

import qualified Parun.Codec.AttackTarget as AttackTarget
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AttackerDeclared as AttackerDeclared

-- | A bare object keyed by the record's field names, replacing the positional
-- array this payload used to be. Runtime-only: GameEvent serialises transcripts,
-- never card data.
codec :: Codec.Codec AttackerDeclared.AttackerDeclared
codec =
  Fields.object $
    AttackerDeclared.MkAttackerDeclared
      <$> Fields.required "attacker" ObjectId.codec AttackerDeclared.attacker
      <*> Fields.required "defender" PlayerId.codec AttackerDeclared.defender
      <*> Fields.required "target" AttackTarget.codec AttackerDeclared.target
      <*> Fields.required "count" Common.natural AttackerDeclared.count
      <*> Fields.required "attackingPlayer" PlayerId.codec AttackerDeclared.attackingPlayer
      <*> Fields.required "snapshot" ObjectSnapshot.codec AttackerDeclared.snapshot
