{-# LANGUAGE Safe #-}

module Parun.Codec.RuleChange where

import qualified Parun.Codec.AimedAt as AimedAt
import qualified Parun.Codec.AttackTarget as AttackTarget
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.Prohibition as Prohibition
import qualified Parun.Codec.ReplacedEvent as ReplacedEvent
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.RuleChange as RuleChange

codec :: Codec.Codec RuleChange.RuleChange
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Prohibited" Prohibition.codec RuleChange.Prohibited (\x -> case x of RuleChange.Prohibited y -> Just y; _ -> Nothing),
      Arm.payload "CannotAttack" (Common.maybe AimedAt.codec) RuleChange.CannotAttack (\x -> case x of RuleChange.CannotAttack y -> Just y; _ -> Nothing),
      Arm.payload "MustAttack" (Common.maybe AttackTarget.codec) RuleChange.MustAttack (\x -> case x of RuleChange.MustAttack y -> Just y; _ -> Nothing),
      Arm.payload "MustBlock" (Common.maybe ObjectId.codec) RuleChange.MustBlock (\x -> case x of RuleChange.MustBlock y -> Just y; _ -> Nothing),
      Arm.payload "MustBeBlocked" (Common.maybe ObjectId.codec) RuleChange.MustBeBlocked (\x -> case x of RuleChange.MustBeBlocked y -> Just y; _ -> Nothing),
      Arm.payload "Replaced" ReplacedEvent.codec RuleChange.Replaced (\x -> case x of RuleChange.Replaced y -> Just y; _ -> Nothing)
    ]

tagOf :: RuleChange.RuleChange -> String
tagOf x = case x of
  RuleChange.Prohibited {} -> "Prohibited"
  RuleChange.CannotAttack {} -> "CannotAttack"
  RuleChange.MustAttack {} -> "MustAttack"
  RuleChange.MustBlock {} -> "MustBlock"
  RuleChange.MustBeBlocked {} -> "MustBeBlocked"
  RuleChange.Replaced {} -> "Replaced"
