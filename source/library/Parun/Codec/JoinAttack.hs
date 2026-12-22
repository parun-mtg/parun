{-# LANGUAGE Safe #-}

module Parun.Codec.JoinAttack where

import qualified Parun.Codec.JoinedAttack as JoinedAttack
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.JoinAttack as JoinAttack

codec :: Codec.Codec JoinAttack.JoinAttack
codec =
  Fields.object $
    JoinAttack.MkJoinAttack
      <$> Fields.required "creature" ObjectRef.codec JoinAttack.creature
      <*> Fields.required "attacked" JoinedAttack.codec JoinAttack.attacked
