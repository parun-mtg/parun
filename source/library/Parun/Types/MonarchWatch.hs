{-# LANGUAGE Safe #-}

module Parun.Types.MonarchWatch where

import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 726 (Palace Jailer): one object exiled "until an opponent becomes the
-- monarch", which its rulings make an event and not a state: an opponent who
-- already is the monarch doesn't return it.
data MonarchWatch = MkMonarchWatch
  { -- | The effect's controller, fixed as the exile resolves, whose opponents are watched for.
    controller :: PlayerId.PlayerId,
    -- | The event group of the first crowning of an opponent since then (CR 610.3d), if any.
    --
    -- An event, since a remembered holder can't tell an unmoved crown from one
    -- that left and came back
    -- (data/scenarios/library-order/cr-726-a-crown-that-goes-to-an-opponent-and-back-inside-one-resolution-still-fre.json).
    due :: Maybe EventGroup.EventGroup
  }
  deriving (Eq, Ord, Show)
