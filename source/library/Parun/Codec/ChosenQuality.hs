{-# LANGUAGE Safe #-}

module Parun.Codec.ChosenQuality where

import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CardSelection as CardSelection
import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.CardTypeOffer as CardTypeOffer
import qualified Parun.Codec.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Codec.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.ColorlessOption as ColorlessOption
import qualified Parun.Codec.ExiledPile as ExiledPile
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.PrintedQuality as PrintedQuality
import qualified Parun.Codec.SubtypeChoice as SubtypeChoice
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardSelection as CardSelection.Type
import qualified Parun.Types.CardTypeOffer as CardTypeOffer.Type
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.ColorlessOption as ColorlessOption

codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (ChosenQuality.ChosenQuality keyword)
codec keywordCodec =
  let -- ChooseBetween's object, with colorless offered beside the colours where
      -- the card says so.
      colors =
        Fields.objectWith colorsPrinted $
          (\least most colorless among selection -> (ChooseBetween.MkChooseBetween least most, colorless, among, selection))
            <$> Fields.required "least" Common.natural (\(r, _, _, _) -> ChooseBetween.least r)
            <*> Fields.required "most" Common.natural (\(r, _, _, _) -> ChooseBetween.most r)
            <*> Fields.defaulted "colorless" ColorlessOption.ColorsOnly ColorlessOption.codec (\(_, c, _, _) -> c)
            <*> Fields.defaulted "among" Nothing (Common.maybe (Common.nonEmpty Color.codec)) (\(_, _, a, _) -> a)
            <*> Fields.defaulted "selection" CardSelection.Type.ByChoice CardSelection.codec (\(_, _, _, s) -> s)
      colorsPrinted (range, colorless, among, selection)
        | ChooseBetween.least range > ChooseBetween.most range = Left (Text.pack "Colors: least must not exceed most")
        | selection == CardSelection.Type.AtRandom && (ChooseBetween.least range /= ChooseBetween.most range || colorless == ColorlessOption.OrColorless) = Left (Text.pack "Colors: random colors are of a fixed number and never colorless")
        | otherwise = Right (range, colorless, among, selection)
      -- No value offers every card type (Umori, the Collector).
      cardType =
        Fields.object $
          (,,,)
            <$> Fields.defaulted "ordinal" ChoiceOrdinal.First ChoiceOrdinal.codec (\(o, _, _, _) -> o)
            <*> Fields.defaulted "distinct" ChoiceDistinct.MayRepeat ChoiceDistinct.codec (\(_, d, _, _) -> d)
            <*> Fields.defaulted "except" [] (Common.list CardType.codec) (\(_, _, e, _) -> e)
            <*> Fields.defaulted "among" CardTypeOffer.Type.Every CardTypeOffer.codec (\(_, _, _, a) -> a)
      -- An absent "most" is no maximum ("a number greater than 0"), and refused
      -- at random (ChosenQuality.Number's Unprinted).
      number =
        Fields.objectWith numberPrinted $
          (,,,,)
            <$> Fields.defaulted "ordinal" ChoiceOrdinal.First ChoiceOrdinal.codec (\(o, _, _, _, _) -> o)
            <*> Fields.required "least" Common.natural (\(_, l, _, _, _) -> l)
            <*> Fields.defaulted "most" Nothing (Common.maybe Common.natural) (\(_, _, m, _, _) -> m)
            <*> Fields.defaulted "selection" CardSelection.Type.ByChoice CardSelection.codec (\(_, _, _, s, _) -> s)
            <*> Fields.defaulted "distinct" ChoiceDistinct.MayRepeat ChoiceDistinct.codec (\(_, _, _, _, d) -> d)
      numberPrinted (ordinal, least, most, selection, distinct)
        | maybe False (least >) most = Left (Text.pack "Number: least must not exceed most")
        | Maybe.isNothing most && selection == CardSelection.Type.AtRandom = Left (Text.pack "Number: a random number needs a most")
        | distinct == ChoiceDistinct.Distinct && selection == CardSelection.Type.AtRandom = Left (Text.pack "Number: a random number may repeat")
        | otherwise = Right (ordinal, least, most, selection, distinct)
      letter =
        Fields.object $
          (,)
            <$> Fields.defaulted "ordinal" ChoiceOrdinal.First ChoiceOrdinal.codec fst
            <*> Fields.defaulted "among" Nothing (Common.maybe Common.text) snd
      printed =
        Fields.object $
          (,,)
            <$> Fields.required "quality" PrintedQuality.codec (\(q, _, _) -> q)
            <*> Fields.defaulted "among" Nothing (Common.maybe (Common.nonEmpty Common.text)) (\(_, a, _) -> a)
            <*> Fields.defaulted "except" [] (Common.list Common.text) (\(_, _, e) -> e)
      exiledCard =
        Fields.object $
          (,)
            <$> Fields.required "pile" ExiledPile.codec fst
            <*> Fields.required "filter" (Filter.codec keywordCodec) snd
   in Arm.tagged
        tagOf
        [ Arm.payload "Colors" colors (\(range, colorless, among, selection) -> ChosenQuality.Colors range colorless among selection) (\x -> case x of ChosenQuality.Colors range colorless among selection -> Just (range, colorless, among, selection); _ -> Nothing),
          Arm.payload "Subtype" SubtypeChoice.codec ChosenQuality.Subtype (\x -> case x of ChosenQuality.Subtype y -> Just y; _ -> Nothing),
          Arm.optionalPayload "CardType" cardType ((\(ordinal, distinct, except, among) -> ChosenQuality.CardType ordinal distinct except among) . Maybe.fromMaybe (ChoiceOrdinal.First, ChoiceDistinct.MayRepeat, [], CardTypeOffer.Type.Every)) (\x -> case x of ChosenQuality.CardType ChoiceOrdinal.First ChoiceDistinct.MayRepeat [] CardTypeOffer.Type.Every -> Just Nothing; ChosenQuality.CardType ordinal distinct except among -> Just (Just (ordinal, distinct, except, among)); _ -> Nothing),
          Arm.payload "Number" number (\(ordinal, least, most, selection, distinct) -> ChosenQuality.Number ordinal least most selection distinct) (\x -> case x of ChosenQuality.Number ordinal least most selection distinct -> Just (ordinal, least, most, selection, distinct); _ -> Nothing),
          Arm.nullary "Parity" ChosenQuality.Parity,
          Arm.payload "Word" (Common.nonEmpty Common.text) ChosenQuality.Word (\x -> case x of ChosenQuality.Word y -> Just y; _ -> Nothing),
          Arm.optionalPayload "Letter" letter (uncurry ChosenQuality.Letter . Maybe.fromMaybe (ChoiceOrdinal.First, Nothing)) (\x -> case x of ChosenQuality.Letter ChoiceOrdinal.First Nothing -> Just Nothing; ChosenQuality.Letter ordinal among -> Just (Just (ordinal, among)); _ -> Nothing),
          Arm.payload "ExiledCard" exiledCard (uncurry ChosenQuality.ExiledCard) (\x -> case x of ChosenQuality.ExiledCard pile cards -> Just (pile, cards); _ -> Nothing),
          Arm.payload "CardName" (Filter.codec keywordCodec) ChosenQuality.CardName (\x -> case x of ChosenQuality.CardName y -> Just y; _ -> Nothing),
          Arm.payload "Keyword" (Filter.codec keywordCodec) ChosenQuality.Keyword (\x -> case x of ChosenQuality.Keyword y -> Just y; _ -> Nothing),
          Arm.payload "Printed" printed (\(quality, among, except) -> ChosenQuality.Printed quality among except) (\x -> case x of ChosenQuality.Printed quality among except -> Just (quality, among, except); _ -> Nothing),
          Arm.payload "RandomCard" (Filter.codec keywordCodec) ChosenQuality.RandomCard (\x -> case x of ChosenQuality.RandomCard y -> Just y; _ -> Nothing)
        ]

tagOf :: ChosenQuality.ChosenQuality keyword -> String
tagOf x = case x of
  ChosenQuality.Colors {} -> "Colors"
  ChosenQuality.Subtype {} -> "Subtype"
  ChosenQuality.Number {} -> "Number"
  ChosenQuality.CardType {} -> "CardType"
  ChosenQuality.Parity -> "Parity"
  ChosenQuality.Word {} -> "Word"
  ChosenQuality.Letter {} -> "Letter"
  ChosenQuality.ExiledCard {} -> "ExiledCard"
  ChosenQuality.CardName {} -> "CardName"
  ChosenQuality.Keyword {} -> "Keyword"
  ChosenQuality.Printed {} -> "Printed"
  ChosenQuality.RandomCard {} -> "RandomCard"
