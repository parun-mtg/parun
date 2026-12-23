{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerChoice where

import qualified Data.Maybe as Maybe
import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Codec.Gift as Gift
import qualified Parun.Codec.KeywordInstance as KeywordInstance
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal.Type
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.SlotName as SlotName

codec :: Codec.Codec PlayerChoice.PlayerChoice
codec =
  Arm.tagged
    tagOf
    [ -- No value is the first choice, a card's only one but Sower of Discord's.
      Arm.optionalPayload "ChosenPlayer" ChoiceOrdinal.codec (PlayerChoice.ChosenPlayer . Maybe.fromMaybe ChoiceOrdinal.Type.First) (\x -> case x of PlayerChoice.ChosenPlayer ChoiceOrdinal.Type.First -> Just Nothing; PlayerChoice.ChosenPlayer ordinal -> Just (Just ordinal); _ -> Nothing),
      Arm.payload "OtherChosenPlayers" SlotName.codec PlayerChoice.OtherChosenPlayers (\x -> case x of PlayerChoice.OtherChosenPlayers slot -> Just slot; _ -> Nothing),
      Arm.payload "Promised" (Common.tuple Gift.codec KeywordInstance.codec) (uncurry PlayerChoice.Promised) (\x -> case x of PlayerChoice.Promised g n -> Just (g, n); _ -> Nothing),
      Arm.nullary "SecretChooser" PlayerChoice.SecretChooser,
      Arm.payload "Targeted" targeted (uncurry PlayerChoice.Targeted) (\x -> case x of PlayerChoice.Targeted a t -> Just (a, t); _ -> Nothing)
    ]

targeted :: Codec.Codec (AbilityName.AbilityName, SlotName.SlotName)
targeted =
  Fields.object $
    (,)
      <$> Fields.required "ability" AbilityName.codec fst
      <*> Fields.required "slot" SlotName.codec snd

tagOf :: PlayerChoice.PlayerChoice -> String
tagOf x = case x of
  PlayerChoice.ChosenPlayer {} -> "ChosenPlayer"
  PlayerChoice.OtherChosenPlayers {} -> "OtherChosenPlayers"
  PlayerChoice.Promised {} -> "Promised"
  PlayerChoice.SecretChooser {} -> "SecretChooser"
  PlayerChoice.Targeted {} -> "Targeted"
