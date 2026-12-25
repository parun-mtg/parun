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
    -- 603.6c / 601.2i / 121.1 / 708.8 / 120.3 no card keeps an attack, a leaving,
    -- a cast, a draw, a turning face up or damage from causing abilities to
    -- trigger" keeps it out of card data.
    Leaving
  | -- | CR 508.3: the creature attacking (Parun.Engine.Event.Binding.attackCausers).
    --
    -- Unprinted: an attack that doesn't cause abilities to trigger
    -- (EntryTriggering.NoTrigger) is unsupported; Parun.CardSpec's "CR 508.3 /
    -- 603.6c / 601.2i / 121.1 / 708.8 / 120.3 no card keeps an attack, a leaving,
    -- a cast, a draw, a turning face up or damage from causing abilities to
    -- trigger" keeps it out of card data.
    Attacking
  | -- | CR 119.9: the row's player gaining life; no permanent makes it, so
    -- EntriesTrigger.entrants is unread (Parun.CardSpec's lint keeps it empty).
    GainingLife
  | -- | CR 601.2i / 707.10: the row's player casting or copying a spell, the
    -- spell read as it stands on the stack.
    --
    -- Unprinted: a cast or copy that doesn't cause abilities to trigger
    -- (EntryTriggering.NoTrigger) is unsupported; Parun.CardSpec's "CR 508.3 /
    -- 603.6c / 601.2i / 121.1 / 708.8 / 120.3 no card keeps an attack, a leaving,
    -- a cast, a draw, a turning face up or damage from causing abilities to
    -- trigger" keeps it out of card data.
    CastingOrCopying
  | -- | CR 121.1: any player drawing a card; no permanent makes it, so
    -- EntriesTrigger.entrants is unread (Parun.CardSpec's lint keeps it empty).
    --
    -- Unprinted: a draw that doesn't cause abilities to trigger
    -- (EntryTriggering.NoTrigger) is unsupported; Parun.CardSpec's "CR 508.3 /
    -- 603.6c / 601.2i / 121.1 / 708.8 / 120.3 no card keeps an attack, a leaving,
    -- a cast, a draw, a turning face up or damage from causing abilities to
    -- trigger" keeps it out of card data.
    Drawing
  | -- | CR 708.8: the permanent being turned face up, whoever turns it, read
    -- after it has turned.
    --
    -- Unprinted: a turning face up that doesn't cause abilities to trigger
    -- (EntryTriggering.NoTrigger) is unsupported; Parun.CardSpec's "CR 508.3 /
    -- 603.6c / 601.2i / 121.1 / 708.8 / 120.3 no card keeps an attack, a leaving,
    -- a cast, a draw, a turning face up or damage from causing abilities to
    -- trigger" keeps it out of card data.
    TurningFaceUp
  | -- | CR 510.2 / 120.3a: the permanent dealing combat damage to a player, read
    -- after the damage.
    --
    -- Unprinted: combat damage that doesn't cause abilities to trigger
    -- (EntryTriggering.NoTrigger) is unsupported; Parun.CardSpec's "CR 508.3 /
    -- 603.6c / 601.2i / 121.1 / 708.8 / 120.3 no card keeps an attack, a leaving,
    -- a cast, a draw, a turning face up or damage from causing abilities to
    -- trigger" keeps it out of card data.
    DealingCombatDamageToPlayer
  | -- | CR 120.3: the permanent being dealt damage, combat damage or not, read
    -- after the damage.
    --
    -- Unprinted: being dealt damage that doesn't cause abilities to trigger
    -- (EntryTriggering.NoTrigger) is unsupported; Parun.CardSpec's "CR 508.3 /
    -- 603.6c / 601.2i / 121.1 / 708.8 / 120.3 no card keeps an attack, a leaving,
    -- a cast, a draw, a turning face up or damage from causing abilities to
    -- trigger" keeps it out of card data.
    BeingDealtDamage
  deriving (Bounded, Enum, Eq, Ord, Show)
