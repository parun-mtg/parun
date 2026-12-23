{-# LANGUAGE Safe #-}

module Parun.Codec.CounterCause where

import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CounterCause as CounterCause

-- | Runtime-only.
codec :: Codec.Codec CounterCause.CounterCause
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "ByEffect" PlayerId.codec CounterCause.ByEffect (\x -> case x of CounterCause.ByEffect y -> Just y; _ -> Nothing),
      Arm.payload "ByPayment" PlayerId.codec CounterCause.ByPayment (\x -> case x of CounterCause.ByPayment y -> Just y; _ -> Nothing),
      Arm.payload "ByRule" PlayerId.codec CounterCause.ByRule (\x -> case x of CounterCause.ByRule y -> Just y; _ -> Nothing)
    ]

tagOf :: CounterCause.CounterCause -> String
tagOf x = case x of
  CounterCause.ByEffect {} -> "ByEffect"
  CounterCause.ByPayment {} -> "ByPayment"
  CounterCause.ByRule {} -> "ByRule"
