{-# LANGUAGE Safe #-}

module Parun.Types.HandActionPerformer where

import qualified Parun.Types.Card as Card
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Game as Game
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 103.5b / CR 103.6: how the closed half performs the effects of an action
-- a card grants from a player's HAND before the game begins, or from the command
-- zone or their deck (Face.gameStartActions).
--
-- A PARAMETER rather than an import because Parun.Engine.Resolve sits ABOVE
-- Parun.Engine.Mulligan in the module graph.
--
-- Deliberately has NO default: "no mulligan performer" would silently disable
-- every CR 103.5b card at whichever call site forgot one.
type HandActionPerformer = ObjectId.ObjectId -> PlayerId.PlayerId -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> Game.Game ()
