{-# LANGUAGE Safe #-}

module Parun.Codec.MoveDuration where

import qualified Control.Monad as Monad
import qualified Data.Text as Text
import qualified Parun.Codec.RollTrigger as RollTrigger
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.MoveDuration as MoveDuration
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollTrigger as RollTrigger.Type

-- | @UntilLeavesTheBattlefield@ is 'Arm.optionalPayload': a bare tag watches
-- the source, a @value@ the slot it names.
codec :: Codec.Codec MoveDuration.MoveDuration
codec =
  Arm.tagged
    tagOf
    [ Arm.optionalPayload "UntilLeavesTheBattlefield" SlotName.codec MoveDuration.UntilLeavesTheBattlefield (\x -> case x of MoveDuration.UntilLeavesTheBattlefield y -> Just y; _ -> Nothing),
      Arm.nullary "UntilAnOpponentBecomesTheMonarch" MoveDuration.UntilAnOpponentBecomesTheMonarch,
      Arm.nullary "UntilAPlayerPlaneswalks" (MoveDuration.UntilAPlayerPlaneswalks False),
      Arm.nullary "UntilPlaneswalkedAwayFrom" (MoveDuration.UntilAPlayerPlaneswalks True),
      Arm.payload "UntilDieRolled" toVisit MoveDuration.UntilDieRolled (\x -> case x of MoveDuration.UntilDieRolled y -> Just y; _ -> Nothing)
    ]

-- | "You" rolling to visit: Parun.Engine.MoveDuration.markRolled is told of no
-- other roll, and Parun.Play.Wording.awaitedRoll words no other roller.
toVisit :: Codec.Codec RollTrigger.Type.RollTrigger
toVisit =
  let refusing watched =
        if RollTrigger.Type.roll watched == RollKind.ToVisit && RollTrigger.Type.roller watched == PlayerRelation.You
          then Right watched
          else Left (Text.pack "UntilDieRolled: a roll other than yours to visit Attractions is unprinted and not supported")
   in RollTrigger.codec {Codec.decode = Codec.decode RollTrigger.codec Monad.>=> refusing}

tagOf :: MoveDuration.MoveDuration -> String
tagOf x = case x of
  MoveDuration.UntilLeavesTheBattlefield {} -> "UntilLeavesTheBattlefield"
  MoveDuration.UntilAnOpponentBecomesTheMonarch {} -> "UntilAnOpponentBecomesTheMonarch"
  MoveDuration.UntilAPlayerPlaneswalks False -> "UntilAPlayerPlaneswalks"
  MoveDuration.UntilAPlayerPlaneswalks True -> "UntilPlaneswalkedAwayFrom"
  MoveDuration.UntilDieRolled {} -> "UntilDieRolled"
