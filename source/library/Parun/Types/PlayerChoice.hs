{-# LANGUAGE Safe #-}

module Parun.Types.PlayerChoice where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.Gift as Gift
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.SlotName as SlotName

-- | Which of an object's chosen players: the key of ObjectChoices.players, and
-- what PlayerRef.ChosenPlayerOfBound asks for. Two are never keys: Targeted,
-- which Parun.Engine.Game.targetedBy reads off the stack, and OtherChosenPlayers,
-- which reads the ChosenPlayer keys.
data PlayerChoice
  = -- | CR 607.2d: "the chosen player", chosen as the object entered (Stuffy
    -- Doll, CR 614.1c) or transformed (Shinryu, Transcendent Rival, CR 701.27i),
    -- or by its own resolving ability (Imprison This Insolent Wretch, ChoosePlayer.linked),
    -- at its ordinal among several (Sower of Discord).
    ChosenPlayer ChoiceOrdinal.ChoiceOrdinal
  | -- | CR 607.2d: every chosen player but the one a slot names, "the other chosen player" (Sower of Discord).
    OtherChosenPlayers SlotName.SlotName
  | -- | CR 702.174a: the opponent this instance of this gift was promised to.
    Promised Gift.Gift KeywordInstance.KeywordInstance
  | -- | The player who secretly made the object's choice (ChooseQuality.secret, ChoosePlayer.secret, EntryRewrite.ChoosePlayer): A Killer Among Us's ruling.
    SecretChooser
  | -- | CR 607.1: the players the object's named ability targets with a slot.
    Targeted AbilityName.AbilityName SlotName.SlotName
  deriving (Eq, Ord, Show)
