{-# LANGUAGE Safe #-}

module Parun.Codec.CounterSubject where

import qualified Parun.Codec.ControllerRelation as ControllerRelation
import qualified Parun.Codec.KeywordFamily as KeywordFamily
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CounterSubject as CounterSubject

codec :: Codec.Codec CounterSubject.CounterSubject
codec =
  Arm.tagged
    tagOf
    [ Arm.optionalPayload "ByEffect" KeywordFamily.codec CounterSubject.ByEffect (\x -> case x of CounterSubject.ByEffect y -> Just y; _ -> Nothing),
      Arm.payload "ByPlayer" ControllerRelation.codec CounterSubject.ByPlayer (\x -> case x of CounterSubject.ByPlayer y -> Just y; _ -> Nothing),
      Arm.nullary "ByAnything" CounterSubject.ByAnything
    ]

tagOf :: CounterSubject.CounterSubject -> String
tagOf x = case x of
  CounterSubject.ByEffect {} -> "ByEffect"
  CounterSubject.ByPlayer {} -> "ByPlayer"
  CounterSubject.ByAnything {} -> "ByAnything"
