{-# LANGUAGE Safe #-}

module Parun.Types.ReturnEnding where

import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.MonarchWatch as MonarchWatch
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.RollWatch as RollWatch

-- | CR 610.3's or 610.4's specified event for one moved or phased-out object,
-- armed from the effect's Parun.Types.MoveDuration with what the game must
-- remember to see it happen.
data ReturnEnding
  = -- | CR 610.3 / 400.7: this incarnation of the object the move watches leaves the battlefield.
    Leaves ObjectId.ObjectId
  | -- | CR 726: an opponent of the watch's controller becomes the monarch.
    OpponentCrowned MonarchWatch.MonarchWatch
  | -- | CR 901.11: a player planeswalks, away from any card named, in the group it names once done.
    Planeswalked (Maybe ObjectId.ObjectId) (Maybe EventGroup.EventGroup)
  | -- | CR 706.2: a die roll the watch names comes out so.
    DieRolled RollWatch.RollWatch
  deriving (Eq, Ord, Show)
