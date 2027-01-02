{-# LANGUAGE Safe #-}

module Parun.Codec.CombatRestriction where

import qualified Parun.Codec.AffectedUnless as AffectedUnless
import qualified Parun.Codec.AloneUnless as AloneUnless
import qualified Parun.Codec.AttackLimitUnless as AttackLimitUnless
import qualified Parun.Codec.CantAttackPlayer as CantAttackPlayer
import qualified Parun.Codec.CantBeBlockedBy as CantBeBlockedBy
import qualified Parun.Codec.CantBlockCreatures as CantBlockCreatures
import qualified Parun.Codec.LimitUnless as LimitUnless
import qualified Parun.Codec.PlayerScope as PlayerScope
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CombatRestriction as CombatRestriction

-- | TAGGED, each arm's payload an object with named keys, so "affected" and
-- "unless" (CR 508.1c) cannot be swapped by accident.
codec :: Codec.Codec CombatRestriction.CombatRestriction
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "CantAttack" AffectedUnless.codec CombatRestriction.CantAttack (\x -> case x of CombatRestriction.CantAttack y -> Just y; _ -> Nothing),
      Arm.payload "CantBlock" AffectedUnless.codec CombatRestriction.CantBlock (\x -> case x of CombatRestriction.CantBlock y -> Just y; _ -> Nothing),
      Arm.payload "CantBeAttacked" AffectedUnless.codec CombatRestriction.CantBeAttacked (\x -> case x of CombatRestriction.CantBeAttacked y -> Just y; _ -> Nothing),
      Arm.payload "CantBeBlockedBy" CantBeBlockedBy.codec CombatRestriction.CantBeBlockedBy (\x -> case x of CombatRestriction.CantBeBlockedBy y -> Just y; _ -> Nothing),
      Arm.payload "CantBlockCreatures" CantBlockCreatures.codec CombatRestriction.CantBlockCreatures (\x -> case x of CombatRestriction.CantBlockCreatures y -> Just y; _ -> Nothing),
      Arm.payload "CantAttackPlayer" CantAttackPlayer.codec CombatRestriction.CantAttackPlayer (\x -> case x of CombatRestriction.CantAttackPlayer y -> Just y; _ -> Nothing),
      Arm.payload "CantAttackAlone" AloneUnless.codec CombatRestriction.CantAttackAlone (\x -> case x of CombatRestriction.CantAttackAlone y -> Just y; _ -> Nothing),
      Arm.payload "CantBlockAlone" AloneUnless.codec CombatRestriction.CantBlockAlone (\x -> case x of CombatRestriction.CantBlockAlone y -> Just y; _ -> Nothing),
      Arm.payload "CantAttackMoreThan" AttackLimitUnless.codec CombatRestriction.CantAttackMoreThan (\x -> case x of CombatRestriction.CantAttackMoreThan y -> Just y; _ -> Nothing),
      Arm.payload "CantAttackOddly" PlayerScope.codec CombatRestriction.CantAttackOddly (\x -> case x of CombatRestriction.CantAttackOddly y -> Just y; _ -> Nothing),
      Arm.payload "CantBlockMoreThan" LimitUnless.codec CombatRestriction.CantBlockMoreThan (\x -> case x of CombatRestriction.CantBlockMoreThan y -> Just y; _ -> Nothing)
    ]

tagOf :: CombatRestriction.CombatRestriction -> String
tagOf x = case x of
  CombatRestriction.CantAttack {} -> "CantAttack"
  CombatRestriction.CantBlock {} -> "CantBlock"
  CombatRestriction.CantBeAttacked {} -> "CantBeAttacked"
  CombatRestriction.CantBeBlockedBy {} -> "CantBeBlockedBy"
  CombatRestriction.CantBlockCreatures {} -> "CantBlockCreatures"
  CombatRestriction.CantAttackPlayer {} -> "CantAttackPlayer"
  CombatRestriction.CantAttackAlone {} -> "CantAttackAlone"
  CombatRestriction.CantBlockAlone {} -> "CantBlockAlone"
  CombatRestriction.CantAttackMoreThan {} -> "CantAttackMoreThan"
  CombatRestriction.CantAttackOddly {} -> "CantAttackOddly"
  CombatRestriction.CantBlockMoreThan {} -> "CantBlockMoreThan"
