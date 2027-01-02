{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.DeckList. Every case builds its own corpus in a temporary
-- directory, for Parun.RegistrySpec's reason: what a deck list has to resolve is
-- a name, and a two-faced card plus a one-faced one is the whole vocabulary
-- these cases need.
module Parun.DeckListSpec where

import Control.Monad ((>=>))
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.Card as EngineCard
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Extra.Exception as Exception.Extra
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.StickerSheets as StickerSheets
import qualified Parun.Support as S
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.Face as Face
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Power as Power
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingArt as PrintingArt
import qualified Parun.Types.PrintingEntry as PrintingEntry
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.PrintingTable as PrintingTable
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Rarity as Rarity
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.StickerSheet as StickerSheet
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Toughness as Toughness

-- A registry over Goblin Piker and Wax // Wane, which between them are a name
-- with no halves and CR 709.4a's name with two, two preparation cards
-- sharing the prepare spell Seed Suture, whose name is therefore no card's,
-- Bumper Cars, whose printings light different numbers (CR 718.1), and
-- Cryptic Spires and The Prismatic Piper, which take a choice as their deck is
-- built (CR 207.5, 903.4b), SP//dr, Piloted by Peni, whose one face's name
-- holds "//", with `printings` for its printing table and the sticker sheets
-- parun ships.
withPool :: (Stack.HasCallStack) => DataRoot.DataRoot -> String -> (Registry.Registry IO -> IO a) -> IO a
withPool dataRoot label action =
  let angelFile = "blossom-blessed-angel-seed-suture.json"
      withData bySlug registry = (Registry.withPrintings printings registry) {Registry.stickerSheets = bySlug}
   in do
        sheets <- StickerSheets.loadRoot (StickerSheets.rootIn dataRoot)
        bySlug <- either (\(file, problem) -> Exception.Extra.throw (userError (file <> ": " <> Text.unpack problem))) pure (Registry.sheetsBySlug sheets)
        piker <- S.pikerJson dataRoot
        waxWane <- S.waxWaneJson dataRoot
        angel <- S.committedJson dataRoot angelFile
        phytomedic <- S.committedJson dataRoot "emergency-phytomedic-seed-suture.json"
        cars <- S.committedJson dataRoot "bumper-cars.json"
        spires <- S.committedJson dataRoot "cryptic-spires.json"
        piper <- S.committedJson dataRoot "the-prismatic-piper.json"
        spdr <- S.committedJson dataRoot "sp-dr-piloted-by-peni.json"
        noted <- traverse (\file -> fmap ((,) file) (S.committedJson dataRoot file)) ["regicide.json", "smuggler-captain.json", "paliano-vanguard.json", "cogwork-tracker.json", "animus-of-predation.json", "unknown-event-shores.json", "common-curve-filler.json", "built-bear.json", "awoken-nephilim.json", "your-favorite-missing-character.json", "the-generational-historian.json", "the-faction-dragon.json", "inspirational-antelope.json"]
        S.withCorpusDir label ([("goblin-piker.json", piker), ("wax-wane.json", waxWane), (angelFile, angel), ("emergency-phytomedic-seed-suture.json", phytomedic), ("bumper-cars.json", cars), ("cryptic-spires.json", spires), ("the-prismatic-piper.json", piper), ("sp-dr-piloted-by-peni.json", spdr)] <> noted) (Registry.fileRegistry >=> action . withData bySlug)

-- Two Bumper Cars printings and a Goblin Piker, as data/printings.json holds
-- them.
printings :: PrintingTable.PrintingTable
printings =
  let entry name lights = (PrintingEntry.plain (Text.pack name) Rarity.MkCommon) {PrintingEntry.lights = Set.fromList lights}
   in PrintingTable.MkPrintingTable
        (Text.pack "2026-11-07")
        ( Map.fromList
            [ (Text.pack "M10", Map.singleton (Text.pack "146") (entry "Goblin Piker" [])),
              (Text.pack "UNF", Map.fromList [(Text.pack "202a", entry "Bumper Cars" [2, 3, 6]), (Text.pack "202f", entry "Bumper Cars" [4, 5, 6])])
            ]
        )
        Map.empty
        PrintingArt.empty

-- The lights of each printing in a deck's Attraction deck, by count.
attractionLights :: Deck.Deck -> [(Set.Set Natural.Natural, Natural.Natural)]
attractionLights deck = fmap (Bifunctor.first Printing.lights) (Map.toList (Map.findWithDefault Map.empty SideDeck.Attraction (Deck.sideDecks deck)))

-- A section's contents as sorted (name, count) pairs. Named through
-- Parun.Engine.Card.combined rather than Parun.DeckList.written, so what an
-- assertion reads is not the same function the parser and renderer agree by.
entriesOf :: Map.Map Printing.Printing Natural.Natural -> [(Text.Text, Natural.Natural)]
entriesOf cards = List.sort (fmap (\(printing, count) -> (CardName.unwrap (S.nameOf (Printing.card printing)), count)) (Map.toList cards))

-- The deck a list means, failing the case rather than escaping when a line did
-- not resolve.
deckOf :: (Stack.HasCallStack) => Spec.Spec IO n -> String -> Registry.Registry IO -> String -> IO Deck.Deck
deckOf s label registry text = do
  result <- DeckList.parse registry (Text.pack text)
  case fmap DeckList.sound result of
    Right (Right deck) -> pure deck
    Right (Left problems) -> Spec.assertFailure s (label <> ": " <> show (fmap (DeckList.explain (const Nothing)) problems))
    Left corpus -> S.brokenCorpus s corpus

-- What a list says, failing the case rather than escaping when the corpus
-- does not read.
listedOf :: (Stack.HasCallStack) => Spec.Spec IO n -> Registry.Registry IO -> String -> IO DeckList.Listed
listedOf s registry text = DeckList.parse registry (Text.pack text) >>= either (S.brokenCorpus s) pure

-- The problems a list raises, failing the case when it unexpectedly parses.
problemsOf :: (Stack.HasCallStack) => Spec.Spec IO n -> String -> Registry.Registry IO -> String -> IO [DeckList.Problem]
problemsOf s label registry text = do
  listed <- listedOf s registry text
  case DeckList.problems listed of
    [] -> Spec.assertFailure s (label <> ": expected the list to be rejected")
    problems -> pure problems

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> DataRoot.DataRoot -> n ()
spec s dataRoot = Spec.describe s "Parun.DeckList" $ do
  Spec.it s "a count and a name become that many copies of one card"
    . withPool dataRoot "counted"
    $ \registry -> do
      deck <- deckOf s "counted" registry "4 Goblin Piker\n"
      Spec.assertEqWith s "four Pikers" (entriesOf (Deck.cards deck)) [(Text.pack "Goblin Piker", 4)]

  -- Blank lines separate sections in every export, and the same name on two
  -- lines is one entry: Parun.Types.Deck.cards is a multiset, so a list writing
  -- "2 Piker" twice means four rather than the later line winning.
  Spec.it s "blank lines are skipped and repeated names add up"
    . withPool dataRoot "repeated"
    $ \registry -> do
      deck <- deckOf s "repeated" registry "2 Goblin Piker\n\n2 Goblin Piker\n"
      Spec.assertEqWith s "two and two" (entriesOf (Deck.cards deck)) [(Text.pack "Goblin Piker", 4)]

  Spec.it s "a bare name is one copy"
    . withPool dataRoot "bare"
    $ \registry -> do
      deck <- deckOf s "bare" registry "Goblin Piker\n"
      Spec.assertEqWith s "one Piker" (entriesOf (Deck.cards deck)) [(Text.pack "Goblin Piker", 1)]

  -- CR 709.4a gives a split card two names and no combined one, and
  -- Parun.RegistrySpec's "a split card is found by either of its names" pins
  -- that the joined string is not one a lookup may ask for. A deck list writes
  -- exactly that joined string, so splitting it is the parser's job (#679).
  -- The two spellings are the printed, spaced one and Parun.Types.CardName.join's
  -- unspaced one, which is what data/comprehensive-rules.txt's examples use;
  -- both are lists a person could hand parun.
  Spec.it s "CR 709.4a a split card's joined name resolves, spaced or not"
    . withPool dataRoot "joined"
    $ \registry -> do
      -- Either half on its own is already a name the card has (#649), so this
      -- is the deck the two joined spellings have to mean as well. Read
      -- through the parser rather than built by hand so the comparison is
      -- between two deck lists rather than between a list and a fixture.
      half <- deckOf s "half" registry "3 Wane\n"
      Spec.assertEqWith s "one card, three times" (entriesOf (Deck.cards half)) [(Text.pack "Wax//Wane", 3)]
      spaced <- DeckList.parse registry (Text.pack "3 Wax // Wane\n")
      Spec.assertEqWith s "the printed spelling is that same deck" (fmap DeckList.sound spaced) (Right (Right half))
      unspaced <- DeckList.parse registry (Text.pack "3 Wax//Wane\n")
      Spec.assertEqWith s "and so is the unspaced spelling" (fmap DeckList.sound unspaced) (Right (Right half))

  -- The halves are looked up before the joined name, which no card has: a
  -- miss reaches the whole pool's index (Registry.registryOver), seconds in
  -- the browser (#12373). A broken file elsewhere in the pool is what that
  -- index would report, so the list reading at all proves it was not built.
  Spec.it s "a split card's joined name resolves without the whole pool" $ do
    waxWane <- S.waxWaneJson dataRoot
    S.withCorpusDir "split-alone" [("wax-wane.json", waxWane), ("broken.json", Text.pack "{")] $ \dir -> do
      registry <- Registry.fileRegistry dir
      deck <- deckOf s "split-alone" registry "2 Wax // Wane\n"
      Spec.assertEqWith s "the one card, twice" (entriesOf (Deck.cards deck)) [(Text.pack "Wax//Wane", 2)]

  -- A face's own name may hold "//"; it names that card rather than two
  -- halves, neither of which is a name, and renders back the same.
  Spec.it s "a name holding \"//\" that a face prints resolves whole"
    . withPool dataRoot "slashed"
    $ \registry -> do
      deck <- deckOf s "slashed" registry "1 SP//dr, Piloted by Peni\n"
      Spec.assertEqWith s "the one card" (entriesOf (Deck.cards deck)) [(Text.pack "SP//dr, Piloted by Peni", 1)]
      again <- deckOf s "slashed-again" registry (Text.unpack (DeckList.render registry Nothing deck))
      Spec.assertEqWith s "and its render parses back" again deck

  -- A joined name whose halves are two cards names no one card. Without this
  -- the parser could take the first half and silently drop the rest, which
  -- would make "Wax // Goblin Piker" a legal way to write three Waxes.
  Spec.it s "CR 709.4a a joined name whose halves disagree is rejected"
    . withPool dataRoot "disagree"
    $ \registry -> do
      problems <- problemsOf s "disagree" registry "3 Wax // Goblin Piker\n"
      Spec.assertEqWith s "the one line" problems [DeckList.HalvesDisagree 1 (CardName.MkCardName (Text.pack "Wax // Goblin Piker"))]

  -- A prepare spell reprinting a real card leaves that name to the real card
  -- (Parun.Registry.index), so the halves' lookups disagree; the joined name
  -- still names the one card whose faces carry both (CR 723.2c), as a set list
  -- writes it (data/decks/sets/sos/all.txt).
  Spec.it s "CR 723.2c a preparation card's joined name resolves when its prepare spell names a real card" $ do
    bolt <- S.committedJson dataRoot "lightning-bolt.json"
    emeritus <- S.committedJson dataRoot "emeritus-of-conflict-lightning-bolt.json"
    S.withCorpusDir "prepared" [("lightning-bolt.json", bolt), ("emeritus-of-conflict-lightning-bolt.json", emeritus)] $ \root -> do
      registry <- Registry.fileRegistry root
      joined <- deckOf s "joined" registry "1 Emeritus of Conflict // Lightning Bolt\n"
      Spec.assertEqWith s "the preparation card" (entriesOf (Deck.cards joined)) [(Text.pack "Emeritus of Conflict", 1)]
      alone <- deckOf s "alone" registry "1 Lightning Bolt\n"
      Spec.assertEqWith s "the spell's name alone is the real card" (entriesOf (Deck.cards alone)) [(Text.pack "Lightning Bolt", 1)]

  -- A shared prepare spell's name is no card's (Parun.Registry.index), so only
  -- the half naming the card resolves; it still carries both.
  Spec.it s "CR 723.2c a joined name whose prepare spell is shared resolves to its own card"
    . withPool dataRoot "shared-prepare"
    $ \registry -> do
      deck <- deckOf s "shared-prepare" registry "1 Blossom-Blessed Angel // Seed Suture\n"
      Spec.assertEqWith s "the angel" (entriesOf (Deck.cards deck)) [(Text.pack "Blossom-Blessed Angel", 1)]

  -- Cards told apart by their keys alone (Card.variant), and two no other card
  -- has both halves of, which need no suffix.
  Spec.it s "a variant's line names it by its key, and its printing must be its own" $ do
    let files = ["bind.json", "bind-liberate-playtest.json", "fast-furious.json", "fast-furious-unknown-event.json", "fire-ice.json", "lava-axe.json", "lava-axe-unknown-event.json", "liberate.json", "start-fire-playtest.json", "start-finish.json"]
        entry = flip PrintingEntry.plain Rarity.MkCommon . Text.pack
        table =
          PrintingTable.empty
            { PrintingTable.printings =
                Map.fromList
                  [ (Text.pack "CMB1", Map.singleton (Text.pack "88") (entry "Bind // Liberate (playtest)")),
                    (Text.pack "MH2", Map.singleton (Text.pack "123") (entry "Fast // Furious")),
                    (Text.pack "UNK", Map.singleton (Text.pack "20250218") (entry "Fast // Furious (Unknown Event)"))
                  ]
            }
        keys deck = Map.fromList (fmap (\(printing, count) -> (Text.unpack (EngineCard.cardKey (Printing.card printing)), (count, fmap PrintingIdentity.set (Printing.identity printing)))) (Map.toList (Deck.cards deck)))
    contents <- traverse (S.committedJson dataRoot) files
    S.withCorpusDir "variants" (zip files contents) $ \root -> do
      registry <- fmap (Registry.withPrintings table) (Registry.fileRegistry root)
      deck <- deckOf s "variants" registry "1 Fast // Furious (Unknown Event)\n2 Fast // Furious\n3 Bind // Liberate (CMB1) 88\n4 Start // Fire\n5 Lava, Axe\n6 Lava Axe\n"
      Spec.assertEqWith
        s
        "each line's card and printing"
        (keys deck)
        ( Map.fromList
            [ ("Fast // Furious (Unknown Event)", (1, Just (Text.pack "UNK"))),
              ("Fast // Furious", (2, Just (Text.pack "MH2"))),
              ("Bind // Liberate (playtest)", (3, Just (Text.pack "CMB1"))),
              ("Start // Fire (playtest)", (4, Nothing)),
              ("Lava, Axe (Unknown Event)", (5, Nothing)),
              ("Lava Axe", (6, Nothing))
            ]
        )
      again <- deckOf s "variants-again" registry (Text.unpack (DeckList.render registry Nothing deck))
      Spec.assertEqWith s "and its render parses back" again deck
      printed <- deckOf s "variants-printed" registry "1 Fast // Furious (UNK) 20250218\n"
      Spec.assertEqWith s "the card printed there" (keys printed) (Map.fromList [("Fast // Furious (Unknown Event)", (1, Just (Text.pack "UNK")))])
      problems <- problemsOf s "another's printing" registry "1 Lava Axe (UNK) 20250218\n1 Fast // Furious (Unknown Event) (MH2) 123\n"
      Spec.assertEqWith
        s
        "a printing of another card, or of the other card of a name the line has told apart"
        problems
        [ DeckList.PrintingDisagrees 1 (CardName.MkCardName (Text.pack "Lava Axe")) (Text.pack "UNK") (Text.pack "20250218"),
          DeckList.PrintingDisagrees 2 (CardName.MkCardName (Text.pack "Fast // Furious (Unknown Event)")) (Text.pack "MH2") (Text.pack "123")
        ]

  Spec.it s "a printing's letter picks its variant, and a bare name is the first" $ do
    let files = ["ineffable-blessing-a.json", "ineffable-blessing-b.json", "ineffable-blessing-c.json"]
        entry letter = (Text.pack ("113" <> letter), PrintingEntry.plain (Text.pack ("Ineffable Blessing (" <> letter <> ")")) Rarity.MkRare)
        table = PrintingTable.empty {PrintingTable.printings = Map.singleton (Text.pack "UST") (Map.fromList (fmap entry ["a", "b", "c"]))}
        keys deck = Map.fromList (fmap (\(printing, count) -> (Text.unpack (EngineCard.cardKey (Printing.card printing)), count)) (Map.toList (Deck.cards deck)))
    contents <- traverse (S.committedJson dataRoot) files
    S.withCorpusDir "lettered" (zip files contents) $ \root -> do
      registry <- fmap (Registry.withPrintings table) (Registry.fileRegistry root)
      deck <- deckOf s "lettered" registry "1 Ineffable Blessing (UST) 113c\n2 Ineffable Blessing\n3 Ineffable Blessing (b)\n"
      Spec.assertEqWith s "each line's card" (keys deck) (Map.fromList [("Ineffable Blessing (a)", 2), ("Ineffable Blessing (b)", 3), ("Ineffable Blessing (c)", 1)])
      again <- deckOf s "lettered-again" registry (Text.unpack (DeckList.render registry Nothing deck))
      Spec.assertEqWith s "and its render parses back" again deck

  -- CR 100.4: a sideboard is a group of cards beside the deck rather than part
  -- of it, which is why Parun.Types.Deck keeps the two apart. Distinct cards on
  -- the two sides, so a parser that put everything in one field could not pass.
  Spec.it s "CR 100.4 lines after a sideboard header are the sideboard"
    . withPool dataRoot "sideboard"
    $ \registry -> do
      deck <- deckOf s "sideboard" registry "4 Goblin Piker\n\nSideboard\n2 Wax // Wane\n"
      Spec.assertEqWith s "the deck" (entriesOf (Deck.cards deck)) [(Text.pack "Goblin Piker", 4)]
      Spec.assertEqWith s "and the sideboard" (entriesOf (Deck.sideboard deck)) [(Text.pack "Wax//Wane", 2)]

  -- A name no file is named for reaches the whole root, and a malformed file
  -- there is the registry's failure rather than a line's problem: the list
  -- is not a deck with one bad line, it is a list the card data cannot read.
  Spec.it s "a name that reaches a malformed card file fails the parse, naming the file" $ do
    piker <- S.pikerJson dataRoot
    S.withCorpusDir "deck-list-malformed" [("goblin-piker.json", piker), ("bird-maiden.json", Text.pack "{oh no")] $ \dir -> do
      registry <- Registry.fileRegistry dir
      broken <- DeckList.parse registry (Text.pack "4 Goblin Piker\n2 Shivan Dragon\n")
      Spec.assertEqWith s "the registry's failure, naming the file" (fmap (fmap (List.isInfixOf "bird-maiden.json") . InvalidCorpus.problems) (either Just (const Nothing) broken)) (Just [True])
      sound <- DeckList.parse registry (Text.pack "4 Goblin Piker\n")
      Spec.assertBool s (either (const False) (Foldable.null . DeckList.problems) sound) "a list reaching only the good file reads"

  -- Every bad line is reported rather than the first, for Parun.Registry.index's
  -- reason: a report naming one offender at a time is read once per offender.
  Spec.it s "an unknown name is reported with its line, and every bad line is named"
    . withPool dataRoot "unknown"
    $ \registry -> do
      problems <- problemsOf s "unknown" registry "4 Goblin Piker\n2 Shivan Dragon\n4Bolt\n"
      Spec.assertEqWith
        s
        "the second line and the third, not the first"
        problems
        [ DeckList.NoSuchCard 2 (CardName.MkCardName (Text.pack "Shivan Dragon")),
          DeckList.Unreadable 3 (Text.pack "4Bolt")
        ]

  -- The rendered list is itself a deck list, which is what makes the output of
  -- `parun deck` something a person can hand back. A split card renders in the
  -- printed, spaced spelling, so the round trip is what pins that the parser
  -- accepts it (#679). A preparation card renders by its front face alone (CR
  -- 723.4).
  Spec.it s "a rendered deck parses back to the same deck"
    . withPool dataRoot "round-trip"
    $ \registry -> do
      deck <- deckOf s "round-trip" registry "4 Goblin Piker\n1 Blossom-Blessed Angel\n\nSideboard\n2 Wax // Wane\n"
      let text = DeckList.render registry Nothing deck
      Spec.assertBool s (Text.isInfixOf (Text.pack "2 Wax // Wane") text) ("the printed spelling: " <> show text)
      again <- deckOf s "round-trip-again" registry (Text.unpack text)
      Spec.assertEqWith s "the same deck" again deck
      Spec.assertBool s (Text.isInfixOf (Text.pack "1 Blossom-Blessed Angel\n") text) ("CR 723.4: the front name alone: " <> show text)

  -- A bad line costs the list its line, not its deck: the good lines still
  -- describe one, so a format can check it in the same report (#6396).
  Spec.it s "a list with a bad line still has the deck its good lines describe"
    . withPool dataRoot "partial"
    $ \registry -> do
      listed <- listedOf s registry "4 Goblin Piker\n2 Shivan Dragon\n"
      Spec.assertEqWith s "the bad line" (DeckList.problems listed) [DeckList.NoSuchCard 2 (CardName.MkCardName (Text.pack "Shivan Dragon"))]
      Spec.assertEqWith s "and the good one's deck" (entriesOf (Deck.cards (DeckList.deck listed))) [(Text.pack "Goblin Piker", 4)]

  Spec.it s "a format header names the list's format, and a rendered list writes it back"
    . withPool dataRoot "format"
    $ \registry -> do
      listed <- listedOf s registry "Format: Limited\n4 Goblin Piker\n"
      Spec.assertEqWith s "lowercased, as a format file is named" (DeckList.format listed) (Just (1, Text.pack "limited"))
      Spec.assertEqWith s "and no card is read from it" (DeckList.problems listed) []
      again <- listedOf s registry (Text.unpack (DeckList.render registry (Just (Text.pack "limited")) (DeckList.deck listed)))
      Spec.assertEqWith s "the same format" (fmap snd (DeckList.format again)) (Just (Text.pack "limited"))
      Spec.assertEqWith s "and the same deck" (DeckList.deck again) (DeckList.deck listed)

  Spec.it s "a second format header is a problem, and the first names the format"
    . withPool dataRoot "format-twice"
    $ \registry -> do
      listed <- listedOf s registry "Format: modern\nFormat: limited\nFormat:\n"
      Spec.assertEqWith s "the format" (DeckList.format listed) (Just (1, Text.pack "modern"))
      Spec.assertEqWith s "the problems" (DeckList.problems listed) [DeckList.HeaderRepeated 2 (Text.pack "format") (Text.pack "limited"), DeckList.Unreadable 3 (Text.pack "Format:")]

  -- The web client's lobby reads a list's format before any registry exists.
  Spec.it s "a list's format reads off its text alone, as parsing it reads it"
    . withPool dataRoot "format-text"
    $ \registry -> do
      let text = "4 Goblin Piker\nFormat:\nFormat: Commander\nFormat: modern\n"
      listed <- listedOf s registry text
      Spec.assertEqWith s "the first header naming one" (DeckList.formatOf (Text.pack text)) (Just (Text.pack "commander"))
      Spec.assertEqWith s "as parsing reads it" (DeckList.formatOf (Text.pack text)) (fmap snd (DeckList.format listed))
      Spec.assertEqWith s "none without a header" (DeckList.formatOf (Text.pack "4 Goblin Piker\n")) Nothing

  -- The web client names a deck by its header, not its file (#9506).
  Spec.it s "a list's name header names its deck as written, and is no card"
    . withPool dataRoot "name-header"
    $ \registry -> do
      let text = "Name: Kamahl's Temper\nFormat: modern\n4 Goblin Piker\n"
      listed <- listedOf s registry text
      Spec.assertEqWith s "no problem" (DeckList.problems listed) []
      Spec.assertEqWith s "the format still read" (DeckList.format listed) (Just (2, Text.pack "modern"))
      Spec.assertEqWith s "the name as written" (DeckList.nameOf (Text.pack text)) (Just (Text.pack "Kamahl's Temper"))
      Spec.assertEqWith s "none without a header" (DeckList.nameOf (Text.pack "4 Goblin Piker\n")) Nothing
      let renamed = DeckList.withName (Text.pack "Tiny <b>Bolt</b>\nagain") (Text.pack text)
      Spec.assertEqWith s "renamed, one line" (DeckList.nameOf renamed) (Just (Text.pack "Tiny <b>Bolt</b> again"))
      Spec.assertEqWith s "the old name dropped" (Foldable.length (filter (Text.isPrefixOf (Text.pack "Name:")) (Text.lines renamed))) 1
      Spec.assertEqWith s "blank keeps the list" (DeckList.withName (Text.pack "  ") (Text.pack text)) (Text.pack text)

  -- The format asked for is checked, but a header naming another is reported
  -- rather than silently overruled.
  Spec.it s "a format asked for that the header contradicts is a problem"
    . withPool dataRoot "format-asked"
    $ \registry -> do
      listed <- listedOf s registry "Format: modern\n4 Goblin Piker\n"
      let modern = Text.pack "modern"
          limited = Text.pack "limited"
      Spec.assertEqWith s "the header's own" (DeckList.formatFor Nothing listed) (Just modern, [])
      Spec.assertEqWith s "the same one asked for" (DeckList.formatFor (Just modern) listed) (Just modern, [])
      Spec.assertEqWith s "another asked for" (DeckList.formatFor (Just limited) listed) (Just limited, [DeckList.FormatDisagrees 1 modern limited])

  Spec.it s "every section's heading reads back as that section" $
    Spec.assertEqWith s "each its own" (fmap (DeckList.sectionNamed . DeckList.heading) DeckList.sections) (fmap Just DeckList.sections)

  -- Each of Parun.Types.Deck's fields beside the deck is a section, and a
  -- rendered list writes each back. Distinct counts and cards per section, so
  -- one section read into another's field cannot pass.
  Spec.it s "each section fills its field, and a rendered list writes it back"
    . withPool dataRoot "sections"
    $ \registry -> do
      deck <-
        deckOf s "sections" registry . unlines $
          [ "Deck",
            "4 Goblin Piker",
            "Sideboard",
            "2 Goblin Piker",
            "Companion",
            "1 Wax // Wane",
            "Commander",
            "1 Blossom-Blessed Angel",
            "Planar Deck",
            "3 Wane",
            "Scheme Deck",
            "5 Goblin Piker",
            "Conspiracies",
            "6 Goblin Piker",
            "Dungeons",
            "1 Goblin Piker",
            "Vanguard",
            "1 Wax"
          ]
      let named = S.nameOf . Printing.card
      Spec.assertEqWith s "the deck" (entriesOf (Deck.cards deck)) [(Text.pack "Goblin Piker", 4)]
      Spec.assertEqWith s "CR 702.139a: the companion in the sideboard" (entriesOf (Deck.sideboard deck)) [(Text.pack "Goblin Piker", 2), (Text.pack "Wax//Wane", 1)]
      Spec.assertEqWith s "the commander" (fmap named (Map.keys (Deck.commander deck))) [CardName.MkCardName (Text.pack "Blossom-Blessed Angel")]
      Spec.assertEqWith s "the side decks" (Map.map entriesOf (Deck.sideDecks deck)) (Map.fromList [(SideDeck.Planar, [(Text.pack "Wax//Wane", 3)]), (SideDeck.Scheme, [(Text.pack "Goblin Piker", 5)])])
      Spec.assertEqWith s "the conspiracies" (entriesOf (Deck.conspiracies deck)) [(Text.pack "Goblin Piker", 6)]
      Spec.assertEqWith s "the dungeons" (fmap named (Set.toList (Deck.dungeons deck))) [CardName.MkCardName (Text.pack "Goblin Piker")]
      Spec.assertEqWith s "the vanguard" (fmap named (Deck.vanguard deck)) (Just (CardName.MkCardName (Text.pack "Wax//Wane")))
      again <- deckOf s "sections-again" registry (Text.unpack (DeckList.render registry Nothing deck))
      Spec.assertEqWith s "the same deck" again deck

  -- CR 902.1: one vanguard card.
  Spec.it s "CR 902.1 a second vanguard is a problem"
    . withPool dataRoot "vanguard"
    $ \registry -> do
      problems <- problemsOf s "vanguard" registry "Vanguard\n1 Wax\n1 Goblin Piker\n2 Wax\n"
      Spec.assertEqWith s "the second line and the third" problems [DeckList.VanguardRepeated 3 (CardName.MkCardName (Text.pack "Goblin Piker")), DeckList.VanguardRepeated 4 (CardName.MkCardName (Text.pack "Wax"))]

  -- CR 718.1: two printings of one Attraction light different numbers, so a
  -- line names which by set code and collector number, as Arena exports it.
  Spec.it s "CR 718.1 a printing suffix brings that printing's lights, and a rendered list writes it back"
    . withPool dataRoot "printing"
    $ \registry -> do
      deck <- deckOf s "printing" registry "Attraction Deck\n2 Bumper Cars (UNF) 202a\n1 Bumper Cars (unf) 202f\n4 Goblin Piker (M10) 146\n"
      Spec.assertEqWith s "two printings, each lit as printed" (attractionLights deck) [(Set.fromList [2, 3, 6], 2), (Set.fromList [4, 5, 6], 1), (Set.empty, 4)]
      let text = DeckList.render registry Nothing deck
      Spec.assertBool s (Text.isInfixOf (Text.pack "1 Bumper Cars (UNF) 202f\n") text) ("the suffix: " <> show text)
      Spec.assertBool s (Text.isInfixOf (Text.pack "4 Goblin Piker\n") text) ("no suffix where nothing is lit: " <> show text)
      again <- deckOf s "printing-again" registry (Text.unpack text)
      Spec.assertEqWith s "the same deck" again deck

  -- The owner's reading on #4118: a bare name is some printing of the card,
  -- here the table's first by set code and collector number.
  Spec.it s "CR 718.1 a bare name is the card's first printing"
    . withPool dataRoot "bare-printing"
    $ \registry -> do
      deck <- deckOf s "bare-printing" registry "Attraction Deck\n1 Bumper Cars\n"
      Spec.assertEqWith s "202a's lights" (attractionLights deck) [(Set.fromList [2, 3, 6], 1)]

  Spec.it s "a suffix the table lacks, or printing another card, is a problem"
    . withPool dataRoot "bad-printing"
    $ \registry -> do
      problems <- problemsOf s "bad-printing" registry "1 Bumper Cars (UNF) 999\n1 Goblin Piker (UNF) 202a\n"
      Spec.assertEqWith s "each line" problems [DeckList.NoSuchPrinting 1 (Text.pack "UNF") (Text.pack "999"), DeckList.PrintingDisagrees 2 (CardName.MkCardName (Text.pack "Goblin Piker")) (Text.pack "UNF") (Text.pack "202a")]

  -- CR 123.2: a sticker sheet is named by name or slug, as a card is, and
  -- kept in the order written, by which a player's sheets are told apart
  -- (CR 123.3a); a rendered list writes that order back, a run of one sheet
  -- as a count.
  Spec.it s "CR 123.2 a Stickers section brings its sheets in order, and a rendered list writes it back"
    . withPool dataRoot "stickers"
    $ \registry -> do
      deck <- deckOf s "stickers" registry "4 Goblin Piker\n\nStickers\n2 Eldrazi Guacamole Tightrope\nslimy-burrito-illusion\n1 Eldrazi Guacamole Tightrope\n"
      let tightrope = Text.pack "Eldrazi Guacamole Tightrope"
      Spec.assertEqWith s "the sheets, in order" (fmap StickerSheet.name (Foldable.toList (Deck.stickerSheets deck))) [tightrope, tightrope, Text.pack "Slimy Burrito Illusion", tightrope]
      Spec.assertEqWith s "and the deck" (entriesOf (Deck.cards deck)) [(Text.pack "Goblin Piker", 4)]
      let text = DeckList.render registry Nothing deck
      Spec.assertBool s (Text.isInfixOf (Text.pack "\nStickers\n2 Eldrazi Guacamole Tightrope\n1 Slimy Burrito Illusion\n1 Eldrazi Guacamole Tightrope\n") text) ("in order: " <> show text)
      again <- deckOf s "stickers-again" registry (Text.unpack text)
      Spec.assertEqWith s "the same deck" again deck

  -- CR 905.2b: one number per copy noted for, in the order written, so a zero
  -- is kept and a repeated name appends rather than adds up; a rendered list
  -- writes each back on a line of its own.
  Spec.it s "CR 905.2b a Draft Notes section notes a number per line, and a rendered list writes it back"
    . withPool dataRoot "draft-notes"
    $ \registry -> do
      deck <- deckOf s "draft-notes" registry "4 Goblin Piker\n\nDraft Notes\n3 Goblin Piker\n0 Goblin Piker\n"
      Spec.assertEqWith s "the notes, in order" (Deck.draftNotes deck) (Map.singleton (CardName.MkCardName (Text.pack "Goblin Piker")) (Seq.fromList [DraftNote.Number 3, DraftNote.Number 0]))
      Spec.assertEqWith s "and the deck" (entriesOf (Deck.cards deck)) [(Text.pack "Goblin Piker", 4)]
      let text = DeckList.render registry Nothing deck
      Spec.assertBool s (Text.isInfixOf (Text.pack "\nDraft Notes\n3 Goblin Piker\n0 Goblin Piker\n") text) ("in order: " <> show text)
      again <- deckOf s "draft-notes-again" registry (Text.unpack text)
      Spec.assertEqWith s "the same deck" again deck

  -- CR 607.2n: the cards exiled before the game are a section per name of
  -- the cards they were exiled with, and a rendered list writes it back.
  Spec.it s "CR 607.2n an Exiled with section exiles its cards with cards of the name, and a rendered list writes it back"
    . withPool dataRoot "exiled-with"
    $ \registry -> do
      deck <- deckOf s "exiled-with" registry "4 Goblin Piker\n\nExiled with Goblin Piker\n2 Wax // Wane\n\nSideboard\n1 Goblin Piker\n"
      let named = CardName.MkCardName . Text.pack
      Spec.assertEqWith s "the exiled cards, by name" (fmap entriesOf (Deck.exiledBeforeGame deck)) (Map.singleton (named "Goblin Piker") [(Text.pack "Wax//Wane", 2)])
      Spec.assertEqWith s "and the deck" (entriesOf (Deck.cards deck)) [(Text.pack "Goblin Piker", 4)]
      Spec.assertEqWith s "and the sideboard after it" (entriesOf (Deck.sideboard deck)) [(Text.pack "Goblin Piker", 1)]
      let text = DeckList.render registry Nothing deck
      Spec.assertBool s (Text.isInfixOf (Text.pack "\nExiled with Goblin Piker\n2 Wax // Wane\n") text) ("its own section: " <> show text)
      again <- deckOf s "exiled-with-again" registry (Text.unpack text)
      Spec.assertEqWith s "the same deck" again deck

  -- Memory Bank, which the pool here lacks: any card may be written there.
  Spec.it s "a Banked section banks its cards, outside the deck, and a rendered list writes it back"
    . withPool dataRoot "banked"
    $ \registry -> do
      deck <- deckOf s "banked" registry "4 Goblin Piker\n\nBanked\n2 Wax // Wane\n"
      Spec.assertEqWith s "banked" (entriesOf (Deck.banked deck)) [(Text.pack "Wax//Wane", 2)]
      Spec.assertEqWith s "and the deck" (entriesOf (Deck.cards deck)) [(Text.pack "Goblin Piker", 4)]
      again <- deckOf s "banked-again" registry (Text.unpack (DeckList.render registry Nothing deck))
      Spec.assertEqWith s "the same deck" again deck

  -- CR 905.2b: a note that is no number is braced after the card's name, one
  -- kind each, a noted name resolved as a card's is; a rendered list writes
  -- one note a line, in order, and reads back the same.
  Spec.it s "CR 905.2b a Draft Notes section notes colours, names, creature types and players, and a rendered list writes them back"
    . withPool dataRoot "draft-notes-braced"
    $ \registry -> do
      deck <- deckOf s "draft-notes-braced" registry "Draft Notes\nRegicide {color: r} {color: U}\nRegicide {color: B}\nSmuggler Captain {name: goblin piker}\nPaliano Vanguard {type: goblin}\nCogwork Tracker {player: 2}\nAnimus of Predation {removed: goblin piker}\n"
      let named = CardName.MkCardName . Text.pack
      Spec.assertEqWith
        s
        "the notes, in order"
        (Deck.draftNotes deck)
        ( Map.fromList
            [ (named "Animus of Predation", Seq.singleton (DraftNote.Removed (named "Goblin Piker") Set.empty)),
              (named "Regicide", Seq.fromList [DraftNote.Color Color.Red, DraftNote.Color Color.Blue, DraftNote.Color Color.Black]),
              (named "Smuggler Captain", Seq.singleton (DraftNote.Name (named "Goblin Piker"))),
              (named "Paliano Vanguard", Seq.singleton (DraftNote.CreatureType (Subtype.Listed ListedSubtype.Goblin))),
              (named "Cogwork Tracker", Seq.singleton (DraftNote.Player (PlayerId.MkPlayerId 1)))
            ]
        )
      let text = DeckList.render registry Nothing deck
      Spec.assertBool s (Text.isInfixOf (Text.pack "\nDraft Notes\nAnimus of Predation {removed: Goblin Piker}\nCogwork Tracker {player: 2}\nPaliano Vanguard {type: Goblin}\nRegicide {color: R}\nRegicide {color: U}\nRegicide {color: B}\nSmuggler Captain {name: Goblin Piker}\n") text) ("one a line: " <> show text)
      again <- deckOf s "draft-notes-braced-again" registry (Text.unpack text)
      Spec.assertEqWith s "the same deck" again deck

  -- Each kind takes its own values, so a word no kind names, a colour no
  -- mana symbol writes, a name no card has, a word no creature type is and a
  -- seat before the first are each a problem.
  Spec.it s "CR 905.2b a braced note of no kind, or a value its kind does not take, is a problem"
    . withPool dataRoot "bad-draft-notes-braced"
    $ \registry -> do
      problems <- problemsOf s "bad-draft-notes-braced" registry "Draft Notes\nRegicide {hue: R}\nRegicide {color: X}\nSmuggler Captain {name: Goblin Pikr}\nPaliano Vanguard {type: Forest}\nCogwork Tracker {player: 0}\n"
      Spec.assertEqWith
        s
        "each line"
        problems
        [ DeckList.BadNote 2 (Text.pack "hue: R"),
          DeckList.BadNote 3 (Text.pack "color: X"),
          DeckList.NoSuchCard 4 (CardName.MkCardName (Text.pack "Goblin Pikr")),
          DeckList.BadNote 5 (Text.pack "type: Forest"),
          DeckList.BadNote 6 (Text.pack "player: 0")
        ]

  Spec.it s "offers the nearest name to one no card has, ignoring case, and none too far" $ do
    let names = fmap (CardName.MkCardName . Text.pack) ["Goblin Piker", "Goblin Guide", "Shock"]
        near = fmap CardName.unwrap . DeckList.nearest names . CardName.MkCardName . Text.pack
    Spec.assertEqWith s "near" (near "goblin pikr", near "Shok", near "Gobbo Guy") (Just (Text.pack "Goblin Piker"), Just (Text.pack "Shock"), Nothing)
    Spec.assertEqWith s "worded" (DeckList.explain (const (Just (CardName.MkCardName (Text.pack "Shock")))) (DeckList.NoSuchCard 2 (CardName.MkCardName (Text.pack "Shok")))) (Text.pack "line 2: no card is named Shok; did you mean Shock?")

  -- A note is a number, so a bare name says none; it is for a card, so a name
  -- no card has is a problem.
  Spec.it s "CR 905.2b a note without a number, or for no card, is a problem"
    . withPool dataRoot "bad-draft-notes"
    $ \registry -> do
      problems <- problemsOf s "bad-draft-notes" registry "Draft Notes\nGoblin Piker\n2 Goblin Pikr\n"
      Spec.assertEqWith s "each line" problems [DeckList.Unreadable 2 (Text.pack "Goblin Piker"), DeckList.NoSuchCard 3 (CardName.MkCardName (Text.pack "Goblin Pikr"))]

  -- A sheet is not a card and a card is not a sheet, so each section reads only
  -- its own names; a sheet has one printing, so a suffix is part of the name.
  Spec.it s "CR 123.2 a name no sheet has is a problem, and a sheet is no card"
    . withPool dataRoot "bad-stickers"
    $ \registry -> do
      problems <- problemsOf s "bad-stickers" registry "1 Slimy Burrito Illusion\nStickers\n1 Goblin Piker\n1 Slimy Burrito Illusion (SUNF) 3\n"
      Spec.assertEqWith
        s
        "each line"
        problems
        [ DeckList.NoSuchCard 1 (CardName.MkCardName (Text.pack "Slimy Burrito Illusion")),
          DeckList.NoSuchStickerSheet 3 (Text.pack "Goblin Piker"),
          DeckList.NoSuchStickerSheet 4 (Text.pack "Slimy Burrito Illusion (SUNF) 3")
        ]

  -- CR 207.5: each copy's circled pair is an annotation after the name, so
  -- two copies circling different pairs are two printings on two lines, and
  -- a rendered list writes each pair back.
  Spec.it s "CR 207.5 an annotation circles each copy's colours, and a rendered list writes it back"
    . withPool dataRoot "circled"
    $ \registry -> do
      deck <- deckOf s "circled" registry "1 Cryptic Spires {circled: W U}\n2 Cryptic Spires {circled: r b}\n"
      Spec.assertEqWith s "two printings, each circling its pair" (List.sort (fmap (Bifunctor.first Printing.circled) (Map.toList (Deck.cards deck)))) [(Set.fromList [Color.White, Color.Blue], 1), (Set.fromList [Color.Black, Color.Red], 2)]
      let text = DeckList.render registry Nothing deck
      Spec.assertEqWith s "one line each" text (Text.pack "2 Cryptic Spires {circled: B R}\n1 Cryptic Spires {circled: W U}\n")
      again <- deckOf s "circled-again" registry (Text.unpack text)
      Spec.assertEqWith s "the same deck" again deck

  -- CR 903.4b: The Prismatic Piper's colour is chosen as its deck's commander.
  Spec.it s "CR 903.4b an annotation chooses a commander's colour, and a rendered list writes it back"
    . withPool dataRoot "chosen"
    $ \registry -> do
      deck <- deckOf s "chosen" registry "4 Goblin Piker\n\nCommander\nThe Prismatic Piper {color: g}\n"
      Spec.assertEqWith s "chosen green" (fmap Printing.chosenColor (Map.keys (Deck.commander deck))) [Just Color.Green]
      let text = DeckList.render registry Nothing deck
      Spec.assertBool s (Text.isInfixOf (Text.pack "\nCommander\n1 The Prismatic Piper {color: G}\n") text) ("the choice: " <> show text)
      again <- deckOf s "chosen-again" registry (Text.unpack text)
      Spec.assertEqWith s "the same deck" again deck

  Spec.it s "an annotation chooses The Generational Historian's year as its deck's commander, and a rendered list writes it back"
    . withPool dataRoot "year"
    $ \registry -> do
      deck <- deckOf s "year" registry "4 Goblin Piker\n\nCommander\nThe Generational Historian {year: 1994}\n"
      Spec.assertEqWith s "1994" (fmap Printing.chosenYear (Map.keys (Deck.commander deck))) [Just 1994]
      let text = DeckList.render registry Nothing deck
      Spec.assertBool s (Text.isInfixOf (Text.pack "\nCommander\n1 The Generational Historian {year: 1994}\n") text) ("the choice: " <> show text)
      again <- deckOf s "year-again" registry (Text.unpack text)
      Spec.assertEqWith s "the same deck" again deck
      problems <- problemsOf s "bad-year" registry "1 The Generational Historian {year: 1994}\n1 The Generational Historian\n1 Goblin Piker {year: 1994}\nCommander\n1 The Generational Historian\n1 The Generational Historian {year: soon}\n1 The Generational Historian {year: 1993 1994}\n"
      let named = CardName.MkCardName . Text.pack
      Spec.assertEqWith
        s
        "each line"
        problems
        [ DeckList.ChoiceNotMade 1 (named "The Generational Historian") DeckList.CommanderYear,
          DeckList.ChoiceNotMade 3 (named "Goblin Piker") DeckList.CommanderYear,
          DeckList.ChoiceMissing 5 (named "The Generational Historian") DeckList.CommanderYear,
          DeckList.BadAnnotation 6 (Text.pack "year: soon"),
          DeckList.BadAnnotation 7 (Text.pack "year: 1993 1994")
        ]

  -- CR 903.13e: two of one commander, the same printing twice.
  Spec.it s "CR 903.13e a Commander section keeps its count, and a rendered list writes it back"
    . withPool dataRoot "chosen"
    $ \registry -> do
      deck <- deckOf s "two-pipers" registry "4 Goblin Piker\n\nCommander\n2 The Prismatic Piper {color: r}\n"
      Spec.assertEqWith s "two red Pipers" (Map.toList (Map.mapKeys Printing.chosenColor (Deck.commander deck))) [(Just Color.Red, 2)]
      let text = DeckList.render registry Nothing deck
      Spec.assertBool s (Text.isInfixOf (Text.pack "\nCommander\n2 The Prismatic Piper {color: R}\n") text) ("the count: " <> show text)
      again <- deckOf s "two-pipers-again" registry (Text.unpack text)
      Spec.assertEqWith s "the same deck" again deck

  -- One closed set of choices, each taking as many colours as its rule says,
  -- recorded once for a card that makes it there and never for one that does
  -- not: The Prismatic Piper outside the Commander section chooses nothing.
  Spec.it s "CR 207.5 an annotation no card's choice reads, or a choice left out, is a problem"
    . withPool dataRoot "bad-annotation"
    $ \registry -> do
      problems <- problemsOf s "bad-annotation" registry "1 Cryptic Spires {flavor: W U}\n1 Cryptic Spires {circled: W}\n1 Cryptic Spires {circled: W W}\n1 Cryptic Spires {circled: W X}\n1 Goblin Piker {circled: W U}\n1 The Prismatic Piper {color: G}\n1 The Prismatic Piper\n1 Cryptic Spires\n1 Cryptic Spires {circled: W U} {circled: B R}\nCommander\n1 The Prismatic Piper\n"
      let named = CardName.MkCardName . Text.pack
      Spec.assertEqWith
        s
        "each line"
        problems
        [ DeckList.BadAnnotation 1 (Text.pack "flavor: W U"),
          DeckList.BadAnnotation 2 (Text.pack "circled: W"),
          DeckList.BadAnnotation 3 (Text.pack "circled: W W"),
          DeckList.BadAnnotation 4 (Text.pack "circled: W X"),
          DeckList.ChoiceNotMade 5 (named "Goblin Piker") DeckList.CircledColors,
          DeckList.ChoiceNotMade 6 (named "The Prismatic Piper") DeckList.CommanderColor,
          DeckList.ChoiceMissing 8 (named "Cryptic Spires") DeckList.CircledColors,
          DeckList.ChoiceRepeated 9 (named "Cryptic Spires") DeckList.CircledColors,
          DeckList.ChoiceMissing 11 (named "The Prismatic Piper") DeckList.CommanderColor
        ]

  -- One card circles one colour (Unknown Event Shores), and an annotation
  -- holds as many as its card says.
  Spec.it s "CR 207.5 Unknown Event Shores circles one colour, never two"
    . withPool dataRoot "one-circled"
    $ \registry -> do
      deck <- deckOf s "one-circled" registry "1 Unknown Event Shores {circled: u}\n"
      Spec.assertEqWith s "blue" (fmap Printing.circled (Map.keys (Deck.cards deck))) [Set.singleton Color.Blue]
      problems <- problemsOf s "two-circled" registry "1 Unknown Event Shores {circled: W U}\n"
      Spec.assertEqWith s "two refused" problems [DeckList.BadAnnotation 1 (Text.pack "circled: W U")]

  Spec.it s "a number chosen for Common Curve Filler is its mana cost, power and toughness, and a rendered list writes it back"
    . withPool dataRoot "numbered"
    $ \registry -> do
      deck <- deckOf s "numbered" registry "1 Common Curve Filler {options: 4}\n2 Common Curve Filler {options: 7}\n"
      Spec.assertEqWith s "each its own" (List.sort (fmap (Bifunctor.first stats) (Map.toList (Deck.cards deck)))) [((Just [ManaSymbol.Generic 4], Just 4, Just 4), 1), ((Just [ManaSymbol.Generic 7], Just 7, Just 7), 2)]
      let text = DeckList.render registry Nothing deck
      Spec.assertEqWith s "one line each" text (Text.pack "1 Common Curve Filler {options: 4}\n2 Common Curve Filler {options: 7}\n")
      again <- deckOf s "numbered-again" registry (Text.unpack text)
      Spec.assertEqWith s "the same deck" again deck

  -- Built Bear's rulings: 0 or 1 points leave {1}{G}, 2 or 3 make it {2}{G}, 4
  -- or 5 {3}{G}; +1/+1 makes it 3/3, and +0/+2 beside it 3/5.
  Spec.it s "Built Bear's circled options change its printed cost and size, as its rulings count the points"
    . withPool dataRoot "legacy"
    $ \registry -> do
      let green n = Just [ManaSymbol.Generic n, ManaSymbol.OfType (ManaType.Colored Color.Green)]
          built note = do
            deck <- deckOf s "legacy" registry ("1 Built Bear" <> note <> "\n")
            Spec.assertEqWith s ("written back" <> note) (DeckList.render registry Nothing deck) (Text.pack ("1 Built Bear" <> note <> "\n"))
            pure (fmap stats (Map.keys (Deck.cards deck)))
          is note expected = built note >>= \found -> Spec.assertEqWith s ("Built Bear" <> note) found [expected]
      is "" (green 1, Just 2, Just 2)
      is " {options: ward}" (green 1, Just 2, Just 2)
      is " {options: mana}" (green 2, Just 2, Just 2)
      is " {options: +1/+1}" (green 2, Just 3, Just 3)
      is " {options: draw}" (green 3, Just 2, Just 2)
      is " {options: draw flash}" (green 3, Just 2, Just 2)
      is " {options: +0/+2 +1/+1}" (green 4, Just 3, Just 5)
      problems <- problemsOf s "bad-legacy" registry "1 Built Bear {options: flying}\n1 Built Bear {options: ward ward}\n1 Goblin Piker {options: ward}\n1 Common Curve Filler\n1 Common Curve Filler {options: 3 4}\n1 Common Curve Filler {options: 10}\n"
      let named = CardName.MkCardName . Text.pack
      Spec.assertEqWith
        s
        "each line"
        problems
        [ DeckList.BadAnnotation 1 (Text.pack "options: flying"),
          DeckList.BadAnnotation 2 (Text.pack "options: ward ward"),
          DeckList.ChoiceNotMade 3 (named "Goblin Piker") DeckList.DeckOptions,
          DeckList.ChoiceMissing 4 (named "Common Curve Filler") DeckList.DeckOptions,
          DeckList.BadAnnotation 5 (Text.pack "options: 3 4"),
          DeckList.BadAnnotation 6 (Text.pack "options: 10")
        ]

  Spec.it s "a faction is chosen for The Faction Dragon as a commander alone, and a keyword or ability word for every Inspirational Antelope"
    . withPool dataRoot "named-abilities"
    $ \registry -> do
      let list = "Deck\n1 The Faction Dragon\n1 Inspirational Antelope {options: first-strike}\n1 Inspirational Antelope {options: landfall}\n\nCommander\n1 The Faction Dragon {options: temur}\n"
      deck <- deckOf s "named-abilities" registry list
      Spec.assertEqWith s "{G}{U}{R}" (fmap stats (Map.keys (Deck.commander deck))) [(Just (fmap (ManaSymbol.OfType . ManaType.Colored) [Color.Green, Color.Blue, Color.Red]), Just 4, Just 3)]
      problems <- problemsOf s "no-named-abilities" registry "Deck\n1 The Faction Dragon {options: temur}\n1 Inspirational Antelope\n1 Inspirational Antelope {options: destroy}\n\nCommander\n1 The Faction Dragon\n"
      let named = CardName.MkCardName . Text.pack
      Spec.assertEqWith
        s
        "each line"
        problems
        [ DeckList.ChoiceNotMade 2 (named "The Faction Dragon") DeckList.DeckOptions,
          DeckList.ChoiceMissing 3 (named "Inspirational Antelope") DeckList.DeckOptions,
          DeckList.BadAnnotation 4 (Text.pack "options: destroy"),
          DeckList.ChoiceMissing 7 (named "The Faction Dragon") DeckList.DeckOptions
        ]

  Spec.it s "a card renamed as its deck was built is listed by its own name, with what was chosen and the name given it"
    . withPool dataRoot "renamed"
    $ \registry -> do
      let list = "1 Awoken Nephilim {options: witch-maw}\n3 Your Favorite Missing Character {options: blue elf red surveil time-lord} {name: Bob: the 2nd}\n"
      deck <- deckOf s "renamed" registry list
      Spec.assertEqWith s "named" (List.sort (fmap (Text.unpack . CardName.unwrap . Face.name . NonEmpty.head . Card.faces . Printing.card) (Map.keys (Deck.cards deck)))) ["Bob: the 2nd", "Witch-Maw Nephilim"]
      Spec.assertEqWith s "written back" (DeckList.render registry Nothing deck) (Text.pack list)
      problems <- problemsOf s "misnamed" registry "1 Your Favorite Missing Character {options: blue red surveil}\n1 Your Favorite Missing Character {options: blue red white surveil} {name: Bob}\n1 Your Favorite Missing Character {options: blue red} {name: Bob}\n1 Your Favorite Missing Character {options: bear blue cat dog elf red surveil} {name: Bob}\n1 Goblin Piker {name: Bob}\n"
      let named = CardName.MkCardName . Text.pack
      Spec.assertEqWith
        s
        "each line"
        problems
        [ DeckList.ChoiceMissing 1 (named "Your Favorite Missing Character") DeckList.NewName,
          DeckList.BadAnnotation 2 (Text.pack "options: blue red white surveil"),
          DeckList.BadAnnotation 3 (Text.pack "options: blue red"),
          DeckList.BadAnnotation 4 (Text.pack "options: bear blue cat dog elf red surveil"),
          DeckList.ChoiceNotMade 5 (named "Goblin Piker") DeckList.NewName
        ]

  -- A printing suffix comes before the annotation, as an export writes it.
  Spec.it s "an annotation follows a printing suffix"
    . withPool dataRoot "suffix-annotation"
    $ \registry -> do
      problems <- problemsOf s "suffix-annotation" registry "1 Goblin Piker (M10) 146 {circled: W U}\n"
      Spec.assertEqWith s "the suffix read, the annotation refused" problems [DeckList.ChoiceNotMade 1 (CardName.MkCardName (Text.pack "Goblin Piker")) DeckList.CircledColors]

-- A printing's mana cost, power and toughness, as printed.
stats :: Printing.Printing -> (Maybe [ManaSymbol.ManaSymbol], Maybe Integer, Maybe Integer)
stats printing =
  let face = NonEmpty.head (Card.faces (Printing.card printing))
      literal quantity = case quantity of
        Quantity.Literal n -> Just n
        _ -> Nothing
   in (fmap ManaCost.unwrap (Face.manaCost face), Face.power face >>= literal . Power.unwrap, Face.toughness face >>= literal . Toughness.unwrap)
