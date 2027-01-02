{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Registry. Every test builds its own corpus in a temporary
-- directory: the committed data/cards is read-only here, and the failure modes
-- (an unknown card, a missing root, a malformed file, two cards claiming one
-- name) have no representative in it -- the last two because the corpus lints
-- in Parun.CardsSpec and Parun.EffectLintSpec forbid them.
module Parun.RegistrySpec where

import qualified Control.Exception as Exception
import qualified Data.Bifunctor as Bifunctor
import qualified Data.ByteString as ByteString
import qualified Data.ByteString.Char8 as ByteString.Char8
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Text.Encoding as Encoding
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CardSpec as CardSpec
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Filter as Engine.Filter
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Exceptions.MissingRoot as MissingRoot
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Interpreter as Interpreter
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Legality as Legality
import qualified Parun.Types.LegalityTable as LegalityTable
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.NameReading as NameReading
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingArt as PrintingArt
import qualified Parun.Types.PrintingEntry as PrintingEntry
import qualified Parun.Types.PrintingFacts as PrintingFacts
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.PrintingTable as PrintingTable
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Rarity as Rarity
import qualified Parun.Types.SetEntry as SetEntry
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Web.CardIndex as CardIndex

-- A registry over a throwaway corpus, handing the case both the root (for the
-- one case that removes a file from it) and the registry itself.
withCorpus :: (Stack.HasCallStack) => String -> [(FilePath, Text.Text)] -> (FilePath -> Registry.Registry IO -> IO a) -> IO a
withCorpus label files action =
  S.withCorpusDir label files (\dir -> Registry.fileRegistry dir >>= action dir)

-- Like withCorpus, but writes a single file's raw bytes rather than Text:
-- withCorpus cannot express a file containing invalid UTF-8, since Text.Text
-- cannot hold one. This exercises Registry.parseCard's decodeUtf8' failure
-- branch, otherwise unreached by any case here.
withInvalidUtf8Corpus :: (Stack.HasCallStack) => String -> (FilePath -> Registry.Registry IO -> IO a) -> IO a
withInvalidUtf8Corpus label action = do
  tmp <- Directory.getTemporaryDirectory
  let dir = tmp <> "/parun-registry-spec-" <> label
      -- Valid JSON except for a lone 0xFF byte inside the name string, which
      -- is not valid UTF-8 on its own (it is never a legal leading byte).
      badBytes =
        ByteString.concat
          [ ByteString.Char8.pack "{\"name\": \"Goblin Piker",
            ByteString.singleton 0xFF,
            ByteString.Char8.pack "\"}"
          ]
  Exception.bracket_
    ( do
        Directory.createDirectoryIfMissing True dir
        ByteString.writeFile (dir <> "/goblin-piker.json") badBytes
    )
    (Directory.removeDirectoryRecursive dir)
    (Registry.fileRegistry dir >>= action dir)

-- An IO action that must fail with a specific exception VALUE. Building a
-- registry throws only for a missing root (MissingRoot); a broken pool answers
-- InvalidCorpus from a lookup instead, asserted on via problemsOf.
--
-- Takes the build itself rather than any IO action: fileRegistry's result is
-- polymorphic in the lookup monad, so naming Registry IO here is what makes
-- these calls unambiguous.
expectException :: (Stack.HasCallStack, Exception.Exception e, Eq e) => Spec.Spec IO n -> String -> e -> IO (Registry.Registry IO) -> IO ()
expectException s label expected action = do
  result <- Exception.try action
  case result of
    Left err -> Spec.assertEqWith s label err expected
    Right _ -> Spec.assertFailure s (label <> ": expected " <> show expected <> ", got a value")

-- The problems an InvalidCorpus carries, for the cases that assert on their
-- content: the lookup or enumeration that reached them must answer one.
problemsOf :: (Stack.HasCallStack) => Spec.Spec IO n -> String -> IO (Either InvalidCorpus.InvalidCorpus a) -> IO [String]
problemsOf s label action = do
  result <- action
  case result of
    Left err -> pure (InvalidCorpus.problems err)
    Right _ -> Spec.assertFailure s (label <> ": expected an InvalidCorpus")

-- Whether a lookup found a card, its InvalidCorpus kept: what lets a case
-- asserting that a lookup still answers name that assertion when it fails.
found :: IO (Either InvalidCorpus.InvalidCorpus (Maybe a)) -> IO (Either InvalidCorpus.InvalidCorpus Bool)
found = fmap (fmap Maybe.isJust)

-- A card's face names, printed order.
faceNames :: Card.Type.Card -> [CardName.CardName]
faceNames = fmap Face.name . NonEmpty.toList . Card.Type.faces

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> DataRoot.DataRoot -> n ()
spec s dataRoot = Spec.describe s "Parun.Registry" $ do
  Spec.it s "a card loads by its real name" $ do
    piker <- S.pikerJson dataRoot
    withCorpus "by-name" [("goblin-piker.json", piker)] $ \_ registry -> do
      p <- S.printingOf s registry "Goblin Piker"
      Spec.assertEq s (S.nameOf $ Printing.card p) . CardName.MkCardName $ Text.pack "Goblin Piker"

  Spec.it s "the same card loads by its slug -- slugify is idempotent" $ do
    piker <- S.pikerJson dataRoot
    withCorpus "by-slug" [("goblin-piker.json", piker)] $ \_ registry -> do
      byName <- Registry.named registry "Goblin Piker"
      bySlug <- Registry.named registry "goblin-piker"
      Spec.assertEq s byName bySlug

  -- CR 709.4a: "Each split card has two names." Neither of them is the joined
  -- string the file is named for, so a lookup by either half's own name is a
  -- map hit under its own key, the same as any other name (#649).
  Spec.it s "CR 709.4a a split card is found by either of its names" $ do
    waxWane <- S.waxWaneJson dataRoot
    withCorpus "split-by-either-name" [("wax-wane.json", waxWane)] $ \_ registry -> do
      byLeft <- Registry.named registry "Wax"
      byRight <- Registry.named registry "Wane"
      Spec.assertEqWith s "the same one card" byLeft byRight
      -- CR 709.2: "each split card is only one card", so what came back is the
      -- whole two-faced card rather than the half that was asked for. Without
      -- this, a fallback that returned some OTHER card entirely would pass the
      -- equality above.
      Spec.assertEqWith
        s
        "both faces"
        (fmap (fmap (fmap Face.name . NonEmpty.toList . Card.Type.faces)) byLeft)
        (Right (Just (fmap (CardName.MkCardName . Text.pack) ["Wax", "Wane"])))
      -- CR 709.4a gives a split card two names and no combined one, so the
      -- joined string is not a name a lookup may ask for -- it survived until
      -- now only because it happened to be the file name (#649).
      byJoined <- Registry.named registry "Wax // Wane"
      Spec.assertEqWith s "and not by the two joined" byJoined (Right Nothing)

  -- A word can recur in a file's name -- Grub, Storied Matriarch // Grub,
  -- Notorious Auntie -- and a lookup by it reaches that one file once, not
  -- once per occurrence, which would read as the card claiming the name twice.
  Spec.it s "a name whose words recur in its file's name reaches that file once" $ do
    waxWane <- S.waxWaneJson dataRoot
    let recurring :: Text.Text
        recurring = Text.Extra.replace ('"' :| "name\": \"Wane\"") (Text.pack "\"name\": \"Wax Wane\"") waxWane
    Spec.assertBool s (recurring /= waxWane) "the fixture's back face was actually renamed"
    withCorpus "recurring" [("wax-wax-wane.json", recurring)] $ \_ registry -> do
      byWord <- found (Registry.named registry "Wax")
      Spec.assertEqWith s "found by the word its file name repeats" byWord (Right True)

  -- The registry reads every file's bytes when it is built and parses them
  -- later, so a file that vanishes in between is still there to parse.
  Spec.it s "a card's file is read when the registry is built: it is still found once its file has vanished" $ do
    piker <- S.pikerJson dataRoot
    withCorpus "cached" [("goblin-piker.json", piker)] $ \root registry -> do
      Directory.removeFile (root <> "/goblin-piker.json")
      afterwards <- found (Registry.named registry "Goblin Piker")
      Spec.assertEqWith s "read at construction, before the file vanished" afterwards (Right True)

  -- A lookup says nothing about files, because it belongs to the interface and
  -- a map-backed registry has no path to report. Nothing says only that no card
  -- has the name; a file that will not parse answers InvalidCorpus instead (the
  -- cases below).
  Spec.it s "an unknown card is missing"
    . withCorpus "missing" []
    $ \_ registry -> do
      result <- Registry.named registry "Goblin Piker"
      Spec.assertEqWith s "missing, by name" result (Right Nothing)

  -- A lazy registry parses what a lookup reaches, so a malformed file is
  -- reported by the lookup that reaches it -- naming it, rather than answering
  -- Nothing as though a broken root were a missing card -- and a lookup that
  -- does not reach it is not poisoned by it. Wax and Wane are the halves of a
  -- file named for neither, which is what shows they resolve without the
  -- fallback over the whole root, which would reach the malformed file.
  Spec.it s "a lookup that reaches a malformed file fails, naming it, and one that does not still answers" $ do
    piker <- S.pikerJson dataRoot
    waxWane <- S.waxWaneJson dataRoot
    withCorpus "malformed" [("goblin-piker.json", piker), ("wax-wane.json", waxWane), ("bird-maiden.json", Text.pack "{oh no")] $ \root registry -> do
      problems <- problemsOf s "malformed" (Registry.named registry "Bird Maiden")
      Spec.assertEqWith s "one problem, for the one bad file" (Foldable.length problems) 1
      Spec.assertBool s (Foldable.any (List.isInfixOf (root <> "/bird-maiden.json")) problems) ("names the path: " <> show problems)
      Spec.assertBool s (not (Foldable.any (List.isInfixOf "goblin-piker") problems)) ("and not the good file: " <> show problems)
      byName <- found (Registry.named registry "Goblin Piker")
      Spec.assertEqWith s "a card filed under its own name still loads" byName (Right True)
      byLeft <- found (Registry.named registry "Wax")
      Spec.assertEqWith s "the left half still loads" byLeft (Right True)
      byRight <- found (Registry.named registry "Wane")
      Spec.assertEqWith s "the right half still loads" byRight (Right True)

  -- A name no file is named for falls back to the whole root, which reaches
  -- every file; index's comment claims it names every offender at once, not
  -- the first (#167), and two bad files are what proves the whole pass runs.
  Spec.it s "a lookup that falls back to the whole root names every malformed file, not just the first" $ do
    withCorpus "malformed-two" [("bird-maiden.json", Text.pack "{oh no"), ("wax-wane.json", Text.pack "[also no")] $ \root registry -> do
      problems <- problemsOf s "malformed-two" (Registry.named registry "Shivan Dragon")
      Spec.assertEqWith s "one problem per bad file" (Foldable.length problems) 2
      Spec.assertBool s (Foldable.any (List.isInfixOf (root <> "/bird-maiden.json")) problems) ("names the first: " <> show problems)
      Spec.assertBool s (Foldable.any (List.isInfixOf (root <> "/wax-wane.json")) problems) ("names the second: " <> show problems)

  -- Enumeration reaches every file, so it is refused over a root holding one
  -- that will not parse rather than quietly listing the rest.
  Spec.it s "the pool's cards are refused over a root holding a malformed file" $ do
    piker <- S.pikerJson dataRoot
    withCorpus "cards-malformed" [("goblin-piker.json", piker), ("bird-maiden.json", Text.pack "{oh no")] $ \root registry -> do
      problems <- problemsOf s "cards-malformed" (Registry.cards registry)
      Spec.assertBool s (Foldable.any (List.isInfixOf (root <> "/bird-maiden.json")) problems) ("names the path: " <> show problems)
    withCorpus "cards-sound" [("goblin-piker.json", piker)] $ \_ registry -> do
      listed <- Registry.cards registry
      Spec.assertEqWith s "and listed over a sound one" (fmap (fmap S.nameOf) listed) (Right [CardName.MkCardName (Text.pack "Goblin Piker")])

  -- A synthetic is out of the reference because its file says so, not because
  -- of its name: Synthetic Destiny is a real card whose file name starts like
  -- every synthetic's.
  Spec.it s "the pool's cards leave out a card marked synthetic, whatever its name" $ do
    destiny <- S.committedJson dataRoot "synthetic-destiny.json"
    engine <- S.committedJson dataRoot "synthetic-alms-engine.json"
    withCorpus "cards-synthetic" [("synthetic-destiny.json", destiny), ("synthetic-alms-engine.json", engine)] $ \_ registry -> do
      listed <- Registry.cards registry
      Spec.assertEqWith s "only the real card" (fmap (fmap S.nameOf) listed) (Right [CardName.MkCardName (Text.pack "Synthetic Destiny")])

  -- CR 709.4a: a name belongs to a card, so one name answering for two cards is
  -- a broken pool rather than a lookup with a preference: a silent
  -- last-one-wins would be a lookup quietly serving a card it was not asked
  -- for. Over the corpus parun ships, Parun.EffectLintSpec's "no two cards own
  -- one name" holds this for every name.
  Spec.it s "a lookup reaching two cards that claim its name fails, naming both" $ do
    waxWane <- S.waxWaneJson dataRoot
    withCorpus "ambiguous" [("wax-wane.json", waxWane), ("wane-wax.json", waxWane)] $ \root registry -> do
      problems <- problemsOf s "ambiguous" (Registry.named registry "Wax")
      Spec.assertBool s (Foldable.any (List.isInfixOf "wax") problems) ("names the ambiguous name: " <> show problems)
      Spec.assertBool s (Foldable.any (List.isInfixOf (root <> "/wax-wane.json")) problems) ("names the first claimant: " <> show problems)
      Spec.assertBool s (Foldable.any (List.isInfixOf (root <> "/wane-wax.json")) problems) ("names the second claimant: " <> show problems)

  -- CR 723.4: a preparation card has only its normal characteristics, so its
  -- prepare spell's name is not one it has, and the card that does have it
  -- answers for it.
  Spec.it s "CR 723.4 a card owning a name outranks a prepare spell holding it" $ do
    aviator <- S.aviatorJson dataRoot
    jump <- S.jumpJson dataRoot
    withCorpus "owned-over-alternative" [("encouraging-aviator-jump.json", aviator), ("jump.json", jump)] $ \_ registry -> do
      byShared <- Registry.named registry "Jump"
      Spec.assertEqWith s "the instant answers" (fmap (fmap faceNames) byShared) (Right (Just [CardName.MkCardName (Text.pack "Jump")]))
      byOwn <- Registry.named registry "Encouraging Aviator"
      Spec.assertEqWith s "and the Aviator its own name" (fmap (fmap faceNames) byOwn) (Right (Just (fmap (CardName.MkCardName . Text.pack) ["Encouraging Aviator", "Jump"])))

  -- CR 723.5: a player may choose a prepare spell's name, so with no card
  -- owning it the name still answers for the preparation card.
  Spec.it s "CR 723.5 a prepare spell's name no card owns answers for its card" $ do
    aviator <- S.aviatorJson dataRoot
    withCorpus "alternative-alone" [("encouraging-aviator-jump.json", aviator)] $ \_ registry -> do
      byAlternative <- Registry.named registry "Jump"
      Spec.assertEqWith s "the Aviator answers" (fmap (fmap faceNames) byAlternative) (Right (Just (fmap (CardName.MkCardName . Text.pack) ["Encouraging Aviator", "Jump"])))

  -- CR 723.4: two cards holding one alternative name, neither owning it, print
  -- the same spell under it, so neither is a card by that name and the pool
  -- is not broken. Interpreter.chosenCard answers the name for CR 723.5
  -- (Parun.PreparationSpec's Seed Suture case).
  Spec.it s "CR 723.4 a name two cards hold only as an alternative is no card's" $ do
    aviator <- S.aviatorJson dataRoot
    let other :: Text.Text
        other = Text.Extra.replace ('"' :| "name\": \"Encouraging Aviator\"") (Text.pack "\"name\": \"Other Aviator\"") aviator
    Spec.assertBool s (other /= aviator) "the fixture's front face was actually renamed"
    withCorpus "shared-alternative" [("encouraging-aviator-jump.json", aviator), ("other-aviator-jump.json", other)] $ \_ registry -> do
      byShared <- Registry.named registry "Jump"
      Spec.assertEqWith s "no card answers" (fmap (fmap faceNames) byShared) (Right Nothing)
      byOwn <- Registry.named registry "Other Aviator"
      Spec.assertEqWith s "and each card its own name" (fmap (fmap faceNames) byOwn) (Right (Just (fmap (CardName.MkCardName . Text.pack) ["Other Aviator", "Jump"])))

  -- Over both registries: the one over files and the
  -- web client's.
  Spec.it s "CR 201.2a a variant leaves its name to the first card of it, unless the name asked is exactly its own" $ do
    let files = ["bind.json", "bind-liberate-playtest.json", "fast-furious.json", "fast-furious-unknown-event.json", "fire-ice.json", "joven-and-chandler.json", "joven-and-chandler-unknown-event.json", "lava-axe.json", "lava-axe-unknown-event.json", "liberate.json", "start-fire-playtest.json", "start-finish.json"]
    contents <- traverse (S.committedJson dataRoot) files
    S.withCorpusDir "variants" (zip files contents) $ \root -> do
      read' <- Registry.readRoot root
      let loaded = fmap (fmap Registry.parseCard) read'
          several = filter (either (const False) (\card -> Foldable.length (Card.Type.faces card) > 1 || Maybe.isJust (Card.Type.variant card)) . snd) loaded
          whole, web :: Registry.Registry IO
          whole = Registry.registryOver root loaded
          web = Registry.withCharacteristics root several loaded (fmap (fmap Registry.parseCharacteristics) read') whole
          asked =
            [ ("Joven and Chandler", "Joven and Chandler"),
              ("Joven and Chandler (Unknown Event)", "Joven and Chandler (Unknown Event)"),
              ("joven-and-chandler-unknown-event", "Joven and Chandler (Unknown Event)"),
              ("Lava Axe", "Lava Axe"),
              ("Lava, Axe", "Lava, Axe (Unknown Event)"),
              ("lava-axe", "Lava Axe"),
              ("lava axe", "Lava Axe"),
              ("Bind", "Bind"),
              ("Start", "Start // Finish"),
              ("Fire", "Fire // Ice"),
              ("Furious", "Fast // Furious"),
              ("Bind // Liberate", "Bind // Liberate (playtest)")
            ]
      Foldable.for_ [("files", whole), ("web client", web)] $ \(label, registry) -> do
        Foldable.for_ asked $ \(name, key) -> do
          answer <- Registry.named registry name
          Spec.assertEqWith s (label <> ": " <> name) (fmap (fmap (Text.unpack . Card.cardKey)) answer) (Right (Just key))
        -- CR 709.4a: no name either card has.
        joined <- Registry.named registry "Fast // Furious"
        Spec.assertEqWith s (label <> ": a joined name another card is filed by") (fmap (fmap Card.cardKey) joined) (Right Nothing)

  Spec.it s "a variant alone answers to its name, and two with no other card of it are refused" $ do
    joven <- S.committedJson dataRoot "joven-and-chandler-unknown-event.json"
    let other :: Text.Text
        other = Text.Extra.replace ('"' :| "variant\": \"Unknown Event\"") (Text.pack "\"variant\": \"playtest\"") joven
    Spec.assertBool s (other /= joven) "the fixture's variant was actually changed"
    withCorpus "variant-alone" [("joven-and-chandler-unknown-event.json", joven)] $ \_ registry -> do
      answer <- Registry.named registry "Joven and Chandler"
      Spec.assertEqWith s "alone" (fmap (fmap Card.cardKey) answer) (Right (Just (Text.pack "Joven and Chandler (Unknown Event)")))
    Foldable.for_ [("two variants", "playtest", other), ("one variant twice", "again", joven)] $ \(label, suffix, second) ->
      withCorpus "variant-twice" [("joven-and-chandler-unknown-event.json", joven), ("joven-and-chandler-" <> suffix <> ".json", second)] $ \root registry -> do
        problems <- problemsOf s label (Registry.named registry "Joven and Chandler")
        Spec.assertBool s (Foldable.any (\problem -> List.isInfixOf (root <> "/joven-and-chandler-unknown-event.json") problem && List.isInfixOf (root <> "/joven-and-chandler-" <> suffix <> ".json") problem) problems) (label <> ": names both: " <> show problems)

  Spec.it s "CR 201.2a of the variants an un-set letters, the first answers to their name, and each to its key" $ do
    let files = ["ineffable-blessing-c.json", "ineffable-blessing-a.json", "ineffable-blessing-b.json"]
    contents <- traverse (S.committedJson dataRoot) files
    S.withCorpusDir "lettered" (zip files contents) $ \root -> do
      read' <- Registry.readRoot root
      let loaded = fmap (fmap Registry.parseCard) read'
          whole, web :: Registry.Registry IO
          whole = Registry.registryOver root loaded
          web = Registry.withCharacteristics root loaded loaded (fmap (fmap Registry.parseCharacteristics) read') whole
      Foldable.for_ [("files", whole), ("web client", web)] $ \(label, registry) ->
        Foldable.for_ [("Ineffable Blessing", "a"), ("ineffable-blessing", "a"), ("Ineffable Blessing (a)", "a"), ("Ineffable Blessing (c)", "c"), ("ineffable-blessing-b", "b")] $ \(name, letter) -> do
          answer <- Registry.named registry name
          Spec.assertEqWith s (label <> ": " <> name) (fmap (fmap (Text.unpack . Card.cardKey)) answer) (Right (Just ("Ineffable Blessing (" <> letter <> ")")))

  -- The pick is fetched back by name (Game.lookUpCard).
  Spec.it s "CR 108.1 a reference pick offers every variant, by its key where its name fetches another, and a name choice each name once" $ do
    let files = ["ineffable-blessing-a.json", "ineffable-blessing-b.json", "joven-and-chandler.json", "joven-and-chandler-unknown-event.json", "lava-axe.json", "lava-axe-unknown-event.json"]
    contents <- traverse (S.committedJson dataRoot) files
    withCorpus "variant-picks" (zip files contents) $ \_ registry -> do
      names <- Interpreter.lookingUpCards registry (Spec.assertFailure s . show) (Spec.assertFailure s . const "asked on") Asked.MkAsked {Asked.enclosing = [], Asked.game = Setup.emptyGame S.bothPlayers, Asked.prompt = Prompt.ReferenceCards (Filter.And []) Nothing Nothing Nothing}
      Spec.assertEq s (List.sort (fmap (Text.unpack . CardName.unwrap) names)) ["Ineffable Blessing", "Ineffable Blessing (b)", "Joven and Chandler", "Joven and Chandler (Unknown Event)", "Lava Axe", "Lava, Axe"]
      fetched <- traverse (Registry.fetchCard registry) names
      Spec.assertEqWith s "each fetches a card of its own" (Set.size (Set.fromList (Maybe.mapMaybe (either (const Nothing) (fmap Card.cardKey)) fetched))) 6
      offered <- Interpreter.cardNames registry (Setup.emptyGame S.bothPlayers) S.alice (Filter.And [])
      Spec.assertEqWith s "a choice of a name" (fmap (fmap (Text.unpack . CardName.unwrap)) offered) (Right ["Ineffable Blessing", "Joven and Chandler", "Lava Axe", "Lava, Axe"])

  -- Registry.ambiguities refuses a name two cards own and a card repeating its
  -- own face name; "a lookup reaching two cards that claim its name" is the
  -- two-cards half, this is the one-card half. Built by hand
  -- (Wane renamed to Wax) rather than by editing data/cards, since a card
  -- that offends a lint must not be a card file parun ships.
  Spec.it s "a lookup reaching a card that repeats a face name fails, naming it" $ do
    waxWane <- S.waxWaneJson dataRoot
    let selfRepeating :: Text.Text
        selfRepeating = Text.Extra.replace ('"' :| "name\": \"Wane\"") (Text.pack "\"name\": \"Wax\"") waxWane
    withCorpus "self-repeating" [("wax-wane.json", selfRepeating)] $ \root registry -> do
      problems <- problemsOf s "self-repeating" (Registry.named registry "Wax")
      Spec.assertBool s (Foldable.any (List.isInfixOf (root <> "/wax-wane.json")) problems) ("names the file: " <> show problems)
      -- Legibility, not just correctness: the message must say the ONE file
      -- was claimed twice rather than rendering it as though two different
      -- claimants happened to share a path (#649).
      Spec.assertBool s (Foldable.any (List.isInfixOf "wax is claimed by") problems) ("names the repeated name: " <> show problems)
      Spec.assertBool s (Foldable.any (List.isInfixOf "its own faces") problems) ("says it is a self-repeat, not a collision: " <> show problems)

  -- CR 400.1: a count scoped to one player's share of a shared zone asks a
  -- question the rules do not have, and it is refused where card data enters
  -- the engine.
  --
  -- The two corpora differ only in Nightmare's own scope. The unmodified file
  -- loading makes the rejection attributable to that swap, and the assertion
  -- that the two texts differ keeps the case from passing vacuously if the
  -- file's formatting changes.
  Spec.it s "CR 400.1 a lookup reaching a card dividing a shared zone between players fails" $ do
    nightmare <- S.nightmareJson dataRoot
    let divided :: Text.Text
        divided =
          Text.Extra.replace
            ('"' :| "value\": \"AnyPlayer\"")
            (Text.pack "\"value\": \"You\"")
            nightmare
    Spec.assertBool s (divided /= nightmare) "the fixture's scope was actually divided"
    withCorpus "shared-zone-whole" [("nightmare.json", nightmare)] $ \_ registry -> do
      whole <- found (Registry.named registry "Nightmare")
      Spec.assertEqWith s "the undivided card loads" whole (Right True)
    withCorpus "shared-zone-divided" [("nightmare.json", divided)] $ \root registry -> do
      problems <- problemsOf s "shared-zone-divided" (Registry.named registry "Nightmare")
      Spec.assertBool s (Foldable.any (List.isInfixOf (root <> "/nightmare.json")) problems) ("names the file: " <> show problems)
      Spec.assertBool s (Foldable.any (List.isInfixOf "Battlefield") problems) ("names the shared zone: " <> show problems)

  -- The filename is a filing convention with no standing in the rules (#649),
  -- so it decides where a file LIVES and never what a lookup may ask for. No
  -- file is named for Goblin Piker here, so finding it is the fallback over
  -- the whole root.
  Spec.it s "a card is found by its own name, and never by its file name" $ do
    piker <- S.pikerJson dataRoot
    withCorpus "misfiled" [("bird-maiden.json", piker)] $ \_ registry -> do
      byOwnName <- found (Registry.named registry "Goblin Piker")
      Spec.assertEqWith s "found by the name the card has" byOwnName (Right True)
      byFileName <- Registry.named registry "Bird Maiden"
      Spec.assertEqWith s "and not by the name its file has" byFileName (Right Nothing)

  Spec.it s "a lookup reaching an undecodable file fails, naming the decode failure"
    . withInvalidUtf8Corpus "invalid-utf8"
    $ \root registry -> do
      problems <- problemsOf s "invalid-utf8" (Registry.named registry "Goblin Piker")
      Spec.assertBool s (Foldable.any (List.isInfixOf (root <> "/goblin-piker.json")) problems) ("names the path: " <> show problems)
      -- Specifically the decodeUtf8' failure, not merely any problem: an
      -- incomplete JSON payload (this file's contents) would fail for an
      -- unrelated reason once decoded, so this pins the decode branch.
      Spec.assertBool s (Foldable.any (List.isInfixOf "not valid UTF-8") problems) ("names the decode failure: " <> show problems)

  -- (b) A mistyped --cards-dir should fail once, at startup, rather than
  -- once per card looked up (#167). It is the one failure of CONSTRUCTING a
  -- file registry rather than of fetching a card.
  Spec.it s "a root that does not exist is rejected when the registry is built, not at the first lookup" $ do
    tmp <- Directory.getTemporaryDirectory
    let missing = tmp <> "/parun-registry-spec-no-such-root"
    Directory.removePathForcibly missing
    expectException s "missing root" MissingRoot.MkMissingRoot {MissingRoot.path = missing} (Registry.fileRegistry missing)

  -- What a registry is built from and what the corpus-wide lints sweep, so
  -- neither restates how a pool is enumerated. Ascending, .json only, and a
  -- file that will not parse is a reported Left rather than a thrown exception
  -- -- one pass names every bad file instead of dying on the first.
  Spec.it s "loadRoot pairs every card file with what its bytes mean" $ do
    piker <- S.pikerJson dataRoot
    S.withCorpusDir
      "load-root"
      [ ("goblin-piker.json", piker),
        ("bird-maiden.json", Text.pack "{oh no"),
        ("README.md", Text.pack "not a card")
      ]
      $ \root -> do
        loaded <- Registry.loadRoot root
        Spec.assertEqWith s "ascending, .json only" (fmap fst loaded) [root <> "/bird-maiden.json", root <> "/goblin-piker.json"]
        Spec.assertEqWith s "the good one parsed" (Maybe.mapMaybe (\entry -> case snd entry of Right c -> Just (Face.name (Card.combined c)); Left _ -> Nothing) loaded) [CardName.MkCardName $ Text.pack "Goblin Piker"]
        Spec.assertEqWith s "and the bad one is reported, not thrown" (Foldable.length (Maybe.mapMaybe (\entry -> case snd entry of Left reason -> Just reason; Right _ -> Nothing) loaded)) 1

  Spec.it s "CR 612.7 characteristics judge a type-line filter as the whole cards do" $ do
    let files = ["avian-changeling.json", "delver-of-secrets-insectile-aberration.json", "eldrazi-skyspawner.json", "marvin-murderous-mimic.json", "prodigal-sorcerer.json", "spy-kit.json", "wax-wane.json"]
    contents <- traverse (S.committedJson dataRoot) files
    S.withCorpusDir "characteristics" (zip files contents) $ \root -> do
      read' <- Registry.readRoot root
      let registry :: Registry.Registry IO
          loaded = fmap (fmap Registry.parseCard) read'
          registry = Registry.withCharacteristics root loaded loaded (fmap (fmap Registry.parseCharacteristics) read') (Registry.registryOver root loaded)
          gs = Setup.emptyGame S.bothPlayers
          names f = fmap (List.sort . Interpreter.referenceNames gs NameReading.OffStack f)
          -- Spy Kit's; devoid's and a colour indicator's colour; changeling's
          -- creature types.
          filters =
            [ Filter.And [Filter.HasCardType CardType.Creature, Filter.Not (Filter.HasSupertype (Supertype.Listed ListedSupertype.Legendary))],
              Filter.HasColor Color.Blue,
              Filter.HasSubtype (Subtype.Listed ListedSubtype.Goblin)
            ]
      whole <- Registry.cards registry
      characteristics <- Registry.characteristics registry
      Foldable.for_ filters $ \f -> do
        Spec.assertBool s (Engine.Filter.readsCharacteristicsOnly f) ("judged by characteristics: " <> show f)
        Spec.assertEqWith s (show f) (names f characteristics) (names f whole)
      Spec.assertEqWith s "no abilities read" (fmap (Foldable.concatMap (Foldable.concatMap Face.activatedAbilities . NonEmpty.toList . Card.Type.faces)) characteristics) (Right [])

  -- Between them: two halves, two faces, every stat a face prints, and a choice
  -- in every section of a list and in one.
  Spec.it s "the card search indexes a card from its printed parts as from the whole of it" $ do
    let files = ["akroma-angel-of-wrath-avatar.json", "built-bear.json", "cryptic-spires.json", "invasion-of-zendikar-awakened-skyclave.json", "jace-beleren.json", "tarmogoyf.json", "the-prismatic-piper.json", "wax-wane.json"]
    Foldable.for_ files $ \file -> do
      bytes <- Encoding.encodeUtf8 <$> S.committedJson dataRoot file
      let whole = Registry.parseCard bytes
          unchosen entry = entry {CardIndex.choices = Map.empty}
          indexed = either (const Nothing) CardIndex.entryOf whole
      Spec.assertBool s (Maybe.isJust indexed) (file <> " is indexed")
      Spec.assertEqWith s file (CardIndex.entryRead (Registry.parsePrinted bytes) whole) indexed
      Spec.assertEqWith s (file <> ", read whole for its choices alone") (fmap unchosen (CardIndex.entryRead (Registry.parsePrinted bytes) (error "read whole"))) (fmap unchosen indexed)

  -- The registry reads no card whole here, so an answer comes from the
  -- characteristics alone. Graf Rats and
  -- Midnight Scavengers meld into Chittering Host, whose name only an ability
  -- holds; Growing Rites of Itlimoc's back face is a land.
  Spec.it s "CR 201.4a / 201.4e the names a choice allows are read off characteristics, a combined back face's among them" $ do
    let files = ["cabal-therapy.json", "graf-rats.json", "growing-rites-of-itlimoc-itlimoc-cradle-of-the-sun.json", "midnight-scavengers.json", "swamp.json", "wax-wane.json"]
    contents <- traverse (S.committedJson dataRoot) files
    S.withCorpusDir "card-names" (zip files contents) $ \root -> do
      read' <- Registry.readRoot root
      let corpus = InvalidCorpus.MkInvalidCorpus {InvalidCorpus.root = root, InvalidCorpus.problems = ["read whole"]}
          registry :: Registry.Registry IO
          registry = (Registry.withCharacteristics root [] [] (fmap (fmap Registry.parseCharacteristics) read') (Registry.registryOver root [])) {Registry.cards = pure (Left corpus)}
          gs = Setup.emptyGame S.bothPlayers
          nonland = Filter.Not (Filter.HasCardType CardType.Land)
          allowed = fmap (CardName.MkCardName . Text.pack) ["Cabal Therapy", "Chittering Host", "Graf Rats", "Growing Rites of Itlimoc", "Midnight Scavengers", "Wane", "Wax"]
      chosen <- Interpreter.cardNames registry gs S.alice nonland
      Spec.assertEqWith s "a choice's names" chosen (Right allowed)
      drawn <- Interpreter.lookingUpCards registry (Spec.assertFailure s . show) (Spec.assertFailure s . const "asked on") Asked.MkAsked {Asked.enclosing = [], Asked.game = gs, Asked.prompt = Prompt.ReferenceNames NameReading.Choosable nonland}
      Spec.assertEqWith s "a random name's" (Set.toList (Set.fromList drawn)) allowed
      whole <- Interpreter.cardNames registry gs S.alice (Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtMost (Operand.Literal 1)))
      Spec.assertEqWith s "a restriction characteristics don't decide reads the cards whole" whole (Left corpus)

  -- Spell Snare is here printed twice, and Ashling is keyed by both its faces.
  Spec.it s "CR 108.1 a reference pick from one set is answered with the cards printed in it, reprints included, and from one pool with those legal or restricted there" $ do
    let files = ["ashling-rekindled-ashling-rimebound.json", "lightning-bolt.json", "spell-snare.json"]
        printed set number card = Map.singleton (Text.pack set) (Map.singleton (Text.pack number) (PrintingEntry.plain (Text.pack card) Rarity.MkCommon))
        table = Map.unionsWith Map.union [printed "DIS" "33" "Spell Snare", printed "ECL" "71" "Spell Snare", printed "ECL" "124" "Ashling, Rekindled // Ashling, Rimebound", printed "LEA" "161" "Lightning Bolt"]
    contents <- traverse (S.committedJson dataRoot) files
    S.withCorpusDir "reference-set" (zip files contents) $ \root -> do
      loaded <- Registry.loadRoot root
      let registry :: Registry.Registry IO
          registry = Registry.withPrintings (PrintingTable.empty {PrintingTable.printings = table}) (Registry.registryOver root loaded)
          legal = LegalityTable.empty {LegalityTable.cards = Map.fromList (fmap (Bifunctor.bimap Text.pack (Map.singleton (Text.pack "vintage"))) [("Ashling, Rekindled // Ashling, Rimebound", Legality.Banned), ("Lightning Bolt", Legality.Legal), ("Spell Snare", Legality.Restricted)])}
          picked known set pool = do
            names <- Interpreter.lookingUpCards known (Spec.assertFailure s . show) (Spec.assertFailure s . const "asked on") Asked.MkAsked {Asked.enclosing = [], Asked.game = Setup.emptyGame S.bothPlayers, Asked.prompt = Prompt.ReferenceCards (Filter.And []) Nothing (fmap Text.pack set) (fmap Text.pack pool)}
            pure (List.sort (fmap (Text.unpack . CardName.unwrap) names))
      answers <- traverse (\set -> picked registry set Nothing) [Just "ECL", Just "LEA", Just "ECX", Nothing]
      Spec.assertEq s answers [["Ashling, Rekindled", "Spell Snare"], ["Lightning Bolt"], [], ["Ashling, Rekindled", "Lightning Bolt", "Spell Snare"]]
      pools <- traverse (picked registry {Registry.legalities = legal} Nothing . Just) ["vintage", "modern"]
      Spec.assertEqWith s "by pool, a banned card and one without an entry left out" pools [["Lightning Bolt", "Spell Snare"], []]
      unknown <- picked registry Nothing (Just "vintage")
      Spec.assertEqWith s "a registry without legalities has none legal" unknown []

  Spec.it s "the watermarks a choice offers are those the table's printings have, each once, and the sets and artists are all it knows, by name" $ do
    let marked number watermark = (Text.pack number, (PrintingEntry.plain (Text.pack "Forest") Rarity.MkCommon) {PrintingEntry.watermark = fmap Text.pack watermark})
        table = Map.fromList [(Text.pack "GK1", Map.fromList [marked "76" (Just "golgari"), marked "127" (Just "selesnya")]), (Text.pack "RAV", Map.fromList [marked "1" (Just "golgari"), marked "2" Nothing])]
        registry :: Registry.Registry IO
        sets = Map.fromList [(Text.pack "RAV", SetEntry.MkSetEntry (Text.pack "Ravnica: City of Guilds") (Text.pack "2005-10-07") (Text.pack "expansion") False), (Text.pack "UNH", SetEntry.MkSetEntry (Text.pack "Unhinged") (Text.pack "2004-11-19") (Text.pack "funny") False)]
        registry = Registry.withPrintings (PrintingTable.empty {PrintingTable.printings = table, PrintingTable.sets = sets, PrintingTable.art = PrintingArt.empty {PrintingArt.credits = Seq.fromList (fmap (Set.fromList . fmap Text.pack) [["Zoltan Boros", "Gabor Szikszai"], ["Gabor Szikszai"]])}}) (Registry.registryOver "" [])
        offered quality = Interpreter.lookingUpCards registry (Spec.assertFailure s . show) (Spec.assertFailure s . const "asked on") Asked.MkAsked {Asked.enclosing = [], Asked.game = Setup.emptyGame S.bothPlayers, Asked.prompt = Prompt.ReferencePrinted quality}
        known = Map.fromList . fmap (Bifunctor.bimap Text.pack Text.pack)
    watermarks <- offered PrintedQuality.Watermark
    Spec.assertEqWith s "watermarks" watermarks (known [("golgari", "golgari"), ("selesnya", "selesnya")])
    chosen <- offered PrintedQuality.Set
    Spec.assertEqWith s "sets" chosen (known [("Ravnica: City of Guilds", "RAV"), ("Unhinged", "UNH")])
    artists <- offered PrintedQuality.Artist
    rarities <- offered PrintedQuality.Rarity
    Spec.assertEqWith s "rarities" (Map.keys rarities) (fmap Text.pack ["common", "mythic rare", "rare", "special", "uncommon"])
    Spec.assertEqWith s "artists, each of a credit's its own" artists (known [("Gabor Szikszai", "Gabor Szikszai"), ("Zoltan Boros", "Zoltan Boros")])

  -- A name two sets had would offer but one of them.
  Spec.it s "no two sets of the shipped table have one name" $ do
    shipped <- Registry.loadPrintings (Registry.printingsPath dataRoot) >>= either (Spec.assertFailure s . Text.unpack) pure
    Spec.assertEq s (Map.size (PrintingTable.choosable PrintedQuality.Set shipped)) (Map.size (PrintingTable.sets shipped))

  -- Swamp's file fails if parsed whole, so an answer read no more of the pool
  -- than its characteristics and the cards holding the name.
  Spec.it s "CR 201.4e / 723.5 a chosen name no one card owns is found without reading every card whole" $ do
    let files = ["blossom-blessed-angel-seed-suture.json", "emergency-phytomedic-seed-suture.json", "graf-rats.json", "midnight-scavengers.json", "swamp.json"]
        name = CardName.MkCardName . Text.pack
    contents <- traverse (S.committedJson dataRoot) files
    piker <- S.pikerJson dataRoot
    S.withCorpusDir "chosen-names" (("misfiled.json", piker) : zip files contents) $ \root -> do
      read' <- Registry.readRoot root
      let loaded = fmap (\(path, bytes) -> (path, if path == root <> "/swamp.json" then Left (Text.pack "read whole") else Registry.parseCard bytes)) read'
          registry :: Registry.Registry IO
          registry = Registry.withCharacteristics root loaded loaded (fmap (fmap Registry.parseCharacteristics) read') (Registry.registryOver root loaded)
          chosen = fmap (fmap (fmap Face.name)) . Interpreter.chosenFace registry . name
      melded <- chosen "Chittering Host"
      Spec.assertEqWith s "a combined back face" melded (Right (Just (name "Chittering Host")))
      shared <- Interpreter.chosenCard registry (name "Seed Suture")
      whole <- Registry.named registry "Blossom-Blessed Angel"
      Spec.assertEqWith s "a shared prepare spell's card, whole" shared whole
      Spec.assertEqWith s "which holds the name" (fmap (fmap faceNames) shared) (Right (Just (fmap name ["Blossom-Blessed Angel", "Seed Suture"])))
      misfiled <- Registry.named registry "Goblin Piker"
      Spec.assertEqWith s "a misfiled card" (fmap (fmap faceNames) misfiled) (Right (Just [name "Goblin Piker"]))
      unknown <- chosen "No Such Card"
      Spec.assertEqWith s "no card's name" unknown (Right Nothing)
      pooled <- problemsOf s "the pool read whole" (Registry.cards registry)
      Spec.assertEqWith s "and Swamp does fail read whole" pooled [root <> "/swamp.json: read whole"]

  -- Goblin Piker's name is a run of words in the malformed file's, which a
  -- registry over the pool alone reaches too.
  Spec.it s "a card filed by its own name is found without parsing another file, and another face's among the cards with several" $ do
    piker <- S.pikerJson dataRoot
    waxWane <- S.waxWaneJson dataRoot
    S.withCorpusDir "filed" [("goblin-piker.json", piker), ("old-goblin-piker.json", Text.pack "{oh no"), ("wane-again.json", Text.pack "{oh no"), ("wax-wane.json", waxWane)] $ \root -> do
      read' <- Registry.readRoot root
      let loaded = fmap (fmap Registry.parseCard) read'
          several = filter ((== root <> "/wax-wane.json") . fst) loaded
          registry :: Registry.Registry IO
          registry = Registry.withCharacteristics root several loaded (fmap (fmap Registry.parseCharacteristics) read') (Registry.registryOver root loaded)
          named = fmap (fmap (fmap faceNames)) . Registry.named registry
      own <- named "Goblin Piker"
      Spec.assertEqWith s "by its own name" own (Right (Just [CardName.MkCardName (Text.pack "Goblin Piker")]))
      other <- named "Wane"
      Spec.assertEqWith s "by its second face's" other (Right (Just (fmap (CardName.MkCardName . Text.pack) ["Wax", "Wane"])))

  -- The second set's printings do not decode, which costs the first's nothing.
  Spec.it s "a registry over bundles decodes each set's printings apart" $ do
    let record key json = ByteString.Char8.pack key <> ByteString.singleton 0 <> ByteString.Char8.pack json <> ByteString.singleton 0
        printings = record "LEA" "{\"161\":{\"card\":\"Lightning Bolt\"}}" <> record "M10" "{oh no"
        firsts = record "Lightning Bolt" "{\"set\":\"LEA\",\"number\":\"161\",\"others\":[\"A25\",\"PRM\"]}"
        sets = record "LEA" "{\"name\":\"Limited Edition Alpha\",\"released\":\"1993-08-05\",\"type\":\"core\"}" <> record "A25" "{\"name\":\"Masters 25\",\"released\":\"2018-03-16\",\"type\":\"masters\"}" <> record "M10" "{oh no" <> record "PRM" "{\"name\":\"Magic Online Promos\",\"released\":\"2002-06-24\",\"type\":\"promo\",\"digital\":true}"
        at set number = PrintingIdentity.MkPrintingIdentity (Text.pack set) (Text.pack number)
        bolt = PrintingEntry.plain (Text.pack "Lightning Bolt") Rarity.MkCommon
        credits = record "credits" "[[\"Dan Frazier\"],[\"Christopher Rush\"]]"
        legal = record "Lightning Bolt" "{\"vintage\":\"Legal\"}"
        drawn = record "LEA" "{\"numbers\":[\"161\"],\"artists\":[[1]]}" <> record "M10" "{oh no"
    S.withCorpusDir "bundled" [] $ \root -> do
      Directory.createDirectoryIfMissing True (root <> "/sticker-sheets")
      ByteString.writeFile (root <> "/printings.bundle") printings
      ByteString.writeFile (root <> "/first-printings.bundle") firsts
      ByteString.writeFile (root <> "/credits.bundle") credits
      ByteString.writeFile (root <> "/printing-art.bundle") drawn
      ByteString.writeFile (root <> "/sets.bundle") sets
      ByteString.writeFile (root <> "/legalities.bundle") legal
      registry <- Registry.bundledRegistry (DataRoot.MkDataRoot root) [] :: IO (Registry.Registry IO)
      Spec.assertEqWith s "a printing" (Registry.printingAt registry (at "LEA" "161")) (Just bolt)
      Spec.assertEqWith s "a card's first" (Registry.firstPrinted registry (Text.pack "Lightning Bolt")) (Just (at "LEA" "161", bolt))
      Spec.assertEqWith s "its artists" (Registry.artistsOf (at "LEA" "161") (PrintingTable.art (Registry.printings registry))) [Set.singleton (Text.pack "Christopher Rush")]
      let facts = Printing.facts (Registry.printedAs registry CardSpec.mountainCard (at "LEA" "161") bolt)
      Spec.assertEqWith s "the set it was first in, and its releases" (fmap (\f -> (PrintingFacts.originally f, PrintingFacts.releases f)) facts) (Just (Set.singleton (Text.pack "LEA"), 2))
      Spec.assertEqWith s "its legalities" (LegalityTable.cards (Registry.legalities registry)) (Map.singleton (Text.pack "Lightning Bolt") (Map.singleton (Text.pack "vintage") Legality.Legal))
      Spec.assertEqWith s "no such set" (Registry.printingAt registry (at "M11" "149")) Nothing
      Spec.assertEqWith s "a set that does not decode" (Registry.printingAt registry (at "M10" "146")) Nothing
      Spec.assertEqWith s "the sets that decode" (fmap SetEntry.year (PrintingTable.sets (Registry.printings registry))) (Map.fromList [(Text.pack "A25", Just 2018), (Text.pack "LEA", Just 1993), (Text.pack "PRM", Just 2002)])

  Spec.it s "loadBundles over slices answers what loadRoot does over the same files" $ do
    piker <- S.pikerJson dataRoot
    let files = [("goblin-piker.json", piker), ("bird-maiden.json", Text.pack "{oh no"), ("README.md", Text.pack "not a card")]
    S.withCorpusDir "load-bundles" files $ \root -> do
      loaded <- Registry.loadRoot root
      let field = (<> ByteString.singleton 0)
          bundleOf :: [(String, Text.Text)] -> ByteString.ByteString
          bundleOf = foldMap (\(name, contents) -> field (ByteString.Char8.pack name) <> field (Encoding.encodeUtf8 contents))
      Spec.assertEq s (Registry.loadBundles root [bundleOf (take 1 files), bundleOf (drop 1 files)]) loaded
