{-# LANGUAGE Safe #-}

module Parun.Types.SourcePlayer where

import qualified Numeric.Natural as Natural

-- | Which players an ability's SOURCE names, read off the source itself:
-- Parun.Engine.SourceContext.sourcePlayersOf is the one reading. Carried as the NamedBySource
-- arm of Parun.Types.ControllerRelation, Parun.Types.PlayerScope,
-- Parun.Types.AttackedSubject and Parun.Types.TargetedSubject.
data SourcePlayer
  = -- | CR 303.4b: the player the source enchants.
    Enchanted
  | -- | CR 303.4b / 110.2: the controller of the object the source is attached to (Brand of Ill Omen).
    HostController
  | -- | CR 607.2d: the source's chosen player, or each of several (PlayerChoice.ChosenPlayer; Sower of Discord).
    Chosen
  | -- | CR 607.2f: the players whose last choice for the source was its word at this 1-based position (ObjectChoices.numberBy; Two Streams Facility).
    LastChoseWord Natural.Natural
  | -- | CR 508.5: the defending player of the attacking source, or of the attack it was removed from.
    Defending
  | -- | CR 805.10c: the attacking players the blocking source may mean, the controllers of the attackers it blocks or blocked, or every attacking player where it blocked none (Souls of the Faultless).
    Attacking
  | -- | CR 508.1b: the players the source has attacked this turn, not a planeswalker's controller or a battle's protector (Bloodthirster).
    AttackedThisTurn
  | -- | CR 108.3: the source's owner (Crown of Doom).
    Owner
  deriving (Eq, Ord, Show)
