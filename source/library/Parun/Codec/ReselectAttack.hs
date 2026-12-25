{-# LANGUAGE Safe #-}

module Parun.Codec.ReselectAttack where

import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.ReselectedAttack as ReselectedAttack
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ReselectAttack as ReselectAttack

-- | "attacked" is required: what a printing moves the creatures onto is the
-- sentence itself.
codec :: Codec.Codec ReselectAttack.ReselectAttack
codec =
  Fields.object $
    ReselectAttack.MkReselectAttack
      <$> Fields.required "creature" ObjectRef.codec ReselectAttack.creature
      <*> Fields.required "attacked" ReselectedAttack.codec ReselectAttack.attacked
