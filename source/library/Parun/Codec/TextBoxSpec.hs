{-# LANGUAGE Safe #-}

module Parun.Codec.TextBoxSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ProjectedCharacteristicsSpec as ProjectedCharacteristicsSpec
import qualified Parun.Codec.TextBox as TextBox
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChangeWord as ChangeWord
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TextBox as TextBox
import qualified Parun.Types.TextWord as TextWord

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TextBox" $ do
  Spec.it s "a text box as printed" $
    CommonSpec.assertCodec
      s
      TextBox.codec
      TextBox.MkTextBox
        { TextBox.holder = ObjectId.MkObjectId 1,
          TextBox.text = ProjectedCharacteristicsSpec.minimalCharacteristics,
          TextBox.wordChanges = []
        }
      " {\"holder\":1,\"text\":{\"names\":[\"Mountain\"],\"cardTypes\":[\"Land\"]}} "
  -- CR 612.1: a Magical Hack made before the exchange goes with the text.
  Spec.it s "a hacked text box" $
    CommonSpec.assertCodec
      s
      TextBox.codec
      TextBox.MkTextBox
        { TextBox.holder = ObjectId.MkObjectId 1,
          TextBox.text = ProjectedCharacteristicsSpec.minimalCharacteristics,
          TextBox.wordChanges = [ChangeWord.MkChangeWord {ChangeWord.from = TextWord.SubtypeWord Subtype.Forest, ChangeWord.to = TextWord.SubtypeWord Subtype.Island}]
        }
      " {\"holder\":1,\"text\":{\"names\":[\"Mountain\"],\"cardTypes\":[\"Land\"]},\"wordChanges\":[{\"from\":{\"type\":\"Forest\"},\"to\":{\"type\":\"Island\"}}]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s TextBox.codec
