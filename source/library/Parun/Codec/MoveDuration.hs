{-# LANGUAGE Safe #-}

module Parun.Codec.MoveDuration where

import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.MoveDuration as MoveDuration

-- | @UntilLeavesTheBattlefield@ is 'Arm.optionalPayload': a bare tag watches
-- the source, a @value@ the slot it names.
codec :: Codec.Codec MoveDuration.MoveDuration
codec =
  Arm.tagged
    tagOf
    [ Arm.optionalPayload "UntilLeavesTheBattlefield" SlotName.codec MoveDuration.UntilLeavesTheBattlefield (\x -> case x of MoveDuration.UntilLeavesTheBattlefield y -> Just y; _ -> Nothing),
      Arm.nullary "UntilAnOpponentBecomesTheMonarch" MoveDuration.UntilAnOpponentBecomesTheMonarch,
      Arm.nullary "UntilAPlayerPlaneswalks" (MoveDuration.UntilAPlayerPlaneswalks False),
      Arm.nullary "UntilPlaneswalkedAwayFrom" (MoveDuration.UntilAPlayerPlaneswalks True)
    ]

tagOf :: MoveDuration.MoveDuration -> String
tagOf x = case x of
  MoveDuration.UntilLeavesTheBattlefield {} -> "UntilLeavesTheBattlefield"
  MoveDuration.UntilAnOpponentBecomesTheMonarch {} -> "UntilAnOpponentBecomesTheMonarch"
  MoveDuration.UntilAPlayerPlaneswalks False -> "UntilAPlayerPlaneswalks"
  MoveDuration.UntilAPlayerPlaneswalks True -> "UntilPlaneswalkedAwayFrom"
