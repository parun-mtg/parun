{-# LANGUAGE Safe #-}

module Parun.Codec.GuessSubject where

import qualified Parun.Codec.CardGuess as CardGuess
import qualified Parun.Codec.CharacteristicGuess as CharacteristicGuess
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.NumberGuess as NumberGuess
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.GuessSubject as GuessSubject

codec :: Codec.Codec GuessSubject.GuessSubject
codec =
  let permanent =
        Fields.object $
          (,,)
            <$> Fields.required "among" (Filter.codec Keyword.codec) (\(among, _, _) -> among)
            <*> Fields.required "secret" SlotName.codec (\(_, secret, _) -> secret)
            <*> Fields.required "slot" SlotName.codec (\(_, _, slot) -> slot)
   in Arm.tagged
        tagOf
        [ Arm.payload "Cards" CardGuess.codec GuessSubject.Cards (\x -> case x of GuessSubject.Cards y -> Just y; _ -> Nothing),
          Arm.payload "SecretNumber" NumberGuess.codec GuessSubject.SecretNumber (\x -> case x of GuessSubject.SecretNumber y -> Just y; _ -> Nothing),
          Arm.payload "Permanent" permanent (\(among, secret, slot) -> GuessSubject.Permanent among secret slot) (\x -> case x of GuessSubject.Permanent among secret slot -> Just (among, secret, slot); _ -> Nothing),
          Arm.payload "Names" ObjectRef.codec GuessSubject.Names (\x -> case x of GuessSubject.Names y -> Just y; _ -> Nothing),
          Arm.payload "Artist" ObjectRef.codec GuessSubject.Artist (\x -> case x of GuessSubject.Artist y -> Just y; _ -> Nothing),
          Arm.payload "Characteristic" CharacteristicGuess.codec GuessSubject.Characteristic (\x -> case x of GuessSubject.Characteristic y -> Just y; _ -> Nothing)
        ]

tagOf :: GuessSubject.GuessSubject -> String
tagOf x = case x of
  GuessSubject.Cards {} -> "Cards"
  GuessSubject.SecretNumber {} -> "SecretNumber"
  GuessSubject.Permanent {} -> "Permanent"
  GuessSubject.Names {} -> "Names"
  GuessSubject.Artist {} -> "Artist"
  GuessSubject.Characteristic {} -> "Characteristic"
