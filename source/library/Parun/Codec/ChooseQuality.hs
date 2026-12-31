{-# LANGUAGE Safe #-}

module Parun.Codec.ChooseQuality where

import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Codec.ChosenQuality as ChosenQuality
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.QualityChooser as QualityChooser
import qualified Parun.Codec.SubtypesHeld as SubtypesHeld
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.ChosenQuality as ChosenQuality.Type
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.QualityChooser as QualityChooser.Type
import qualified Parun.Types.SubtypeChoice as SubtypeChoice

-- | A bare object keyed by the record's field names, @linked@ and @secret@
-- defaulting to False and @chooser@ to the resolving controller. Refuses each
-- player choosing anything but a word, one subtype at the first ordinal in the
-- open, or a number in secret (ChooseQuality.chooser), a Distinct word in
-- secret, a card name, which Effect.ChooseCardName chooses, and a slot
-- confining anything but a subtype or colours (ChooseQuality.among).
codec :: Codec.Codec ChooseQuality.ChooseQuality
codec =
  let printed choice = case (ChooseQuality.chooser choice, ChooseQuality.quality choice) of
        (_, ChosenQuality.Type.CardName _) -> Left (Text.pack "ChooseQuality: a card name chosen as an effect resolves is ChooseCardName's")
        (_, quality) | Maybe.isJust (ChooseQuality.among choice), not (confinable quality) -> Left (Text.pack "ChooseQuality: a slot confines only a choice of a subtype or colours")
        (QualityChooser.Type.Player _, _) -> Right choice
        (QualityChooser.Type.EachPlayer _ distinct, ChosenQuality.Type.Word _)
          | distinct == ChoiceDistinct.MayRepeat || not (ChooseQuality.secret choice) -> Right choice
        (QualityChooser.Type.EachPlayer _ ChoiceDistinct.MayRepeat, ChosenQuality.Type.Subtype subtype)
          | SubtypeChoice.ordinal subtype == ChoiceOrdinal.First, SubtypeChoice.distinct subtype == ChoiceDistinct.MayRepeat, SubtypeChoice.selection subtype == CardSelection.ByChoice, not (ChooseQuality.secret choice) -> Right choice
        (QualityChooser.Type.EachPlayer _ ChoiceDistinct.MayRepeat, ChosenQuality.Type.Number ChoiceOrdinal.First _ _ CardSelection.ByChoice ChoiceDistinct.MayRepeat)
          | ChooseQuality.secret choice -> Right choice
        (QualityChooser.Type.EachPlayer _ _, _) -> Left (Text.pack "ChooseQuality: each player chooses only a word, one subtype in the open, or a number in secret, and a distinct word only in the open")
      confinable quality = case quality of
        ChosenQuality.Type.Subtype {} -> True
        ChosenQuality.Type.Colors {} -> True
        _ -> False
   in Fields.objectWith printed $
        ChooseQuality.MkChooseQuality
          <$> Fields.required "quality" (ChosenQuality.codec Keyword.codec) ChooseQuality.quality
          <*> Fields.defaulted "linked" False Common.boolean ChooseQuality.linked
          <*> Fields.defaulted "secret" False Common.boolean ChooseQuality.secret
          <*> Fields.defaulted "chooser" (QualityChooser.Type.Player (PlayerRef.Relative PlayerRelation.You)) QualityChooser.codec ChooseQuality.chooser
          <*> Fields.defaulted "among" Nothing (Common.maybe SubtypesHeld.codec) ChooseQuality.among
