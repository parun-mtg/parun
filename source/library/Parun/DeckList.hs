{-# LANGUAGE Safe #-}

-- Answering one question: given the text a player would actually type, what
-- deck is that?
--
-- A deck list is a count and a card name per line, optionally naming a printing
-- by set code and collector number and the choices made for that copy as the
-- deck was built, with each thing a player brings beside the deck
-- (Parun.Types.Deck's fields) written as a section of its own. This module
-- decides what a line means; a Parun.Registry decides what a name means.
module Parun.DeckList where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Card as EngineCard
import qualified Parun.Engine.DeckOption as DeckOption.Engine
import qualified Parun.Engine.DraftNote as DraftNote.Engine
import qualified Parun.Engine.ManaSymbolText as ManaSymbolText
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Registry as Registry
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CharacteristicColors as CharacteristicColors
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.DeckChoice as DeckChoice
import qualified Parun.Types.DeckOption as DeckOption
import qualified Parun.Types.DeckOptions as DeckOptions
import qualified Parun.Types.DeckRule as DeckRule
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.Face as Face
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingEntry as PrintingEntry
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.PrintingTable as PrintingTable
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.StickerSheet as StickerSheet
import qualified Parun.Types.Subtype as Subtype
import qualified Text.Read as Read

-- | Why a deck list's line did not become a deck entry, and which line it was.
-- Every arm carries the one-based line number, since a report that cannot say
-- WHERE is not worth reading.
--
-- A returned value rather than an exception, as a registry's lookup is. Every
-- bad line is reported, not just the first.
data Problem
  = -- | A line that is neither blank, a section header, nor a count and a name.
    Unreadable Natural.Natural Text.Text
  | -- | A name -- or, for a joined name, one of its halves -- that no card has.
    NoSuchCard Natural.Natural CardName.CardName
  | -- | CR 709.4a: a joined name whose halves name two different cards, so the
    -- line names no one card.
    HalvesDisagree Natural.Natural CardName.CardName
  | -- | A header naming what one before it already named: its key, and what it
    -- names.
    HeaderRepeated Natural.Natural Text.Text Text.Text
  | -- | A format header naming one format when another was asked for.
    FormatDisagrees Natural.Natural Text.Text Text.Text
  | -- | A set code and collector number the registry knows no printing at.
    NoSuchPrinting Natural.Natural Text.Text Text.Text
  | -- | A set code and collector number printing a card other than the line's.
    PrintingDisagrees Natural.Natural CardName.CardName Text.Text Text.Text
  | -- | CR 902.1: a vanguard card after the one the list already brings.
    VanguardRepeated Natural.Natural CardName.CardName
  | -- | CR 123.2: a name in the Stickers section that no sticker sheet has.
    NoSuchStickerSheet Natural.Natural Text.Text
  | -- | A braced annotation naming no choice (`choiceOf`), or not what the
    -- line's card lets its player choose (`annotate`).
    BadAnnotation Natural.Natural Text.Text
  | -- | An annotation recording a choice the line's card makes none of there.
    ChoiceNotMade Natural.Natural CardName.CardName Choice
  | -- | A card that makes a choice as its deck is built, written without it.
    ChoiceMissing Natural.Natural CardName.CardName Choice
  | -- | One choice recorded twice on one line.
    ChoiceRepeated Natural.Natural CardName.CardName Choice
  | -- | CR 905.2b: a braced draft note naming no kind of note, or a value its
    -- kind does not take (`noteIn`).
    BadNote Natural.Natural Text.Text
  deriving (Eq, Ord, Show)

-- | A choice made for one copy of a card as its deck is built, which a line
-- records after the name as @{circled: W U}@.
data Choice
  = -- | CR 207.5: Printing.circled.
    CircledColors
  | -- | CR 903.4b: Printing.chosenColor.
    CommanderColor
  | -- | Printing.options.
    DeckOptions
  | -- | The name a card's player gives it (Parun.Types.DeckOptions.newName).
    NewName
  | -- | Printing.chosenYear.
    CommanderYear
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | The word an annotation names a choice by.
keyword :: Choice -> Text.Text
keyword choice = Text.pack $ case choice of
  CircledColors -> "circled"
  CommanderColor -> "color"
  DeckOptions -> "options"
  NewName -> "name"
  CommanderYear -> "year"

-- | One thing chosen.
data Value
  = Color Color.Color
  | -- | DeckOption.name.
    Option Text.Text
  | -- | A name of the player's own.
    Written Text.Text
  | -- | A year of the player's own.
    Year Natural.Natural
  deriving (Eq, Ord, Show)

-- | The word an annotation records a value by: a colour's mana symbol letter
-- (CR 107.4a), a name or a year.
valueWord :: Value -> Text.Text
valueWord value = case value of
  Color color -> colorLetter color
  Option name -> name
  Written name -> name
  Year year -> Text.pack (show year)

-- | The colours among values.
colorsIn :: Set.Set Value -> Set.Set Color.Color
colorsIn chosen =
  Set.fromList
    ( do
        Color color <- Set.toList chosen
        pure color
    )

-- | Values a card lets its player choose among, and how many of them.
data Offer = MkOffer
  { -- | Each value with the points it costs, in printed order; none where the player writes it.
    offering :: [(Value, Natural.Natural)],
    fewest :: Int,
    atMost :: Int
  }
  deriving (Eq, Show)

-- | The values a printing records for a choice.
chosenFor :: Choice -> Printing.Printing -> Set.Set Value
chosenFor choice printing = case choice of
  CircledColors -> Set.map Color (Printing.circled printing)
  CommanderColor -> foldMap (Set.singleton . Color) (Printing.chosenColor printing)
  DeckOptions -> Set.map Option (Printing.options printing)
  NewName -> foldMap (Set.singleton . Written . CardName.unwrap) (DeckOption.Engine.newName printing)
  CommanderYear -> foldMap (Set.singleton . Year) (Printing.chosenYear printing)

-- | A printing recording these values for a choice it records none for yet.
choose :: Choice -> Set.Set Value -> Printing.Printing -> Printing.Printing
choose choice chosen printing = case choice of
  CircledColors -> printing {Printing.circled = colorsIn chosen}
  CommanderColor -> printing {Printing.chosenColor = Set.lookupMin (colorsIn chosen)}
  DeckOptions -> DeckOption.Engine.choose (Set.map valueWord chosen) printing
  NewName -> Foldable.foldr (DeckOption.Engine.rename . CardName.MkCardName . valueWord) printing chosen
  CommanderYear -> printing {Printing.chosenYear = Maybe.listToMaybe (do Year year <- Set.toList chosen; pure year)}

-- | What a card, read in a section, lets its player choose as its deck is
-- built: CR 207.5's colours for a card that has them circled, CR 903.4b's for
-- a commander whose colour-defining ability is the chosen colour, its options,
-- a name, or a commander's year. None where it makes no such choice; several
-- where it chooses several times over, no value in two of them.
offersOf :: Section -> Choice -> Card.Card -> [Offer]
offersOf within choice card =
  let faces = Card.faces card
      colors count = [MkOffer (fmap (\color -> (Color color, 0)) Color.five) count count]
      offered = Foldable.toList (DeckOption.Engine.offered card)
   in case choice of
        CircledColors -> case Foldable.maximum (fmap Face.circles faces) of
          0 -> []
          count -> colors (Natural.toIntSaturating count)
        CommanderColor
          | within == Commander && Foldable.any (Foldable.any CharacteristicColors.chosen . Face.characteristicColors) faces -> colors 1
          | otherwise -> []
        DeckOptions -> do
          deckChoice <- DeckOption.Engine.choicesFor (within == Commander) card
          let options = fmap (\option -> (Option (DeckOption.name option), DeckOption.points option)) (DeckOption.Engine.optionsOf deckChoice)
          pure (MkOffer options (Natural.toIntSaturating (DeckChoice.fewest deckChoice)) (maybe (Foldable.length options) Natural.toIntSaturating (DeckChoice.atMost deckChoice)))
        NewName -> MkOffer [] 1 1 <$ filter DeckOptions.newName offered
        CommanderYear -> MkOffer [] 1 1 <$ Monad.guard (within == Commander && Set.member DeckRule.ReleasedInChosenYear (Face.deckRules (EngineCard.frontFace card)))

-- | A problem as a line a person can read, a name no card has followed by
-- the name `near` offers for it ('nearest'), if any.
explain :: (CardName.CardName -> Maybe CardName.CardName) -> Problem -> Text.Text
explain near problem =
  let at n = Text.pack ("line " <> show n <> ": ")
   in case problem of
        Unreadable n content -> at n <> Text.pack "not a count and a card name: " <> content
        NoSuchCard n name -> at n <> Text.pack "no card is named " <> CardName.unwrap name <> foldMap (\offered -> Text.pack "; did you mean " <> CardName.unwrap offered <> Text.singleton '?') (near name)
        HalvesDisagree n name -> at n <> Text.pack "the halves of " <> CardName.unwrap name <> Text.pack " are different cards"
        HeaderRepeated n key name -> at n <> Text.pack "the " <> key <> Text.pack " is already named, so not " <> name
        FormatDisagrees n named asked -> at n <> Text.pack "the list names the format " <> named <> Text.pack ", not " <> asked
        NoSuchPrinting n set number -> at n <> Text.pack "nothing is printed at " <> suffix (PrintingIdentity.MkPrintingIdentity set number)
        PrintingDisagrees n name set number -> at n <> Text.pack "the printing at " <> suffix (PrintingIdentity.MkPrintingIdentity set number) <> Text.pack " is not " <> CardName.unwrap name
        VanguardRepeated n name -> at n <> Text.pack "the list already brings a vanguard, so not " <> CardName.unwrap name
        NoSuchStickerSheet n name -> at n <> Text.pack "no sticker sheet is named " <> name
        BadAnnotation n content -> at n <> Text.pack "not a choice the card offers: {" <> content <> Text.singleton '}'
        BadNote n content -> at n <> Text.pack "not a draft note: {" <> content <> Text.singleton '}'
        ChoiceNotMade n name choice -> at n <> CardName.unwrap name <> Text.pack " makes no " <> keyword choice <> Text.pack " choice here"
        ChoiceMissing n name choice -> at n <> CardName.unwrap name <> Text.pack " needs its " <> keyword choice <> Text.pack " choice"
        ChoiceRepeated n name choice -> at n <> CardName.unwrap name <> Text.pack " has its " <> keyword choice <> Text.pack " choice twice"

-- | The one of `names` nearest a name no card has, as a "did you mean"
-- offers it: the fewest single-character edits away, ignoring case, and no
-- more than one for every four characters typed (at least one); the first
-- in order among ties. None where none is that near.
nearest :: [CardName.CardName] -> CardName.CardName -> Maybe CardName.CardName
nearest names name =
  let key = Text.toLower . CardName.unwrap
      typed = key name
      most = max 1 (div (Text.length typed) 4)
      scored = do
        candidate <- names
        let k = key candidate
        Monad.guard (abs (Text.length k - Text.length typed) <= most)
        let d = editDistance typed k
        Monad.guard (d <= most)
        pure (d, candidate)
   in fmap snd (Maybe.listToMaybe (List.sortOn fst scored))

-- The fewest single-character insertions, deletions and substitutions that
-- turn one text into the other.
editDistance :: Text.Text -> Text.Text -> Int
editDistance from to =
  let target = Text.unpack to
      row previous c = case previous of
        [] -> []
        above : rest -> List.scanl (\left (t, diagonal, up) -> Foldable.minimum [left + 1, up + 1, diagonal + if t == c then 0 else 1]) (above + 1) (List.zip3 target previous rest)
   in Maybe.fromMaybe 0 (Maybe.listToMaybe (List.reverse (Foldable.foldl' row [0 .. Foldable.length target] (Text.unpack from))))

-- | Which part of what a player brings the lines that follow belong to: the
-- deck or one of Parun.Types.Deck's fields beside it.
data Section
  = -- | Deck.cards.
    Main
  | -- | CR 100.4: Deck.sideboard.
    Side
  | -- | CR 702.139a: a companion, which is brought in the sideboard, as Arena
    -- exports it.
    Companion
  | -- | CR 903.3: Deck.commander.
    Commander
  | -- | CR 718.2, 901.3, 904.3: one of Deck.sideDecks.
    Supplementary SideDeck.SideDeck
  | -- | CR 315.2: Deck.conspiracies.
    Conspiracies
  | -- | CR 309.2: Deck.dungeons.
    Dungeons
  | -- | CR 902.3: Deck.vanguard.
    Vanguard
  | -- | CR 123.2: Deck.stickerSheets.
    Stickers
  | -- | CR 905.2b: Deck.draftNotes.
    DraftNotes
  | -- | CR 607.2n: Deck.exiledBeforeGame's cards exiled with cards of the name,
    -- headed "Exiled with Arcane Savant".
    ExiledWith CardName.CardName
  | -- | Memory Bank: Deck.banked, which a game of a match writes for the next (Parun.Play.Banked).
    Banked
  deriving (Eq, Ord, Show)

-- | Every section but CR 607.2n's, one per name, in the order `render` writes
-- them.
sections :: [Section]
sections = [Main, Side, Companion, Commander] <> fmap Supplementary [minBound .. maxBound] <> [Conspiracies, Dungeons, Vanguard, Stickers, DraftNotes, Banked]

-- | The header a section is written under.
heading :: Section -> Text.Text
heading section = case section of
  Main -> Text.pack "Deck"
  Side -> Text.pack "Sideboard"
  Companion -> Text.pack "Companion"
  Commander -> Text.pack "Commander"
  Supplementary SideDeck.Attraction -> Text.pack "Attraction Deck"
  Supplementary SideDeck.Contraption -> Text.pack "Contraption Deck"
  Supplementary SideDeck.Planar -> Text.pack "Planar Deck"
  Supplementary SideDeck.Scheme -> Text.pack "Scheme Deck"
  Conspiracies -> Text.pack "Conspiracies"
  Dungeons -> Text.pack "Dungeons"
  Vanguard -> Text.pack "Vanguard"
  Stickers -> Text.pack "Stickers"
  DraftNotes -> Text.pack "Draft Notes"
  ExiledWith name -> exiledWith <> CardName.unwrap name
  Banked -> Text.pack "Banked"

-- What CR 607.2n's header says before its name.
exiledWith :: Text.Text
exiledWith = Text.pack "Exiled with "

-- | What a deck list says: the deck its good lines describe, the format its
-- header names, and every line that did not become part of either. A list with
-- a bad line still has a deck, so it can be checked against its format in the
-- same report (#6396).
data Listed = MkListed
  { -- | The deck the resolved lines add up to.
    deck :: Deck.Deck,
    -- | The line of the list's format header and the format it names.
    format :: Maybe (Natural.Natural, Text.Text),
    -- | Every bad line, in order.
    problems :: [Problem]
  }
  deriving (Eq, Show)

-- | What a deck list says; outside it, the registry's failure to read a card
-- file a lookup reached.
--
-- Each section fills its field. Which commanders or vanguards are legal is the
-- format's business, not the list's.
parse :: (Monad m) => Registry.Registry m -> Text.Text -> m (Either InvalidCorpus.InvalidCorpus Listed)
parse registry text = do
  let rows = Text.lines text
  looked <- traverse (lineOf registry) (List.zip3 [1 ..] (sectionsOf rows) rows)
  pure (fmap assemble (sequenceA looked))

-- | The section each of a list's lines is read in, the one the headers before
-- it name, and last the one after them all.
sectionsOf :: [Text.Text] -> [Section]
sectionsOf = List.scanl (\section line -> Maybe.fromMaybe section (sectionNamed (Text.strip line))) Main

-- What one line of a deck list means.
data Line
  = -- | Nothing.
    Blank
  | -- | The section the lines after it belong to.
    Header Section
  | -- | The format the list is for.
    Named Text.Text
  | -- | A count, the name written and the printing it names.
    Entry Natural.Natural CardName.CardName Printing.Printing
  | -- | A count and the sticker sheet it names.
    Sheet Natural.Natural StickerSheet.StickerSheet
  | -- | The name of a card and what was noted for it during the draft.
    Note CardName.CardName [DraftNote.DraftNote]

-- The deck the lines' meanings add up to, the format the first header naming one
-- names, and every line that is none of them.
assemble :: [(Natural.Natural, Either Problem Line)] -> Listed
assemble results =
  let step (section, entries, sheets, notes, named, bad) (number, result) = case result of
        Left problem -> (section, entries, sheets, notes, named, problem : bad)
        Right Blank -> (section, entries, sheets, notes, named, bad)
        Right (Header next) -> (next, entries, sheets, notes, named, bad)
        Right (Named name) -> case named of
          Nothing -> (section, entries, sheets, notes, Just (number, name), bad)
          Just _ -> (section, entries, sheets, notes, named, HeaderRepeated number formatKey name : bad)
        Right (Entry count name printing)
          | count == 0 -> (section, entries, sheets, notes, named, bad)
          | section == Vanguard && (count > 1 || Foldable.any (\(s, _, _) -> s == Vanguard) entries) -> (section, entries, sheets, notes, named, VanguardRepeated number name : bad)
          | otherwise -> (section, (section, printing, count) : entries, sheets, notes, named, bad)
        -- In the order written: a player's sheets are told apart by position
        -- (Parun.Types.StickerRef, CR 123.3a).
        Right (Sheet count sheet) -> (section, entries, sheets <> Seq.replicate (Natural.toIntSaturating count) sheet, notes, named, bad)
        -- In the order written, so a zero is kept and a repeated name appends.
        Right (Note name values) -> (section, entries, sheets, Map.insertWith (flip (<>)) name (Seq.fromList values) notes, named, bad)
      (_, found, brought, noted, header, reported) = Foldable.foldl' step (Main, [], Seq.empty, Map.empty, Nothing, []) results
      gather want =
        Map.fromListWith
          (+)
          (fmap (\(_, printing, count) -> (printing, count)) (filter (\(section, _, _) -> Foldable.elem section want) found))
      once want = Map.keysSet (gather [want])
      sideDecks = Map.filter (not . Map.null) (Map.fromList (fmap (\sideDeck -> (sideDeck, gather [Supplementary sideDeck])) [minBound .. maxBound]))
   in MkListed
        { deck =
            (Deck.fromCards (gather [Main]))
              { Deck.sideboard = gather [Side, Companion],
                Deck.commander = gather [Commander],
                Deck.sideDecks = sideDecks,
                Deck.conspiracies = gather [Conspiracies],
                Deck.dungeons = once Dungeons,
                Deck.vanguard = Set.lookupMin (once Vanguard),
                Deck.stickerSheets = brought,
                Deck.draftNotes = noted,
                Deck.banked = gather [Banked],
                Deck.exiledBeforeGame =
                  Map.fromListWith
                    (Map.unionWith (+))
                    ( do
                        (ExiledWith name, printing, count) <- found
                        pure (name, Map.singleton printing count)
                    )
              },
          format = header,
          problems = List.reverse reported
        }

-- | The deck of a list with no bad line, or every bad line: for a caller that
-- plays the deck rather than reporting on it.
sound :: Listed -> Either [Problem] Deck.Deck
sound listed = case problems listed of
  [] -> Right (deck listed)
  bad -> Left bad

-- | The format a list is checked against: the one asked for, else the one its
-- header names. A header naming another is a problem rather than silently
-- overruled, and the format asked for is still the one checked.
formatFor :: Maybe Text.Text -> Listed -> (Maybe Text.Text, [Problem])
formatFor asked listed = case (asked, format listed) of
  (Just wanted, Just (number, named)) | wanted /= named -> (asked, [FormatDisagrees number named wanted])
  (Just _, _) -> (asked, [])
  (Nothing, header) -> (fmap snd header, [])

-- What one line, read in a section, means: nothing (blank, or the deck's
-- name), the section the lines after it belong to, the format the list is
-- for, or a count and the printing -- or, in the Stickers section, the
-- sticker sheet -- it names, or, in the Draft Notes section, a card's draft
-- notes (`noteOf`).
lineOf :: (Monad m) => Registry.Registry m -> (Natural.Natural, Section, Text.Text) -> m (Either InvalidCorpus.InvalidCorpus (Natural.Natural, Either Problem Line))
lineOf registry (number, within, raw) =
  let trimmed = Text.strip raw
   in if Text.null trimmed
        then pure (Right (number, Right Blank))
        else case (sectionNamed trimmed, formatNamed trimmed, headerNamed nameKey trimmed) of
          (Just section, _, _) -> pure (Right (number, Right (Header section)))
          (_, Just named, _) -> pure (Right (number, maybe (Left (Unreadable number trimmed)) (Right . Named) named))
          -- The deck's own name (nameOf), which the deck it describes does
          -- not depend on.
          (_, _, Just (Just _)) -> pure (Right (number, Right Blank))
          _ | within == Stickers -> pure (Right (number, sheetOf (Registry.stickerSheetNamed registry) number trimmed))
          _ | within == DraftNotes -> fmap (fmap ((,) number)) (noteOf registry number trimmed)
          _ -> case entryOf trimmed of
            Nothing -> pure (Right (number, Left (Unreadable number trimmed)))
            Just (count, name, at, notes) ->
              let printed card = printingOf registry number name at card >>= annotate number within name notes
               in fmap (fmap ((,) number . (>>= fmap (Entry count name) . printed))) (resolveAt registry number name at)

-- What a line of the Draft Notes section means (CR 905.2b): a number and the
-- card it was noted for, "3 Lurking Automaton", whose count a bare name would
-- leave unsaid; or the card and the other notes made for it, each braced as
-- its kind and value: "Regicide {color: R}", "Smuggler Captain {name: Shock}",
-- "Paliano Vanguard {type: Soldier}", "Cogwork Tracker {player: 2}", the
-- player by the seat number `parun play` shows, "Animus of Predation
-- {removed: Storm Crow}".
noteOf :: (Monad m) => Registry.Registry m -> Natural.Natural -> Text.Text -> m (Either InvalidCorpus.InvalidCorpus (Either Problem Line))
noteOf registry number text =
  let unreadable = Right (Left (Unreadable number text))
      carrier values name = fmap (fmap (fmap (\card -> Note (CardName.MkCardName (printedName card)) values))) (resolve registry number (CardName.MkCardName name))
   in case annotationsOf text of
        _ | maybe False (Char.isDigit . fst) (Text.uncons text) -> case countOf text of
          Just (noted, name) -> carrier [DraftNote.Number noted] name
          Nothing -> pure unreadable
        (name, braced@(_ : _)) | not (Text.null name) -> do
          parsed <- traverse (noteIn registry number) braced
          case fmap sequenceA (sequenceA parsed) of
            Right (Right values) -> carrier values name
            Right (Left problem) -> pure (Right (Left problem))
            Left invalid -> pure (Left invalid)
        _ -> pure unreadable

-- One braced draft note, `noteOf`'s: a colour as its mana symbol's letter (CR
-- 107.4a), a card's name, one creature type, a seat counted from one, or a card
-- removed from the draft by its name.
noteIn :: (Monad m) => Registry.Registry m -> Natural.Natural -> Text.Text -> m (Either InvalidCorpus.InvalidCorpus (Either Problem DraftNote.DraftNote))
noteIn registry number note =
  let (kind, rest) = Text.Extra.breakOn (Text.singleton ':') note
      value = Text.strip (Text.drop 1 rest)
      bad = Right (Left (BadNote number note))
      found = maybe bad (Right . Right)
      seatNote seat = if seat > 0 then Just (DraftNote.Player (PlayerId.MkPlayerId (seat - 1))) else Nothing
   in if Text.null value
        then pure bad
        else case Text.unpack (Text.toLower (Text.strip kind)) of
          "color" -> pure (found (lookup (Text.toUpper value) (fmap (\color -> (colorLetter color, DraftNote.Color color)) Color.five)))
          "name" -> fmap (fmap (fmap (DraftNote.Name . CardName.MkCardName . printedName))) (resolve registry number (CardName.MkCardName value))
          "type" ->
            pure
              ( found
                  ( lookup
                      (Text.toLower value)
                      ( do
                          subtype <- Subtype.every
                          Just word <- [Subtype.creatureTypeWord subtype]
                          pure (Text.toLower word, DraftNote.CreatureType subtype)
                      )
                  )
              )
          "removed" -> fmap (fmap (fmap DraftNote.Engine.removed)) (resolve registry number (CardName.MkCardName value))
          "player" -> pure (found (Read.readMaybe (Text.unpack value) >>= seatNote))
          _ -> pure bad

-- A colour's mana symbol letter (CR 107.4a).
colorLetter :: Color.Color -> Text.Text
colorLetter color = Text.pack (filter (\c -> ManaSymbolText.manaType c == Just (ManaType.Colored color)) "WUBRG")

-- What a line of the Stickers section means: a count and the sheet it names,
-- through Parun.Registry.stickerSheetNamed. No printing suffix: a sheet has
-- one printing.
sheetOf :: (Text.Text -> Maybe StickerSheet.StickerSheet) -> Natural.Natural -> Text.Text -> Either Problem Line
sheetOf named number text = case countOf text of
  Nothing -> Left (Unreadable number text)
  Just (count, name) -> maybe (Left (NoSuchStickerSheet number name)) (Right . Sheet count) (named name)

-- | The format a list's text names, as 'parse' reads it into 'format', read
-- without resolving a card: for a caller holding no registry yet.
formatOf :: Text.Text -> Maybe Text.Text
formatOf text =
  Maybe.listToMaybe
    ( do
        line <- Text.lines text
        Just (Just named) <- [formatNamed (Text.strip line)]
        pure named
    )

-- The format a "Format:" header names, lowercased as data/formats files are
-- named; Just Nothing for a header naming none.
formatNamed :: Text.Text -> Maybe (Maybe Text.Text)
formatNamed = fmap (fmap Text.toLower) . headerNamed formatKey

-- | The name a list's "Name:" header gives its deck, as written: the first
-- naming one. Read without resolving a card, as `formatOf` is.
nameOf :: Text.Text -> Maybe Text.Text
nameOf text =
  Maybe.listToMaybe
    ( do
        line <- Text.lines text
        Just (Just named) <- [headerNamed nameKey (Text.strip line)]
        pure named
    )

-- | The list headed by a "Name:" header giving its deck this name, in place
-- of any it had; a line break in the name is a space, so the header stays
-- one line, and a blank name leaves the list as it was.
withName :: Text.Text -> Text.Text -> Text.Text
withName named text =
  let one = Text.strip (Text.map (\c -> if c == '\n' || c == '\r' then ' ' else c) named)
   in if Text.null one
        then text
        else Text.unlines (Text.pack "Name: " <> one : Text.lines (unnamed text))

-- | The list without its "Name:" headers (nameOf).
unnamed :: Text.Text -> Text.Text
unnamed text = Text.unlines (filter (not . isNameHeader . Text.strip) (Text.lines text))

-- | Whether a line is a "Name:" header (nameOf), which names no card.
isNameHeader :: Text.Text -> Bool
isNameHeader = Maybe.isJust . headerNamed nameKey

-- | Whether a line is a header with a value of its own, which names no card.
isHeader :: Text.Text -> Bool
isHeader line = Foldable.any (\key -> Maybe.isJust (headerNamed key line)) [formatKey, nameKey]

-- | What a header naming the list's format is keyed.
formatKey :: Text.Text
formatKey = Text.pack "format"

-- | What a header naming the deck is keyed.
nameKey :: Text.Text
nameKey = Text.pack "name"

-- What a header line keyed `key`, any case, says: Just its value, Just
-- Nothing for one saying none, Nothing for a line that is no such header. No
-- card's name begins with a key and a colon, so a header never hides a card.
headerNamed :: Text.Text -> Text.Text -> Maybe (Maybe Text.Text)
headerNamed key text =
  let (before, rest) = Text.Extra.breakOn (Text.singleton ':') text
      value = Text.strip (Text.drop 1 rest)
   in if Text.toLower (Text.strip before) == key && not (Text.null rest)
        then Just (if Text.null value then Nothing else Just value)
        else Nothing

-- The section a header line names, if it is one: a section's `heading`, or
-- another spelling of the deck's. Everything else on a line of its own is a
-- card name with an implicit count of one, so this set stays closed rather
-- than swallowing lines it does not understand. No card is named for a
-- heading, so a header never hides a card.
sectionNamed :: Text.Text -> Maybe Section
sectionNamed text =
  let spelled = Text.toLower (Text.strip (Text.filter (/= ':') text))
      -- CR 607.2n: the name as written, which no lookup spells for it.
      exiled = case Text.splitAt (Text.length exiledWith) (Text.strip text) of
        (before, name) | Text.toLower before == Text.toLower exiledWith, not (Text.null (Text.strip name)) -> Just (ExiledWith (CardName.MkCardName (Text.strip name)))
        _ -> Nothing
   in Maybe.listToMaybe (Maybe.maybeToList (lookup spelled (fmap (\section -> (Text.toLower (heading section), section)) sections <> [(Text.pack "maindeck", Main), (Text.pack "main deck", Main)])) <> Maybe.maybeToList exiled)

-- A line's count, the name it precedes, the printing it names, if any, and
-- the inside of each annotation after it. A bare name is one copy, which is
-- how every export writes a singleton deck's list.
entryOf :: Text.Text -> Maybe (Natural.Natural, CardName.CardName, Maybe (Text.Text, Text.Text), [Text.Text])
entryOf text = do
  (count, rest) <- countOf text
  let (before, notes) = annotationsOf rest
      (name, at) = printingNamed before
  pure (count, CardName.MkCardName name, at, notes)

-- A line's text less the braced annotations ending it, and the inside of each,
-- in order. Last on the line, so no export's printing suffix (`printingNamed`)
-- is mistaken for one; no card's name ends in a brace.
annotationsOf :: Text.Text -> (Text.Text, [Text.Text])
annotationsOf =
  let go notes text = case Text.stripSuffix (Text.singleton '}') (Text.stripEnd text) of
        Just inner
          | (before, note) <- Text.Extra.breakOnEnd (Text.singleton '{') inner,
            not (Text.null before) ->
              go (Text.strip note : notes) (Text.dropEnd 1 before)
        _ -> (Text.stripEnd text, notes)
   in go []

-- The choice an annotation's inside names and the values it records, each once.
-- How many, and which options, is the card's to say (`annotate`).
choiceOf :: Natural.Natural -> Text.Text -> Either Problem (Choice, Set.Set Value)
choiceOf number note =
  let (named, rest) = Text.Extra.breakOn (Text.singleton ':') note
      said = Text.strip (Text.drop 1 rest)
      colorOf word = case Text.unpack (Text.toUpper word) of
        [c] | Just (ManaType.Colored color) <- ManaSymbolText.manaType c -> Just (Color color)
        _ -> Nothing
      valueOf choice = case choice of
        CircledColors -> colorOf
        CommanderColor -> colorOf
        DeckOptions -> Just . Option . Text.toLower
        NewName -> Just . Written
        CommanderYear -> yearIn
      -- A name is its words together.
      listed choice = if choice == NewName then filter (not . Text.null) [said] else Text.words said
      read' = do
        choice <- lookup (Text.toLower (Text.strip named)) (fmap (\choice -> (keyword choice, choice)) [minBound .. maxBound])
        found <- traverse (valueOf choice) (listed choice)
        let distinct = Set.fromList found
        Monad.guard (not (Foldable.null found) && Set.size distinct == Foldable.length found)
        pure (choice, distinct)
   in maybe (Left (BadAnnotation number note)) Right read'

-- | A year as a player writes it, in digits alone.
yearIn :: Text.Text -> Maybe Value
yearIn text = do
  Monad.guard (not (Text.null text) && Text.all Char.isDigit text)
  Year <$> Read.readMaybe (Text.unpack text)

-- | Which of these values an offer takes: one the player writes takes any they
-- wrote.
chosenAmong :: Offer -> Set.Set Value -> Set.Set Value
chosenAmong offer = Set.filter $ \value -> case value of
  Written _ -> Foldable.null (offering offer)
  Year _ -> Foldable.null (offering offer)
  _ -> Foldable.elem value (fmap fst (offering offer))

-- A line's printing with the choices its annotations record. A card that makes
-- a choice as its deck is built is written with it, unless it may choose
-- nothing, and one that makes none is written with none.
annotate :: Natural.Natural -> Section -> CardName.CardName -> [Text.Text] -> Printing.Printing -> Either Problem Printing.Printing
annotate number within name notes printing = do
  made <- traverse (\note -> fmap ((,) note) (choiceOf number note)) notes
  let given :: Map.Map Choice [(Text.Text, Set.Set Value)]
      given = Map.fromListWith (<>) (fmap (\(note, (choice, chosen)) -> (choice, [(note, chosen)])) made)
      fits offers chosen = Foldable.all (\offer -> let count = Set.size (chosenAmong offer chosen) in count >= fewest offer && count <= atMost offer) offers && Foldable.sum (fmap (\offer -> Set.size (chosenAmong offer chosen)) offers) == Set.size chosen
      step p choice = case (Map.lookup choice given, offersOf within choice (Printing.card printing)) of
        (Just [_], []) -> Left (ChoiceNotMade number name choice)
        (Nothing, offers)
          | Foldable.all ((== 0) . fewest) offers -> Right p
          | otherwise -> Left (ChoiceMissing number name choice)
        (Just [(note, chosen)], offers)
          | fits offers chosen -> Right (choose choice chosen p)
          | otherwise -> Left (BadAnnotation number note)
        (Just _, _) -> Left (ChoiceRepeated number name choice)
  Foldable.foldlM step printing [minBound .. maxBound]

-- The annotations a printing is written with, one per choice it records.
annotationsFor :: Printing.Printing -> [Text.Text]
annotationsFor printing =
  do
    choice <- [minBound .. maxBound]
    let chosen = chosenFor choice printing
    Monad.guard (not (Set.null chosen))
    pure (annotationOf choice chosen)

-- | The annotation recording these values for a choice, which `choiceOf` reads.
annotationOf :: Choice -> Set.Set Value -> Text.Text
annotationOf choice chosen = Text.singleton '{' <> keyword choice <> Text.pack ": " <> Text.unwords (fmap valueWord (Set.toAscList chosen)) <> Text.singleton '}'

-- A line's count and the text after it.
countOf :: Text.Text -> Maybe (Natural.Natural, Text.Text)
countOf text =
  let (digits, rest) = Text.span Char.isDigit text
      named = Text.strip
   in if Text.null digits
        then Just (1, named text)
        else do
          count <- Read.readMaybe (Text.unpack digits)
          -- "4Bolt" is not four Bolts: a count is a word of its own, and the
          -- alternative reading would silently accept a name beginning with a
          -- digit as a count plus the rest of itself.
          stripped <- if maybe True (Char.isSpace . fst) (Text.uncons rest) then Just (Text.strip rest) else Nothing
          if Text.null stripped then Nothing else Just (count, named stripped)

-- A name and the printing an Arena or MTGO export's suffix names, "(M10) 146":
-- a set code in parentheses and a collector number, each one word. The set
-- code is upper-cased, as MTGJSON writes it.
printingNamed :: Text.Text -> (Text.Text, Maybe (Text.Text, Text.Text))
printingNamed text = case List.reverse (Text.words text) of
  number : code : rest@(_ : _)
    | Just set <- Text.stripPrefix (Text.singleton '(') code >>= Text.stripSuffix (Text.singleton ')'),
      not (Text.null set) ->
        (Text.unwords (List.reverse rest), Just (Text.toUpper set, number))
  _ -> (text, Nothing)

-- The printing a line means of the card its name resolved to: the one at the
-- set code and collector number it names, else the first the table holds of
-- the card (Registry.firstPrinted), else the card and no printing of it.
--
-- The printing at a suffix must be of the line's card, by
-- Parun.Engine.Card.cardKey.
printingOf :: Registry.Registry m -> Natural.Natural -> CardName.CardName -> Maybe (Text.Text, Text.Text) -> Card.Card -> Either Problem Printing.Printing
printingOf registry number name at card =
  let being (identity, entry) = Registry.printedAs registry card identity entry
   in case at of
        Nothing -> Right (maybe (Printing.ofCard card) being (Registry.firstPrinted registry (EngineCard.cardKey card)))
        Just (set, collector) -> case Registry.printingAt registry (PrintingIdentity.MkPrintingIdentity set collector) of
          Nothing -> Left (NoSuchPrinting number set collector)
          Just entry
            | PrintingEntry.card entry /= EngineCard.cardKey card -> Left (PrintingDisagrees number name set collector)
            | otherwise -> Right (being (PrintingIdentity.MkPrintingIdentity set collector, entry))

-- The printing a line names after its card: the one it is, unless its bare
-- name already brings that one. A printing with lights that says no identity,
-- as a scenario's may, is written as the first the table holds of its card
-- with them.
suffixFor :: Registry.Registry m -> Printing.Printing -> Maybe PrintingIdentity.PrintingIdentity
suffixFor registry printing =
  let key = EngineCard.printingKey printing
      bare = fmap fst (Registry.firstPrinted registry key)
   in case Printing.identity printing of
        Just identity -> if bare == Just identity then Nothing else Just identity
        Nothing
          | Set.null (Printing.lights printing) -> Nothing
          | otherwise ->
              Maybe.listToMaybe
                ( do
                    (set, byNumber) <- Map.toAscList (PrintingTable.printings (Registry.printings registry))
                    (collector, entry) <- Map.toAscList byNumber
                    Monad.guard (PrintingEntry.card entry == key)
                    Monad.guard (PrintingEntry.lights entry == Printing.lights printing)
                    pure (PrintingIdentity.MkPrintingIdentity set collector)
                )

-- A printing as a line's suffix writes it.
suffix :: PrintingIdentity.PrintingIdentity -> Text.Text
suffix (PrintingIdentity.MkPrintingIdentity set number) = Text.singleton '(' <> set <> Text.pack ") " <> number

-- The card a deck list's name means.
--
-- Every deck list writes a split card's two names joined ("Wax // Wane"), which
-- is not a name a card has (CR 709.4a), so it is split here rather than taught
-- to the registry (#649). Each half is resolved, and the line names the card
-- found for one of them whose faces carry every half, so a line naming two
-- cards is an error rather than a silent choice of the first. Faces, not
-- lookups, must agree: a prepare spell reprinting a real card leaves that name
-- to the real card (Registry.index), yet "Emeritus of Conflict // Lightning
-- Bolt" is the preparation card (CR 723.2c).
--
-- Trimming the halves accepts both the printed, spaced "Wax // Wane" and
-- Parun.Types.CardName.join's unspaced "Wax//Wane".
--
-- A name a face prints with "//" in it (SP//dr, Piloted by Peni) is looked up
-- whole when its halves name no one card. The halves go first because a miss
-- searches the whole pool (Registry.registryOver,
-- Registry.withCharacteristics), reading every card file: seconds in the
-- browser (#12373). So are a variant's key ("Fast // Furious (Unknown Event)"),
-- its last half no card's name, and a variant whose halves are each another
-- card's (Bind // Liberate).
resolve :: (Monad m) => Registry.Registry m -> Natural.Natural -> CardName.CardName -> m (Either InvalidCorpus.InvalidCorpus (Either Problem Card.Card))
resolve registry number name =
  let halves = halvesOf name
      carriesEvery card =
        let faces = Set.fromList (fmap (Registry.slugFor . Face.name) (NonEmpty.toList (Card.faces card)))
         in Foldable.length halves == 1 || Foldable.all ((\x -> Set.member x faces) . Registry.slugFor) halves
   in do
        looked <- sequenceA <$> traverse (Registry.fetchCard registry) halves
        case looked of
          Left problem -> pure (Left problem)
          Right found -> case Foldable.find carriesEvery (Maybe.catMaybes (NonEmpty.toList found)) of
            Just card -> pure (Right (Right card))
            Nothing -> do
              whole <- if Foldable.length halves > 1 then Registry.fetchCard registry name else pure (Right Nothing)
              pure . flip fmap whole $ \held -> case held of
                Just card -> Right card
                Nothing
                  | Foldable.any Maybe.isNothing found -> Left (NoSuchCard number name)
                  | otherwise -> Left (HalvesDisagree number name)

-- | 'resolve' for a line naming a printing, which decides among the cards of one
-- name: "Ineffable Blessing (UST) 113c" is the variant printed there
-- (Card.variant). A line naming a variant by its key has said which.
resolveAt :: (Monad m) => Registry.Registry m -> Natural.Natural -> CardName.CardName -> Maybe (Text.Text, Text.Text) -> m (Either InvalidCorpus.InvalidCorpus (Either Problem Card.Card))
resolveAt registry number name at = do
  found <- resolve registry number name
  let printedThere = at >>= Registry.printingAt registry . uncurry PrintingIdentity.MkPrintingIdentity
      bare card = Registry.slugFor (CardName.MkCardName (EngineCard.cardKey card {Card.variant = Nothing}))
  case (found, printedThere) of
    (Right (Right card), Just entry)
      | PrintingEntry.card entry /= EngineCard.cardKey card ->
          flip fmap (Registry.fetchCard registry (CardName.MkCardName (PrintingEntry.card entry))) . fmap $ \held -> case held of
            Just other | bare other == Registry.slugFor name -> Right other
            _ -> Right card
    _ -> pure found

-- The names a written name joins, which for every name but a split card's is
-- the one name itself.
halvesOf :: CardName.CardName -> NonEmpty.NonEmpty CardName.CardName
halvesOf name =
  let parts = filter (not . Text.null) (fmap Text.strip (Text.Extra.splitOn ('/' :| "/") (CardName.unwrap name)))
   in case NonEmpty.nonEmpty parts of
        Nothing -> NonEmpty.singleton name
        Just halves -> fmap CardName.MkCardName halves

-- | A deck as a deck list, headed by the format it is for, if any, each
-- printing but the one its bare name brings named by its set code and
-- collector number (`suffixFor`) and followed by the choices made for it,
-- which `parse` reads back through the same registry. A companion is written
-- in the sideboard it is brought in.
--
-- Sorted by the line written, not by the Map's structural keys. Sticker sheets
-- are the exception, written in their order (`assemble`), and so are a name's
-- draft notes, one line per note (`noteOf`).
render :: Registry.Registry m -> Maybe Text.Text -> Deck.Deck -> Text.Text
render registry header listed =
  let entries m = fmap line (List.sortOn snd (fmap (\(printing, count) -> (count, writtenAt printing)) (Map.toList m)))
      writtenAt printing = maybe (written (Printing.card printing)) CardName.unwrap (Printing.filedAs printing) <> foldMap ((Text.singleton ' ' <>) . suffix) (suffixFor registry printing) <> foldMap (Text.singleton ' ' <>) (annotationsFor printing)
      line (count, name) = Text.pack (show count) <> Text.singleton ' ' <> name
      braced name kind value = name <> Text.pack (" {" <> kind <> ": ") <> value <> Text.singleton '}'
      noteLine name noted = case noted of
        DraftNote.Number n -> line (n, name)
        DraftNote.Color color -> braced name "color" (colorLetter color)
        DraftNote.Name named -> braced name "name" (CardName.unwrap named)
        DraftNote.CreatureType subtype -> braced name "type" (Subtype.subtypeWord subtype)
        DraftNote.Player pid -> braced name "player" (Text.pack (show (PlayerId.unwrap pid + 1)))
        DraftNote.Removed named _ -> braced name "removed" (CardName.unwrap named)
      once = Map.fromSet (const (1 :: Natural.Natural))
      contents section = case section of
        Main -> entries (Deck.cards listed)
        Side -> entries (Deck.sideboard listed)
        Companion -> []
        Commander -> entries (Deck.commander listed)
        Supplementary sideDeck -> entries (Map.findWithDefault Map.empty sideDeck (Deck.sideDecks listed))
        Conspiracies -> entries (Deck.conspiracies listed)
        Dungeons -> entries (once (Deck.dungeons listed))
        Vanguard -> entries (once (Set.fromList (Maybe.maybeToList (Deck.vanguard listed))))
        Stickers -> fmap (\run -> line (Natural.length run, StickerSheet.name (NonEmpty.head run))) (NonEmpty.group (Deck.stickerSheets listed))
        DraftNotes -> do
          (name, notes) <- Map.toAscList (Deck.draftNotes listed)
          noted <- Foldable.toList notes
          pure (noteLine (CardName.unwrap name) noted)
        ExiledWith name -> entries (Map.findWithDefault Map.empty name (Deck.exiledBeforeGame listed))
        Banked -> entries (Deck.banked listed)
      block section = case contents section of
        [] -> []
        written' -> Text.empty : heading section : written'
      top = foldMap (\named -> [Text.pack "Format: " <> named]) header
      body = top <> (if Foldable.null top then [] else [Text.empty]) <> contents Main <> foldMap block (filter (/= Main) sections <> fmap ExiledWith (Map.keys (Deck.exiledBeforeGame listed)))
   in Text.unlines body

-- A card's name as a deck list writes it: the names of the faces it shows off
-- the stack (Parun.Engine.Card.combinedFaces), joined by a spaced "//", which
-- is how every printing and every export spells a split card's name (#679);
-- `halvesOf` accepts the unspaced spelling too. Every other layout shows one
-- face (CR 710.2, 712.6a, 713.1b, 716.4, 721.4, 723.4), so its inset or back
-- face's name, which another card may share, is not written.
--
-- A variant (Card.variant) is written by its key, which alone names it.
written :: Card.Card -> Text.Text
written card = if Maybe.isJust (Card.variant card) then EngineCard.cardKey card else printedName card

-- | 'written' without what tells a variant apart: the name a draft note gives a
-- card, which the game compares with the names cards have (CR 201.2a).
printedName :: Card.Card -> Text.Text
printedName = Text.intercalate (Text.pack " // ") . NonEmpty.toList . fmap (CardName.unwrap . Face.name) . EngineCard.combinedFaces
