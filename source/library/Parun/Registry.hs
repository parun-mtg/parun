{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}

-- Answering four questions: given a card's name, what card is that? Which cards
-- are there? What does a set code and collector number print? And given a
-- sticker sheet's name, what sheet is that? How a registry answers is not part
-- of the type.
--
-- Parameterized over the monad a LOOKUP works in: a registry that does no IO to
-- answer can be used at whatever monad the caller has, while one fetching cards
-- from a remote source needs effects at lookup time, mid-game where
-- Parun.Interpreter.lookingUpCards asks.
--
-- Lints of the corpus parun ships live in the test suite (Parun.CardsSpec,
-- Parun.EffectLintSpec), which borrows the facts about the on-disk format
-- below.
module Parun.Registry where

import qualified Control.Applicative as Applicative
import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.ByteString as ByteString
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Lazy as Map.Lazy
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.LegalityTable as LegalityTable.Codec
import qualified Parun.Codec.PrintingArt as PrintingArt.Codec
import qualified Parun.Codec.PrintingIdentity as PrintingIdentity.Codec
import qualified Parun.Codec.PrintingTable as PrintingTable.Codec
import qualified Parun.Codec.SetArt as SetArt.Codec
import qualified Parun.Codec.SetEntry as SetEntry.Codec
import qualified Parun.Engine.Card as EngineCard
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Exceptions.MissingRoot as MissingRoot
import qualified Parun.Extra.Encoding as Encoding.Extra
import qualified Parun.Extra.Exception as Exception.Extra
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Registry.Bundle as Bundle
import qualified Parun.Slug as Slug
import qualified Parun.StickerSheets as StickerSheets
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Face as Face
import qualified Parun.Types.LegalityTable as LegalityTable
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingArt as PrintingArt
import qualified Parun.Types.PrintingEntry as PrintingEntry
import qualified Parun.Types.PrintingFacts as PrintingFacts
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.PrintingTable as PrintingTable
import qualified Parun.Types.Rarity as Rarity
import qualified Parun.Types.SetArt as SetArt
import qualified Parun.Types.SetEntry as SetEntry
import qualified Parun.Types.StickerSheet as StickerSheet

