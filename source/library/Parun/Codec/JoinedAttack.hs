{-# LANGUAGE Safe #-}

module Parun.Codec.JoinedAttack where

import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.JoinedAttack as JoinedAttack

-- | CR 508.4's readings for a creature stated to be attacking: chosen among
-- what a player is attacking, or specified as a player.
codec :: Codec.Codec JoinedAttack.JoinedAttack
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Alongside" PlayerRef.codec JoinedAttack.Alongside (\x -> case x of JoinedAttack.Alongside y -> Just y; _ -> Nothing),
      Arm.payload "ThatPlayer" PlayerRef.codec JoinedAttack.ThatPlayer (\x -> case x of JoinedAttack.ThatPlayer y -> Just y; _ -> Nothing)
    ]

tagOf :: JoinedAttack.JoinedAttack -> String
tagOf x = case x of
  JoinedAttack.Alongside {} -> "Alongside"
  JoinedAttack.ThatPlayer {} -> "ThatPlayer"
