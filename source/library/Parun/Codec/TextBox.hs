{-# LANGUAGE Safe #-}

module Parun.Codec.TextBox where

import qualified Parun.Codec.Acquisition as Acquisition
import qualified Parun.Codec.ChangeWord as ChangeWord
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.TextBox as TextBox

codec :: Codec.Codec TextBox.TextBox
codec =
  Fields.object $
    TextBox.MkTextBox
      <$> Fields.required "holder" ObjectId.codec TextBox.holder
      <*> Fields.defaulted "acquisition" Acquisition.Own Acquisition.codec TextBox.acquisition
      <*> Fields.required "text" ProjectedCharacteristics.codec TextBox.text
      <*> Fields.defaulted "wordChanges" [] (Common.list ChangeWord.codec) TextBox.wordChanges
