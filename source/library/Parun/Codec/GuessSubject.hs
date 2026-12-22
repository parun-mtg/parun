{-# LANGUAGE Safe #-}

module Parun.Codec.GuessSubject where

import qualified Parun.Codec.CardGuess as CardGuess
import qualified Parun.Codec.NumberGuess as NumberGuess
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.GuessSubject as GuessSubject

codec :: Codec.Codec GuessSubject.GuessSubject
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Cards" CardGuess.codec GuessSubject.Cards (\x -> case x of GuessSubject.Cards y -> Just y; _ -> Nothing),
      Arm.payload "SecretNumber" NumberGuess.codec GuessSubject.SecretNumber (\x -> case x of GuessSubject.SecretNumber y -> Just y; _ -> Nothing)
    ]

tagOf :: GuessSubject.GuessSubject -> String
tagOf x = case x of
  GuessSubject.Cards {} -> "Cards"
  GuessSubject.SecretNumber {} -> "SecretNumber"
