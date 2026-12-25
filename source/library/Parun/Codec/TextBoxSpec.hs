{-# LANGUAGE Safe #-}

module Parun.Codec.TextBoxSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ProjectedCharacteristicsSpec as ProjectedCharacteristicsSpec
import qualified Parun.Codec.TextBox as TextBox
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ChangeWord as ChangeWord
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TextBox as TextBox
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.Timestamp as Timestamp

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TextBox" $ do
  Spec.it s "a text box as printed" $
    CommonSpec.assertCodec
      s
      TextBox.codec
      TextBox.MkTextBox
        { TextBox.holder = ObjectId.MkObjectId 1,
          TextBox.acquisition = Acquisition.Own,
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
          TextBox.acquisition = Acquisition.Own,
          TextBox.text = ProjectedCharacteristicsSpec.minimalCharacteristics,
          TextBox.wordChanges = [ChangeWord.MkChangeWord {ChangeWord.from = TextWord.SubtypeWord Subtype.Forest, ChangeWord.to = TextWord.SubtypeWord Subtype.Island}]
        }
      " {\"holder\":1,\"text\":{\"names\":[\"Mountain\"],\"cardTypes\":[\"Land\"]},\"wordChanges\":[{\"from\":{\"type\":\"Forest\"},\"to\":{\"type\":\"Island\"}}]} "
  -- CR 607.5: a text box taken while a copy effect gave the holder its text.
  Spec.it s "a copied text box" $
    CommonSpec.assertCodec
      s
      TextBox.codec
      TextBox.MkTextBox
        { TextBox.holder = ObjectId.MkObjectId 1,
          TextBox.acquisition = Acquisition.Copied (Timestamp.MkTimestamp 5),
          TextBox.text = ProjectedCharacteristicsSpec.minimalCharacteristics,
          TextBox.wordChanges = []
        }
      " {\"holder\":1,\"acquisition\":{\"type\":\"Copied\",\"value\":5},\"text\":{\"names\":[\"Mountain\"],\"cardTypes\":[\"Land\"]}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s TextBox.codec
