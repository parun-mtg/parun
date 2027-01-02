{-# LANGUAGE Safe #-}

module Parun.Codec.GameSettings where

import qualified Data.Map.Strict as Map
import qualified Parun.Codec.AttackOption as AttackOption
import qualified Parun.Codec.Emperors as Emperors
import qualified Parun.Codec.Format as Format
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Codec.Teams as Teams
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.GameSettings as GameSettings

-- | An OBJECT and not a bare boolean: each further option of CR 800.2 is
-- another field here. 'Fields.required' rather than a default, so no reader has
-- to guess which options are in play. The losses are no option, and left out
-- where there are none.
codec :: Codec.Codec GameSettings.GameSettings
codec =
  Fields.object $
    GameSettings.MkGameSettings
      <$> Fields.required "brawl" Common.boolean GameSettings.brawl
      <*> Fields.required "attackOption" (Common.maybe AttackOption.codec) GameSettings.attackOption
      <*> Fields.required "teams" Teams.codec GameSettings.teams
      <*> Fields.required "sharedTeamTurns" Common.boolean GameSettings.sharedTeamTurns
      <*> Fields.required "sharedTeamLife" Common.boolean GameSettings.sharedTeamLife
      <*> Fields.required "rangeOfInfluence" RangeOfInfluence.codec GameSettings.rangeOfInfluence
      <*> Fields.required "deployCreatures" Common.boolean GameSettings.deployCreatures
      <*> Fields.required "emperors" Emperors.codec GameSettings.emperors
      <*> Fields.required "twoHeadedGiant" Common.boolean GameSettings.twoHeadedGiant
      <*> Fields.required "alternatingTeams" Common.boolean GameSettings.alternatingTeams
      <*> Fields.required "grandMelee" Common.boolean GameSettings.grandMelee
      <*> Fields.required "ante" Common.boolean GameSettings.ante
      <*> Fields.required "singlePlanarDeck" Common.boolean GameSettings.singlePlanarDeck
      <*> Fields.required "format" (Common.maybe Format.codec) GameSettings.format
      -- Emitted only for a game whose host names its players.
      <*> Fields.defaulted "playerNames" Map.empty (Common.naturalMap PlayerId.codec Common.text) GameSettings.playerNames
      <*> Fields.defaulted "losses" Map.empty (Common.multiset PlayerId.codec) GameSettings.losses
