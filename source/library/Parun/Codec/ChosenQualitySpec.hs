{-# LANGUAGE Safe #-}

module Parun.Codec.ChosenQualitySpec where

import qualified Data.Either as Either
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChosenQuality as ChosenQuality
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CardTypeOffer as CardTypeOffer
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorlessOption as ColorlessOption
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeChoice as SubtypeChoice
import qualified Parun.Types.SubtypeFamily as SubtypeFamily

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChosenQuality" $ do
  Spec.it s "Colors (Tablet of the Guilds)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Colors (ChooseBetween.MkChooseBetween 2 2) ColorlessOption.ColorsOnly Nothing CardSelection.ByChoice)
      " {\"type\":\"Colors\",\"value\":{\"least\":2,\"most\":2}} "
  Spec.it s "Colors as a range (Scuttlemutt)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Colors (ChooseBetween.MkChooseBetween 1 5) ColorlessOption.ColorsOnly Nothing CardSelection.ByChoice)
      " {\"type\":\"Colors\",\"value\":{\"least\":1,\"most\":5}} "
  Spec.it s "Colors offering colorless (Angelic Intervention)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Colors (ChooseBetween.MkChooseBetween 1 1) ColorlessOption.OrColorless Nothing CardSelection.ByChoice)
      " {\"type\":\"Colors\",\"value\":{\"least\":1,\"most\":1,\"colorless\":\"OrColorless\"}} "
  Spec.it s "Colors among a list (Mangara's Equity)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Colors (ChooseBetween.MkChooseBetween 1 1) ColorlessOption.ColorsOnly (Just (Color.Black :| [Color.Red])) CardSelection.ByChoice)
      " {\"type\":\"Colors\",\"value\":{\"least\":1,\"most\":1,\"among\":[\"Black\",\"Red\"]}} "
  Spec.it s "Number (Shapeshifter)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Number ChoiceOrdinal.First 0 (Just 7) CardSelection.ByChoice ChoiceDistinct.MayRepeat)
      " {\"type\":\"Number\",\"value\":{\"least\":0,\"most\":7}} "
  Spec.it s "Number with no maximum (Fluros of Myra's Marvels)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Number ChoiceOrdinal.First 1 Nothing CardSelection.ByChoice ChoiceDistinct.MayRepeat)
      " {\"type\":\"Number\",\"value\":{\"least\":1}} "
  Spec.it s "Number at random (Haktos the Unscarred)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Number ChoiceOrdinal.First 2 (Just 4) CardSelection.AtRandom ChoiceDistinct.MayRepeat)
      " {\"type\":\"Number\",\"value\":{\"least\":2,\"most\":4,\"selection\":\"AtRandom\"}} "
  Spec.it s "Number, other than the earlier ones (The Toymaker's Trap)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Number ChoiceOrdinal.First 1 (Just 5) CardSelection.ByChoice ChoiceDistinct.Distinct)
      " {\"type\":\"Number\",\"value\":{\"least\":1,\"most\":5,\"distinct\":\"Distinct\"}} "
  -- Lydari Elephant's second number.
  Spec.it s "Number at an ordinal" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Number ChoiceOrdinal.Second 3 (Just 7) CardSelection.AtRandom ChoiceDistinct.MayRepeat)
      " {\"type\":\"Number\",\"value\":{\"ordinal\":\"Second\",\"least\":3,\"most\":7,\"selection\":\"AtRandom\"}} "
  Spec.it s "Colors at random (Gem Bazaar)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Colors (ChooseBetween.MkChooseBetween 1 1) ColorlessOption.ColorsOnly Nothing CardSelection.AtRandom)
      " {\"type\":\"Colors\",\"value\":{\"least\":1,\"most\":1,\"selection\":\"AtRandom\"}} "
  Spec.it s "refuses random Colors of a range or beside colorless" $
    Spec.assertEq
      s
      (fmap (\extra -> Either.isLeft (Common.parse (Text.pack ("{\"type\":\"Colors\",\"value\":{\"least\":1,\"selection\":\"AtRandom\"," <> extra <> "}}")) >>= Codec.decode (ChosenQuality.codec Keyword.codec))) ["\"most\":2", "\"most\":1,\"colorless\":\"OrColorless\"", "\"most\":1"])
      [True, True, False]
  Spec.it s "refuses a random Number other than the earlier ones" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " {\"type\":\"Number\",\"value\":{\"least\":2,\"most\":4,\"selection\":\"AtRandom\",\"distinct\":\"Distinct\"}} ") >>= Codec.decode (ChosenQuality.codec Keyword.codec)))
      "expected a decode failure"
  Spec.it s "refuses a random Number with no most" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " {\"type\":\"Number\",\"value\":{\"least\":2,\"selection\":\"AtRandom\"}} ") >>= Codec.decode (ChosenQuality.codec Keyword.codec)))
      "expected a decode failure"
  Spec.it s "Subtype (Deification)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Subtype (SubtypeChoice.plain SubtypeFamily.PlaneswalkerType))
      " {\"type\":\"Subtype\",\"value\":{\"family\":\"PlaneswalkerType\"}} "
  Spec.it s "Subtype among a printed list (Eclipsed Realms)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Subtype (SubtypeChoice.plain SubtypeFamily.CreatureType) {SubtypeChoice.among = Just (Subtype.Listed ListedSubtype.Elf :| [Subtype.Listed ListedSubtype.Goblin])})
      " {\"type\":\"Subtype\",\"value\":{\"among\":[\"Elf\",\"Goblin\"],\"family\":\"CreatureType\"}} "
  Spec.it s "Subtype other than the listed ones (Imagecrafter)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Subtype (SubtypeChoice.plain SubtypeFamily.CreatureType) {SubtypeChoice.except = [Subtype.Listed ListedSubtype.Wall]})
      " {\"type\":\"Subtype\",\"value\":{\"except\":[\"Wall\"],\"family\":\"CreatureType\"}} "
  Spec.it s "Subtype second and distinct (Illusionary Terrain)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Subtype (SubtypeChoice.plain SubtypeFamily.BasicLandType) {SubtypeChoice.ordinal = ChoiceOrdinal.Second, SubtypeChoice.distinct = ChoiceDistinct.Distinct})
      " {\"type\":\"Subtype\",\"value\":{\"distinct\":\"Distinct\",\"family\":\"BasicLandType\",\"ordinal\":\"Second\"}} "
  Spec.it s "CardType (Umori, the Collector)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.CardType ChoiceOrdinal.First ChoiceDistinct.MayRepeat [] CardTypeOffer.Every)
      " {\"type\":\"CardType\"} "
  Spec.it s "CardType other than the listed ones (Arachne, Psionic Weaver)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.CardType ChoiceOrdinal.First ChoiceDistinct.MayRepeat [CardType.Creature] CardTypeOffer.Every)
      " {\"type\":\"CardType\",\"value\":{\"except\":[\"Creature\"]}} "
  Spec.it s "CardType among a printed list (Season of Gathering)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.CardType ChoiceOrdinal.First ChoiceDistinct.MayRepeat [] (CardTypeOffer.Listed (CardType.Artifact :| [CardType.Enchantment])))
      " {\"type\":\"CardType\",\"value\":{\"among\":{\"type\":\"Listed\",\"value\":[\"Artifact\",\"Enchantment\"]}}} "
  Spec.it s "CardType third and distinct among a printed list (Rite of Ruin)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.CardType ChoiceOrdinal.Third ChoiceDistinct.Distinct [] (CardTypeOffer.Listed (CardType.Artifact :| [CardType.Creature, CardType.Land])))
      " {\"type\":\"CardType\",\"value\":{\"among\":{\"type\":\"Listed\",\"value\":[\"Artifact\",\"Creature\",\"Land\"]},\"distinct\":\"Distinct\",\"ordinal\":\"Third\"}} "
  Spec.it s "Parity (Gollum, Riddle Master)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      ChosenQuality.Parity
      " {\"type\":\"Parity\"} "
  Spec.it s "Word (Citadel Siege)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Word (Text.pack "Khans" :| [Text.pack "Dragons"]))
      " {\"type\":\"Word\",\"value\":[\"Khans\",\"Dragons\"]} "
  Spec.it s "Letter (_____ _____ Rocketship)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Letter ChoiceOrdinal.First Nothing)
      " {\"type\":\"Letter\"} "
  Spec.it s "Letter, of a list (Staff of the Letter Magus)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Letter ChoiceOrdinal.First (Just (Text.pack "BC")))
      " {\"type\":\"Letter\",\"value\":{\"among\":\"BC\"}} "
  Spec.it s "Letter, a second one (Leading Performance)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Letter ChoiceOrdinal.Second Nothing)
      " {\"type\":\"Letter\",\"value\":{\"ordinal\":\"Second\"}} "
  Spec.it s "ExiledCard (Koh, the Face Stealer)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.ExiledCard ExiledPile.OwnAbilities (Filter.HasCardType CardType.Creature))
      " {\"type\":\"ExiledCard\",\"value\":{\"pile\":{\"type\":\"OwnAbilities\"},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  Spec.it s "CardName (Psychic Paper)" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.CardName (Filter.HasCardType CardType.Creature))
      " {\"type\":\"CardName\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "Printed" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Printed PrintedQuality.Watermark Nothing [])
      " {\"type\":\"Printed\",\"value\":{\"quality\":\"Watermark\"}} "
  Spec.it s "Printed, with an exception" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Printed PrintedQuality.Artist Nothing [Text.pack "Rebecca Guay"])
      " {\"type\":\"Printed\",\"value\":{\"except\":[\"Rebecca Guay\"],\"quality\":\"Artist\"}} "
  Spec.it s "Printed, among these words" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Printed PrintedQuality.Border (Just (Text.pack "white-bordered" :| [Text.pack "silver-bordered"])) [])
      " {\"type\":\"Printed\",\"value\":{\"among\":[\"white-bordered\",\"silver-bordered\"],\"quality\":\"Border\"}} "
  Spec.it s "Keyword" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.Keyword (Filter.HasCardType CardType.Creature))
      " {\"type\":\"Keyword\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "RandomCard" $
    CommonSpec.assertCodec
      s
      (ChosenQuality.codec Keyword.codec)
      (ChosenQuality.RandomCard (Filter.HasCardType CardType.Plane))
      " {\"type\":\"RandomCard\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Plane\"}} "