-- Nothing says only that no card has that name, and the caller supplied the
-- name (#649). A lookup that reaches a file the registry cannot use answers
-- InvalidCorpus instead, so a broken root never reads as a missing card; what
-- that means is the caller's to decide.
data Registry m = MkRegistry
  { fetchCard :: CardName.CardName -> m (Either InvalidCorpus.InvalidCorpus (Maybe Card.Card)),
    -- | Every card of the Oracle card reference the pool holds, once each. A
    -- synthetic test fixture is in the pool without being such a card.
    cards :: m (Either InvalidCorpus.InvalidCorpus [Card.Card]),
    -- | `cards`, each read only as far as its characteristics
    -- (Parun.Codec.Card.decodeCharacteristics), for a question
    -- Parun.Engine.Filter.readsCharacteristicsOnly says they answer, such as
    -- CR 612.7's or CR 201.4a's, which read every card. A registry with no
    -- cheaper reading answers `cards`.
    characteristics :: m (Either InvalidCorpus.InvalidCorpus [Card.Card]),
    -- | The pool's cards' printings, which a deck list naming a printing
    -- reads (#4118), as does a reference pick from one set. Data rather than a
    -- lookup in m: its bytes are read before the registry exists.
    printings :: PrintingTable.PrintingTable,
    -- | The pool's cards' legalities, which a reference pick from one format's
    -- cards reads. Lazy: the shipped table is decoded when one first does. A
    -- registry without one, or whose file will not parse, has none legal.
    legalities :: LegalityTable.LegalityTable,
    -- | Each card's first printing in `printings` ('firstPrintings'), the
    -- printing a deck list's bare name means, built once per registry rather
    -- than per list: seconds over the shipped decks in the browser (#12373).
    -- Set with `printings` by 'withPrintings' or 'bundledRegistry'.
    firstPrinted :: Text.Text -> Maybe (PrintingIdentity.PrintingIdentity, PrintingEntry.PrintingEntry),
    -- | The sets a card has an English printing in (PrintingTable.printedIn), by
    -- its PrintingEntry.card, built and set as `firstPrinted` is.
    printedIn :: Text.Text -> Set.Set Text.Text,
    -- | CR 123.2: the sticker sheets parun ships, by the slug of their name,
    -- which a deck list's Stickers section reads (#6667). Not cards, so not
    -- answered by `fetchCard`; data for `printings`' reason.
    stickerSheets :: Map.Map Slug.Slug StickerSheet.StickerSheet
  }

-- The same registry answering in another monad, each lookup carried over.
hoist :: (forall a. m a -> n a) -> Registry m -> Registry n
hoist lift registry = MkRegistry {fetchCard = lift . fetchCard registry, cards = lift (cards registry), characteristics = lift (characteristics registry), printings = printings registry, legalities = legalities registry, firstPrinted = firstPrinted registry, printedIn = printedIn registry, stickerSheets = stickerSheets registry}

-- A card by name ("Goblin Piker") or by slug ("goblin-piker") -- a file-backed
-- registry slugifies, and slugify is idempotent, so both are the same lookup.
-- Takes a String because parun does not enable OverloadedStrings: the newtype is
-- what the interface speaks, this is what callers write.
named :: Registry m -> String -> m (Either InvalidCorpus.InvalidCorpus (Maybe Card.Card))
named registry = fetchCard registry . CardName.MkCardName . Text.pack

-- The card corpus's root beneath a data directory, its cards directory.
-- 'fileRegistry' takes any root; this is the shipped one's.
rootIn :: DataRoot.DataRoot -> FilePath
rootIn dataRoot = DataRoot.unwrap dataRoot <> "/cards"

-- The registry parun ships: 'registryOver' the cards 'loadRoot' read from
-- 'rootIn' the data directory, knowing the printings its printings.json holds,
-- drawn as its printing-art.json says, the legalities its legalities.json holds,
-- and the sheets its sticker-sheets does. Taking the cards loaded lets a
-- caller that also reads them, the test suite's lints, share each file's one
-- parse with it.
defaultRegistry :: (Stack.HasCallStack, Applicative m) => DataRoot.DataRoot -> [(FilePath, Either Text.Text Card.Card)] -> IO (Registry m)
defaultRegistry dataRoot loaded = do
  let path = printingsPath dataRoot
  table <- loadPrintings path
  known <- either (failing . (,) path) pure table
  art <- loadTable PrintingArt.Codec.codec (artPath dataRoot) >>= either (failing . (,) (artPath dataRoot)) pure
  legal <- loadLegalities (legalitiesPath dataRoot)
  withShippedSheets dataRoot (withPrintings known {PrintingTable.art = art} (registryOver (rootIn dataRoot) loaded)) {legalities = Either.fromRight LegalityTable.empty legal}

-- | 'defaultRegistry' from the bundles the web client ships
-- (script/bundle-data.js) in place of printings.json: each set's printings are
-- decoded when one of them is first asked for, and each card's first printing
-- and the other sets it is in were found as the bundle was made. The table
-- holds no date.
bundledRegistry :: (Stack.HasCallStack, Applicative m) => DataRoot.DataRoot -> [(FilePath, Either Text.Text Card.Card)] -> IO (Registry m)
bundledRegistry dataRoot loaded = do
  sets <- ByteString.readFile (DataRoot.unwrap dataRoot <> "/printings.bundle")
  firsts <- ByteString.readFile (DataRoot.unwrap dataRoot <> "/first-printings.bundle")
  credits <- ByteString.readFile (DataRoot.unwrap dataRoot <> "/credits.bundle")
  drawn <- ByteString.readFile (DataRoot.unwrap dataRoot <> "/printing-art.bundle")
  released <- ByteString.readFile (DataRoot.unwrap dataRoot <> "/sets.bundle")
  legal <- loadLegalityBundle (legalityBundlePath dataRoot)
  let known =
        PrintingTable.empty
          { PrintingTable.printings = Bundle.orEmpty (Bundle.table PrintingTable.Codec.setCodec sets),
            PrintingTable.sets = Map.mapMaybe (either (const Nothing) Just) (Bundle.table SetEntry.Codec.codec released),
            PrintingTable.art =
              PrintingArt.MkPrintingArt
                { PrintingArt.credits = Foldable.fold (Bundle.orEmpty (Bundle.table PrintingArt.Codec.creditsCodec credits)),
                  PrintingArt.sets = Map.Lazy.map (Either.fromRight SetArt.empty) (Bundle.table SetArt.Codec.codec drawn)
                }
          }
      found = Bundle.table PrintingIdentity.Codec.codec firsts
      first key = do
        Right identity <- Map.lookup key found
        entry <- entryAt known identity
        pure (identity, entry)
      others = Bundle.orEmpty (Bundle.table (Fields.object (Fields.defaulted "others" Set.empty (Common.set Common.text) id)) firsts)
      within key = Map.findWithDefault Set.empty key others <> foldMap (\(identity, entry) -> if PrintingTable.inEnglish entry then Set.singleton (PrintingIdentity.set identity) else Set.empty) (first key)
  withShippedSheets dataRoot (registryOver (rootIn dataRoot) loaded) {printings = known, legalities = legal, firstPrinted = first, printedIn = within}

-- The registry over the bundles in the web client's data directory, each name
-- looked up as 'withCharacteristics' does, with every card file whole, and
-- read only as far as its characteristics, each parsed when read.
loadBundled :: (Stack.HasCallStack, Applicative m) => DataRoot.DataRoot -> IO (Registry m, [(FilePath, Either Text.Text Card.Card)], [(FilePath, Either Text.Text Card.Card)])
loadBundled dataRoot = do
  bundles <- traverse ByteString.readFile (bundlePaths dataRoot)
  let root = rootIn dataRoot
      files = readBundles root bundles
      loaded = fmap (fmap parseCard) files
      read' = fmap (fmap parseCharacteristics) files
  built <- bundledRegistry dataRoot loaded
  pure (withCharacteristics root (loadBundles root (take 1 bundles)) loaded read' built, loaded, read')

-- The registry knowing the sticker sheets the data directory holds.
withShippedSheets :: (Stack.HasCallStack) => DataRoot.DataRoot -> Registry m -> IO (Registry m)
withShippedSheets dataRoot registry = do
  sheets <- StickerSheets.loadRoot (StickerSheets.rootIn dataRoot)
  bySlug <- either failing pure (sheetsBySlug sheets)
  pure registry {stickerSheets = bySlug}

-- A data file that will not parse, thrown with why.
failing :: (Stack.HasCallStack) => (FilePath, Text.Text) -> IO a
failing (file, problem) = Exception.Extra.throw (userError (file <> ": " <> Text.unpack problem))

-- | CR 123.2: the sticker sheet a name means, by name or slug, as a card is
-- looked up ('slugFor').
stickerSheetNamed :: Registry m -> Text.Text -> Maybe StickerSheet.StickerSheet
stickerSheetNamed registry name = Map.lookup (Slug.fromText name) (stickerSheets registry)

-- | The registry knowing this printing table, and each card's first printing
-- and sets in it.
withPrintings :: PrintingTable.PrintingTable -> Registry m -> Registry m
withPrintings table registry = registry {printings = table, firstPrinted = flip Map.lookup (firstPrintings table), printedIn = flip (Map.findWithDefault Set.empty) (PrintingTable.printedIn table)}

-- | What this set code and collector number print, if the table says.
printingAt :: Registry m -> PrintingIdentity.PrintingIdentity -> Maybe PrintingEntry.PrintingEntry
printingAt = entryAt . printings

-- | 'printingAt' of a table.
entryAt :: PrintingTable.PrintingTable -> PrintingIdentity.PrintingIdentity -> Maybe PrintingEntry.PrintingEntry
entryAt table (PrintingIdentity.MkPrintingIdentity set number) = Map.lookup set (PrintingTable.printings table) >>= Map.lookup number

-- | A card as the registry's table says this printing of it is.
printedAs :: Registry m -> Card.Card -> PrintingIdentity.PrintingIdentity -> PrintingEntry.PrintingEntry -> Printing.Printing
printedAs registry card identity entry =
  (Printing.ofCard card)
    { Printing.lights = PrintingEntry.lights entry,
      Printing.identity = Just identity,
      Printing.facts =
        let within = printedIn registry (PrintingEntry.card entry)
         in Just
              PrintingFacts.MkPrintingFacts
                { PrintingFacts.rarity = PrintingEntry.rarity entry,
                  PrintingFacts.border = PrintingEntry.border entry,
                  PrintingFacts.watermark = PrintingEntry.watermark entry,
                  PrintingFacts.marks = PrintingEntry.marks entry,
                  PrintingFacts.originally = PrintingTable.originallyAmong (printings registry) within,
                  PrintingFacts.releases = Natural.length (PrintingTable.releasesAmong (printings registry) within),
                  PrintingFacts.year = Applicative.asum [PrintingEntry.year entry, Map.lookup (PrintingIdentity.set identity) (PrintingTable.sets (printings registry)) >>= SetEntry.year],
                  PrintingFacts.artists = artistsOf identity (PrintingTable.art (printings registry)),
                  PrintingFacts.illustrations = illustrationsOf identity (PrintingTable.art (printings registry))
                }
    }

-- | Each face's artists, as PrintingFacts.artists has them.
artistsOf :: PrintingIdentity.PrintingIdentity -> PrintingArt.PrintingArt -> [Set.Set Text.Text]
artistsOf identity art =
  let credited place = Maybe.fromMaybe Set.empty (Natural.toInt place >>= flip Seq.lookup (PrintingArt.credits art))
   in fmap credited (facesOf SetArt.artists identity art)

-- | Each face's illustration, as PrintingFacts.illustrations has them.
illustrationsOf :: PrintingIdentity.PrintingIdentity -> PrintingArt.PrintingArt -> [Natural.Type.Natural]
illustrationsOf = facesOf SetArt.illustrations

facesOf :: (SetArt.SetArt -> Map.Map Text.Text [Natural.Type.Natural]) -> PrintingIdentity.PrintingIdentity -> PrintingArt.PrintingArt -> [Natural.Type.Natural]
facesOf part (PrintingIdentity.MkPrintingIdentity set number) art =
  Maybe.fromMaybe [] (Map.lookup set (PrintingArt.sets art) >>= Map.lookup number . part)

-- | How rare this printing is, if the table says.
rarityAt :: Registry m -> PrintingIdentity.PrintingIdentity -> Maybe Rarity.Rarity
rarityAt registry = fmap PrintingEntry.rarity . printingAt registry

-- | Each card's first printing in the table, by set code then collector
-- number: the printing a bare name means
-- (docs/decisions/which-printing-a-deck-lists-bare-name-brings.md).
firstPrintings :: PrintingTable.PrintingTable -> Map.Map Text.Text (PrintingIdentity.PrintingIdentity, PrintingEntry.PrintingEntry)
firstPrintings table = Map.fromListWith (\_ earlier -> earlier) $ do
  (set, byNumber) <- Map.toAscList (PrintingTable.printings table)
  (number, entry) <- Map.toAscList byNumber
  pure (PrintingEntry.card entry, (PrintingIdentity.MkPrintingIdentity set number, entry))

-- Every sheet a root holds by the slug of its name, or the first file that
-- will not parse.
sheetsBySlug :: [(FilePath, Either Text.Text StickerSheet.StickerSheet)] -> Either (FilePath, Text.Text) (Map.Map Slug.Slug StickerSheet.StickerSheet)
sheetsBySlug = fmap Map.fromList . traverse (\(file, parsed) -> either (Left . (,) file) (\sheet -> Right (Slug.fromText (StickerSheet.name sheet), sheet)) parsed)

-- Where the shipped printing table is, script/ingest/printings.jq's output.
printingsPath :: DataRoot.DataRoot -> FilePath
printingsPath dataRoot = DataRoot.unwrap dataRoot <> "/printings.json"

-- Where who drew each printing is, script/ingest/printing-art.jq's output.
artPath :: DataRoot.DataRoot -> FilePath
artPath dataRoot = DataRoot.unwrap dataRoot <> "/printing-art.json"

-- The registry parun ships, its cards read from the data directory
-- ('defaultRegistry' over 'loadRoot'), and their characteristics from the same
-- bytes ('withCharacteristics').
loadDefault :: (Stack.HasCallStack, Applicative m) => DataRoot.DataRoot -> IO (Registry m)
loadDefault dataRoot = do
  let root = rootIn dataRoot
  files <- readRoot root
  let loaded = fmap (fmap parseCard) files
  fmap (withCharacteristics root loaded loaded (fmap (fmap parseCharacteristics) files)) (defaultRegistry dataRoot loaded)

-- The registry over the cards `loaded` answering `characteristics` from the
-- same files each parsed by 'parseCharacteristics', or InvalidCorpus naming
-- each that will not parse. A name is answered by the card whose file is named
-- for it if that card has a face of exactly that name, which parses no other,
-- and else looked for among `several`, the files of the variants and the cards
-- with several faces if the caller knows them, since no other card's name
-- differs from its file's: an exact match there outranks the card the file is
-- named for ("Lava, Axe" over Lava Axe, which owns their one slug). Two cards
-- owning one name go unreported, unlike in 'registryOver', since the index that
-- finds them would add seconds in a browser.
--
-- A lookup falls back to the characteristics too, reading whole only the cards
-- with a face of exactly that name, so a misfiled card answers to its name here
-- but not to its slug.
withCharacteristics :: (Applicative m) => FilePath -> [(FilePath, Either Text.Text Card.Card)] -> [(FilePath, Either Text.Text Card.Card)] -> [(FilePath, Either Text.Text Card.Card)] -> Registry m -> Registry m
withCharacteristics root several loaded read' registry =
  let sound = usable root $ case unparsed read' of
        [] -> Right read'
        problems -> Left problems
      holding name = Set.fromList . fmap fst . filter (either (const False) (Maybe.isJust . EngineCard.faceNamed name) . snd)
      byPath = Map.Lazy.fromList loaded
      filed name = case Map.lookup (cardPath root (slugFor name)) byPath of
        Just (Right card) | Set.member (slugFor name) (owned card) -> Just card
        _ -> Nothing
      exactly name = Maybe.isJust . EngineCard.faceNamed name
      near = nearby root several
      search name = do
        paths <- fmap (holding name) sound
        fmap (answerTo name) (usable root (index (filter (flip Set.member paths . fst) loaded)))
      find name = case filed name of
        Just card | exactly name card -> Right (Just card)
        held -> do
          among <- near name
          case (among, held) of
            (Just card, _) | exactly name card -> Right among
            (_, Just _) -> Right held
            (Just _, _) -> Right among
            _ -> search name
   in registry {fetchCard = pure . find, characteristics = pure (fmap (Maybe.mapMaybe referenceCard) sound)}

-- The printing table a file holds.
loadPrintings :: FilePath -> IO (Either Text.Text PrintingTable.PrintingTable)
loadPrintings = loadTable PrintingTable.Codec.codec

-- | Where a data directory's legality table is.
legalitiesPath :: DataRoot.DataRoot -> FilePath
legalitiesPath dataRoot = DataRoot.unwrap dataRoot <> "/legalities.json"

-- | The legality table a file holds.
loadLegalities :: FilePath -> IO (Either Text.Text LegalityTable.LegalityTable)
loadLegalities = loadTable LegalityTable.Codec.codec

-- | Where the web client's bundle of the table is.
legalityBundlePath :: DataRoot.DataRoot -> FilePath
legalityBundlePath dataRoot = DataRoot.unwrap dataRoot <> "/legalities.bundle"

-- | 'loadLegalities' from a bundle of each card's legalities, each decoded when
-- one first asks for it. It holds no date.
loadLegalityBundle :: FilePath -> IO LegalityTable.LegalityTable
loadLegalityBundle path = fmap (\bytes -> LegalityTable.empty {LegalityTable.cards = Bundle.orEmpty (Bundle.table LegalityTable.Codec.poolsCodec bytes)}) (ByteString.readFile path)

-- What a table's file holds.
loadTable :: Codec.Codec a -> FilePath -> IO (Either Text.Text a)
loadTable codec path = do
  bytes <- ByteString.readFile path
  pure $ do
    contents <- Encoding.Extra.decodeUtf8 bytes
    Common.parse contents >>= Codec.decode codec

-- A registry over a directory of one-card-per-file JSON, read once, here:
-- 'registryOver' what 'loadRoot' reads.
--
-- The root is checked before anything else because a mistyped --cards-dir
-- otherwise surfaces as N identical failures, one per card, instead of one
-- clear failure at startup (#167).
fileRegistry :: (Stack.HasCallStack, Applicative m) => FilePath -> IO (Registry m)
fileRegistry root = do
  exists <- Directory.doesDirectoryExist root
  if not exists
    then Exception.Extra.throw MissingRoot.MkMissingRoot {MissingRoot.path = root}
    else fmap (registryOver root) (loadRoot root)

-- A registry over the cards 'loadRoot' read from a root, parsed only as far as
-- lookups reach. It knows no printing and no sticker sheet; 'defaultRegistry'
-- adds the shipped ones.
--
-- Each file's parse is a pure thunk shared by every holder of the list, so each
-- file is parsed at most once (#265) without a lock or unsafeInterleaveIO. A
-- lookup parses the files whose names hold its slug as a run of words, which
-- under filedAs is every file the name can belong to ('nearby'); failing
-- that, it falls back to one index of the whole root, built once, which finds a
-- card in a misfiled root and answers Nothing. `cards` forces that same index.
--
-- A lookup or enumeration that reaches a file that will not parse, or a name
-- two cards own, answers InvalidCorpus naming every such problem among the
-- files it reached. The rest of the root is not validated here.
registryOver :: (Applicative m) => FilePath -> [(FilePath, Either Text.Text Card.Card)] -> Registry m
registryOver root loaded =
  let whole = usable root (index loaded)
      near = nearby root loaded
      find name = near name >>= maybe (fmap (answerTo name) whole) (Right . Just)
      every = fmap (const (Maybe.mapMaybe referenceCard loaded)) whole
   in MkRegistry {fetchCard = pure . find, cards = pure every, characteristics = pure every, printings = PrintingTable.empty, legalities = LegalityTable.empty, firstPrinted = const Nothing, printedIn = const Set.empty, stickerSheets = Map.empty}

-- A lookup among the files whose names hold the name's slug as a run of words,
-- indexed at most once by a lazy thunk per run, which an application to the
-- first two arguments shares.
nearby :: FilePath -> [(FilePath, Either Text.Text Card.Card)] -> CardName.CardName -> Either InvalidCorpus.InvalidCorpus (Maybe Card.Card)
nearby root loaded =
  let byRun = Map.Lazy.map (usable root . index) (Map.fromListWith (<>) (Foldable.concatMap (\entry -> fmap (\run -> (run, [entry])) (Set.toList (runs (stemOf (fst entry))))) loaded))
   in \name -> fmap (answerTo name) (Map.findWithDefault (Right Map.empty) (slugFor name) byRun)

-- The problems found in a root's files, as the InvalidCorpus a lookup answers.
usable :: FilePath -> Either [String] a -> Either InvalidCorpus.InvalidCorpus a
usable root = Bifunctor.first (\problems -> InvalidCorpus.MkInvalidCorpus {InvalidCorpus.root = root, InvalidCorpus.problems = problems})

-- The slug a card file is named by: its file name, less the directory and the
-- extension.
stemOf :: FilePath -> Slug.Slug
stemOf path = Slug.fromText (Text.pack (List.reverse (List.drop (Foldable.length (".json" :: String)) (List.takeWhile (/= '/') (List.reverse path)))))

-- Every run of consecutive words in a slug, each once however often it recurs.
-- filedAs joins a card's face names, so each face name's slug is one of these
-- runs of the card's file name, a variant's included.
runs :: Slug.Slug -> Set.Set Slug.Slug
runs slug =
  let segments = Text.Extra.splitOn (pure '-') (Slug.unwrap slug)
   in Set.fromList $ do
        start <- List.tails segments
        size <- [1 .. Foldable.length start]
        pure (Slug.fromText (Text.intercalate (Text.singleton '-') (List.take size start)))

-- A parsed card of the Oracle card reference, which a synthetic is not: a card
-- no printing carries, written only to reach a rule (docs/design.md section 6).
-- Its file says so (Card.synthetic) rather than its name: a real card's name
-- can start "Synthetic" (Synthetic Destiny).
referenceCard :: (FilePath, Either Text.Text Card.Card) -> Maybe Card.Card
referenceCard (_, parsed) = either (const Nothing) (\card -> if Card.synthetic card then Nothing else Just card) parsed

-- The slug a name is looked up by. `named` accepts a name or a slug for the
-- same reason: slugify is idempotent, so the two are one lookup.
slugFor :: CardName.CardName -> Slug.Slug
slugFor = Slug.fromText . CardName.unwrap

-- Every name a lookup answers to, pointing at the cards claiming it -- or every
-- reason the pool cannot be indexed.
--
-- Two tiers. A card's OWN names are the ones it has off the stack
-- (Parun.Engine.Card.combinedNames, CR 709.4a). Its other faces' names are
-- ALTERNATIVE: an Adventure's, an omen's or a prepare spell's (CR 716.4, 721.4,
-- 723.4), a back face's (CR 712.6a). A player may choose one as a card name (CR
-- 716.5, 721.5, 723.5, 201.4d), so a lookup answers it too, but an own name
-- wins: a prepare spell reprinting a real card (Encouraging Aviator's Jump)
-- leaves the name to that card. A name several cards hold only as an
-- alternative (Seed Suture, CR 723.4) answers none here, and
-- Parun.Interpreter.chosenCard finds a card holding it.
--
-- A variant (Card.variant) owns its key alone, so the first card of its name or
-- slug is found as if it were not there; see 'claims'. Of the variants an un-set
-- letters, the first is that card (Parun.Engine.Card.ownsName).
--
-- An own name claimed by two cards is fatal, and so is a card repeating its own
-- face name; see 'ambiguities'.
index :: [(FilePath, Either Text.Text Card.Card)] -> Either [String] (Map.Map Slug.Slug Claimants)
index loaded =
  let parsed = Maybe.mapMaybe (\entry -> case entry of (path, Right card) -> Just (path, card); _ -> Nothing) loaded
      claimed = claims parsed
   in case unparsed loaded <> ambiguities claimed of
        [] -> Right claimed
        problems -> Left problems

-- The card an index answers a name with. Names one slug covers can differ
-- ("Lava, Axe", "Lava Axe"), so the cards with a face of exactly the name asked
-- come first, and every claimant of the slug only where there is none.
answerTo :: CardName.CardName -> Map.Map Slug.Slug Claimants -> Maybe Card.Card
answerTo name indexed = do
  claimants <- Map.lookup (slugFor name) indexed
  let exact = Map.filter (Maybe.isJust . EngineCard.faceNamed name)
      pick held others = case (Map.elems held, Map.elems others) of
        ([card], _) -> Just card
        ([], [card]) -> Just card
        _ -> Nothing
      (own, other) = (owners claimants, alternatives claimants)
  if Map.null (exact own) && Map.null (exact other) then pick own other else pick (exact own) (exact other)

-- Each file that would not parse, with why.
unparsed :: [(FilePath, Either Text.Text Card.Card)] -> [String]
unparsed = Maybe.mapMaybe (\entry -> case entry of (path, Left reason) -> Just (path <> ": " <> Text.unpack reason); _ -> Nothing)

-- Who claims one name: the cards owning it and the cards holding it only as an
-- alternative, each by path, with every face of a path that claims it.
data Claimants = MkClaimants
  { owners :: Map.Map FilePath Card.Card,
    alternatives :: Map.Map FilePath Card.Card,
    claimsPerPath :: Map.Map FilePath Int
  }

instance Semigroup Claimants where
  MkClaimants a b c <> MkClaimants a' b' c' = MkClaimants (Map.union a a') (Map.union b b') (Map.unionWith (+) c c')

-- The slugs a card owns: those of the names it has off the stack, if a bare one
-- means it, and a variant's key's.
owned :: Card.Card -> Set.Set Slug.Slug
owned card =
  Set.union
    (if EngineCard.ownsName card then Set.map slugFor (EngineCard.combinedNames card) else Set.empty)
    (if Maybe.isJust (Card.variant card) then Set.singleton (filedAs card) else Set.empty)

-- Every face name of every card, by slug, with who claims it. A variant claims
-- its key too, and its faces' names joined, which Parun.DeckList.resolve asks
-- for where no other card has every half ("Bind // Liberate"): not if another
-- card is filed by them, as Fast // Furious is.
claims :: [(FilePath, Card.Card)] -> Map.Map Slug.Slug Claimants
claims parsed =
  let filed = Set.fromList (fmap (filedAs . snd) (filter (Maybe.isNothing . Card.variant . snd) parsed))
   in Map.fromListWith (<>) $ do
        (path, card) <- parsed
        let own = owned card
            names = fmap (slugFor . Face.name) (NonEmpty.toList (Card.faces card))
            joined = filedAs card {Card.variant = Nothing}
            keyed = do
              Monad.guard (Maybe.isJust (Card.variant card))
              filedAs card : filter (\slug -> Foldable.length names > 1 && Set.notMember slug filed) [joined]
        slug <- names <> keyed
        let held = Map.singleton path card
            claimant = if Set.member slug own then MkClaimants held Map.empty else MkClaimants Map.empty held
        pure (slug, claimant (Map.singleton path 1))

-- Every name the pool cannot answer with one card: one card repeating a face
-- name, or two cards owning one, or two variants of one name and no card owning
-- it, one of which should then be no variant. Other cards holding one name only
-- as an alternative print the same spell under it (CR 723.4), so they contest
-- nothing ('index'). Over the corpus parun ships, Parun.EffectLintSpec's "no two
-- cards own one name" holds this for every file.
ambiguities :: Map.Map Slug.Slug Claimants -> [String]
ambiguities claimed = do
  (slug, claimants) <- Map.toAscList claimed
  let name = Text.unpack (Slug.unwrap slug)
      repeats = Map.toAscList (Map.filter (> 1) (claimsPerPath claimants))
      contested = if Map.null (owners claimants) then Map.filter (Maybe.isJust . Card.variant) (alternatives claimants) else owners claimants
  fmap (\(path, n) -> name <> " is claimed by " <> path <> ", which repeats it across " <> show n <> " of its own faces") repeats
    <> (Monad.guard (Map.size contested > 1) *> [name <> " is claimed by " <> List.intercalate ", " (Map.keys contested)])

-- Where the file for a given slug lives, one file per card. What the slug IS
-- varies by caller: for a single-faced card it is the card's own name, but
-- `filedAs` below derives it from a split or adventurer card's JOINED face
-- names instead, so "the card's own name" does not hold in general.
cardPath :: FilePath -> Slug.Slug -> FilePath
cardPath root slug = root <> "/" <> Text.unpack (Slug.unwrap slug) <> ".json"

-- What a card file's bytes mean. The caller pairs the reason with the path.
--
-- Decoded as UTF-8 explicitly rather than via Data.Text.IO.readFile, which
-- decodes using the locale encoding -- ASCII under LC_ALL=C -- so a card with a
-- non-ASCII character would fail with "invalid byte sequence" instead of naming
-- the offending file.
parseCard :: ByteString.ByteString -> Either Text.Text Card.Card
parseCard = parseWith (Common.parse Monad.>=> Codec.decode Card.codec)

-- 'parseCard' read only as far as Card.decodeCharacteristics reads.
parseCharacteristics :: ByteString.ByteString -> Either Text.Text Card.Card
parseCharacteristics = parseWith Card.decodeCharacteristics

-- 'parseCard' read only as far as Card.printedKeys.
parsePrinted :: ByteString.ByteString -> Either Text.Text Card.Card
parsePrinted = parseWith (Card.decodeKeeping Card.printedKeys)

-- A card file's bytes decoded as UTF-8 and read by `decode`.
parseWith :: (Text.Text -> Either Text.Text Card.Card) -> ByteString.ByteString -> Either Text.Text Card.Card
parseWith decode bytes = do
  contents <- Encoding.Extra.decodeUtf8 bytes
  decode contents

-- The slug a card's file is named for: its face names joined, and its variant if
-- it has one (Parun.Engine.Card.cardKey), slugified.
--
-- A FILING convention and not a name the card has (CR 709.4a), so this decides
-- where a card LIVES and never what a lookup may ask for. Not
-- Parun.Engine.Card.combined's name, which only coincidentally matches: CR
-- 716.4 gives an adventurer card its normal face's name alone.
filedAs :: Card.Card -> Slug.Slug
filedAs = Slug.fromText . EngineCard.cardKey

-- Every card file in a root, ascending by path, each paired with what its bytes
-- mean. Sorted so that what a caller reports first doesn't depend on the order
-- a directory enumerates in. Non-.json entries are ignored.
--
-- Per-file Either, so one pass can name every bad file -- but only one that
-- will not PARSE. A file that cannot be READ (a permission error, or one
-- removed between listDirectory and the read) throws a raw IOException and
-- aborts construction.
loadRoot :: FilePath -> IO [(FilePath, Either Text.Text Card.Card)]
loadRoot root = listNames root >>= loadNames root

-- | 'loadRoot' of the files 'listNames' found, for a caller that also keeps
-- their names.
loadNames :: FilePath -> [Text.Text] -> IO [(FilePath, Either Text.Text Card.Card)]
loadNames root = fmap (fmap (fmap parseCard)) . readNames root

-- 'loadRoot''s files, their bytes not yet parsed.
readRoot :: FilePath -> IO [(FilePath, ByteString.ByteString)]
readRoot root = listNames root >>= readNames root

-- 'readRoot' of these files.
readNames :: FilePath -> [Text.Text] -> IO [(FilePath, ByteString.ByteString)]
readNames root names = do
  -- Gathered in reverse, since a traverse would hold a frame per file across
  -- every read, and each file by its name, its path left unbuilt.
  gathered <- Foldable.foldlM (\found name -> fmap (\bytes -> (name, bytes) : found) (ByteString.readFile (beneath root name))) [] names
  pure (Foldable.foldl' (\files (name, bytes) -> (beneath root name, bytes) : files) [] gathered)

-- 'readRoot''s answer from a bundle of the root's card files rather than the
-- directory, a record (Parun.Registry.Bundle) for each file's JSON by its name
-- beneath the root, as script/bundle-data.js packs data/cards. The web client
-- reads one file where a directory would cost it a WASI round trip and a Handle
-- per card.
readBundle :: FilePath -> ByteString.ByteString -> [(FilePath, ByteString.ByteString)]
readBundle root =
  List.sortOn fst . filter (List.isSuffixOf ".json" . fst) . fmap (Bifunctor.first (beneath root)) . Bundle.records

-- | Several bundles' cards, ascending by path: the web client's four
-- (script/bundle-data.js) as one, parsed as lazily as 'loadRoot''s.
loadBundles :: FilePath -> [ByteString.ByteString] -> [(FilePath, Either Text.Text Card.Card)]
loadBundles root = fmap (fmap parseCard) . readBundles root

-- | 'loadBundles''s files, their bytes not yet parsed.
readBundles :: FilePath -> [ByteString.ByteString] -> [(FilePath, ByteString.ByteString)]
readBundles root = List.sortOn fst . Foldable.concatMap (readBundle root)

-- Where the web client's bundles of the shipped cards are, 'loadBundles''s
-- input, in order: the first holds the variants and the cards with several faces
-- ('withCharacteristics').
bundlePaths :: DataRoot.DataRoot -> [FilePath]
bundlePaths dataRoot = fmap (\k -> DataRoot.unwrap dataRoot <> "/cards-" <> show k <> ".bundle") [0 :: Int .. 3]

-- Every card file in a root, ascending by path, read no further: the
-- enumeration half of 'loadRoot', for a caller that parses each file later.
listRoot :: FilePath -> IO [FilePath]
listRoot root = fmap (fmap (beneath root)) (listNames root)

-- 'listRoot''s files, each named beneath the root.
listNames :: FilePath -> IO [Text.Text]
listNames root = fmap (List.sort . filter (Text.isSuffixOf (Text.pack ".json")) . fmap Text.pack) (Directory.listDirectory root)

-- The path of a root's file.
beneath :: FilePath -> Text.Text -> FilePath
beneath root name = root <> "/" <> Text.unpack name
