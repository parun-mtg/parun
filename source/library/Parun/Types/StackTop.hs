{-# LANGUAGE Safe #-}

module Parun.Types.StackTop where

import qualified Parun.Types.ObjectId as ObjectId

-- | CR 405.5: what would resolve next, by an object that outlasts it.
data StackTop
  = Spell ObjectId.ObjectId
  | -- | CR 113.7: an ability, by its source, if it has one.
    Ability (Maybe ObjectId.ObjectId)
  deriving (Eq, Ord, Show)
