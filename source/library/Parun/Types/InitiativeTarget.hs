{-# LANGUAGE Safe #-}

module Parun.Types.InitiativeTarget where

-- | CR 727.1: which player an Effect.TakeTheInitiative names, exactly one
-- (CR 727.3). No InSlot arm, where MonarchTarget has one: no printing names a
-- targeted player (Scryfall o:"takes the initiative", 2026-09-03).
data InitiativeTarget
  = -- | "You take the initiative": the resolving controller.
    TheController
  | -- | CR 727.2: the controller of the object bound as the ability's source.
    ControllerOfSource
  deriving (Eq, Ord, Show)
