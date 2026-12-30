{-# LANGUAGE Safe #-}

module Parun.Types.AttackTarget where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | What an attacking creature is attacking (CR 508.1b), which CR 506.3 limits
-- to a player, a planeswalker or a battle.
data AttackTarget
  = OfPlayer PlayerId.PlayerId
  | -- | CR 306.6: it can stop being attacked while the creature stays in combat (CR 506.4c).
    --
    -- So a reader asks Parun.Engine.Combat.stillAttacked, and
    -- Parun.Types.Combat's attackingNothing.
    OfPlaneswalker ObjectId.ObjectId
  | -- | CR 310.5: by the battle's id, its protector changing mid-attack (CR 310.9f, 310.9d).
    --
    -- Unlike OfPlaneswalker, the target need not belong to the defending
    -- player: a Siege's own controller can attack it (CR 310.9b, 310.12a).
    OfBattle ObjectId.ObjectId
  deriving (Eq, Ord, Show)
