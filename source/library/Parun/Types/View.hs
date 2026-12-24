{-# LANGUAGE Safe #-}

module Parun.Types.View where

-- | A rendering of part of the game state that a View check compares.
data View
  = -- | CR 405.1: the stack, top first.
    Stack
  | -- | CR 500.1: the current step.
    Step
  | -- | CR 117.1: the actions a player is offered at priority.
    Offered
  | -- | The next prompt other than priority a player is asked, by kind, and what it offers.
    Prompt
  | -- | CR 301.5 / 303.4: what an object is attached to.
    AttachedTo
  | -- | CR 108.4: an object's controller.
    Controller
  | -- | CR 108.3: an object's owner.
    Owner
  | -- | CR 104: how the game ended, if it has.
    Result
  | -- | CR 102.1: the active player.
    ActivePlayer
  | -- | CR 117.1: who holds priority.
    Priority
  | -- | CR 400.1: the objects in one of a player's zones, in order.
    Zone
  | -- | CR 105.2: an object's colors.
    Colors
  | -- | CR 106.4: the mana in a player's pool.
    ManaPool
  | -- | CR 731.1: whether it is day or night, if either.
    Daytime
  | -- | CR 310.9: a battle's protector.
    Protector
  | -- | CR 701 / 702: the designations an object or a player has.
    Designations
  | -- | CR 701.54a: whose Ring-bearer an object is, if anyone's.
    RingBearer
  | -- | CR 205.4: an object's supertypes.
    Supertypes
  | -- | CR 903.10a: the combat damage each commander has dealt a player, by
    -- the designated card's name (CR 903.3).
    CommanderDamage
  | -- | CR 108.3 / 407.3: each card whose owner changed, as `[card, starting owner, owner]`.
    OwnershipChanges
  | -- | CR 400.2 / 724.4: the seats that may see an object's face, in turn order.
    Seers
  | -- | CR 701.20a / 701.20e / 608.2d: what a player was shown this turn, in order.
    Witnessed
  | -- | CR 728.1 / 730.1a / 708.9: what a player was shown in the final turn of
    -- each game that ended into this one this turn or last, in order.
    WitnessedEndedGames
  | -- | CR 608.2d / 101.1: each player's number chosen for an object, as a
    -- player's view of it shows them, as `[seat, number]`.
    ChosenNumbers
  | -- | CR 702.179b: a player's speed, null for a player who has none.
    Speed
  | -- | The Unstable FAQ: the cards in a player's Contraption deck, top first.
    ContraptionDeck
  | -- | The Unstable FAQ: the sprocket a player's CRANK! counter is on.
    CrankCounter
  | -- | CR 101.4: this turn's prompts other than priority, in the order asked, by decider and kind.
    Asked
  | -- | CR 400.11a: the cards in a player's sideboard, as `[card, copies]`.
    OutsideTheGame
  | -- | CR 120.1: this turn's damage events, in order, as `[source, recipient, amount]`.
    DamageDealt
  | -- | CR 615.13: this turn's preventions, in order, each its `[source, recipient, amount]` shares.
    Prevented
  deriving (Bounded, Enum, Eq, Ord, Show)
