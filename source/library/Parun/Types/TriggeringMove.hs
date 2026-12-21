{-# LANGUAGE Safe #-}

module Parun.Types.TriggeringMove where

-- | Which event an effect changes the triggering of
-- (Parun.Types.EntriesTrigger).
data TriggeringMove
  = -- | CR 603.6a: the permanent entering the battlefield.
    Entering
  | -- | CR 700.4: the permanent dying.
    Dying
  | -- | CR 603.6c: the permanent leaving the battlefield, dying included.
    --
    -- Unprinted: a leaving that doesn't cause abilities to trigger
    -- (EntryTriggering.NoTrigger) is unsupported; Parun.CardSpec's "CR 508.3 /
    -- 603.6c / 601.2i / 121.1 no card keeps an attack, a leaving, a cast or a
    -- draw from causing abilities to trigger" keeps it out of card data.
    Leaving
  | -- | CR 508.3: the creature attacking (Parun.Engine.Event.Binding.attackCausers).
    --
    -- Unprinted: an attack that doesn't cause abilities to trigger
    -- (EntryTriggering.NoTrigger) is unsupported; Parun.CardSpec's "CR 508.3 /
    -- 603.6c / 601.2i / 121.1 no card keeps an attack, a leaving, a cast or a
    -- draw from causing abilities to trigger" keeps it out of card data.
    Attacking
  | -- | CR 119.9: the row's player gaining life; no permanent makes it, so
    -- EntriesTrigger.entrants is unread (Parun.CardSpec's lint keeps it empty).
    GainingLife
  | -- | CR 601.2i / 707.10: the row's player casting or copying a spell, the
    -- spell read as it stands on the stack.
    --
    -- Unprinted: a cast or copy that doesn't cause abilities to trigger
    -- (EntryTriggering.NoTrigger) is unsupported; Parun.CardSpec's "CR 508.3 /
    -- 603.6c / 601.2i / 121.1 no card keeps an attack, a leaving, a cast or a
    -- draw from causing abilities to trigger" keeps it out of card data.
    CastingOrCopying
  | -- | CR 121.1: any player drawing a card; no permanent makes it, so
    -- EntriesTrigger.entrants is unread (Parun.CardSpec's lint keeps it empty).
    --
    -- Unprinted: a draw that doesn't cause abilities to trigger
    -- (EntryTriggering.NoTrigger) is unsupported; Parun.CardSpec's "CR 508.3 /
    -- 603.6c / 601.2i / 121.1 no card keeps an attack, a leaving, a cast or a
    -- draw from causing abilities to trigger" keeps it out of card data.
    Drawing
  deriving (Bounded, Enum, Eq, Ord, Show)
