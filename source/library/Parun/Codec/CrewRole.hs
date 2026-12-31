{-# LANGUAGE Safe #-}

module Parun.Codec.CrewRole where

import qualified Data.Maybe as Maybe
import qualified Parun.Codec.CrewerTrigger as CrewerTrigger
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.TriggerFrequency as TriggerFrequency
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CrewRole as CrewRole
import qualified Parun.Types.Filter as Filter

codec :: Codec.Codec CrewRole.CrewRole
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Vehicle" TriggerFrequency.codec CrewRole.Vehicle (\x -> case x of CrewRole.Vehicle y -> Just y; _ -> Nothing),
      Arm.payload "Crewer" CrewerTrigger.codec CrewRole.Crewer (\x -> case x of CrewRole.Crewer y -> Just y; _ -> Nothing),
      -- "A creature" narrows by nothing and writes no value.
      Arm.optionalPayload "Enlister" (Filter.codec Keyword.codec) (CrewRole.Enlister . Maybe.fromMaybe (Filter.And [])) (\x -> case x of CrewRole.Enlister y -> Just (if y == Filter.And [] then Nothing else Just y); _ -> Nothing)
    ]

tagOf :: CrewRole.CrewRole -> String
tagOf x = case x of
  CrewRole.Vehicle {} -> "Vehicle"
  CrewRole.Crewer {} -> "Crewer"
  CrewRole.Enlister {} -> "Enlister"
