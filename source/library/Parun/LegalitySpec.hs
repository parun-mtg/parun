{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Legality, the shipped formats and legality table, and the
-- refusal `parun play` and `parun match` make through Parun.Play.Command,
-- and the format they start the game under.
module Parun.LegalitySpec where

import qualified Data.ByteString as ByteString
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Text.Encoding as Encoding
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.DeckOption as DeckOption
import qualified Parun.Legality as Legality
import qualified Parun.Play.Command as Command
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.StickerSheets as StickerSheets
import qualified Parun.Support as S
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.DraftBooster as DraftBooster
import qualified Parun.Types.Format as Format
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.Legality as Legality.Type
import qualified Parun.Types.LegalityTable as LegalityTable
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.RuleFamily as RuleFamily
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.StickerSheet as StickerSheet
import qualified Parun.Types.Violation as Violation

-- A deck and a sideboard, each as (name, count) pairs.
deckOf :: (Stack.HasCallStack) => Spec.Spec IO n -> Registry.Registry IO -> [(String, Natural.Natural)] -> [(String, Natural.Natural)] -> IO Deck.Deck
deckOf s registry main side = do
  let section :: (Stack.HasCallStack, Num a) => [(String, a)] -> IO (Map.Map Printing.Printing a)
      section entries = fmap (Map.fromListWith (+)) (traverse (\(name, count) -> fmap (\p -> (p, count)) (S.printingOf s registry name)) entries)
  cards <- section main
  sideboard <- section side
  pure (Deck.fromCards cards) {Deck.sideboard = sideboard}

-- The violations a deck raises under a rule family with no pool, in a game
-- not for ante.
violations :: (Stack.HasCallStack) => Spec.Spec IO n -> Registry.Registry IO -> RuleFamily.RuleFamily -> [(String, Natural.Natural)] -> [(String, Natural.Natural)] -> IO [Violation.Violation]
violations s registry family = violationsIn s registry GameSettings.plain (Format.MkFormat family Nothing Set.empty) LegalityTable.empty

violationsIn :: (Stack.HasCallStack) => Spec.Spec IO n -> Registry.Registry IO -> GameSettings.GameSettings -> Format.Format -> LegalityTable.LegalityTable -> [(String, Natural.Natural)] -> [(String, Natural.Natural)] -> IO [Violation.Violation]
violationsIn s registry settings format table main side = fmap (Legality.check table settings format Nothing) (deckOf s registry main side)

-- The violations a deck raises under a rule family beside these conspiracies.
beside :: (Stack.HasCallStack) => Spec.Spec IO n -> Registry.Registry IO -> RuleFamily.RuleFamily -> [(String, Natural.Natural)] -> [(String, Natural.Natural)] -> IO [Violation.Violation]
beside s registry family main conspiring = do
  deck <- deckOf s registry main conspiring
  pure (Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat family Nothing Set.empty) Nothing deck {Deck.sideboard = Map.empty, Deck.conspiracies = Deck.sideboard deck})

-- The violations a deck list raises under a rule family, its lines given, which
-- may name printings.
fromList :: (Stack.HasCallStack) => Spec.Spec IO n -> Registry.Registry IO -> RuleFamily.RuleFamily -> [String] -> IO [Violation.Violation]
fromList s registry family entries = do
  parsed <- DeckList.parse registry (Text.unlines (fmap Text.pack entries)) >>= either (S.brokenCorpus s) pure
  pure (Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat family Nothing Set.empty) Nothing (DeckList.deck parsed))

-- The violations a deck raises in a shipped format, by name, in a game not
-- for ante.
violationsNamed :: (Stack.HasCallStack) => (Text.Text -> IO (Either Text.Text Legality.Checker)) -> Spec.Spec IO n -> Registry.Registry IO -> String -> [(String, Natural.Natural)] -> [(String, Natural.Natural)] -> IO [Violation.Violation]
violationsNamed checkerNamed s registry name main side = do
  checker <- checkerNamed (Text.pack name)
  deck <- deckOf s registry main side
  either (Spec.assertFailure s . Text.unpack) (\known -> pure (known GameSettings.plain Nothing deck)) checker

-- A deck and a sideboard led by the commanders named.
ledBy :: (Stack.HasCallStack) => Spec.Spec IO n -> Registry.Registry IO -> [String] -> [(String, Natural.Natural)] -> [(String, Natural.Natural)] -> IO Deck.Deck
ledBy s registry commanders main side = do
  deck <- deckOf s registry main side
  named <- traverse (S.printingOf s registry) commanders
  pure deck {Deck.commander = Map.fromListWith (+) (fmap (\printing -> (printing, 1)) named)}

-- The violations a deck led by the commanders named raises under a rule
-- family with no pool, in a game whose settings say nothing of Brawl.
ledViolations :: (Stack.HasCallStack) => Spec.Spec IO n -> Registry.Registry IO -> RuleFamily.RuleFamily -> [String] -> [(String, Natural.Natural)] -> [(String, Natural.Natural)] -> IO [Violation.Violation]
ledViolations s registry family commanders main side = fmap (Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat family Nothing Set.empty) Nothing) (ledBy s registry commanders main side)

-- The violations a deck led by the commanders named raises in a shipped
-- format, by name, in a game whose settings say nothing of Brawl.
ledViolationsNamed :: (Stack.HasCallStack) => (Text.Text -> IO (Either Text.Text Legality.Checker)) -> Spec.Spec IO n -> Registry.Registry IO -> String -> [String] -> [(String, Natural.Natural)] -> [(String, Natural.Natural)] -> IO [Violation.Violation]
ledViolationsNamed checkerNamed s registry name commanders main side = do
  checker <- checkerNamed (Text.pack name)
  deck <- ledBy s registry commanders main side
  either (Spec.assertFailure s . Text.unpack) (\known -> pure (known GameSettings.plain Nothing deck)) checker

-- The shipped formats' names.
shippedNames :: DataRoot.DataRoot -> IO [Text.Text]
shippedNames dataRoot = do
  let root = Legality.formatsRoot dataRoot
  fmap (fmap Text.pack . Maybe.mapMaybe (fmap reverse . List.stripPrefix (reverse ".json") . reverse)) (Directory.listDirectory root)

nameOf :: String -> CardName.CardName
nameOf = CardName.MkCardName . Text.pack

-- The committed sticker sheets, in collector-number order.
committedSheets :: (Stack.HasCallStack) => DataRoot.DataRoot -> Spec.Spec IO n -> IO [StickerSheet.StickerSheet]
committedSheets dataRoot s = do
  let root = StickerSheets.rootIn dataRoot
  loaded <- StickerSheets.loadRoot root
  sheets <- traverse (either (Spec.assertFailure s . Text.unpack) pure . snd) loaded
  pure (List.sortOn StickerSheet.number sheets)

-- The violations a deck bringing these sheets raises under a rule family with
-- no pool, in a game not for ante.
withSheets :: (Stack.HasCallStack) => Spec.Spec IO n -> Registry.Registry IO -> RuleFamily.RuleFamily -> [(String, Natural.Natural)] -> [StickerSheet.StickerSheet] -> IO [Violation.Violation]
withSheets s registry family main sheets = do
  deck <- deckOf s registry main []
  pure (Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat family Nothing Set.empty) Nothing deck {Deck.stickerSheets = Seq.fromList sheets})

-- The violations a deck bringing these supplementary decks and this vanguard
-- raises under a rule family with no pool, in a game with these settings.
withSideDecks :: (Stack.HasCallStack) => Spec.Spec IO n -> Registry.Registry IO -> RuleFamily.RuleFamily -> GameSettings.GameSettings -> Deck.Deck -> [(SideDeck.SideDeck, [(String, Natural.Natural)])] -> Maybe String -> IO [Violation.Violation]
withSideDecks s registry family settings deck piles vanguard = fmap (Legality.check LegalityTable.empty settings (Format.MkFormat family Nothing Set.empty) Nothing) (supplied s registry deck piles vanguard)

-- A deck bringing the supplementary decks and the vanguard named.
supplied :: (Stack.HasCallStack) => Spec.Spec IO n -> Registry.Registry IO -> Deck.Deck -> [(SideDeck.SideDeck, [(String, Natural.Natural)])] -> Maybe String -> IO Deck.Deck
supplied s registry deck piles vanguard = do
  let section :: (Stack.HasCallStack, Num a) => [(String, a)] -> IO (Map.Map Printing.Printing a)
      section entries = fmap (Map.fromListWith (+)) (traverse (\(name, count) -> fmap (\p -> (p, count)) (S.printingOf s registry name)) entries)
  held <- traverse (traverse section) piles
  brought <- traverse (S.printingOf s registry) vanguard
  pure deck {Deck.sideDecks = Map.fromList held, Deck.vanguard = brought}

-- Ten planes of different names.
tenPlanes :: [(String, Natural.Natural)]
tenPlanes = fmap (\name -> (name, 1)) ["Academy at Tolaria West", "Agyrem", "Akoum", "Astral Arena", "Celestine Reef", "Eloren Wilds", "Fields of Summer", "Naya", "Orzhova", "Panopticon"]

-- Ten planes of different names, none of tenPlanes'.
otherTen :: [(String, Natural.Natural)]
otherTen = fmap (\name -> (name, 1)) ["Inys Haen", "Prime Minister's Cabinet Room", "Raiders' Allegiance", "Sanctum of Serra", "Strixhaven", "Tazeem", "The Caldaia", "The Dining Car", "The Lux Foundation Library", "The Moonbase"]

