{-# LANGUAGE Safe #-}

module Parun.Codec.ControlSubject where

import qualified Parun.Codec.PlayerActsOn as PlayerActsOn
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ControlSubject as ControlSubject

codec :: Codec.Codec ControlSubject.ControlSubject
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Self" ControlSubject.Self,
      Arm.payload "Bound" SlotName.codec ControlSubject.Bound (\x -> case x of ControlSubject.Bound y -> Just y; _ -> Nothing),
      Arm.payload "Matching" PlayerActsOn.codec ControlSubject.Matching (\x -> case x of ControlSubject.Matching y -> Just y; _ -> Nothing)
    ]

tagOf :: ControlSubject.ControlSubject -> String
tagOf x = case x of
  ControlSubject.Self {} -> "Self"
  ControlSubject.Bound {} -> "Bound"
  ControlSubject.Matching {} -> "Matching"
