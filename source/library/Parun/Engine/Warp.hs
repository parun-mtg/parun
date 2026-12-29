{-# LANGUAGE Safe #-}

-- CR 702.185b: the stamp that makes an exiled card a WARPED one, defined by
-- provenance, so the one route to it is Effect.MakeWarped, in warp's own
-- delayed ability (Parun.Engine.Keyword.warpExile). CR 702.185a's permission is
-- read off the stamp by Parun.Engine.Cast.permitsCastWarped.
--
-- No event is recorded beside the stamp: nothing triggers on a card becoming
-- warped.
module Parun.Engine.Warp where

import qualified Data.Map.Strict as Map
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- CR 702.185b: stamp a card with the turn the warp ability's delayed trigger
-- exiled it on, which CR 702.185a's "after the current turn has ended" is
-- compared against. Takes CR 400.7's exiled incarnation, not the permanent that
-- left the battlefield.
becomeWarped :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
becomeWarped newId gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.warped = Just (TurnRegisters.turnNumber (GameState.turn gs))}) newId (GameState.objects gs)
    }
