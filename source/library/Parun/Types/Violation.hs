{-# LANGUAGE Safe #-}

module Parun.Types.Violation where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.SideDeck as SideDeck

-- | One way a deck breaks its format's construction rules.
data Violation
  = -- | CR 100.2a / 100.2b / 718.2 / 901.3 / 901.15a / 904.3: too few cards; the size, the minimum.
    TooFewCards (Maybe SideDeck.SideDeck) Natural.Natural Natural.Natural
  | -- | CR 903.5a / 903.12d: too many cards in the deck; its size, then the maximum.
    TooManyCards Natural.Natural Natural.Natural
  | -- | CR 100.2a / 100.4a / 718.2a / 901.3 / 904.3: too many of one name; the count, the limit.
    TooManyCopies (Maybe SideDeck.SideDeck) CardName.CardName Natural.Natural Natural.Natural
  | -- | CR 100.4a: too many cards in the sideboard; its size, then the maximum.
    SideboardTooLarge Natural.Natural Natural.Natural
  | -- | CR 113.6n: a card the format's pool bans, or that says it is banned.
    BannedCard CardName.CardName
  | -- | A card the format's pool does not have.
    NotLegalCard CardName.CardName
  | -- | A card the legality table does not have, so its standing is unknown.
    NoLegalityData CardName.CardName
  | -- | CR 407.3: an ante card in a deck or sideboard of a game not for ante.
    AnteCard CardName.CardName
  | -- | CR 207.5: the wrong number of colours circled; the count circled, then instructed.
    MiscircledCard CardName.CardName Natural.Natural Natural.Natural
  | -- | A card left with options its text does not let its player choose (Parun.Types.DeckOptions).
    MischosenCard CardName.CardName (Set.Set Text.Text)
  | -- | A card left without the name its player gives it, or given one that is a card's.
    MisnamedCard CardName.CardName (Maybe CardName.CardName)
  | -- | CR 315.1: a conspiracy card in a constructed deck or sideboard.
    ConspiracyCard CardName.CardName
  | -- | CR 315.3: a conspiracy card in the deck itself.
    ConspiracyInDeck CardName.CardName
  | -- | CR 903.3: a Commander deck that designates no commander.
    NoCommander
  | -- | CR 903.3 / 903.12c / 702.124: a card that can't be the commander, alone or in its pair.
    IllegalCommander CardName.CardName
  | -- | CR 903.5c / 903.5d: a card outside its commander's colour identity.
    OutsideColorIdentity CardName.CardName
  | -- | CR 123.2a: too few sticker sheets brought; the number brought, then the minimum.
    TooFewStickerSheets Natural.Natural Natural.Natural
  | -- | CR 123.2a: a sticker sheet brought more than once; its name, then how many.
    DuplicateStickerSheet Text.Text Natural.Natural
  | -- | CR 901.3 / 901.15a: too many phenomena in a planar deck; the count, then the maximum.
    TooManyPhenomena Natural.Natural Natural.Natural
  | -- | CR 718.2a / 901.3 / 904.3: a card not of the kind its supplementary deck holds.
    MisplacedCard SideDeck.SideDeck CardName.CardName
  | -- | CR 100.2b: a card in a limited deck, neither a basic land card nor in its card pool.
    NotInCardPool CardName.CardName
  | -- | CR 902.3: a vanguard designation that is not a vanguard card.
    NotVanguardCard CardName.CardName
  | -- | CR 902.3: players without a vanguard card where another has one; how many, of how many.
    MissingVanguard Natural.Natural Natural.Natural
  | -- | CR 607.2n: the wrong number of cards exiled before the game for a name; then how many.
    PregameExileCount CardName.CardName Natural.Natural
  | -- | CR 607.2n: a card exiled before the game that cards of the second name don't exile.
    PregameExileMismatch CardName.CardName CardName.CardName
  | -- | CR 101.1 / 315.5a / 903.5e: a starting-deck card a commander, conspiracy or vanguard forbids; then that one.
    ProhibitedCard CardName.CardName CardName.CardName
  deriving (Eq, Ord, Show)
