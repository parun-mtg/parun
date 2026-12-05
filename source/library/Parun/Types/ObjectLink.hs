{-# LANGUAGE Safe #-}

module Parun.Types.ObjectLink where

import qualified Parun.Types.ObjectId as ObjectId

-- | A relation from an object a seat sees to another object, carried on the
-- dependent end only (Parun.Types.ObjectView.links). Every relation keyed by
-- an ObjectId that a player tracks is a constructor here.
data ObjectLink
  = -- | CR 607.2a: exiled with that permanent, by one of its abilities.
    ExiledWith ObjectId.ObjectId
  deriving (Eq, Ord, Show)