copies :: String -> Natural.Natural -> Violation.Violation
copies name count = Violation.TooManyCopies Nothing (CardName.MkCardName (Text.pack name)) count 4

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> DataRoot.DataRoot -> Registry.Registry IO -> Registry.Registry Identity.Identity -> (Text.Text -> IO (Either Text.Text Legality.Checker)) -> n ()
spec s dataRoot registry reference checkerNamed = Spec.describe s "Parun.Legality" $ do
  -- Abundance's legalities do not decode, which costs Shock's nothing.
  Spec.it s "a bundled table decodes each card's legalities apart" $ do
    let bundle = Text.pack "Abundance\0{oh no\0Shock\0{\"modern\":\"Legal\"}\0"
    table <- S.withCorpusDir "legalities" [("legalities.bundle", bundle)] $ \root -> do
      table <- Registry.loadLegalityBundle (Registry.legalityBundlePath (DataRoot.MkDataRoot root))
      table <$ Spec.assertEqWith s "the cards named" (Map.keys (LegalityTable.cards table)) (fmap Text.pack ["Abundance", "Shock"])
    Spec.assertEqWith s "Shock's" (Map.lookup (Text.pack "Shock") (LegalityTable.cards table)) (Just (Map.singleton (Text.pack "modern") Legality.Type.Legal))

  Spec.it s "CR 100.2a: five Grizzly Bears in a constructed deck are one too many" $ do
    found <- violations s registry RuleFamily.Constructed [("Grizzly Bears", 5), ("Mountain", 55)] []
    Spec.assertEqWith s "violations" found [copies "Grizzly Bears" 5]

  -- A misspelt name does not keep the rest of the list from being checked:
  -- both are reported together (#6396).
  Spec.it s "CR 100.2a: a list with a bad line still has its five Grizzly Bears counted" $ do
    let text = "5 Grizzly Bears\n55 Mountain\n1 Lightnin Bolt\n"
    listed <- DeckList.parse registry (Text.pack text) >>= either (S.brokenCorpus s) pure
    (format, reported) <- Legality.report (Legality.named dataRoot) GameSettings.plain (Just (Text.pack "constructed")) Nothing listed
    Spec.assertEqWith s "the format" format (Just (Text.pack "constructed"))
    Spec.assertEqWith s "the bad line, then the violation" reported [DeckList.explain (const Nothing) (DeckList.NoSuchCard 3 (nameOf "Lightnin Bolt")), Legality.explain (copies "Grizzly Bears" 5)]
    headed <- DeckList.parse registry (Text.pack ("Format: limited\n" <> text)) >>= either (S.brokenCorpus s) pure
    (headerFormat, headerReported) <- Legality.report (Legality.named dataRoot) GameSettings.plain Nothing Nothing headed
    Spec.assertEqWith s "the header's format" headerFormat (Just (Text.pack "limited"))
    Spec.assertEqWith s "under which five are legal" headerReported [DeckList.explain (const Nothing) (DeckList.NoSuchCard 4 (nameOf "Lightnin Bolt"))]

  Spec.it s "CR 100.2a: assess returns a constructed deck's five Lightning Bolts as a violation" $ do
    listed <- DeckList.parse registry (Text.pack "5 Lightning Bolt\n55 Mountain\n") >>= either (S.brokenCorpus s) pure
    (_, lines', found) <- Legality.assess checkerNamed GameSettings.plain (Just (Text.pack "constructed")) Nothing listed
    Spec.assertEqWith s "the lines and violations" (lines', found) ([], [copies "Lightning Bolt" 5])

  Spec.it s "assess says a header naming no shipped format, with no violations" $ do
    listed <- DeckList.parse registry (Text.pack "Format: nonsense\n5 Lightning Bolt\n") >>= either (S.brokenCorpus s) pure
    (_, lines', found) <- Legality.assess checkerNamed GameSettings.plain Nothing Nothing listed
    Spec.assertEqWith s "the lines and violations" (lines', found) ([Text.pack "not a format: nonsense"], [])

  Spec.it s "namedCard names the card of too many copies, and none for too few cards" $ do
    Spec.assertEqWith s "the cards" (fmap Legality.namedCard [copies "Grizzly Bears" 5, Violation.TooFewCards Nothing 59 60]) [Just (nameOf "Grizzly Bears"), Nothing]

  Spec.it s "shippedFormats lists every format file by name, in order" $ do
    named <- Legality.shippedFormats dataRoot
    Spec.assertEqWith s "constructed and limited among them, sorted" (Foldable.all (\x -> Foldable.elem x named) [Text.pack "constructed", Text.pack "limited"], named == List.sort named) (True, True)

  Spec.it s "CR 100.2a / 100.2b: builtFormats lists the shipped formats but the drafted ones, in order" $ do
    named <- Legality.builtFormats dataRoot
    shipped <- Legality.shippedFormats dataRoot
    Spec.assertEqWith s "the formats" named (filter (\x -> Foldable.notElem x [Text.pack "commanderdraft", Text.pack "limited"]) shipped)

  Spec.it s "CR 100.2a / 100.4a / 903.5a: sizesFor gives each format's minimum, whether a commander counts toward it and its largest sideboard, and nothing for no format" $ do
    sizes <- traverse (Legality.sizesFor dataRoot . Text.pack) ["constructed", "limited", "commander", "nonsense"]
    Spec.assertEqWith s "the sizes" sizes [Just (60, False, Just 15), Just (40, False, Nothing), Just (100, True, Nothing), Nothing]

  Spec.it s "CR 100.2a: a constructed deck of 59 cards is too small" $ do
    found <- violations s registry RuleFamily.Constructed [("Grizzly Bears", 4), ("Mountain", 55)] []
    Spec.assertEqWith s "violations" found [Violation.TooFewCards Nothing 59 60]

  Spec.it s "CR 100.4a: the four-card limit counts the sideboard too" $ do
    found <- violations s registry RuleFamily.Constructed [("Lightning Bolt", 3), ("Mountain", 57)] [("Lightning Bolt", 2)]
    Spec.assertEqWith s "violations" found [copies "Lightning Bolt" 5]

  Spec.it s "CR 100.4a: a sixteen-card sideboard is too large" $ do
    found <- violations s registry RuleFamily.Constructed [("Mountain", 60)] [("Mountain", 16)]
    Spec.assertEqWith s "violations" found [Violation.SideboardTooLarge 16 15]

  Spec.it s "CR 100.2a / 100.4a: a deck breaking four rules reports all four" $ do
    found <- violations s registry RuleFamily.Constructed [("Grizzly Bears", 5), ("Lightning Bolt", 3), ("Mountain", 50)] [("Lightning Bolt", 2), ("Mountain", 14)]
    Spec.assertEqWith s "violations" found [Violation.TooFewCards Nothing 58 60, copies "Grizzly Bears" 5, copies "Lightning Bolt" 5, Violation.SideboardTooLarge 16 15]

  Spec.it s "CR 100.2a / 205.4c: basic land cards are exempt by supertype, snow basics included" $ do
    found <- violations s registry RuleFamily.Constructed [("Grizzly Bears", 4), ("Mountain", 28), ("Snow-Covered Mountain", 28)] []
    Spec.assertEqWith s "violations" found []

  Spec.it s "CR 100.2b: a limited deck of forty has no copy limit" $ do
    found <- violations s registry RuleFamily.Limited [("Grizzly Bears", 5), ("Mountain", 35)] []
    Spec.assertEqWith s "violations" found []

  Spec.it s "CR 100.2b: a limited deck of 39 cards is too small" $ do
    found <- violations s registry RuleFamily.Limited [("Grizzly Bears", 5), ("Mountain", 34)] []
    Spec.assertEqWith s "violations" found [Violation.TooFewCards Nothing 39 40]

  Spec.it s "CR 100.2a: a deck can have up to nine cards named Nazgul" $ do
    found <- violations s registry RuleFamily.Constructed [("Nazgûl", 9), ("Mountain", 51)] []
    Spec.assertEqWith s "violations" found []

  Spec.it s "CR 100.2a: ten cards named Nazgul are one too many" $ do
    found <- violations s registry RuleFamily.Constructed [("Nazgûl", 10), ("Mountain", 50)] []
    Spec.assertEqWith s "violations" found [Violation.TooManyCopies Nothing (CardName.MkCardName (Text.pack "Nazgûl")) 10 9]

  Spec.it s "CR 100.4a: a card's own limit counts the sideboard too" $ do
    found <- violations s registry RuleFamily.Constructed [("Nazgûl", 9), ("Mountain", 51)] [("Nazgûl", 1)]
    Spec.assertEqWith s "violations" found [Violation.TooManyCopies Nothing (CardName.MkCardName (Text.pack "Nazgûl")) 10 9]

  Spec.it s "CR 100.2a: a deck can have any number of cards named Relentless Rats" $ do
    found <- violations s registry RuleFamily.Constructed [("Relentless Rats", 40), ("Mountain", 20)] [("Relentless Rats", 15)]
    Spec.assertEqWith s "violations" found []

  Spec.it s "Can't Quite Recall can't be in a starting deck, but can be in a sideboard" $ do
    let recall = CardName.MkCardName (Text.pack "Can't Quite Recall")
    aside <- violations s registry RuleFamily.Constructed [("Island", 60)] [("Can't Quite Recall", 4)]
    Spec.assertEqWith s "in the sideboard" aside []
    found <- violations s registry RuleFamily.Constructed [("Can't Quite Recall", 1), ("Island", 59)] []
    Spec.assertEqWith s "in the deck" found [Violation.TooManyCopies Nothing recall 1 0]
    limited <- violations s registry RuleFamily.Limited [("Can't Quite Recall", 1), ("Island", 39)] []
    Spec.assertEqWith s "in a limited deck" limited [Violation.TooManyCopies Nothing recall 1 0]

  -- Nazgûl's ruling of 2023-06-16: in limited play the rest stay in the
  -- sideboard (CR 100.4b), so the deck alone is counted.
  Spec.it s "CR 100.2b: a limited deck can have nine Nazgul but not ten" $ do
    nine <- violations s registry RuleFamily.Limited [("Nazgûl", 9), ("Mountain", 31)] [("Nazgûl", 3)]
    Spec.assertEqWith s "nine" nine []
    ten <- violations s registry RuleFamily.Limited [("Nazgûl", 10), ("Mountain", 30)] []
    Spec.assertEqWith s "ten" ten [Violation.TooManyCopies Nothing (CardName.MkCardName (Text.pack "Nazgûl")) 10 9]

  Spec.it s "CR 100.2b: a limited deck holds only its card pool and basic lands, no more of a card than the pool" $ do
    let pool = "1 Llanowar Elves\n1 Grizzly Bears\n"
    pooled <- DeckList.parse registry (Text.pack pool) >>= either (S.brokenCorpus s) pure
    let held = Just (Legality.poolOf (DeckList.deck pooled))
        sealed text = DeckList.parse registry (Text.pack text) >>= either (S.brokenCorpus s) pure >>= Legality.report (Legality.named dataRoot) GameSettings.plain (Just (Text.pack "limited")) held
    (_, outside) <- sealed "2 Llanowar Elves\n1 Lightning Bolt\n37 Forest\n"
    Spec.assertEqWith s "a Lightning Bolt and a second Llanowar Elves" outside (fmap Legality.explain [Violation.NotInCardPool (nameOf "Lightning Bolt"), Violation.TooManyCopies Nothing (nameOf "Llanowar Elves") 2 1])
    (_, legal) <- sealed "1 Llanowar Elves\n39 Forest\n"
    Spec.assertEqWith s "one Llanowar Elves" legal []
    (_, sideboard) <- sealed "1 Llanowar Elves\n39 Forest\n\nSideboard\n1 Llanowar Elves\n"
    Spec.assertEqWith s "CR 100.4b: a second in the sideboard" sideboard (fmap Legality.explain [Violation.TooManyCopies Nothing (nameOf "Llanowar Elves") 2 1])
    (_, constructed) <- DeckList.parse registry (Text.pack "4 Lightning Bolt\n56 Mountain\n") >>= either (S.brokenCorpus s) pure >>= Legality.report (Legality.named dataRoot) GameSettings.plain (Just (Text.pack "constructed")) held
    Spec.assertEqWith s "a constructed deck ignores the pool" constructed []

  Spec.it s "CR 718.2b: a limited Attraction deck draws on the card pool" $ do
    deck <- deckOf s registry [("Mountain", 40)] []
    attractions <- supplied s registry deck [(SideDeck.Attraction, [("Bumper Cars", 3)])] Nothing
    let limited held = Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat RuleFamily.Limited Nothing Set.empty) (Just (Map.singleton (nameOf "Bumper Cars") held)) attractions
    Spec.assertEqWith s "three of three" (limited 3) []
    Spec.assertEqWith s "three of two" (limited 2) [Violation.TooManyCopies Nothing (nameOf "Bumper Cars") 3 2]

  -- Proficient Pyrodancer's player brings sheets for its stickers.
  Spec.it s "CR 123.2a: a constructed player bringing sticker sheets brings ten, each unique" $ do
    committed <- committedSheets dataRoot s
    let sheets = List.take 10 committed
        main = [("Proficient Pyrodancer", 4), ("Mountain", 56 :: Natural.Natural)]
        firstName = foldMap StickerSheet.name (List.take 1 sheets)
    Spec.assertEqWith s "ten sheets are committed" (Foldable.length sheets) 10
    none <- withSheets s registry RuleFamily.Constructed main []
    Spec.assertEqWith s "none, played without stickers" none []
    two <- withSheets s registry RuleFamily.Constructed main (take 2 sheets)
    Spec.assertEqWith s "two" two [Violation.TooFewStickerSheets 2 10]
    nine <- withSheets s registry RuleFamily.Constructed main (take 9 sheets)
    Spec.assertEqWith s "nine unique" nine [Violation.TooFewStickerSheets 9 10]
    repeated <- withSheets s registry RuleFamily.Constructed main (take 9 sheets <> take 1 sheets)
    Spec.assertEqWith s "ten with a duplicate" repeated [Violation.DuplicateStickerSheet firstName 2]
    ten <- withSheets s registry RuleFamily.Constructed main sheets
    Spec.assertEqWith s "ten unique" ten []
    Spec.assertEqWith s "explained" (fmap Legality.explain (two <> repeated)) (fmap Text.pack ["2 sticker sheets, fewer than 10", "2 copies of the sticker sheet " <> Text.unpack firstName <> ", more than 1"])

  Spec.it s "CR 901.3: a planar deck holds ten planes or phenomena, all names different" $ do
    deck <- deckOf s registry [("Mountain", 60)] []
    let planar cards = withSideDecks s registry RuleFamily.Constructed GameSettings.plain deck [(SideDeck.Planar, cards)] Nothing
        reef = nameOf "Celestine Reef"
    nine <- planar (drop 1 tenPlanes)
    Spec.assertEqWith s "nine" nine [Violation.TooFewCards (Just SideDeck.Planar) 9 10]
    ten <- planar tenPlanes
    Spec.assertEqWith s "ten" ten []
    twoReefs <- planar (("Celestine Reef", 1) : tenPlanes)
    Spec.assertEqWith s "two Celestine Reef" twoReefs [Violation.TooManyCopies (Just SideDeck.Planar) reef 2 1]
    phenomena <- planar (tenPlanes <> [("Fixed Point in Time", 1), ("Mutual Epiphany", 1)])
    Spec.assertEqWith s "two phenomena" phenomena []
    three <- planar (tenPlanes <> [("Fixed Point in Time", 2), ("Mutual Epiphany", 1)])
    Spec.assertEqWith s "three phenomena" three [Violation.TooManyCopies (Just SideDeck.Planar) (nameOf "Fixed Point in Time") 2 1, Violation.TooManyPhenomena 3 2]
    Spec.assertEqWith s "explained" (fmap Legality.explain (nine <> twoReefs <> three)) (fmap Text.pack ["9 cards in the planar deck, fewer than 10", "2 copies of Celestine Reef in the planar deck, more than 1", "2 copies of Fixed Point in Time in the planar deck, more than 1", "3 phenomena in the planar deck, more than 2"])

  -- CR 901.15a's communal deck is every seat's cards together, which
  -- Legality.checkGame sizes.
  Spec.it s "CR 901.15a: a share of a communal planar deck is not sized alone" $ do
    deck <- deckOf s registry [("Mountain", 60)] []
    found <- withSideDecks s registry RuleFamily.Constructed GameSettings.plain {GameSettings.singlePlanarDeck = True} deck [(SideDeck.Planar, [("Celestine Reef", 1), ("All in Good Time", 1)])] Nothing
    Spec.assertEqWith s "only the scheme refused" found [Violation.MisplacedCard SideDeck.Planar (nameOf "All in Good Time")]

  Spec.it s "CR 901.15a: a communal planar deck holds ten a player, at most two phenomena a player, all names different" $ do
    deck <- deckOf s registry [("Mountain", 60)] []
    let communal = GameSettings.plain {GameSettings.singlePlanarDeck = True}
        seats shares = fmap (Legality.checkGame communal) (traverse (\share -> supplied s registry deck [(SideDeck.Planar, share)] Nothing) shares)
    twenty <- seats [tenPlanes, otherTen]
    Spec.assertEqWith s "twenty names" twenty []
    shared <- seats [tenPlanes, ("Celestine Reef", 1) : drop 1 otherTen]
    Spec.assertEqWith s "Celestine Reef in both" shared [Violation.TooManyCopies (Just SideDeck.Planar) (nameOf "Celestine Reef") 2 1]
    nineteen <- seats [tenPlanes, drop 1 otherTen]
    Spec.assertEqWith s "nineteen for two" nineteen [Violation.TooFewCards (Just SideDeck.Planar) 19 20]
    six <- seats [take 5 tenPlanes, drop 5 tenPlanes, take 5 otherTen, drop 5 otherTen, [("Fixed Point in Time", 1), ("Mutual Epiphany", 1)], []]
    Spec.assertEqWith s "forty for six" six [Violation.TooFewCards (Just SideDeck.Planar) 22 40]
    phenomena <- seats [tenPlanes <> [("Fixed Point in Time", 1)], otherTen <> [("Mutual Epiphany", 1)]]
    Spec.assertEqWith s "two phenomena for two" phenomena []
    five <- seats [tenPlanes <> [("Fixed Point in Time", 2), ("Mutual Epiphany", 1)], otherTen <> [("Mutual Epiphany", 2)]]
    Spec.assertEqWith s "five phenomena for two" five [Violation.TooManyCopies (Just SideDeck.Planar) (nameOf "Fixed Point in Time") 2 1, Violation.TooManyCopies (Just SideDeck.Planar) (nameOf "Mutual Epiphany") 3 1, Violation.TooManyPhenomena 5 4]
    separate <- fmap (Legality.checkGame GameSettings.plain) (traverse (\share -> supplied s registry deck [(SideDeck.Planar, share)] Nothing) [tenPlanes, tenPlanes])
    Spec.assertEqWith s "own decks are not pooled" separate []

  -- Memory Bank: "It still counts toward your deck minimum."
  Spec.it s "CR 100.2a: a banked card counts toward the minimum deck size, and the most copies of a card" $ do
    bank <- S.printingOf s registry "Memory Bank"
    let checkedIn family lands left banked = do
          deck <- deckOf s registry [("Island", lands), ("Memory Bank", left)] []
          pure (Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat family Nothing Set.empty) Nothing deck {Deck.banked = Map.singleton bank banked})
        checked = checkedIn RuleFamily.Constructed
    sixty <- checked 58 1 1
    Spec.assertEqWith s "sixty with it" sixty []
    short <- checked 57 1 1
    Spec.assertEqWith s "one fewer" short [Violation.TooFewCards Nothing 59 60]
    commanders <- fmap (Foldable.foldMap (\violation -> case violation of Violation.TooFewCards {} -> [violation]; _ -> [])) (checkedIn RuleFamily.Commander 97 1 1)
    Spec.assertEqWith s "and toward Commander's hundred" commanders [Violation.TooFewCards Nothing 99 100]
    five <- checked 56 4 1
    Spec.assertEqWith s "a fifth copy" five [Violation.TooManyCopies Nothing (nameOf "Memory Bank") 5 4]

  -- CR 607.2n with Arcane Savant's ruling of 2016-08-23: each Savant
  -- revealed exiles one instant or sorcery card, so a deck exiles no more
  -- than it has Savants, and nothing else.
  Spec.it s "CR 607.2n: a deck exiles before the game only what its cards of the name exile" $ do
    let exilingIn family lands savants exiled = do
          deck <- deckOf s registry [("Island", lands), ("Arcane Savant", savants)] []
          cards <- fmap (Map.fromListWith (+)) (traverse (\(name, count) -> fmap (\p -> (p, count)) (S.printingOf s registry name)) exiled)
          pure (Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat family Nothing Set.empty) Nothing deck {Deck.exiledBeforeGame = Map.singleton (nameOf "Arcane Savant") cards})
        exiling = exilingIn RuleFamily.Limited 40
    one <- exiling 1 [("Lightning Bolt", 1)]
    Spec.assertEqWith s "one Savant, one instant" one []
    two <- exiling 2 [("Lightning Bolt", 1), ("Divination", 1)]
    Spec.assertEqWith s "two Savants, an instant and a sorcery" two []
    tooMany <- exiling 1 [("Lightning Bolt", 2)]
    Spec.assertEqWith s "one Savant, two cards" tooMany [Violation.PregameExileCount (nameOf "Arcane Savant") 2]
    none <- exiling 0 [("Lightning Bolt", 1)]
    Spec.assertEqWith s "no Savant" none [Violation.PregameExileCount (nameOf "Arcane Savant") 1]
    creature <- exiling 1 [("Grizzly Bears", 1)]
    Spec.assertEqWith s "a creature card" creature [Violation.PregameExileMismatch (nameOf "Grizzly Bears") (nameOf "Arcane Savant")]
    chimera <- do
      deck <- deckOf s registry [("Mountain", 40), ("Volatile Chimera", 1)] []
      let exiledWith cards = do
            exiled <- fmap (Map.fromListWith (+)) (traverse (\(name, count) -> fmap (\p -> (p, count)) (S.printingOf s registry name)) cards)
            pure (Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat RuleFamily.Limited Nothing Set.empty) Nothing deck {Deck.exiledBeforeGame = Map.singleton (nameOf "Volatile Chimera") exiled})
      traverse exiledWith [[("Grizzly Bears", 2)], [("Grizzly Bears", 2), ("Hill Giant", 2)]]
    Spec.assertEqWith s "one Chimera, two creatures, then four" chimera [[Violation.PregameExileCount (nameOf "Volatile Chimera") 2], []]
    constructed <- exilingIn RuleFamily.Constructed 59 1 [("Lightning Bolt", 1)]
    Spec.assertEqWith s "nothing was drafted in constructed play" constructed [Violation.PregameExileCount (nameOf "Arcane Savant") 1]

  Spec.it s "CR 902.3: each player in a Vanguard game brings a vanguard card" $ do
    deck <- deckOf s registry [("Mountain", 60)] []
    let seats vanguards = fmap (Legality.checkGame GameSettings.plain) (traverse (supplied s registry deck []) vanguards)
    one <- seats [Just "Barrin", Nothing]
    Spec.assertEqWith s "Barrin and none" one [Violation.MissingVanguard 1 2]
    both <- seats [Just "Barrin", Just "Selenia"]
    Spec.assertEqWith s "Barrin and Selenia" both []
    neither <- seats [Nothing, Nothing]
    Spec.assertEqWith s "no Vanguard game" neither []
    Spec.assertEqWith s "explained" (fmap Legality.explain one) [Text.pack "1 of 2 players without a vanguard card"]

  Spec.it s "CR 904.3: a scheme deck holds twenty schemes, at most two of a name" $ do
    deck <- deckOf s registry [("Mountain", 60)] []
    found <- withSideDecks s registry RuleFamily.Constructed GameSettings.plain deck [(SideDeck.Scheme, [("All in Good Time", 3)])] Nothing
    Spec.assertEqWith s "three All in Good Time" found [Violation.TooFewCards (Just SideDeck.Scheme) 3 20, Violation.TooManyCopies (Just SideDeck.Scheme) (nameOf "All in Good Time") 3 2]

  Spec.it s "CR 904.13d: a Commander archenemy scheme deck holds ten, all names different" $ do
    deck <- ledBy s registry ["Krenko, Mob Boss"] [("Mountain", 99)] []
    found <- withSideDecks s registry RuleFamily.Commander GameSettings.plain deck [(SideDeck.Scheme, [("All in Good Time", 2)])] Nothing
    Spec.assertEqWith s "two All in Good Time" found [Violation.TooFewCards (Just SideDeck.Scheme) 2 10, Violation.TooManyCopies (Just SideDeck.Scheme) (nameOf "All in Good Time") 2 1]

  Spec.it s "CR 718.2a: a constructed Attraction deck holds ten, all names different" $ do
    deck <- deckOf s registry [("Mountain", 60)] []
    found <- withSideDecks s registry RuleFamily.Constructed GameSettings.plain deck [(SideDeck.Attraction, [("Bumper Cars", 2)])] Nothing
    Spec.assertEqWith s "two Bumper Cars" found [Violation.TooFewCards (Just SideDeck.Attraction) 2 10, Violation.TooManyCopies (Just SideDeck.Attraction) (nameOf "Bumper Cars") 2 1]

  Spec.it s "CR 718.2b: a limited Attraction deck holds three, duplicates allowed" $ do
    deck <- deckOf s registry [("Mountain", 40)] []
    let attractions count = withSideDecks s registry RuleFamily.Limited GameSettings.plain deck [(SideDeck.Attraction, [("Bumper Cars", count)])] Nothing
    three <- attractions 3
    Spec.assertEqWith s "three Bumper Cars" three []
    two <- attractions 2
    Spec.assertEqWith s "two Bumper Cars" two [Violation.TooFewCards (Just SideDeck.Attraction) 2 3]

  -- The Unstable FAQ's rulings of 2018-01-19 (Applied Aeronautics).
  Spec.it s "Unstable FAQ: a constructed Contraption deck holds fifteen, a limited one any number" $ do
    constructed <- deckOf s registry [("Mountain", 60)] []
    two <- withSideDecks s registry RuleFamily.Constructed GameSettings.plain constructed [(SideDeck.Contraption, [("Arms Depot", 2)])] Nothing
    Spec.assertEqWith s "constructed" two [Violation.TooFewCards (Just SideDeck.Contraption) 2 15, Violation.TooManyCopies (Just SideDeck.Contraption) (nameOf "Arms Depot") 2 1]
    limited <- deckOf s registry [("Mountain", 40)] []
    some <- withSideDecks s registry RuleFamily.Limited GameSettings.plain limited [(SideDeck.Contraption, [("Arms Depot", 2)])] Nothing
    Spec.assertEqWith s "limited" some []

  -- A vanguard card in a supplementary deck would be a second one in the
  -- command zone, which Parun.Engine.Vanguard.vanguardOf would break a tie on.
  Spec.it s "CR 902.3: Barrin as a vanguard with Selenia in a scheme deck is refused" $ do
    deck <- deckOf s registry [("Mountain", 60)] []
    found <- withSideDecks s registry RuleFamily.Constructed GameSettings.plain deck [(SideDeck.Scheme, [("Selenia", 1)])] (Just "Barrin")
    Spec.assertEqWith s "Selenia misplaced" found [Violation.MisplacedCard SideDeck.Scheme (nameOf "Selenia"), Violation.TooFewCards (Just SideDeck.Scheme) 1 20]
    alone <- withSideDecks s registry RuleFamily.Constructed GameSettings.plain deck [] (Just "Barrin")
    Spec.assertEqWith s "Barrin alone" alone []
    bears <- withSideDecks s registry RuleFamily.Constructed GameSettings.plain deck [] (Just "Grizzly Bears")
    Spec.assertEqWith s "Grizzly Bears" bears [Violation.NotVanguardCard (nameOf "Grizzly Bears")]
    Spec.assertEqWith s "explained" (fmap Legality.explain (found <> bears)) (fmap Text.pack ["Selenia does not belong in the scheme deck", "1 cards in the scheme deck, fewer than 20", "Grizzly Bears is not a vanguard card"])

  Spec.it s "CR 902.1: a deck list naming Barrin and Selenia as vanguards is refused" $ do
    listed <- DeckList.parse registry (Text.pack "60 Mountain\nVanguard\n1 Barrin\n1 Selenia\n") >>= either (S.brokenCorpus s) pure
    (_, reported) <- Legality.report (Legality.named dataRoot) GameSettings.plain (Just (Text.pack "constructed")) Nothing listed
    Spec.assertEqWith s "the second refused" reported [DeckList.explain (const Nothing) (DeckList.VanguardRepeated 4 (nameOf "Selenia"))]

  Spec.it s "CR 123.2a: a Commander player bringing sticker sheets is in constructed play too" $ do
    sheets <- committedSheets dataRoot s
    found <- fmap (\deck -> Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat RuleFamily.Commander Nothing Set.empty) Nothing deck {Deck.stickerSheets = Seq.fromList (take 2 sheets)}) (ledBy s registry ["Krenko, Mob Boss"] [("Mountain", 99)] [])
    Spec.assertEqWith s "violations" found [Violation.TooFewStickerSheets 2 10]

  Spec.it s "CR 123.2b: a limited player may bring two of one sticker sheet" $ do
    sheets <- committedSheets dataRoot s
    found <- withSheets s registry RuleFamily.Limited [("Proficient Pyrodancer", 4), ("Mountain", 36)] (take 1 sheets <> take 1 sheets)
    Spec.assertEqWith s "violations" found []

  Spec.it s "every shipped format file decodes, constructed and limited with no pool" $ do
    let root = Legality.formatsRoot dataRoot
    names <- shippedNames dataRoot
    loaded <- traverse (Legality.loadFormat root) names
    Spec.assertEqWith
      s
      "problems"
      ( do
          (name, Just (Left problem)) <- zip names loaded
          pure (name, problem)
      )
      []
    Spec.assertEqWith s "constructed" (lookup (Text.pack "constructed") (zip names loaded)) (Just (Just (Right (Format.MkFormat RuleFamily.Constructed Nothing Set.empty))))
    Spec.assertEqWith s "limited" (lookup (Text.pack "limited") (zip names loaded)) (Just (Just (Right (Format.MkFormat RuleFamily.Limited Nothing Set.empty))))
    Spec.assertEqWith s "commander" (lookup (Text.pack "commander") (zip names loaded)) (Just (Just (Right (Format.MkFormat RuleFamily.Commander (Just (Text.pack "commander")) Set.empty))))
    Spec.assertEqWith s "brawl, from Standard's pool (CR 903.12b)" (lookup (Text.pack "brawl") (zip names loaded)) (Just (Just (Right (Format.MkFormat RuleFamily.Brawl (Just (Text.pack "standard")) Set.empty))))
    Spec.assertEqWith s "commanderdraft, of Commander Legends boosters (CR 903.13a)" (lookup (Text.pack "commanderdraft") (zip names loaded)) (Just (Just (Right (Format.MkFormat RuleFamily.CommanderDraft Nothing (Set.singleton DraftBooster.CommanderLegends)))))

  Spec.it s "a name with no format file is no format" $ do
    let root = Legality.formatsRoot dataRoot
    found <- traverse (Legality.loadFormat root . Text.pack) ["nonesuch", "../cards/black-lotus", ""]
    Spec.assertEqWith s "found" found [Nothing, Nothing, Nothing]

  Spec.it s "every shipped format's pool is a pool of the shipped table" $ do
    let root = Legality.formatsRoot dataRoot
    names <- shippedNames dataRoot
    pools <-
      fmap
        ( \loaded -> do
            Just (Right format) <- loaded
            Just pool <- [Format.pool format]
            pure pool
        )
        (traverse (Legality.loadFormat root) names)
    table <- Registry.loadLegalities (Registry.legalitiesPath dataRoot) >>= either (Spec.assertFailure s . Text.unpack) pure
    let known = foldMap Map.keysSet (LegalityTable.cards table)
    Spec.assertEqWith s "unknown pools" (filter (\x -> Set.notMember x known) pools) []

  Spec.it s "the shipped table renders back to its own file" $ do
    let path = Registry.legalitiesPath dataRoot
    table <- Registry.loadLegalities path >>= either (Spec.assertFailure s . Text.unpack) pure
    bytes <- ByteString.readFile path
    Spec.assertEqWith s "rendered" (Encoding.encodeUtf8 (Legality.renderTable table)) bytes

  Spec.it s "vintage restricts Black Lotus to one copy" $ do
    one <- violationsNamed checkerNamed s registry "vintage" [("Black Lotus", 1), ("Mountain", 59)] []
    Spec.assertEqWith s "one" one []
    two <- violationsNamed checkerNamed s registry "vintage" [("Black Lotus", 1), ("Mountain", 59)] [("Black Lotus", 1)]
    Spec.assertEqWith s "two" two [Violation.TooManyCopies Nothing (nameOf "Black Lotus") 2 1]

  Spec.it s "legacy bans Black Lotus" $ do
    found <- violationsNamed checkerNamed s registry "legacy" [("Black Lotus", 1), ("Mountain", 59)] []
    Spec.assertEqWith s "violations" found [Violation.BannedCard (nameOf "Black Lotus")]

  Spec.it s "vintage and legacy ban Shahrazad" $ do
    vintage <- violationsNamed checkerNamed s registry "vintage" [("Shahrazad", 1), ("Mountain", 59)] []
    Spec.assertEqWith s "vintage" vintage [Violation.BannedCard (nameOf "Shahrazad")]
    legacy <- violationsNamed checkerNamed s registry "legacy" [("Mountain", 60)] [("Shahrazad", 1)]
    Spec.assertEqWith s "legacy" legacy [Violation.BannedCard (nameOf "Shahrazad")]

  Spec.it s "Black Lotus is not legal in modern" $ do
    found <- violationsNamed checkerNamed s registry "modern" [("Black Lotus", 1), ("Mountain", 59)] []
    Spec.assertEqWith s "violations" found [Violation.NotLegalCard (nameOf "Black Lotus")]

  -- The MBC card of the name is legal in commander, the other in nothing.
  Spec.it s "a variant has its own standing, not the other card's of its name" $ do
    found <- violationsNamed checkerNamed s registry "commander" [("Joven and Chandler", 1), ("Joven and Chandler (Unknown Event)", 1)] []
    Spec.assertEqWith s "the variant alone" (filter (== Violation.NotLegalCard (nameOf "Joven and Chandler")) found) [Violation.NotLegalCard (nameOf "Joven and Chandler")]
    plain <- violationsNamed checkerNamed s registry "commander" [("Joven and Chandler", 1)] []
    Spec.assertBool s (Foldable.notElem (Violation.NotLegalCard (nameOf "Joven and Chandler")) plain) "not the MBC card"

  Spec.it s "CR 100.2a / 201.2a the variants an un-set letters are one name to the copy limit" $ do
    found <- violationsNamed checkerNamed s registry "vintage" [("Ineffable Blessing", 2), ("Ineffable Blessing (b)", 2), ("Ineffable Blessing (c)", 1), ("Forest", 55)] []
    Spec.assertBool s (Foldable.elem (copies "Ineffable Blessing" 5) found) ("five of four: " <> show found)
    four <- violationsNamed checkerNamed s registry "vintage" [("Ineffable Blessing", 2), ("Ineffable Blessing (b)", 2), ("Forest", 56)] []
    Spec.assertBool s (Foldable.notElem (copies "Ineffable Blessing" 4) four) ("four of four: " <> show four)

  Spec.it s "CR 113.6n: Gleemox is banned in every format, one without a pool included" $ do
    let deck = [("Gleemox", 1), ("Mountain", 59)] :: [(String, Natural.Natural)]
        banned = Violation.BannedCard (nameOf "Gleemox")
    Foldable.for_ [minBound .. maxBound] $ \family -> do
      found <- violationsIn s registry GameSettings.plain (Format.MkFormat family Nothing Set.empty) LegalityTable.empty deck []
      Spec.assertBool s (Foldable.elem banned found) (show family <> ": " <> show found)
    sideboard <- violationsIn s registry GameSettings.plain (Format.MkFormat RuleFamily.Constructed Nothing Set.empty) LegalityTable.empty [("Mountain", 60)] [("Gleemox", 1)]
    Spec.assertEqWith s "in a sideboard" sideboard [banned]

  Spec.it s "a card the table does not have has no legality data, which is not not legal" $ do
    found <- violationsNamed checkerNamed s registry "vintage" [("Synthetic Ability Audit", 1), ("Mountain", 59)] []
    Spec.assertEqWith s "violations" found [Violation.NoLegalityData (nameOf "Synthetic Ability Audit")]

  Spec.it s "CR 407.3: Amulet of Quoz is refused unless the game is for ante" $ do
    let constructed = Format.MkFormat RuleFamily.Constructed Nothing Set.empty
        deck = [("Amulet of Quoz", 1), ("Mountain", 59)] :: [(String, Natural.Natural)]
    notForAnte <- violationsIn s registry GameSettings.plain constructed LegalityTable.empty deck []
    Spec.assertEqWith s "not for ante" notForAnte [Violation.AnteCard (nameOf "Amulet of Quoz")]
    forAnte <- violationsIn s registry GameSettings.plain {GameSettings.ante = True} constructed LegalityTable.empty deck []
    Spec.assertEqWith s "for ante" forAnte []

  Spec.it s "CR 407.3: an ante card in a limited sideboard is refused too" $ do
    found <- violations s registry RuleFamily.Limited [("Mountain", 40)] [("Amulet of Quoz", 1)]
    Spec.assertEqWith s "violations" found [Violation.AnteCard (nameOf "Amulet of Quoz")]

  Spec.it s "CR 315.1: Power Play in a constructed sideboard is refused" $ do
    found <- violations s registry RuleFamily.Constructed [("Mountain", 60)] [("Power Play", 1)]
    Spec.assertEqWith s "violations" found [Violation.ConspiracyCard (nameOf "Power Play")]

  Spec.it s "CR 315.1: Power Play in a limited sideboard is not" $ do
    found <- violations s registry RuleFamily.Limited [("Mountain", 40)] [("Power Play", 1)]
    Spec.assertEqWith s "violations" found []

  Spec.it s "CR 315.1: a conspiracy brought to a constructed game's command zone is refused" $ do
    found <- beside s registry RuleFamily.Constructed [("Mountain", 60)] [("Power Play", 1)]
    Spec.assertEqWith s "violations" found [Violation.ConspiracyCard (nameOf "Power Play")]

  Spec.it s "CR 315.3: a conspiracy in a limited deck itself is refused" $ do
    found <- violations s registry RuleFamily.Limited [("Mountain", 40), ("Power Play", 1)] []
    Spec.assertEqWith s "violations" found [Violation.ConspiracyInDeck (nameOf "Power Play")]

  Spec.it s "CR 100.2b / 315.5a: each Advantageous Proclamation takes five off the minimum deck size" $ do
    one <- beside s registry RuleFamily.Limited [("Mountain", 35)] [("Advantageous Proclamation", 1)]
    Spec.assertEqWith s "35 with one" one []
    short <- beside s registry RuleFamily.Limited [("Mountain", 34)] [("Advantageous Proclamation", 1)]
    Spec.assertEqWith s "34 with one" short [Violation.TooFewCards Nothing 34 35]
    two <- beside s registry RuleFamily.Limited [("Mountain", 30)] [("Advantageous Proclamation", 2)]
    Spec.assertEqWith s "30 with two" two []
    unused <- violations s registry RuleFamily.Limited [("Mountain", 35)] [("Advantageous Proclamation", 1)]
    Spec.assertEqWith s "left in the sideboard" unused [Violation.TooFewCards Nothing 35 40]

  Spec.it s "CR 101.1 / 315.5a: Sovereign's Realm forbids basic land cards in the deck, and no other land" $ do
    let around lands = beside s registry RuleFamily.Limited (("Grizzly Bears", 39) : lands) [("Sovereign's Realm", 1)]
    basic <- around [("Snow-Covered Forest", 1)]
    Spec.assertEqWith s "a basic land" basic [Violation.ProhibitedCard (nameOf "Snow-Covered Forest") (nameOf "Sovereign's Realm")]
    other <- around [("Rootbound Crag", 1)]
    Spec.assertEqWith s "another land" other []

  Spec.it s "CR 101.1 / 902.3: Ral's Vanguard forbids every starting deck card but an instant, a sorcery and a land" $ do
    let around family size card = do
          deck <- deckOf s registry [("Mountain", size), (card, 1)] []
          withSideDecks s registry family GameSettings.plain deck [] (Just "Ral's Vanguard")
        forbidden card = [Violation.ProhibitedCard (nameOf card) (nameOf "Ral's Vanguard")]
    Foldable.for_ [(RuleFamily.Constructed, 59), (RuleFamily.Limited, 39)] $ \(family, size) -> do
      creature <- around family size "Grizzly Bears"
      Spec.assertEqWith s ("a creature, " <> show family) creature (forbidden "Grizzly Bears")
      Foldable.for_ ["Shock", "Divination", "Rootbound Crag"] $ \card -> do
        kept <- around family size card
        Spec.assertEqWith s (card <> ", " <> show family) kept []

  Spec.it s "CR 207.5: a Cryptic Spires circling blue and black is legal, one circling none or three is not" $ do
    let constructed = Format.MkFormat RuleFamily.Constructed Nothing Set.empty
        circling colors = do
          spires <- S.printingOf s registry "Cryptic Spires"
          deck <- deckOf s registry [("Mountain", 59)] []
          pure (Legality.check LegalityTable.empty GameSettings.plain constructed Nothing deck {Deck.cards = Map.insert spires {Printing.circled = Set.fromList colors} 1 (Deck.cards deck)})
    two <- circling [Color.Blue, Color.Black]
    Spec.assertEqWith s "two circled" two []
    none <- circling []
    Spec.assertEqWith s "none circled" none [Violation.MiscircledCard (nameOf "Cryptic Spires") 0 2]
    three <- circling [Color.White, Color.Blue, Color.Black]
    Spec.assertEqWith s "three circled" three [Violation.MiscircledCard (nameOf "Cryptic Spires") 3 2]

  -- A Common Curve Filler's numbers make printings of their own but one name.
  Spec.it s "CR 100.2a: Common Curve Fillers of different numbers count together, and one of none is refused" $ do
    filler <- S.printingOf s registry "Common Curve Filler"
    let constructed = Format.MkFormat RuleFamily.Constructed Nothing Set.empty
        numbered n = DeckOption.choose (Set.singleton (Text.pack n)) filler
        holding extra = do
          deck <- deckOf s registry [("Mountain", 56)] []
          pure (Legality.check LegalityTable.empty GameSettings.plain constructed Nothing deck {Deck.cards = Map.unionsWith (+) (Deck.cards deck : extra)})
    four <- holding [Map.singleton (numbered "2") 3, Map.singleton (numbered "5") 1]
    Spec.assertEqWith s "three and one" four []
    five <- holding [Map.singleton (numbered "2") 3, Map.singleton (numbered "5") 2]
    Spec.assertEqWith s "three and two" five [Violation.TooManyCopies Nothing (nameOf "Common Curve Filler") 5 4]
    none <- holding [Map.singleton filler 4]
    Spec.assertEqWith s "no number" none [Violation.MischosenCard (nameOf "Common Curve Filler") Set.empty]

  -- docs/decisions/which-name-a-deck-holds-a-renamed-card-under.md
  Spec.it s "CR 100.2a: a card renamed in deck building counts by its own name, which its new one may not share with a card" $ do
    character <- S.printingOf s registry "Your Favorite Missing Character"
    awoken <- S.printingOf s registry "Awoken Nephilim"
    checker <- checkerNamed (Text.pack "constructed")
    let options = Set.fromList . fmap Text.pack
        called name = DeckOption.rename (nameOf name) (DeckOption.choose (options ["white", "red", "surveil"]) character)
        nephilim name = DeckOption.choose (options [name]) awoken
        holding extra = do
          deck <- deckOf s registry [("Mountain", 56), ("Glint-Eye Nephilim", 4)] []
          either (Spec.assertFailure s . Text.unpack) (\known -> pure (known GameSettings.plain Nothing deck {Deck.cards = Map.unionsWith (+) (Deck.cards deck : extra)})) checker
        own = nameOf "Your Favorite Missing Character"
    fine <- holding [Map.singleton (called "Zed the Lost") 4, Map.singleton (nephilim "glint-eye") 4]
    Spec.assertEqWith s "four of each" fine []
    many <- holding [Map.singleton (called "Zed the Lost") 3, Map.singleton (called "Zed the Found") 2, Map.singleton (nephilim "glint-eye") 3, Map.singleton (nephilim "witch-maw") 2]
    Spec.assertEqWith s "five of each" many [Violation.TooManyCopies Nothing (nameOf "Awoken Nephilim") 5 4, Violation.TooManyCopies Nothing own 5 4]
    taken <- holding [Map.fromList (fmap (\name -> (called name, 1)) ["shivan dragon", "Wane"])]
    Spec.assertEqWith s "a card's name, or a half's" taken [Violation.MisnamedCard own (Just (nameOf "Wane")), Violation.MisnamedCard own (Just (nameOf "shivan dragon"))]
    unnamed <- holding [Map.singleton (DeckOption.choose (options ["white", "red", "surveil"]) character) 1]
    Spec.assertEqWith s "no name" unnamed [Violation.MisnamedCard own Nothing]
    short <- holding [Map.singleton (DeckOption.rename (nameOf "Zed the Lost") (DeckOption.choose (options ["white", "surveil"]) character)) 1]
    Spec.assertEqWith s "one colour" short [Violation.MischosenCard own (options ["white", "surveil"])]

  Spec.it s "CR 903.4 a commander's identity is its college's colours, or those of the Nephilim or the colours chosen for it" $ do
    rover <- S.printingOf s registry "The Strixhaven-Lorwyn Rover"
    awoken <- S.printingOf s registry "Awoken Nephilim"
    character <- S.printingOf s registry "Your Favorite Missing Character"
    deck <- deckOf s registry [("Plains", 20), ("Swamp", 20), ("Mountain", 20), ("Forest", 20), ("Island", 19)] []
    let led names printing = Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat RuleFamily.Commander Nothing Set.empty) Nothing deck {Deck.commander = Map.singleton (DeckOption.choose (Set.fromList (fmap Text.pack names)) printing) 1}
        outside :: [String] -> [Violation.Violation]
        outside = fmap (Violation.OutsideColorIdentity . nameOf)
    Spec.assertEqWith s "Silverquill" (led ["silverquill", "giant"] rover) (outside ["Forest", "Island", "Mountain"])
    Spec.assertEqWith s "Glint-Eye, all but white" (led ["glint-eye"] awoken) (outside ["Plains"])
    Spec.assertEqWith s "white and red" (led ["white", "red", "surveil"] (DeckOption.rename (nameOf "Zed the Lost") character)) (outside ["Forest", "Island", "Swamp"])

  Spec.it s "CR 903.4 The Faction Dragon has a faction as a commander, whose colours are its identity, and none in a deck" $ do
    dragon <- S.printingOf s registry "The Faction Dragon"
    deck <- deckOf s registry [("Plains", 33), ("Swamp", 33), ("Forest", 32), ("Island", 1)] []
    let abzan = DeckOption.choose (Set.singleton (Text.pack "abzan")) dragon
        check = Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat RuleFamily.Commander Nothing Set.empty) Nothing
        refusals = filter (\violation -> case violation of Violation.MischosenCard {} -> True; _ -> False)
    Spec.assertEqWith s "Abzan, all but the Island" (check deck {Deck.commander = Map.singleton abzan 1}) [Violation.OutsideColorIdentity (nameOf "Island")]
    Spec.assertEqWith s "no faction" (refusals (check deck {Deck.commander = Map.singleton dragon 1})) [Violation.MischosenCard (nameOf "The Faction Dragon") Set.empty]
    Spec.assertEqWith s "in the deck, with and without" (fmap (\held -> refusals (check deck {Deck.cards = Map.insert held 1 (Deck.cards deck)})) [abzan, dragon]) [[Violation.MischosenCard (nameOf "The Faction Dragon") (Set.singleton (Text.pack "abzan"))], []]

  -- docs/decisions/whether-the-generational-historian-must-be-released-in-its-year.md
  Spec.it s "The Generational Historian's deck holds only cards released in the year chosen for it" $ do
    let list year = "99 Forest (3ED) 304\n\nCommander\n1 The Generational Historian" <> year <> "\n"
        mixed = "97 Forest (3ED) 304\n1 Grizzly Bears (3ED) 201\n1 Giant Growth (10E) 266\n\nCommander\n1 The Generational Historian {year: 1994}\n"
        judged text = do
          parsed <- DeckList.parse registry (Text.pack text)
          listed <- either (Spec.assertFailure s . show) pure parsed
          pure (Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat RuleFamily.Commander Nothing Set.empty) Nothing (DeckList.deck listed))
        refused card = Violation.ProhibitedCard (nameOf card) (nameOf "The Generational Historian")
    kept <- judged (list " {year: 1994}")
    Spec.assertEqWith s "a 2026 Historian leads 1994's Forests" kept []
    wrong <- judged (list " {year: 1993}")
    Spec.assertEqWith s "but not as 1993's" wrong [refused "Forest"]
    one <- judged mixed
    Spec.assertEqWith s "2007's Giant Growth alone is refused" one [refused "Giant Growth"]
    historian <- S.printingOf s registry "The Generational Historian"
    -- Of no known printing, so of no year either.
    forests <- deckOf s registry [("Forest", 99)] []
    let unchosen = Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat RuleFamily.Commander Nothing Set.empty) Nothing forests {Deck.commander = Map.singleton historian 1}
    Spec.assertEqWith s "no year, no card" unchosen [refused "Forest"]

  Spec.it s "a Built Bear with nothing circled is legal" $ do
    bare <- violations s registry RuleFamily.Constructed [("Mountain", 59), ("Built Bear", 1)] []
    Spec.assertEqWith s "nothing circled" bare []

  Spec.it s "CR 207.5: a sideboard Mountain circling two colours is refused" $ do
    mountain <- S.printingOf s registry "Mountain"
    deck <- deckOf s registry [("Mountain", 60)] []
    let found = Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat RuleFamily.Limited Nothing Set.empty) Nothing deck {Deck.sideboard = Map.singleton mountain {Printing.circled = Set.fromList [Color.Red, Color.Green]} 1}
    Spec.assertEqWith s "violations" found [Violation.MiscircledCard (nameOf "Mountain") 2 0]

  Spec.it s "CR 903.5: Krenko leading Lightning Bolt and 98 Mountains is a legal Commander deck" $ do
    found <- ledViolationsNamed checkerNamed s registry "commander" ["Krenko, Mob Boss"] [("Lightning Bolt", 1), ("Mountain", 98)] []
    Spec.assertEqWith s "violations" found []

  Spec.it s "CR 903.5c: Brainstorm is outside Krenko's colour identity" $ do
    found <- ledViolationsNamed checkerNamed s registry "commander" ["Krenko, Mob Boss"] [("Brainstorm", 1), ("Mountain", 98)] []
    Spec.assertEqWith s "violations" found [Violation.OutsideColorIdentity (nameOf "Brainstorm")]

  Spec.it s "CR 903.5c: Transguild Courier is outside Krenko's colour identity by the colours it defines" $ do
    found <- ledViolationsNamed checkerNamed s registry "commander" ["Krenko, Mob Boss"] [("Transguild Courier", 1), ("Mountain", 98)] []
    Spec.assertEqWith s "violations" found [Violation.OutsideColorIdentity (nameOf "Transguild Courier")]

  Spec.it s "CR 903.4 / 903.5c: Fallaji Wayfarer's all colors leave its identity green, so it is inside Ezuri's and outside Krenko's" $ do
    green <- ledViolations s registry RuleFamily.Commander ["Ezuri, Renegade Leader"] [("Fallaji Wayfarer", 1), ("Forest", 98)] []
    Spec.assertEqWith s "under Ezuri" green []
    red <- ledViolations s registry RuleFamily.Commander ["Krenko, Mob Boss"] [("Fallaji Wayfarer", 1), ("Mountain", 98)] []
    Spec.assertEqWith s "under Krenko" red [Violation.OutsideColorIdentity (nameOf "Fallaji Wayfarer")]

  Spec.it s "CR 903.5: the commander is checked against the pool too, which bans Golos" $ do
    found <- ledViolationsNamed checkerNamed s registry "commander" ["Golos, Tireless Pilgrim"] [("Mountain", 99)] []
    Spec.assertEqWith s "violations" found [Violation.BannedCard (nameOf "Golos, Tireless Pilgrim")]

  Spec.it s "CR 903.5d: a Plains is outside Krenko's colour identity by the mana it makes" $ do
    found <- ledViolations s registry RuleFamily.Commander ["Krenko, Mob Boss"] [("Plains", 1), ("Mountain", 98)] []
    Spec.assertEqWith s "violations" found [Violation.OutsideColorIdentity (nameOf "Plains")]

  Spec.it s "CR 903.5b: two Lightning Bolt in a Commander deck are one too many" $ do
    found <- ledViolations s registry RuleFamily.Commander ["Krenko, Mob Boss"] [("Lightning Bolt", 2), ("Mountain", 97)] []
    Spec.assertEqWith s "violations" found [Violation.TooManyCopies Nothing (nameOf "Lightning Bolt") 2 1]

  Spec.it s "CR 903.5b: a second Krenko beside the commander is one too many" $ do
    found <- ledViolations s registry RuleFamily.Commander ["Krenko, Mob Boss"] [("Krenko, Mob Boss", 1), ("Mountain", 98)] []
    Spec.assertEqWith s "violations" found [Violation.TooManyCopies Nothing (nameOf "Krenko, Mob Boss") 2 1]

  Spec.it s "CR 903.5a: a Commander deck is exactly 100 cards, its commander included" $ do
    small <- ledViolations s registry RuleFamily.Commander ["Krenko, Mob Boss"] [("Lightning Bolt", 1), ("Mountain", 97)] []
    Spec.assertEqWith s "99" small [Violation.TooFewCards Nothing 99 100]
    large <- ledViolations s registry RuleFamily.Commander ["Krenko, Mob Boss"] [("Lightning Bolt", 1), ("Mountain", 99)] []
    Spec.assertEqWith s "101" large [Violation.TooManyCards 101 100]

  Spec.it s "CR 903.5e: Whtz, the Bibliophile lifts CR 903.5a's maximum for the deck it leads" $ do
    whtz <- ledViolationsNamed checkerNamed s registry "commander" ["Whtz, the Bibliophile"] [("Plains", 100)] []
    Spec.assertEqWith s "Whtz leading 101" whtz []
    other <- ledViolationsNamed checkerNamed s registry "commander" ["Cho-Manno, Revolutionary"] [("Plains", 100)] []
    Spec.assertEqWith s "Cho-Manno leading 101" other [Violation.TooManyCards 101 100]
    small <- ledViolationsNamed checkerNamed s registry "commander" ["Whtz, the Bibliophile"] [("Plains", 98)] []
    Spec.assertEqWith s "Whtz leading 99" small [Violation.TooFewCards Nothing 99 100]

  Spec.it s "CR 903.5e: The Zonian Brawler leads a deck of 60 cards, up to CR 903.5a's 100" $ do
    let led n = ledViolations s registry RuleFamily.Commander ["The Zonian Brawler"] [("Mountain", n)] []
    least <- led 59
    Spec.assertEqWith s "60" least []
    small <- led 58
    Spec.assertEqWith s "59" small [Violation.TooFewCards Nothing 59 60]
    most <- led 99
    Spec.assertEqWith s "100" most []
    large <- led 100
    Spec.assertEqWith s "101" large [Violation.TooManyCards 101 100]

  Spec.it s "CR 903.5e: Seluma, Light of Aysen admits Angel and basic land cards of any colour identity" $ do
    seluma <- ledViolationsNamed checkerNamed s registry "commander" ["Seluma, Light of Aysen"] [("Illusory Angel", 1), ("Island", 1), ("Plains", 97)] []
    Spec.assertEqWith s "Seluma leading a blue Angel and an Island" seluma []
    other <- ledViolationsNamed checkerNamed s registry "commander" ["Cho-Manno, Revolutionary"] [("Illusory Angel", 1), ("Island", 1), ("Plains", 97)] []
    Spec.assertEqWith s "Cho-Manno leading both" other [Violation.OutsideColorIdentity (nameOf "Illusory Angel"), Violation.OutsideColorIdentity (nameOf "Island")]
    brainstorm <- ledViolationsNamed checkerNamed s registry "commander" ["Seluma, Light of Aysen"] [("Brainstorm", 1), ("Plains", 98)] []
    Spec.assertEqWith s "Seluma leading a blue non-Angel" brainstorm [Violation.OutsideColorIdentity (nameOf "Brainstorm")]

  Spec.it s "CR 903.3a: a legendary sorcery that can be your commander leads a deck" $ do
    ashaya <- ledViolations s registry RuleFamily.Commander ["Ashaya's Enduring Bond"] [("Mountain", 50), ("Forest", 49)] []
    Spec.assertEqWith s "Ashaya's Enduring Bond leading" ashaya []

  Spec.it s "CR 903.3a: a nonlegendary sorcery that can be your commander leads a deck" $ do
    comma <- ledViolations s registry RuleFamily.Commander ["Lava, Axe"] [("Mountain", 99)] []
    Spec.assertEqWith s "Lava, Axe leading" comma []
    plain <- ledViolations s registry RuleFamily.Commander ["Lava Axe"] [("Mountain", 99)] []
    Spec.assertEqWith s "Lava Axe leading" plain [Violation.IllegalCommander (nameOf "Lava Axe")]

  Spec.it s "CR 903.5e: Grizzlegom, Hurloon Hero admits land cards of any colour identity" $ do
    lands <- ledViolations s registry RuleFamily.Commander ["Grizzlegom, Hurloon Hero"] [("Watery Grave", 1), ("Island", 1), ("Mountain", 97)] []
    Spec.assertEqWith s "Grizzlegom leading blue and black lands" lands []
    spell <- ledViolations s registry RuleFamily.Commander ["Grizzlegom, Hurloon Hero"] [("Brainstorm", 1), ("Mountain", 98)] []
    Spec.assertEqWith s "Grizzlegom leading a blue spell" spell [Violation.OutsideColorIdentity (nameOf "Brainstorm")]

  Spec.it s "CR 903.5e: Maular, the Next Evolution admits creature cards of mana value 7 or greater of any colour identity" $ do
    large <- ledViolations s registry RuleFamily.Commander ["Maular, the Next Evolution"] [("Tidal Kraken", 1), ("Island", 1), ("Forest", 97)] []
    Spec.assertEqWith s "Maular leading a blue eight-drop" large []
    small <- ledViolations s registry RuleFamily.Commander ["Maular, the Next Evolution"] [("Mahamoti Djinn", 1), ("Forest", 98)] []
    Spec.assertEqWith s "Maular leading a blue six-drop" small [Violation.OutsideColorIdentity (nameOf "Mahamoti Djinn")]

  Spec.it s "CR 903.5e: Arvad of the Weatherlight admits legendary permanent cards of any colour identity" $ do
    permanent <- ledViolations s registry RuleFamily.Commander ["Arvad of the Weatherlight"] [("Krenko, Mob Boss", 1), ("Plains", 98)] []
    Spec.assertEqWith s "Arvad leading a red legendary creature" permanent []
    others <- ledViolations s registry RuleFamily.Commander ["Arvad of the Weatherlight"] [("Goblin Piker", 1), ("Jaya's Immolating Inferno", 1), ("Plains", 97)] []
    Spec.assertEqWith s "Arvad leading a red creature and a red legendary sorcery" others [Violation.OutsideColorIdentity (nameOf "Goblin Piker"), Violation.OutsideColorIdentity (nameOf "Jaya's Immolating Inferno")]

  Spec.it s "CR 903.5e: Daxiver, Izzet Electromancer admits instant and sorcery cards of any colour identity" $ do
    spells <- ledViolations s registry RuleFamily.Commander ["Daxiver, Izzet Electromancer"] [("Doom Blade", 1), ("Wrath of God", 1), ("Island", 97)] []
    Spec.assertEqWith s "Daxiver leading a black instant and a white sorcery" spells []
    creature <- ledViolations s registry RuleFamily.Commander ["Daxiver, Izzet Electromancer"] [("Llanowar Elves", 1), ("Island", 98)] []
    Spec.assertEqWith s "Daxiver leading a green creature" creature [Violation.OutsideColorIdentity (nameOf "Llanowar Elves")]

  Spec.it s "CR 903.5e: The Mystery Booster's deck holds only playtest cards, Mystery Booster cards and basic lands, of any colour identity" $ do
    let led card = fromList s registry RuleFamily.Commander ["Commander", "1 The Mystery Booster", "Deck", "1 " <> card, "98 Forest"]
        barred card = Violation.ProhibitedCard (nameOf card) (nameOf "The Mystery Booster")
    Foldable.for_ ["Golgari Death Swarm (CMB1) 91", "Abrupt Decay (MB2) 78", "Counterspell (SLD) SCTLR", "Snow-Covered Island"] $ \card -> do
      found <- led card
      Spec.assertEqWith s card found []
    colorless <- led "Ornithopter"
    Spec.assertEqWith s "an ordinary colourless card" colorless [barred "Ornithopter"]
    decay <- led "Abrupt Decay (RTR) 141"
    Spec.assertEqWith s "Abrupt Decay of another set" decay [barred "Abrupt Decay", Violation.OutsideColorIdentity (nameOf "Abrupt Decay")]
    theList <- led "Bonesplitter (PLST) MRD-146"
    Spec.assertEqWith s "a card of The List" theList [barred "Bonesplitter"]

  Spec.it s "CR 702.139a / 903.5c: The Mystery Booster as a companion admits any colour identity, where the deck meets its condition" $ do
    let led commander side cards = fromList s registry RuleFamily.Commander (["Commander", "1 " <> commander, "Deck", "1 Golgari Death Swarm (CMB1) 91"] <> cards <> side)
        booster = ["Companion", "1 The Mystery Booster"]
        swarm = [Violation.OutsideColorIdentity (nameOf "Golgari Death Swarm")]
    met <- led "Narod, the Beige Flower" booster ["98 Forest"]
    Spec.assertEqWith s "met" met []
    without <- led "Narod, the Beige Flower" [] ["98 Forest"]
    Spec.assertEqWith s "no companion" without (Violation.OutsideColorIdentity (nameOf "Forest") : swarm)
    unmet <- led "Krenko, Mob Boss" booster ["98 Mountain"]
    Spec.assertEqWith s "a commander the condition refuses" unmet swarm

  Spec.it s "CR 903.5e: The Everforger admits artifact creature and Equipment cards of any colour identity" $ do
    kinds <- ledViolations s registry RuleFamily.Commander ["The Everforger"] [("Porcelain Legionnaire", 1), ("Embercleave", 1), ("Island", 97)] []
    Spec.assertEqWith s "the Everforger leading a white artifact creature and a red Equipment" kinds []
    creature <- ledViolations s registry RuleFamily.Commander ["The Everforger"] [("Goblin Piker", 1), ("Island", 98)] []
    Spec.assertEqWith s "the Everforger leading a red creature that is no artifact" creature [Violation.OutsideColorIdentity (nameOf "Goblin Piker")]

  Spec.it s "CR 903.5e: The Waffle Restaurant admits cards of any colour identity that can create Food tokens" $ do
    let led card = ledViolations s registry RuleFamily.Commander ["The Waffle Restaurant"] [(card, 1), ("Island", 98)] []
        admits card why = led card >>= \found -> Spec.assertEqWith s (card <> ": " <> why) found []
        refuses card why = led card >>= \found -> Spec.assertEqWith s (card <> ": " <> why) found [Violation.OutsideColorIdentity (nameOf card)]
    admits "Gilded Goose" "its trigger creates one"
    admits "Curious Pair" "its Adventure does"
    admits "Peregrin Took" "its replacement does"
    refuses "Raise the Alarm" "its tokens are no Foods"
    refuses "Sundering Growth" "it copies whatever token there is"
    refuses "Wolf's Quarry" "the ability is its token's"

  Spec.it s "CR 903.5e: Valko Indorian admits Phyrexian cards of any colour identity" $ do
    phyrexian <- ledViolations s registry RuleFamily.Commander ["Valko Indorian"] [("Porcelain Legionnaire", 1), ("Island", 1), ("Swamp", 97)] []
    Spec.assertEqWith s "Valko leading a white Phyrexian" phyrexian []
    other <- ledViolations s registry RuleFamily.Commander ["Valko Indorian"] [("Goblin Piker", 1), ("Swamp", 98)] []
    Spec.assertEqWith s "Valko leading a red Goblin" other [Violation.OutsideColorIdentity (nameOf "Goblin Piker")]

  Spec.it s "CR 903.5e: Valko Indorian, Researcher admits artifacts and enchantments of any colour identity" $ do
    admitted <- ledViolations s registry RuleFamily.Commander ["Valko Indorian, Researcher"] [("Furnace of Rath", 1), ("Sphinx of the Steel Wind", 1), ("Island", 97)] []
    Spec.assertEqWith s "a red enchantment and a black artifact" admitted []
    other <- ledViolations s registry RuleFamily.Commander ["Valko Indorian, Researcher"] [("Goblin Piker", 1), ("Island", 98)] []
    Spec.assertEqWith s "a red Goblin" other [Violation.OutsideColorIdentity (nameOf "Goblin Piker")]

  Spec.it s "CR 903.5e: The Paradise Bird admits cards of any colour identity" $ do
    found <- ledViolations s registry RuleFamily.Commander ["The Paradise Bird"] [("Goblin Piker", 1), ("Island", 49), ("Swamp", 49)] []
    Spec.assertEqWith s "a red Goblin, Islands and Swamps" found []

  Spec.it s "CR 903.5a: The Covert Blue Mage has no maximum deck size, and Krenko's deck has" $ do
    mage <- ledViolations s registry RuleFamily.Commander ["The Covert Blue Mage"] [("Island", 119)] []
    Spec.assertEqWith s "120 cards" mage []
    krenko <- ledViolations s registry RuleFamily.Commander ["Krenko, Mob Boss"] [("Mountain", 119)] []
    Spec.assertEqWith s "Krenko's 120" krenko [Violation.TooManyCards 120 100]

  Spec.it s "CR 903.5e: Tolabow, Loch Rascal admits instant and sorcery cards of one chosen colour more" $ do
    black <- ledViolationsNamed checkerNamed s registry "commander" ["Tolabow, Loch Rascal"] [("Doom Blade", 1), ("Sign in Blood", 1), ("Swamp", 1), ("Island", 96)] []
    Spec.assertEqWith s "Tolabow leading a black instant, a black sorcery and a Swamp" black []
    other <- ledViolationsNamed checkerNamed s registry "commander" ["Tolabow, Loch Rascal"] [("Doom Blade", 1), ("Day of Judgment", 1), ("Island", 97)] []
    Spec.assertEqWith s "Tolabow leading a black instant and a white sorcery" other [Violation.OutsideColorIdentity (nameOf "Doom Blade")]
    most <- ledViolationsNamed checkerNamed s registry "commander" ["Tolabow, Loch Rascal"] [("Doom Blade", 1), ("Sign in Blood", 1), ("Day of Judgment", 1), ("Island", 96)] []
    Spec.assertEqWith s "Tolabow leading two black spells and a white one" most [Violation.OutsideColorIdentity (nameOf "Day of Judgment")]
    beyond <- ledViolationsNamed checkerNamed s registry "commander" ["Tolabow, Loch Rascal"] [("Crackling Doom", 1), ("Phyrexian Arena", 1), ("Island", 97)] []
    Spec.assertEqWith s "Tolabow leading a three-colour instant and a black enchantment" beyond [Violation.OutsideColorIdentity (nameOf "Crackling Doom"), Violation.OutsideColorIdentity (nameOf "Phyrexian Arena")]
    control <- ledViolationsNamed checkerNamed s registry "commander" ["Krenko, Mob Boss"] [("Lightning Bolt", 1), ("Doom Blade", 1), ("Mountain", 97)] []
    Spec.assertEqWith s "Krenko leading a black instant" control [Violation.OutsideColorIdentity (nameOf "Doom Blade")]

  Spec.it s "CR 101.1: Mister Cheddar, Cheese Sliver admits any number of a Sliver card as commander" $ do
    slivers <- ledViolations s registry RuleFamily.Commander ["Mister Cheddar, Cheese Sliver"] [("Clot Sliver", 30), ("Swamp", 69)] []
    Spec.assertEqWith s "thirty Clot Slivers" slivers []
    rats <- ledViolations s registry RuleFamily.Commander ["Mister Cheddar, Cheese Sliver"] [("Typhoid Rats", 2), ("Swamp", 97)] []
    Spec.assertEqWith s "two Typhoid Rats" rats [Violation.TooManyCopies Nothing (nameOf "Typhoid Rats") 2 1]
    main <- ledViolations s registry RuleFamily.Commander ["Krenko, Mob Boss"] [("Mister Cheddar, Cheese Sliver", 1), ("Clot Sliver", 2), ("Mountain", 96)] []
    Spec.assertEqWith s "in the deck, not leading it" (filter (/= Violation.OutsideColorIdentity (nameOf "Mister Cheddar, Cheese Sliver")) (filter (/= Violation.OutsideColorIdentity (nameOf "Clot Sliver")) main)) [Violation.TooManyCopies Nothing (nameOf "Clot Sliver") 2 1]

  Spec.it s "CR 903.3: a Commander deck with no commander is refused" $ do
    found <- ledViolations s registry RuleFamily.Commander [] [("Mountain", 100)] []
    Spec.assertEqWith s "violations" found [Violation.NoCommander]

  Spec.it s "Mothers Yamazaki partners with itself: two lead one Commander deck, three do not fit in it" $ do
    let mothers = CardName.MkCardName (Text.pack "Mothers Yamazaki")
    both <- ledViolations s registry RuleFamily.Commander ["Mothers Yamazaki", "Mothers Yamazaki"] [("Mountain", 49), ("Plains", 49)] []
    Spec.assertEqWith s "both as commanders" both []
    third <- ledViolations s registry RuleFamily.Commander ["Mothers Yamazaki", "Mothers Yamazaki"] [("Mothers Yamazaki", 1), ("Mountain", 48), ("Plains", 49)] []
    Spec.assertEqWith s "a third" third [Violation.TooManyCopies Nothing mothers 3 2]

  Spec.it s "CR 702.124h: Rograkh beside Shimatsu, who has no partner, is refused" $ do
    refused <- ledViolations s registry RuleFamily.Commander ["Rograkh, Son of Rohgahh", "Shimatsu the Bloodcloaked"] [("Mountain", 98)] []
    Spec.assertEqWith s "refused" refused [Violation.IllegalCommander (nameOf "Rograkh, Son of Rohgahh"), Violation.IllegalCommander (nameOf "Shimatsu the Bloodcloaked")]
    partners <- ledViolations s registry RuleFamily.Commander ["Rograkh, Son of Rohgahh", "Akiri, Line-Slinger"] [("Mountain", 97), ("Plains", 1)] []
    Spec.assertEqWith s "control leg: Rograkh beside Akiri, both with partner, and her white" partners []

  Spec.it s "CR 702.124i: ready to run and partner\8212King and Queen each pair only with themselves" $ do
    runners <- ledViolations s registry RuleFamily.Commander ["The Bear Force Pilot Runner", "The Gunky Runner"] [("Forest", 49), ("Swamp", 49)] []
    Spec.assertEqWith s "two ready to run" runners []
    royals <- ledViolations s registry RuleFamily.Commander ["The King of Grixis", "The Queen of Wolves"] [("Forest", 98)] []
    Spec.assertEqWith s "the King and the Queen" royals []
    crossed <- ledViolations s registry RuleFamily.Commander ["The Bear Force Pilot Runner", "The Queen of Wolves"] [("Forest", 98)] []
    Spec.assertEqWith s "a runner and the Queen" (take 2 crossed) [Violation.IllegalCommander (nameOf "The Bear Force Pilot Runner"), Violation.IllegalCommander (nameOf "The Queen of Wolves")]

  Spec.it s "CR 903.3: The Knight of Land Drops leads beside any legendary Knight" $ do
    knights <- ledViolations s registry RuleFamily.Commander ["The Knight of Land Drops", "Syr Konrad, the Grim"] [("Mountain", 49), ("Swamp", 49)] []
    Spec.assertEqWith s "Syr Konrad, who has no partner" knights []
    common <- ledViolations s registry RuleFamily.Commander ["The Knight of Land Drops", "Black Knight"] [("Mountain", 98)] []
    Spec.assertEqWith s "a Knight that is not legendary" (take 2 common) [Violation.IllegalCommander (nameOf "Black Knight"), Violation.IllegalCommander (nameOf "The Knight of Land Drops")]
    goblin <- ledViolations s registry RuleFamily.Commander ["Krenko, Mob Boss", "The Knight of Land Drops"] [("Mountain", 98)] []
    Spec.assertEqWith s "a legendary Goblin" goblin [Violation.IllegalCommander (nameOf "Krenko, Mob Boss"), Violation.IllegalCommander (nameOf "The Knight of Land Drops")]

  Spec.it s "CR 903.3 / 205.4: a card its fellow commander makes legendary leads, where CR 903.3 allows it once legendary" $ do
    promoted <- ledViolations s registry RuleFamily.Commander ["Sol, Advocate Eternal", "Memnite"] [("Forest", 98)] []
    Spec.assertEqWith s "Memnite beside Sol" promoted []
    instant <- ledViolations s registry RuleFamily.Commander ["Opt", "Sol, Advocate Eternal"] [("Forest", 98)] []
    Spec.assertEqWith s "an instant beside Sol" instant [Violation.IllegalCommander (nameOf "Opt"), Violation.IllegalCommander (nameOf "Sol, Advocate Eternal")]
    identity <- ledViolations s registry RuleFamily.Commander ["Memnite", "Wizard from Beyond"] [("Mountain", 98)] []
    Spec.assertEqWith s "both commanders' colours are the deck's (CR 903.4)" identity []

  Spec.it s "CR 903.5f / 702.139a: a Commander deck has no sideboard but its companion" $ do
    companion <- ledViolations s registry RuleFamily.Commander ["Krenko, Mob Boss"] [("Lightning Bolt", 1), ("Mountain", 98)] [("Zirda, the Dawnwaker", 1)]
    Spec.assertEqWith s "Zirda" companion []
    more <- ledViolations s registry RuleFamily.Commander ["Krenko, Mob Boss"] [("Lightning Bolt", 1), ("Mountain", 98)] [("Zirda, the Dawnwaker", 1), ("Lightning Bolt", 1)]
    Spec.assertEqWith s "Zirda and a Lightning Bolt" more [Violation.SideboardTooLarge 2 1]
    bolt <- ledViolations s registry RuleFamily.Commander ["Krenko, Mob Boss"] [("Lightning Bolt", 1), ("Mountain", 98)] [("Lightning Bolt", 1)]
    Spec.assertEqWith s "a Lightning Bolt" bolt [Violation.SideboardTooLarge 1 0]

  Spec.it s "CR 903.5: a Commander deck breaking four rules reports all four" $ do
    found <- ledViolations s registry RuleFamily.Commander ["Krenko, Mob Boss"] [("Lightning Bolt", 2), ("Brainstorm", 1), ("Mountain", 95)] [("Lightning Bolt", 1)]
    Spec.assertEqWith s "violations" found [Violation.TooFewCards Nothing 99 100, Violation.TooManyCopies Nothing (nameOf "Lightning Bolt") 2 1, Violation.SideboardTooLarge 1 0, Violation.OutsideColorIdentity (nameOf "Brainstorm")]

  Spec.it s "CR 903.12d: a Brawl deck is exactly 60 cards" $ do
    legal <- ledViolationsNamed checkerNamed s registry "brawl" ["Krenko, Mob Boss"] [("Mountain", 59)] []
    Spec.assertEqWith s "60" legal []
    large <- ledViolationsNamed checkerNamed s registry "brawl" ["Krenko, Mob Boss"] [("Mountain", 99)] []
    Spec.assertEqWith s "100" large [Violation.TooManyCards 100 60]

  Spec.it s "CR 903.12b: Lightning Bolt is not in a Brawl deck's Standard pool" $ do
    found <- ledViolationsNamed checkerNamed s registry "brawl" ["Krenko, Mob Boss"] [("Lightning Bolt", 1), ("Mountain", 58)] []
    Spec.assertEqWith s "violations" found [Violation.NotLegalCard (nameOf "Lightning Bolt")]

  -- The settings say nothing of Brawl, so the format alone admits Karn.
  Spec.it s "CR 903.12c / 903.12e: Karn Liberated leads a Brawl deck of Mountains, and no Commander deck" $ do
    brawl <- ledViolations s registry RuleFamily.Brawl ["Karn Liberated"] [("Mountain", 59)] []
    Spec.assertEqWith s "Brawl" brawl []
    commander <- ledViolations s registry RuleFamily.Commander ["Karn Liberated"] [("Mountain", 99)] []
    Spec.assertEqWith s "Commander" commander [Violation.IllegalCommander (nameOf "Karn Liberated"), Violation.OutsideColorIdentity (nameOf "Mountain")]

  Spec.it s "CR 903.12e: a colourless Brawl commander admits basic lands of one type only" $ do
    found <- ledViolations s registry RuleFamily.Brawl ["Karn Liberated"] [("Mountain", 30), ("Plains", 29)] []
    Spec.assertEqWith s "violations" found [Violation.OutsideColorIdentity (nameOf "Plains")]

  -- CR 903.4b: both Pipers chose red, so they are one printing twice.
  Spec.it s "CR 903.13e / 903.13f: two The Prismatic Piper lead a 70-card Commander Draft deck with three Lightning Bolt, and no Commander deck" $ do
    piper <- S.printingOf s registry "The Prismatic Piper"
    deck <- deckOf s registry [("Lightning Bolt", 3), ("Mountain", 65)] []
    let led = deck {Deck.commander = Map.singleton piper {Printing.chosenColor = Just Color.Red} 2}
    checker <- checkerNamed (Text.pack "commanderdraft")
    draft <- either (Spec.assertFailure s . Text.unpack) (\known -> pure (known GameSettings.plain Nothing led)) checker
    Spec.assertEqWith s "Commander Draft" draft []
    let commander = Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat RuleFamily.Commander Nothing Set.empty) Nothing led
    Spec.assertEqWith s "Commander" commander [Violation.TooFewCards Nothing 70 100, Violation.TooManyCopies Nothing (nameOf "Lightning Bolt") 3 1, Violation.TooManyCopies Nothing (nameOf "The Prismatic Piper") 2 1]

  Spec.it s "CR 903.13e / 903.13f(2): a Commander Draft deck draws on its card pool, but for two The Prismatic Piper leading it" $ do
    piper <- S.printingOf s registry "The Prismatic Piper"
    deck <- deckOf s registry [("Lightning Bolt", 3), ("Mountain", 65)] []
    let draft boosters = Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat RuleFamily.CommanderDraft Nothing (Set.fromList boosters)) (Just (Map.singleton (nameOf "Lightning Bolt") 3))
        led = deck {Deck.commander = Map.singleton piper {Printing.chosenColor = Just Color.Red} 2}
    Spec.assertEqWith s "Commander Legends" (draft [DraftBooster.CommanderLegends] led) []
    Spec.assertEqWith s "Battle for Baldur's Gate" (draft [DraftBooster.BattleForBaldursGate] led) [Violation.NotInCardPool (nameOf "The Prismatic Piper")]
    let main = led {Deck.cards = Map.insert piper 1 (Deck.cards led)}
    Spec.assertEqWith s "a third in the deck" (draft [DraftBooster.CommanderLegends] main) [Violation.TooManyCopies Nothing (nameOf "The Prismatic Piper") 3 2]

  Spec.it s "CR 903.13f(1): a Commander Draft deck is at least 60 cards" $ do
    small <- ledViolations s registry RuleFamily.CommanderDraft ["Krenko, Mob Boss"] [("Mountain", 58)] []
    Spec.assertEqWith s "59" small [Violation.TooFewCards Nothing 59 60]

  Spec.it s "CR 903.13f(3): only a Commander Masters draft pairs Krenko with Shimatsu" $ do
    deck <- ledBy s registry ["Krenko, Mob Boss", "Shimatsu the Bloodcloaked"] [("Mountain", 58)] []
    let draft boosters = Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat RuleFamily.CommanderDraft Nothing (Set.fromList boosters)) Nothing deck
    Spec.assertEqWith s "Commander Masters" (draft [DraftBooster.CommanderLegends, DraftBooster.CommanderMasters]) []
    Spec.assertEqWith s "Commander Legends" (draft [DraftBooster.CommanderLegends]) [Violation.IllegalCommander (nameOf "Krenko, Mob Boss"), Violation.IllegalCommander (nameOf "Shimatsu the Bloodcloaked")]

  Spec.it s "CR 903.13a / 903.13g: a Commander Draft deck is limited play in a Commander game" $ do
    deck <- ledBy s registry ["Krenko, Mob Boss"] [("Mountain", 59)] []
    sheets <- committedSheets dataRoot s
    let draft = Legality.check LegalityTable.empty GameSettings.plain (Format.MkFormat RuleFamily.CommanderDraft Nothing Set.empty) Nothing
    Spec.assertEqWith s "CR 123.2b: two sticker sheets" (draft deck {Deck.stickerSheets = Seq.fromList (take 2 sheets)}) []
    attractions <- withSideDecks s registry RuleFamily.CommanderDraft GameSettings.plain deck [(SideDeck.Attraction, [("Bumper Cars", 3)])] Nothing
    Spec.assertEqWith s "CR 718.2b: three Bumper Cars" attractions []
    schemes <- withSideDecks s registry RuleFamily.CommanderDraft GameSettings.plain deck [(SideDeck.Scheme, [("All in Good Time", 2)])] Nothing
    Spec.assertEqWith s "CR 904.13d: two All in Good Time" schemes [Violation.TooFewCards (Just SideDeck.Scheme) 2 10, Violation.TooManyCopies (Just SideDeck.Scheme) (nameOf "All in Good Time") 2 1]

  Spec.it s "parun play --format refuses a name with no format file"
    . S.withCorpusDir "legality-play-nonesuch" [("legal.txt", Text.pack "4 Grizzly Bears\n56 Mountain\n")]
    $ \dir -> do
      result <- started dataRoot reference GameSettings.plain (Just (Text.pack "nonesuch")) [dir <> "/legal.txt", dir <> "/legal.txt"]
      Spec.assertEqWith s "refused" result (Left (fmap Text.pack [dir <> "/legal.txt: not a format: nonesuch", dir <> "/legal.txt: not a format: nonesuch"]))

  Spec.it s "parun play --format constructed refuses five Grizzly Bears before the game starts"
    . S.withCorpusDir "legality-play" [("bears.txt", Text.pack "5 Grizzly Bears\n55 Mountain\n"), ("legal.txt", Text.pack "4 Grizzly Bears\n56 Mountain\n")]
    $ \dir -> do
      result <- started dataRoot reference GameSettings.plain (Just (Text.pack "constructed")) [dir <> "/bears.txt", dir <> "/legal.txt"]
      Spec.assertEqWith s "refused" result (Left (fmap Text.pack [dir <> "/bears.txt: 5 copies of Grizzly Bears, more than 4"]))

  Spec.it s "parun play --format vintage refuses two Black Lotus before the game starts"
    . S.withCorpusDir "legality-play-vintage" [("lotus.txt", Text.pack "1 Black Lotus\n59 Mountain\nSideboard\n1 Black Lotus\n"), ("legal.txt", Text.pack "1 Black Lotus\n59 Mountain\n")]
    $ \dir -> do
      result <- started dataRoot reference GameSettings.plain (Just (Text.pack "vintage")) [dir <> "/lotus.txt", dir <> "/legal.txt"]
      Spec.assertEqWith s "refused" result (Left (fmap Text.pack [dir <> "/lotus.txt: 2 copies of Black Lotus, more than 1"]))

  Spec.it s "CR 407.3 a game starts with an ante card only when it is played for ante"
    . S.withCorpusDir "legality-play-ante" [("amulet.txt", Text.pack "Format: constructed\n1 Amulet of Quoz\n59 Mountain\n")]
    $ \dir -> do
      plain <- started dataRoot reference GameSettings.plain Nothing [dir <> "/amulet.txt", dir <> "/amulet.txt"]
      Spec.assertEqWith s "not for ante" plain (Left (fmap Text.pack [dir <> "/amulet.txt: Amulet of Quoz is an ante card in a game not for ante", dir <> "/amulet.txt: Amulet of Quoz is an ante card in a game not for ante"]))
      ante <- started dataRoot reference GameSettings.plain {GameSettings.ante = True} Nothing [dir <> "/amulet.txt", dir <> "/amulet.txt"]
      Spec.assertEqWith s "for ante" ante (Right (Just (Format.MkFormat RuleFamily.Constructed Nothing Set.empty)))

  Spec.it s "parun play with no --format refuses a Format: limited list of 39 cards"
    . S.withCorpusDir "legality-play-header" [("small.txt", Text.pack "Format: limited\n4 Grizzly Bears\n35 Mountain\n"), ("legal.txt", Text.pack "4 Grizzly Bears\n56 Mountain\n")]
    $ \dir -> do
      result <- started dataRoot reference GameSettings.plain Nothing [dir <> "/small.txt", dir <> "/legal.txt"]
      Spec.assertEqWith s "refused" result (Left (fmap Text.pack [dir <> "/small.txt: 39 cards in the deck, fewer than 40"]))

  Spec.it s "parun play --format vintage refuses a Format: modern list"
    . S.withCorpusDir "legality-play-disagrees" [("modern.txt", Text.pack "Format: modern\n60 Mountain\n"), ("legal.txt", Text.pack "60 Mountain\n")]
    $ \dir -> do
      result <- started dataRoot reference GameSettings.plain (Just (Text.pack "vintage")) [dir <> "/modern.txt", dir <> "/legal.txt"]
      Spec.assertEqWith s "refused" result (Left (fmap Text.pack [dir <> "/modern.txt: line 1: the list names the format modern, not vintage"]))

  -- The format a game starts under when no --format names one. Neither
  -- command's game is played here: RecordSpec's Yorion, Sky Nomad case is a
  -- format reaching the game and being read there (CR 702.139a, #6724).
  Spec.it s "CR 100.2a parun match settles on the format one header names"
    . S.withCorpusDir "legality-match-header-game" [("one.txt", yorionList Nothing), ("two.txt", yorionList (Just "constructed"))]
    $ \dir -> do
      format <- started dataRoot reference GameSettings.plain Nothing [dir <> "/one.txt", dir <> "/two.txt"]
      Spec.assertEqWith s "the header's format" format (Right (Just (Format.MkFormat RuleFamily.Constructed Nothing Set.empty)))

  Spec.it s "parun play refuses lists whose headers name different formats"
    . S.withCorpusDir "legality-play-headers-disagree" [("constructed.txt", Text.pack "Format: constructed\n60 Mountain\n"), ("limited.txt", Text.pack "Format: limited\n60 Mountain\n")]
    $ \dir -> do
      result <- started dataRoot reference GameSettings.plain Nothing [dir <> "/constructed.txt", dir <> "/limited.txt"]
      Spec.assertEqWith s "refused" result (Left (fmap Text.pack [dir <> "/constructed.txt names constructed, " <> dir <> "/limited.txt names limited; name one with --format"]))

  Spec.it s "CR 100.2b parun play checks a list with no header against the format the other names"
    . S.withCorpusDir "legality-play-unheaded" [("small.txt", Text.pack "4 Grizzly Bears\n35 Mountain\n"), ("limited.txt", Text.pack "Format: limited\n4 Grizzly Bears\n36 Mountain\n")]
    $ \dir -> do
      result <- started dataRoot reference GameSettings.plain Nothing [dir <> "/small.txt", dir <> "/limited.txt"]
      Spec.assertEqWith s "refused" result (Left (fmap Text.pack [dir <> "/small.txt: 39 cards in the deck, fewer than 40"]))

  Spec.it s "a pasted deck list naming a card the pool lacks is refused, naming it" $ do
    problems <- Command.check dataRoot reference (Text.pack "59 Forest\n1 No Such Card\n")
    Spec.assertBool s (Foldable.any (Text.isInfixOf (Text.pack "No Such Card")) problems) (show problems)

  Spec.it s "a pasted deck list's every misspelt name is refused, unlabelled, offering the nearest name" $ do
    problems <- Command.check dataRoot reference (Text.pack "20 Forest\n4 Llanowar Elvs\n4 Grizzly Bears\n4 giant grwth\n")
    Spec.assertEqWith s "both lines" problems [Text.pack "line 2: no card is named Llanowar Elvs; did you mean Llanowar Elves?", Text.pack "line 4: no card is named giant grwth; did you mean Giant Growth?"]

  Spec.it s "CR 100.2a a pasted deck list breaking its header's format is refused" $ do
    problems <- Command.check dataRoot reference (Text.pack "Format: constructed\n40 Forest\n")
    Spec.assertEqWith s "refused" problems [Text.pack "40 cards in the deck, fewer than 60"]

  Spec.it s "a sound pasted deck list is accepted" $ do
    problems <- Command.check dataRoot reference (Text.pack "60 Forest\n")
    Spec.assertEqWith s "accepted" problems []

-- Eighty cards, twenty over constructed's sixty, with Yorion, Sky Nomad as
-- the companion, under a header naming `format` if any.
yorionList :: Maybe String -> Text.Text
yorionList format = Text.pack (foldMap (\name -> "Format: " <> name <> "\n") format <> "4 Grizzly Bears\n76 Forest\nCompanion\n1 Yorion, Sky Nomad\n")

-- The format `parun play` and `parun match` start a game between these lists
-- under, the one `asked` for if any, or why they refuse to (Command.load,
-- Command.settle), in a game with `settings`' options, the cards named looked
-- up in `reference`.
started :: DataRoot.DataRoot -> Registry.Registry Identity.Identity -> GameSettings.GameSettings -> Maybe Text.Text -> [FilePath] -> IO (Either [Text.Text] (Maybe Format.Format))
started dataRoot reference settings asked paths = do
  lists <- traverse (Command.load reference) paths
  either (pure . Left) (Command.settle dataRoot settings asked . zip paths) (sequenceA lists)
