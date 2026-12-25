{-# LANGUAGE Safe #-}

module Parun.Codec.ReselectedAttack where

import qualified Parun.Codec.AttackTargetKind as AttackTargetKind
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.ReselectedAttack as ReselectedAttack

-- | CR 508.7's readings for a creature already attacking: reselected among
-- kinds of target, or stated as a player.
codec :: Codec.Codec ReselectedAttack.ReselectedAttack
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Among" (Common.set AttackTargetKind.codec) ReselectedAttack.Among (\x -> case x of ReselectedAttack.Among y -> Just y; _ -> Nothing),
      Arm.payload "ThatPlayer" PlayerRef.codec ReselectedAttack.ThatPlayer (\x -> case x of ReselectedAttack.ThatPlayer y -> Just y; _ -> Nothing)
    ]

tagOf :: ReselectedAttack.ReselectedAttack -> String
tagOf x = case x of
  ReselectedAttack.Among {} -> "Among"
  ReselectedAttack.ThatPlayer {} -> "ThatPlayer"
