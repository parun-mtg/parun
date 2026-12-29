{-# LANGUAGE Safe #-}

module Parun.Types.InitiativeTarget where

-- | CR 727.1: which player an Effect.TakeTheInitiative names. Its own sum
-- rather than a Parun.Types.PlayerRef because CR 727.3 gives the designation to
-- exactly one player at a time. No InSlot arm, where MonarchTarget has one: no
-- printing names a targeted player (Scryfall o:"takes the initiative",
-- 2026-09-03).
data InitiativeTarget
  = -- | "you take the initiative" (Aarakocra Sneak's entry): the resolving
    -- controller.
    TheController
  | -- | CR 727.2: "the controller of those creatures takes the initiative" (the
    -- combat-damage hand-off): the controller of the object bound as the
    -- ability's source.
    ControllerOfSource
  deriving (Eq, Ord, Show)
