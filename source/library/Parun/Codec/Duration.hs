{-# LANGUAGE Safe #-}

module Parun.Codec.Duration where

import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.DurationEvent as DurationEvent
import qualified Parun.Codec.NextStepOf as NextStepOf
import qualified Parun.Codec.NextWindowOf as NextWindowOf
import qualified Parun.Codec.PhaseAnchor as PhaseAnchor
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.UntilPaid as UntilPaid
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.WhileLimit as WhileLimit

codec :: Codec.Codec Duration.Duration
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "UntilEndOfTurn" Duration.UntilEndOfTurn,
      Arm.nullary "Indefinite" Duration.Indefinite,
      Arm.nullary "Perpetual" Duration.Perpetual,
      Arm.payload "UntilNextTurnOf" PlayerRef.codec Duration.UntilNextTurnOf (\x -> case x of Duration.UntilNextTurnOf y -> Just y; _ -> Nothing),
      Arm.payload "UntilNextStepOf" NextStepOf.codec Duration.UntilNextStepOf (\x -> case x of Duration.UntilNextStepOf y -> Just y; _ -> Nothing),
      Arm.nullary "UntilEndOfYourNextTurn" Duration.UntilEndOfYourNextTurn,
      Arm.nullary "UntilEndOfNextTurn" Duration.UntilEndOfNextTurn,
      Arm.payload "UntilEndOfNextTurnOf" PlayerRef.codec Duration.UntilEndOfNextTurnOf (\x -> case x of Duration.UntilEndOfNextTurnOf y -> Just y; _ -> Nothing),
      Arm.payload "DuringNextOf" NextWindowOf.codec Duration.DuringNextOf (\x -> case x of Duration.DuringNextOf y -> Just y; _ -> Nothing),
      Arm.nullary "DuringYourNextTurn" Duration.DuringYourNextTurn,
      Arm.nullary "DuringThatExtraTurn" Duration.DuringThatExtraTurn,
      Arm.payload "DuringThatCombatPhase" PhaseAnchor.codec Duration.DuringThatCombatPhase (\x -> case x of Duration.DuringThatCombatPhase y -> Just y; _ -> Nothing),
      Arm.payload "ForAsLongAs" Condition.codec (\c -> Duration.ForAsLongAs c WhileLimit.Unlimited) (\x -> case x of Duration.ForAsLongAs y WhileLimit.Unlimited -> Just y; _ -> Nothing),
      Arm.payload "UntilEndOfTurnForAsLongAs" Condition.codec (\c -> Duration.ForAsLongAs c WhileLimit.UntilEndOfTurn) (\x -> case x of Duration.ForAsLongAs y WhileLimit.UntilEndOfTurn -> Just y; _ -> Nothing),
      Arm.nullary "UntilEndOfCombat" Duration.UntilEndOfCombat,
      Arm.nullary "UntilEndOfCombatOnYourNextTurn" Duration.UntilEndOfCombatOnYourNextTurn,
      Arm.payload "UntilPaid" UntilPaid.codec Duration.UntilPaid (\x -> case x of Duration.UntilPaid y -> Just y; _ -> Nothing),
      Arm.optionalPayload "UntilUsed" SlotName.codec (\y -> Duration.UntilUsed y WhileLimit.UntilEndOfTurn) (\x -> case x of Duration.UntilUsed y WhileLimit.UntilEndOfTurn -> Just y; _ -> Nothing),
      Arm.optionalPayload "UntilNextUsed" SlotName.codec (\y -> Duration.UntilUsed y WhileLimit.Unlimited) (\x -> case x of Duration.UntilUsed y WhileLimit.Unlimited -> Just y; _ -> Nothing),
      Arm.payload "UntilEvent" DurationEvent.codec (\y -> Duration.UntilEvent y WhileLimit.Unlimited) (\x -> case x of Duration.UntilEvent y WhileLimit.Unlimited -> Just y; _ -> Nothing),
      Arm.payload "UntilEndOfTurnOrEvent" DurationEvent.codec (\y -> Duration.UntilEvent y WhileLimit.UntilEndOfTurn) (\x -> case x of Duration.UntilEvent y WhileLimit.UntilEndOfTurn -> Just y; _ -> Nothing)
    ]

tagOf :: Duration.Duration -> String
tagOf x = case x of
  Duration.UntilEndOfTurn {} -> "UntilEndOfTurn"
  Duration.Indefinite {} -> "Indefinite"
  Duration.Perpetual {} -> "Perpetual"
  Duration.UntilNextTurnOf {} -> "UntilNextTurnOf"
  Duration.UntilNextStepOf {} -> "UntilNextStepOf"
  Duration.UntilEndOfYourNextTurn {} -> "UntilEndOfYourNextTurn"
  Duration.UntilEndOfNextTurn {} -> "UntilEndOfNextTurn"
  Duration.UntilEndOfNextTurnOf {} -> "UntilEndOfNextTurnOf"
  Duration.DuringNextOf {} -> "DuringNextOf"
  Duration.DuringYourNextTurn {} -> "DuringYourNextTurn"
  Duration.DuringThatExtraTurn {} -> "DuringThatExtraTurn"
  Duration.DuringThatCombatPhase {} -> "DuringThatCombatPhase"
  Duration.ForAsLongAs _ WhileLimit.Unlimited -> "ForAsLongAs"
  Duration.ForAsLongAs _ WhileLimit.UntilEndOfTurn -> "UntilEndOfTurnForAsLongAs"
  Duration.UntilEndOfCombat {} -> "UntilEndOfCombat"
  Duration.UntilEndOfCombatOnYourNextTurn {} -> "UntilEndOfCombatOnYourNextTurn"
  Duration.UntilPaid {} -> "UntilPaid"
  Duration.UntilUsed _ WhileLimit.UntilEndOfTurn -> "UntilUsed"
  Duration.UntilUsed _ WhileLimit.Unlimited -> "UntilNextUsed"
  Duration.UntilEvent _ WhileLimit.Unlimited -> "UntilEvent"
  Duration.UntilEvent _ WhileLimit.UntilEndOfTurn -> "UntilEndOfTurnOrEvent"
