{-# LANGUAGE Safe #-}

module Parun.Types.ChosenQuality where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CardTypeOffer as CardTypeOffer
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorlessOption as ColorlessOption
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.SubtypeChoice as SubtypeChoice

-- | What a choice of a quality has its chooser pick, written to the object it
-- is made for: as it enters (CR 614.1c), becomes attached (CR 607.2d) or
-- resolves (CR 608.2d), or as its cost is paid (CR 601.2h). A chosen card is
-- written to its link to that object instead.
data ChosenQuality keyword
  = -- | CR 105.4 / 105.2c: that many colours, chosen or random, of any list; or colorless if offered.
    --
    -- Unprinted: a random choice of a range of colours, or offering colorless. Parun.Codec.ChosenQuality refuses both.
    Colors ChooseBetween.ChooseBetween ColorlessOption.ColorlessOption (Maybe (NonEmpty.NonEmpty Color.Color)) CardSelection.CardSelection
  | -- | CR 205.3: one subtype (ObjectChoices.subtype).
    Subtype SubtypeChoice.SubtypeChoice
  | -- | CR 205.2a: an offered card type outside the list, replacing those from the ordinal on.
    CardType ChoiceOrdinal.ChoiceOrdinal ChoiceDistinct.ChoiceDistinct [CardType.CardType] CardTypeOffer.CardTypeOffer
  | -- | CR 607.2d: a number from the least to the most, Nothing being no most; chosen or random.
    --
    -- Unprinted: a random number with no most, or Distinct. Parun.Codec.ChosenQuality refuses both.
    Number ChoiceOrdinal.ChoiceOrdinal Natural.Natural (Maybe Natural.Natural) CardSelection.CardSelection ChoiceDistinct.ChoiceDistinct
  | -- | CR 607.2d: odd or even, written to ObjectChoices.number as 1 or 0.
    Parity
  | -- | CR 607.2f / 614.12c: one of these words, as its 1-based position in ObjectChoices.number.
    Word (NonEmpty.NonEmpty Text.Text)
  | -- | CR 123.6d: a letter, one of these if given and none chosen at an earlier ordinal, as its 1-based alphabet position in ObjectChoices.number.
    Letter ChoiceOrdinal.ChoiceOrdinal (Maybe Text.Text)
  | -- | CR 607.2d: a card of the pile the Filter matches, replacing the last (ExileLink.chosen).
    ExiledCard ExiledPile.ExiledPile (Filter.Filter keyword)
  | -- | CR 201.4a: the name of a card the Filter matches, replacing the last (ObjectChoices.names).
    CardName (Filter.Filter keyword)
  | -- | CR 607.2d: a keyword ability an object the Filter matches has, its payload with it (ObjectChoices.keyword).
    Keyword (Filter.Filter keyword)
  | -- | CR 607.2d: a value of a printing's quality, one of these words if given and none of those (ObjectChoices.printed, PrintingTable.choosable).
    Printed PrintedQuality.PrintedQuality (Maybe (NonEmpty.NonEmpty Text.Text)) [Text.Text]
  | -- | CR 108.1 / 607.2d: a random card of the Oracle reference the Filter matches, replacing the last (ObjectChoices.card).
    RandomCard (Filter.Filter keyword)
  deriving (Eq, Ord, Show)
