{-# LANGUAGE Safe #-}

module Parun.Types.RuleChange where

import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.ReplacedEvent as ReplacedEvent

-- | CR 613.11, 614.1: what a resolved effect outside the layers makes true of an object
-- it names, as a seat's view of that object says it (Parun.Types.AffectedBy).
data RuleChange
  = -- | It is under a stored prohibition (CR 101.2).
    Prohibited Prohibition.Prohibition
  | -- | It can't attack (CR 508.1c), or not what is aimed at, one player's row each unless only some permanents are barred.
    CannotAttack (Maybe AimedAt.AimedAt)
  | -- | It must attack (CR 508.1d), and what, where the effect names one.
    MustAttack (Maybe AttackTarget.AttackTarget)
  | -- | It must block (CR 509.1c), and which attacker, where the effect names one.
    MustBlock (Maybe ObjectId.ObjectId)
  | -- | It must be blocked (CR 509.1c), and by which creature, where the effect names one.
    MustBeBlocked (Maybe ObjectId.ObjectId)
  | -- | An event of it is watched for by a waiting replacement or prevention effect (CR 614.1, 615.1).
    Replaced ReplacedEvent.ReplacedEvent
  deriving (Eq, Ord, Show)
