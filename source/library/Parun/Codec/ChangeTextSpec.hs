{-# LANGUAGE Safe #-}

module Parun.Codec.ChangeTextSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChangeText as ChangeText
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChangeText as ChangeText
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.NewWord as NewWord
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.WordFamily as WordFamily

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChangeText" $ do
  -- CR 611.2a's Indefinite is the default and is omitted.
  Spec.it s "MkChangeText, one family indefinitely" $
    CommonSpec.assertCodec
      s
      ChangeText.codec
      ( ChangeText.MkChangeText
          { ChangeText.families = Set.singleton WordFamily.BasicLandType,
            ChangeText.newWord = NewWord.Another Set.empty,
            ChangeText.slot = SlotName.MkSlotName (Text.pack "target"),
            ChangeText.duration = Duration.Indefinite
          }
      )
      " {\"families\":[\"BasicLandType\"],\"newWord\":{\"type\":\"Another\",\"value\":[]},\"slot\":\"target\"} "
  -- Whim of Volrath's two families and stated duration.
  Spec.it s "MkChangeText, two families until end of turn" $
    CommonSpec.assertCodec
      s
      ChangeText.codec
      ( ChangeText.MkChangeText
          { ChangeText.families = Set.fromList [WordFamily.Color, WordFamily.BasicLandType],
            ChangeText.newWord = NewWord.Another Set.empty,
            ChangeText.slot = SlotName.MkSlotName (Text.pack "target"),
            ChangeText.duration = Duration.UntilEndOfTurn
          }
      )
      " {\"duration\":{\"type\":\"UntilEndOfTurn\"},\"families\":[\"BasicLandType\",\"Color\"],\"newWord\":{\"type\":\"Another\",\"value\":[]},\"slot\":\"target\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ChangeText.codec
