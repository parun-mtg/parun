{-# LANGUAGE Safe #-}

module Parun.Codec.CounterKindsFrom where

import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CounterKindsFrom as CounterKindsFrom

codec :: Codec.Codec CounterKindsFrom.CounterKindsFrom
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "KindsOn" ObjectRef.codec CounterKindsFrom.KindsOn (\x -> case x of CounterKindsFrom.KindsOn y -> Just y; _ -> Nothing),
      Arm.payload "KindsBound" SlotName.codec CounterKindsFrom.KindsBound (\x -> case x of CounterKindsFrom.KindsBound y -> Just y; _ -> Nothing)
    ]

tagOf :: CounterKindsFrom.CounterKindsFrom -> String
tagOf x = case x of
  CounterKindsFrom.KindsOn {} -> "KindsOn"
  CounterKindsFrom.KindsBound {} -> "KindsBound"
