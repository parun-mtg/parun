{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerChoiceSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerChoice as PlayerChoice
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.Gift as Gift
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerChoice" $ do
  Spec.it s "ChosenPlayer" $
    CommonSpec.assertCodec
      s
      PlayerChoice.codec
      (PlayerChoice.ChosenPlayer ChoiceOrdinal.First)
      " {\"type\":\"ChosenPlayer\"} "
  Spec.it s "ChosenPlayer, the second" $
    CommonSpec.assertCodec
      s
      PlayerChoice.codec
      (PlayerChoice.ChosenPlayer ChoiceOrdinal.Second)
      " {\"type\":\"ChosenPlayer\",\"value\":\"Second\"} "
  Spec.it s "OtherChosenPlayers (Sower of Discord)" $
    CommonSpec.assertCodec
      s
      PlayerChoice.codec
      (PlayerChoice.OtherChosenPlayers (SlotName.MkSlotName (Text.pack "thatPlayer")))
      " {\"type\":\"OtherChosenPlayers\",\"value\":\"thatPlayer\"} "
  Spec.it s "Promised" $
    CommonSpec.assertCodec
      s
      PlayerChoice.codec
      (PlayerChoice.Promised Gift.Card (KeywordInstance.Own 2))
      " {\"type\":\"Promised\",\"value\":[{\"type\":\"Card\"},{\"type\":\"Own\",\"value\":2}]} "
  Spec.it s "SecretChooser" $
    CommonSpec.assertCodec
      s
      PlayerChoice.codec
      PlayerChoice.SecretChooser
      " {\"type\":\"SecretChooser\"} "
  Spec.it s "Targeted" $
    CommonSpec.assertCodec
      s
      PlayerChoice.codec
      (PlayerChoice.Targeted (AbilityName.MkAbilityName (Text.pack "drain")) (SlotName.MkSlotName (Text.pack "target")))
      " {\"type\":\"Targeted\",\"value\":{\"ability\":\"drain\",\"slot\":\"target\"}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PlayerChoice.codec
