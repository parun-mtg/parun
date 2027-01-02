{-# LANGUAGE Safe #-}

module Parun.Codec.WatchedAbility where

import qualified Parun.Codec.CausingEntry as CausingEntry
import qualified Parun.Codec.ChapterMoment as ChapterMoment
import qualified Parun.Codec.TriggerFrequency as TriggerFrequency
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.WatchedAbility as WatchedAbility

codec :: Codec.Codec WatchedAbility.WatchedAbility
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "SagaFinalChapter" ChapterMoment.codec WatchedAbility.SagaFinalChapter (\x -> case x of WatchedAbility.SagaFinalChapter y -> Just y; _ -> Nothing),
      Arm.nullary "CausedByOwnAttack" WatchedAbility.CausedByOwnAttack,
      Arm.payload "CausedByEntry" CausingEntry.codec WatchedAbility.CausedByEntry (\x -> case x of WatchedAbility.CausedByEntry y -> Just y; _ -> Nothing),
      Arm.payload "OfBearer" TriggerFrequency.codec WatchedAbility.OfBearer (\x -> case x of WatchedAbility.OfBearer y -> Just y; _ -> Nothing)
    ]

tagOf :: WatchedAbility.WatchedAbility -> String
tagOf x = case x of
  WatchedAbility.SagaFinalChapter {} -> "SagaFinalChapter"
  WatchedAbility.CausedByOwnAttack -> "CausedByOwnAttack"
  WatchedAbility.CausedByEntry {} -> "CausedByEntry"
  WatchedAbility.OfBearer {} -> "OfBearer"
