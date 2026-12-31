{-# LANGUAGE Safe #-}

module Parun.Codec.ForbiddenAct where

import qualified Parun.Codec.AbilityKind as AbilityKind
import qualified Parun.Codec.Daytime as Daytime
import qualified Parun.Codec.ForbiddenCausing as ForbiddenCausing
import qualified Parun.Codec.ForbiddenPayment as ForbiddenPayment
import qualified Parun.Codec.LifeLossCause as LifeLossCause
import qualified Parun.Codec.LimitedAct as LimitedAct
import qualified Parun.Codec.PlayerCounterKind as PlayerCounterKind
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ForbiddenAct as ForbiddenAct

codec :: Codec.Codec ForbiddenAct.ForbiddenAct
codec =
  let limit =
        Fields.object $
          (,)
            <$> Fields.required "act" LimitedAct.codec fst
            <*> Fields.required "count" Common.natural snd
      loss = Fields.object $ Fields.defaulted "whichCause" Nothing (Common.maybe LifeLossCause.codec) id
      payment =
        Fields.object $
          (,)
            <$> Fields.required "payment" ForbiddenPayment.codec fst
            <*> Fields.defaulted "whichKind" Nothing (Common.maybe AbilityKind.codec) snd
   in Arm.tagged
        tagOf
        [ Arm.nullary "GainLife" ForbiddenAct.GainLife,
          Arm.payload "LoseLife" loss ForbiddenAct.LoseLife (\x -> case x of ForbiddenAct.LoseLife y -> Just y; _ -> Nothing),
          Arm.payload "MoreThanEachTurn" limit (uncurry ForbiddenAct.MoreThanEachTurn) (\x -> case x of ForbiddenAct.MoreThanEachTurn y z -> Just (y, z); _ -> Nothing),
          Arm.payload "PayToCastOrActivate" payment (uncurry ForbiddenAct.PayToCastOrActivate) (\x -> case x of ForbiddenAct.PayToCastOrActivate y z -> Just (y, z); _ -> Nothing),
          Arm.nullary "BecomeMonarch" ForbiddenAct.BecomeMonarch,
          Arm.payload "RemovePlayerCounters" PlayerCounterKind.codec ForbiddenAct.RemovePlayerCounters (\x -> case x of ForbiddenAct.RemovePlayerCounters y -> Just y; _ -> Nothing),
          Arm.payload "BecomeDaytime" Daytime.codec ForbiddenAct.BecomeDaytime (\x -> case x of ForbiddenAct.BecomeDaytime y -> Just y; _ -> Nothing),
          Arm.nullary "CommitCrime" ForbiddenAct.CommitCrime,
          Arm.nullary "CastForAlternativeCost" ForbiddenAct.CastForAlternativeCost,
          Arm.payload "CausedTo" ForbiddenCausing.codec ForbiddenAct.CausedTo (\x -> case x of ForbiddenAct.CausedTo y -> Just y; _ -> Nothing),
          Arm.payload "BlockWithMoreThan" Common.natural ForbiddenAct.BlockWithMoreThan (\x -> case x of ForbiddenAct.BlockWithMoreThan y -> Just y; _ -> Nothing)
        ]

tagOf :: ForbiddenAct.ForbiddenAct -> String
tagOf x = case x of
  ForbiddenAct.GainLife -> "GainLife"
  ForbiddenAct.LoseLife {} -> "LoseLife"
  ForbiddenAct.MoreThanEachTurn {} -> "MoreThanEachTurn"
  ForbiddenAct.PayToCastOrActivate {} -> "PayToCastOrActivate"
  ForbiddenAct.BecomeMonarch -> "BecomeMonarch"
  ForbiddenAct.RemovePlayerCounters {} -> "RemovePlayerCounters"
  ForbiddenAct.BecomeDaytime {} -> "BecomeDaytime"
  ForbiddenAct.CommitCrime -> "CommitCrime"
  ForbiddenAct.CastForAlternativeCost -> "CastForAlternativeCost"
  ForbiddenAct.CausedTo {} -> "CausedTo"
  ForbiddenAct.BlockWithMoreThan {} -> "BlockWithMoreThan"
