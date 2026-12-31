{-# LANGUAGE Safe #-}

module Parun.Codec.SubtypeChoice where

import qualified Parun.Codec.CardSelection as CardSelection
import qualified Parun.Codec.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Codec.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.SubtypeFamily as SubtypeFamily
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardSelection as CardSelection.Type
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.SubtypeChoice as SubtypeChoice

codec :: Codec.Codec SubtypeChoice.SubtypeChoice
codec =
  Fields.object $
    SubtypeChoice.MkSubtypeChoice
      <$> Fields.defaulted "ordinal" ChoiceOrdinal.First ChoiceOrdinal.codec SubtypeChoice.ordinal
      <*> Fields.defaulted "distinct" ChoiceDistinct.MayRepeat ChoiceDistinct.codec SubtypeChoice.distinct
      <*> Fields.required "family" SubtypeFamily.codec SubtypeChoice.family
      <*> Fields.defaulted "except" [] (Common.list Subtype.codec) SubtypeChoice.except
      <*> Fields.defaulted "among" Nothing (Common.maybe (Common.nonEmpty Subtype.codec)) SubtypeChoice.among
      <*> Fields.defaulted "selection" CardSelection.Type.ByChoice CardSelection.codec SubtypeChoice.selection
