{-# LANGUAGE Safe #-}

module Parun.Types.ChosenQuality where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorlessOption as ColorlessOption
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily

-- | What a choice of a quality has its chooser pick, written to the object it
-- is made for: as it enters (CR 614.1c, EntryRewrite.ChooseQuality), as it
-- becomes attached (CR 607.2d, AttachRewrite.ChooseQuality), as it resolves
-- (CR 608.2d, Effect.ChooseQuality) or as its cost is paid (CR 601.2h,
-- CostComponent.ChooseQuality). A chosen card is written to its link to that
-- object instead.
--
-- PARAMETRIC in the keyword for the Filter it carries, Parun.Types.CostComponent's reason.
data ChosenQuality keyword
  = -- | CR 105.4 / 105.2c: between least and most different colours, of the list's where the card lists them, the chooser picking how many, or colorless where offered, written to ObjectChoices.colors and ObjectChoices.colorless (Painter's Servant, Scuttlemutt, Angelic Intervention, Mangara's Equity).
    Colors ChooseBetween.ChooseBetween ColorlessOption.ColorlessOption (Maybe (NonEmpty.NonEmpty Color.Color))
  | -- | CR 205.3: one subtype of the family other than the first list's, of the second's where the card lists them, other than the earlier choices' where Distinct, written to ObjectChoices.subtype at the ordinal, replacing it and every later one (Convincing Mirage, Illusionary Terrain, Vision Charm, Imagecrafter).
    Subtype ChoiceOrdinal.ChoiceOrdinal ChoiceDistinct.ChoiceDistinct SubtypeFamily.SubtypeFamily [Subtype.Subtype] (Maybe (NonEmpty.NonEmpty Subtype.Subtype))
  | -- | CR 205.2a: one card type other than the first list's, of the second's where the card lists them, other than the earlier choices' where Distinct, written to ObjectChoices.cardType at the ordinal, replacing it and every later one (Umori, the Collector; Season of Gathering; Rite of Ruin).
    CardType ChoiceOrdinal.ChoiceOrdinal ChoiceDistinct.ChoiceDistinct [CardType.CardType] (Maybe (NonEmpty.NonEmpty CardType.CardType))
  | -- | CR 607.2d: one number from the least through the most, unbounded above where Nothing, by the chooser or at random, written to ObjectChoices.number, replacing the last, or after the earlier ones and other than them where Distinct (Shapeshifter; Fluros of Myra's Marvels; Haktos the Unscarred; The Toymaker's Trap).
    --
    -- Unprinted: a random number with no most, or Distinct. Parun.Codec.ChosenQuality refuses both.
    Number Natural.Natural (Maybe Natural.Natural) CardSelection.CardSelection ChoiceDistinct.ChoiceDistinct
  | -- | CR 607.2d: odd or even, written to ObjectChoices.number as 0 or 1 for Filter.MeasureParity to read (Gollum, Riddle Master).
    Parity
  | -- | CR 607.2f / 614.12c: one of the card's words, written to ObjectChoices.number as its 1-based position for a Quantity.ChosenNumber condition to read (Citadel Siege).
    Word (NonEmpty.NonEmpty Text.Text)
  | -- | CR 123.6d: one letter of the alphabet, written to ObjectChoices.number as its 1-based position for NameStickerTest.BeginningWithChosenLetter to read (_____ _____ Rocketship).
    Letter
  | -- | CR 607.2d: one card of the pile the Filter matches, replacing the last, written to its ExileLink.chosen (Koh, the Face Stealer).
    ExiledCard ExiledPile.ExiledPile (Filter.Filter keyword)
  | -- | CR 201.4a: the name of a card the Filter matches, replacing the last, written to ObjectChoices.names under its chooser (Runed Halo, Psychic Paper).
    CardName (Filter.Filter keyword)
  deriving (Eq, Ord, Show)
