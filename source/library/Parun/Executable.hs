{-# LANGUAGE Safe #-}

module Parun.Executable where

import qualified Control.Exception as Exception
import Control.Monad ((>=>))
import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.ByteString as ByteString
import qualified Data.ByteString.Builder as Builder
import qualified Data.ByteString.Lazy as LazyByteString
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Lazy as Map.Lazy
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Text.Encoding as Encoding
import qualified Data.Text.IO as TextIO
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.Schema as Codec.Schema
import qualified Parun.Codec.StickerSheet as StickerSheet
import qualified Parun.CommandLine as CommandLine
import qualified Parun.CommandLine.Bare.Config as Bare.Config
import qualified Parun.CommandLine.Bare.Flag as Bare.Flag
import qualified Parun.CommandLine.Completion as Completion
import qualified Parun.CommandLine.Completion.Command as Command
import qualified Parun.CommandLine.Completion.Reply as Reply
import qualified Parun.CommandLine.Completion.Shim as Shim
import qualified Parun.CommandLine.Completion.Value as Completion.Value
import qualified Parun.CommandLine.Deck.Config as Deck.Config
import qualified Parun.CommandLine.Deck.Flag as Deck.Flag
import qualified Parun.CommandLine.Read.Config as Read.Config
import qualified Parun.CommandLine.Read.Flag as Read.Flag
import qualified Parun.CommandLine.Scenario.Config as Scenario.Config
import qualified Parun.CommandLine.Scenario.Flag as Scenario.Flag
import qualified Parun.DeckList as DeckList
import qualified Parun.Exceptions.InvalidOption as InvalidOption
import qualified Parun.Extra.Concurrent as Concurrent
import qualified Parun.Extra.Encoding as Encoding.Extra
import qualified Parun.Extra.Exception as Exception.Extra
import qualified Parun.Ingest as Ingest
import qualified Parun.Ingest.Reading as Reading
import qualified Parun.Json.Pretty as Pretty
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonSchema.Define as Define
import qualified Parun.Legality as Legality
import qualified Parun.Oracle as Oracle
import qualified Parun.Oracle.Normalise as Normalise
import qualified Parun.Play.Ab
import qualified Parun.Play.Ab.Config
import qualified Parun.Play.Command
import qualified Parun.Play.Command.Config
import qualified Parun.Play.Fit
import qualified Parun.Play.Match
import qualified Parun.Play.Match.Config
import qualified Parun.Play.Meta
import qualified Parun.Registry as Registry
import qualified Parun.Scenario as Scenario
import qualified Parun.Scenario.Load as Load
import qualified Parun.Scenario.Perturb as Perturb
import qualified Parun.Slug as Slug
import qualified Parun.StickerSheets as StickerSheets
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Entry as Entry
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LegalityTable as LegalityTable
import qualified Parun.Types.Scenario as Scenario.Type
import qualified Parun.Types.StickerSheet as StickerSheet.Type
import qualified System.Environment as Environment
import qualified System.Exit as Exit
import qualified System.IO as IO
import qualified Text.Read as Read

-- | Every entry point a release ships, behind one dispatch through
-- 'subcommands'. The `parun` executable is a thin `Main.hs` wrapper around it.
-- The test suite (Parun.Test) and the benchmark (Parun.Benchmark) are
-- executables of their own, which keeps them out of the released binary.
--
-- `__complete` is the hidden one, answering a shell's tab completion
-- (Parun.CommandLine.Completion); the shims `parun completion` prints call it.
main :: (Stack.HasCallStack) => IO ()
main = do
  arguments <- Environment.getArgs
  case arguments of
    "__complete" : index : typed -> completeCommand index typed
    named : rest | Just subcommand <- Foldable.find ((== named) . Command.name . command) subcommands -> run subcommand rest
    [help] | Foldable.elem help ["-h", "--help"] -> Environment.getProgName >>= putStr . overview
    _ -> do
      Environment.getProgName >>= IO.hPutStr IO.stderr . overview
      Exit.exitFailure

-- | A subcommand: what tab completion sees of it, its name included, and
-- what it does with the arguments after its name.
data Subcommand = MkSubcommand
  { command :: Command.Command,
    run :: [String] -> IO ()
  }

-- | Every subcommand, in the order the usage lists them.
subcommands :: (Stack.HasCallStack) => [Subcommand]
subcommands =
  [ MkSubcommand (Command.new "schema" Bare.Flag.flags) schemaCommand,
    MkSubcommand Deck.Config.command deckCommand,
    MkSubcommand ((Command.new "ingest" Bare.Flag.reading) {Command.values = [("data", Completion.Value.MkFiles)], Command.positionals = [Completion.Value.MkFiles]}) ingestCommand,
    MkSubcommand ((Command.new "oracle" Bare.Flag.reading) {Command.values = [("data", Completion.Value.MkFiles)]}) oracleCommand,
    MkSubcommand Read.Config.command readCommand,
    MkSubcommand Scenario.Config.command scenarioCommand,
    MkSubcommand Parun.Play.Command.Config.command Parun.Play.Command.main,
    MkSubcommand Parun.Play.Match.Config.command Parun.Play.Match.main,
    MkSubcommand Parun.Play.Meta.command Parun.Play.Meta.main,
    MkSubcommand Parun.Play.Ab.Config.command Parun.Play.Ab.main,
    MkSubcommand Parun.Play.Fit.command Parun.Play.Fit.main,
    MkSubcommand ((Command.new "completion" Bare.Flag.flags) {Command.positionals = [Completion.Value.MkChoices (fmap fst Shim.shells)]}) completionCommand
  ]

-- | The commands the executable named `name` dispatches to, each with its own
-- usage behind `--help`.
overview :: (Stack.HasCallStack) => String -> String
overview name =
  unlines
    [ "usage: " <> name <> " COMMAND [ARGUMENT...]",
      "",
      "commands: " <> List.intercalate ", " (fmap (Command.name . command) subcommands),
      "",
      "Run `" <> name <> " COMMAND --help` for a command's usage."
    ]

-- | `parun completion`: its command line read (Parun.CommandLine.Bare.Config),
-- then the shim of the shell it names (Parun.CommandLine.Completion.Shim).
completionCommand :: (Stack.HasCallStack) => [String] -> IO ()
completionCommand arguments = do
  config <- CommandLine.configured Shim.usage Bare.Config.help $ do
    config <- Bare.Flag.fromArguments Bare.Flag.flags arguments >>= uncurry (Bare.Config.fromFlags ["SHELL"] (Just 1))
    Monad.unless (Bare.Config.help config) . Foldable.traverse_ (Exception.Extra.throw . InvalidOption.MkInvalidOption . ("not a shell, bash, zsh or fish: " <>)) $ filter (\x -> Foldable.notElem x (fmap fst Shim.shells)) (Bare.Config.arguments config)
    pure config
  Foldable.traverse_ putStr (Maybe.listToMaybe (Bare.Config.arguments config) >>= (\x -> lookup x Shim.shells))

-- | `parun __complete INDEX WORD...`: the reply for the word at INDEX
-- (Parun.CommandLine.Completion), or a failed exit for an INDEX that is not
-- a number. The formats offered are those of the default data directory.
completeCommand :: (Stack.HasCallStack) => String -> [String] -> IO ()
completeCommand index typed = case Read.readMaybe index of
  Nothing -> Exit.exitFailure
  Just at -> do
    formats <- Legality.shippedFormats CommandLine.defaultData
    putStr . Reply.render $ Completion.complete (fmap Text.unpack formats) (fmap command subcommands) at typed

-- | `parun deck`: its command line read (Parun.CommandLine.Deck.Config), then
-- 'deck'.
deckCommand :: (Stack.HasCallStack) => [String] -> IO ()
deckCommand arguments = do
  config <- CommandLine.configured Deck.Flag.usage Deck.Config.help (Deck.Flag.fromArguments arguments >>= uncurry Deck.Config.fromFlags >>= CommandLine.withData Deck.Config.help Deck.Config.dataRoot)
  Foldable.for_ (Deck.Config.file config) $ deck (Deck.Config.dataRoot config) (Deck.Config.format config) (Deck.Config.pool config)

-- | Reads a deck list and writes back the deck it means, which is what makes a
-- deck expressible as the text a player types rather than only as Haskell.
-- Round-tripping it is the point: the output is itself a deck list, so a name
-- that resolved is echoed in the spelling this pool files it under.
--
-- Decoded as UTF-8 explicitly rather than through TextIO.readFile, for
-- Parun.Registry.parseCard's reason: that one decodes using the locale encoding,
-- so a card with a non-ASCII character in its name would fail under LC_ALL=C.
--
-- With a format, asked for or named by the list's header, a deck breaking its
-- rules or pool in a game not for ante is reported, every violation beside
-- every bad line, and not written back. A limited deck is checked against the
-- card pool a second list holds (Parun.Legality.fromPool), whose bad lines are
-- reported too.
deck :: (Stack.HasCallStack) => DataRoot.DataRoot -> Maybe Text.Text -> Maybe FilePath -> FilePath -> IO ()
deck dataRoot format poolPath path = do
  registry <- Registry.loadDefault dataRoot
  listed <- readDeckList registry path
  pool <- traverse (readDeckList registry) poolPath
  let poolProblems = do
        (file, held) <- Maybe.maybeToList ((,) <$> poolPath <*> pool)
        problem <- DeckList.problems held
        pure (Text.pack (file <> ": ") <> DeckList.explain (const Nothing) problem)
  (checked, problems) <- Legality.report dataRoot GameSettings.plain format (fmap (Legality.poolOf . DeckList.deck) pool) listed
  case poolProblems <> fmap (Text.pack (path <> ": ") <>) problems of
    [] -> TextIO.putStr (DeckList.render registry checked (DeckList.deck listed))
    reported -> do
      Foldable.traverse_ (TextIO.hPutStrLn IO.stderr) reported
      Exit.exitFailure

-- The deck list a file holds, or a stop naming why it holds none.
readDeckList :: Registry.Registry IO -> FilePath -> IO DeckList.Listed
readDeckList registry path = do
  result <- readUtf8 path >>= DeckList.parse registry
  case result of
    Left corpus -> do
      IO.hPutStrLn IO.stderr (Exception.displayException corpus)
      Exit.exitFailure
    Right listed -> pure listed

-- | `parun ingest`: its command line read (Parun.CommandLine.Bare.Config),
-- then 'ingest'.
ingestCommand :: (Stack.HasCallStack) => [String] -> IO ()
ingestCommand arguments = do
  config <- bare "ingest" "FILE" ["FILE"] (Just 1) arguments
  Foldable.traverse_ (ingest (Bare.Config.dataRoot config)) . Maybe.listToMaybe $ Bare.Config.arguments config

-- | `parun oracle`: its command line read (Parun.CommandLine.Bare.Config),
-- then 'oracle'.
oracleCommand :: (Stack.HasCallStack) => [String] -> IO ()
oracleCommand arguments = bare "oracle" "" [] (Just 0) arguments >>= oracle . Bare.Config.dataRoot

-- | The config of a command taking no option but the usage's and `--data`
-- ('Bare.Flag.reading'), under the usage of its name and positional arguments
-- ('Bare.Flag.usage'), those checked against the names required and the most
-- allowed; or the exit refusing it.
bare :: (Stack.HasCallStack) => String -> String -> [String] -> Maybe Natural.Natural -> [String] -> IO Bare.Config.Config
bare name positional required most arguments = CommandLine.configured (Bare.Flag.usage Bare.Flag.reading name positional) Bare.Config.help (Bare.Flag.fromArguments Bare.Flag.reading arguments >>= uncurry (Bare.Config.fromFlags required most) >>= CommandLine.withData Bare.Config.help Bare.Config.dataRoot)

-- | Reads script/ingest/candidates.jq's reduction of MTGJSON's AtomicCards and
-- writes a card file for every keyword-only card it holds, Oracle text included
-- (#9). A card already in the pool is never overwritten -- the hand-written
-- file wins -- and is named on stderr if it says something other than MTGJSON
-- does. Then every pool card gains its faces' Oracle text, the one field this
-- writes into a hand-written file, and data/legalities.json is rewritten with
-- the pool's cards' legalities, and data/oracle-unrendered is synced as
-- `parun oracle` syncs it. Files are written in the canonical form
-- script/format-json.sh keeps.
--
-- Prints what it did, and why the cards it did not write were left out, by the
-- kind of word that disqualified them.
ingest :: DataRoot.DataRoot -> FilePath -> IO ()
ingest dataRoot path = do
  bytes <- ByteString.readFile path
  let parsed = do
        contents <- Encoding.Extra.decodeUtf8 bytes
        fields <- Common.parse contents >>= Common.asObject
        records <- Common.field "cards" fields >>= Common.asArray
        known <- Common.field "texts" fields >>= Ingest.texts
        date <- Common.field "date" fields >>= Common.asText
        legalities <- Common.field "legalities" fields >>= Ingest.legalities
        pure (records, known, LegalityTable.MkLegalityTable date legalities)
  case parsed of
    Left problem -> do
      TextIO.hPutStrLn IO.stderr (Text.pack (path <> ": ") <> problem)
      Exit.exitFailure
    Right (records, known, everyCard) -> do
      let root = Registry.rootIn dataRoot
      outcomes <- traverse (ingestOne root) records
      loaded <- Registry.loadRoot root
      let pool = Maybe.mapMaybe (\entry@(file, _) -> fmap ((,) file) (Registry.referenceCard entry)) loaded
      sheets <- StickerSheets.loadRoot (StickerSheets.rootIn dataRoot)
      let stamping = do
            cards <- traverse (\(file, card) -> fmap ((,,) file card) (Ingest.stamp known card)) pool
            stickers <- sequenceA (do (file, Right sheet) <- sheets; pure (fmap ((,,) file sheet) (stampSheet known sheet)))
            pure (cards, stickers)
      (cards, stickers) <- case stamping of
        Left problem -> do
          TextIO.hPutStrLn IO.stderr (Text.pack (path <> ": ") <> problem)
          Exit.exitFailure
        Right both -> pure both
      stamped <- fmap Foldable.length (Monad.filterM (\(file, card, new) -> if new == card then pure False else True <$ writeCard file new) cards)
      let tableFile = Legality.tablePath dataRoot
          table = everyCard {LegalityTable.cards = Map.restrictKeys (LegalityTable.cards everyCard) (Set.fromList (fmap (Ingest.cardKey . snd) pool))}
      ByteString.writeFile tableFile (Encoding.encodeUtf8 (Legality.renderTable table))
      sheetsStamped <- fmap Foldable.length (Monad.filterM (\(file, sheet, new) -> if new == sheet then pure False else True <$ ByteString.writeFile file (fileBytes StickerSheet.codec new)) stickers)
      markers <- syncMarkers dataRoot "oracle-unrendered" (filter (Maybe.isNothing . Reading.rendering) (fmap snd pool))
      let reasons =
            Map.fromListWith
              (+)
              ( do
                  Left reason <- outcomes
                  pure (Text.takeWhile (/= ':') reason, 1 :: Int)
              )
      putStrLn $ "written: " <> show (Foldable.length (filter (== Right True) outcomes))
      putStrLn $ "already in the pool: " <> show (Foldable.length (filter (== Right False) outcomes))
      putStrLn $ "pool files given Oracle text: " <> show stamped
      putStrLn $ "sticker sheets given Oracle text: " <> show sheetsStamped
      reportMarkers "unrendered" markers
      putStrLn $ "pool cards with legality data: " <> show (Map.size (LegalityTable.cards table)) <> " of " <> show (Foldable.length pool)
      putStrLn $ "left out: " <> show (Foldable.sum reasons)
      Foldable.traverse_ (\(kind, n) -> TextIO.putStrLn (Text.pack "  " <> kind <> Text.pack (": " <> show n))) (Map.toDescList reasons)

-- | Prints how much of the pool Parun.Oracle renders, by card and by ability:
-- the coverage the Oracle check measures (#5477). Parun.IngestSpec checks the
-- cards it renders in full; an ability rendered on any other card is counted
-- but not checked. Of the cards whose whole text is read, prints how many of
-- those texts come back ('Oracle.Fidelity'). Also syncs data/oracle-unrendered
-- and data/oracle-reworded ('syncMarkers'). As many threads as the runtime has
-- capabilities read the cards.
oracle :: DataRoot.DataRoot -> IO ()
oracle dataRoot = do
  let root = Registry.rootIn dataRoot
      says = not . Foldable.null . Oracle.wordings
      -- Every face, whatever its layout: what the web client words (#9868). Each
      -- is read here, the reading being what this command spends its time on.
      one card = do
        let these = Foldable.concatMap (uncurry (flip Reading.describedBy)) faces
            faces = fmap (\face -> (face, Oracle.readings face)) (Foldable.toList (Card.Type.faces card))
            passages = Foldable.concatMap (fmap (not . Foldable.null . snd) . snd) faces
            standing = fmap (Foldable.foldl' max Oracle.Preferred . fmap (\(face, passage, reading) -> Oracle.fidelity face passage reading)) (Oracle.readInFull card faces)
        Monad.void (Exception.evaluate (Foldable.sum (fmap (\a -> if says a then 1 else Foldable.length (Oracle.node a)) these) + Foldable.length (filter id passages) + maybe 0 fromEnum standing))
        pure (card, these, passages, standing)
  loaded <- Registry.loadRoot root
  let cards = Maybe.mapMaybe Registry.referenceCard loaded
  threads <- Concurrent.capabilities
  read_ <- Concurrent.started threads (fmap one cards) >>= sequenceA
  let each = fmap (\(card, these, _, _) -> (card, these)) read_
      (rendered, unrendered) = List.partition (\(card, these) -> Maybe.isJust (Oracle.renderable card) && Foldable.all says these) each
      abilities = Foldable.concatMap (\(card, these) -> fmap (\a -> Maybe.isJust (Oracle.renderable card) && says a) these) each
      whole = Foldable.concatMap snd rendered
      parsed = Foldable.concatMap (\(_, _, passages, _) -> passages) read_
      wordedAs fidelity = Maybe.mapMaybe (\(card, _, _, standing) -> card <$ Monad.guard (standing == Just fidelity)) read_
      total = Foldable.length (Maybe.mapMaybe (\(_, _, _, standing) -> standing) read_)
  syncMarkers dataRoot "oracle-unrendered" (fmap fst unrendered) >>= reportMarkers "unrendered"
  syncMarkers dataRoot "oracle-reworded" (wordedAs Oracle.Reworded) >>= reportMarkers "reworded"
  putStrLn $ "rendered: " <> show (Foldable.length rendered) <> " of " <> show (Foldable.length cards)
  putStrLn $ "abilities rendered: " <> show (Foldable.length (filter id abilities)) <> " of " <> show (Foldable.length abilities) <> ", " <> show (Foldable.length whole) <> " of them on cards rendered in full"
  putStrLn $ "passages parsed: " <> show (Foldable.length (filter id parsed)) <> " of " <> show (Foldable.length parsed)
  putStrLn $ "cards read in full: " <> show total
  Foldable.for_ [(Oracle.Preferred, "first wording is the text"), (Oracle.Admitted, "another wording is the text"), (Oracle.Reworded, "worded only so as to be read the same")] $ \(fidelity, label) ->
    putStrLn $ "  " <> label <> ": " <> show (Foldable.length (wordedAs fidelity))
  let described = Foldable.concatMap snd each
      ranked = List.sortOn (\(name, (alone, _)) -> (negate alone, name)) (Map.toList (Oracle.blockers described))
  putStrLn "abilities with a wording, by kind, on every face:"
  Foldable.for_ [minBound .. maxBound] $ \k -> do
    let these = filter ((== k) . Oracle.kind) described
    Monad.unless (Foldable.null these) . putStrLn $ "  " <> show k <> ": " <> show (Foldable.length (filter (not . Foldable.null . Oracle.wordings) these)) <> " of " <> show (Foldable.length these)
  putStrLn $ "constructors only abilities with no wording hold: " <> show (Foldable.length ranked) <> "; the 20 that alone block the most (alone, held by):"
  Foldable.for_ (take 20 ranked) $ \(name, (alone, held)) -> putStrLn $ "  " <> name <> ": " <> show alone <> ", " <> show held

-- | `parun read`: its command line read (Parun.CommandLine.Read.Config), then
-- 'readCards'.
readCommand :: (Stack.HasCallStack) => [String] -> IO ()
readCommand arguments = do
  config <- CommandLine.configured Read.Flag.usage Read.Config.help (Read.Flag.fromArguments arguments >>= uncurry Read.Config.fromFlags >>= CommandLine.withData Read.Config.help Read.Config.dataRoot)
  Foldable.for_ (Read.Config.candidates config) $ \candidates ->
    readCards (Read.Config.dataRoot config) candidates (Read.Config.out config) (Read.Config.set config) (Read.Config.sharing config) (Read.Config.names config)

-- | Reads the named cards, or a set's, from their Oracle text (#14021), which
-- CANDIDATES (script/ingest/candidates.jq's output) supplies with their printed
-- characteristics, and writes a card file for each read in full
-- ('Reading.card'). A card the pool already holds is never overwritten; it is
-- named on stderr if it differs from what is read. With --out every accepted
-- card is written to DIR instead, the pool's included. A name written @FILE
-- stands for the names FILE lists, one a line. Each card rejected is named on
-- stderr with why, a line for each passage not read, ">>>" where it stops, or
-- read two ways. Each card accepted is listed with its abilities, each marked
-- new or named with a pool card that shares its wording; with --no-sharing, by name alone. As many threads as the
-- runtime has capabilities read the cards, which are reported and written in the
-- order of their names.
readCards :: DataRoot.DataRoot -> FilePath -> Maybe FilePath -> Maybe Text.Text -> Bool -> [Text.Text] -> IO ()
readCards dataRoot candidatesPath out set shares requested =
  let inSet code value = do
        fields <- Common.asObject value
        name <- Common.field "name" fields >>= Common.asText
        sets <- maybe (Right []) (Common.asArray >=> traverse Common.asText) (Common.optionalField "printings" fields)
        pure
          (Monad.guard (Foldable.elem code sets) *> [name])
   in do
        contents <- readUtf8 candidatesPath
        let parsed = do
              fields <- Common.parseMembers (Set.fromList (fmap Text.pack ["cards", "texts"])) contents >>= Common.asObject
              known <- Common.field "texts" fields >>= Ingest.texts
              records <- Common.field "cards" fields >>= Common.asArray
              printed <- case set of
                Nothing -> Right []
                Just code -> fmap Foldable.concat (traverse (inSet code) records)
              named <- traverse (\record -> fmap (\name -> (name, (,) <$> Ingest.melded record <*> Ingest.printedFaces record)) (Common.asObject record >>= Common.field "name" >>= Common.asText)) records
              -- Lazy, so that only the cards asked for are read.
              pure (known, Map.Lazy.fromList named, printed)
        case parsed of
          Left problem -> do
            TextIO.hPutStrLn IO.stderr (Text.pack (candidatesPath <> ": ") <> problem)
            Exit.exitFailure
          Right (known, records, printed) -> do
            listed <- traverse (\name -> maybe (pure [name]) (fmap (filter (not . Text.null) . Text.lines) . readUtf8 . Text.unpack) (Text.stripPrefix (Text.pack "@") name)) requested
            let root = Registry.rootIn dataRoot
            threads <- Concurrent.capabilities
            let names = Set.toList (Set.fromList (Foldable.concat listed <> printed))
            waits <- Concurrent.started threads (fmap (readOne known records) names)
            outcomes <- Monad.zipWithM (\name wait -> wait >>= settleOne root out name) names waits
            let (rejected, accepted) = Either.partitionEithers outcomes
                tally f xs = List.sortOn (negate . snd) (Map.toList (Map.fromListWith (+) (fmap (\x -> (f x, 1 :: Int)) xs)))
            putStrLn $ "read: " <> show (Foldable.length accepted)
            Foldable.traverse_ (\(kind, n) -> putStrLn ("  " <> kind <> ": " <> show n)) (tally fst accepted)
            if shares && not (Foldable.null accepted)
              then do
                pool <- fmap (Maybe.mapMaybe (either (const Nothing) Just . snd)) (Registry.loadRoot root)
                Foldable.traverse_ (TextIO.putStrLn . sharing (worded pool) . snd) accepted
              else Foldable.traverse_ (TextIO.putStrLn . wholeName . snd) accepted
            putStrLn $ "rejected: " <> show (Foldable.length rejected)
            -- The words before a card's first reason's colon.
            Foldable.traverse_ (\(reason, n) -> TextIO.putStrLn (Text.pack "  " <> reason <> Text.pack (": " <> show n))) (tally (Text.takeWhile (/= ':') . NonEmpty.head) rejected)

-- A file's text, or an exit naming it when it is not UTF-8.
readUtf8 :: FilePath -> IO Text.Text
readUtf8 path = do
  bytes <- ByteString.readFile path
  case Encoding.Extra.decodeUtf8 bytes of
    Right text -> pure text
    Left problem -> do
      TextIO.hPutStrLn IO.stderr $ Text.pack (path <> ": ") <> problem
      Exit.exitFailure

-- Each ability's wordings in the cards given, normalised, with the names of the
-- cards having it.
worded :: [Card.Type.Card] -> Map.Map [Text.Text] (Set.Set Text.Text)
worded pool =
  Map.fromListWith
    Set.union
    ( do
        card <- pool
        (key, _) <- abilitiesOf card
        pure (key, Set.singleton (wholeName card))
    )

-- A card's abilities by their first wording, normalised and as it is.
abilitiesOf :: Card.Type.Card -> [([Text.Text], Text.Text)]
abilitiesOf card = do
  Just faces <- [Oracle.renderable card]
  face <- NonEmpty.toList faces
  wording : _ <- Oracle.faceAbilities face
  pure (Normalise.normalise (Face.name face) wording, wording)

wholeName :: Card.Type.Card -> Text.Text
wholeName = CardName.unwrap . CardName.join . fmap Face.name . Card.Type.faces

-- One line per ability of a card read: whether another pool card has an
-- ability its wording matches, modulo 'Normalise.normalise', and which. Cards
-- sharing an ability's wording share its scenarios (CLAUDE.md), so an ability
-- marked new is one that owes a scenario of its own.
sharing :: Map.Map [Text.Text] (Set.Set Text.Text) -> Card.Type.Card -> Text.Text
sharing byWording card =
  let name = wholeName card
      line (key, wording) = case Set.toList (Set.delete name (Map.findWithDefault Set.empty key byWording)) of
        [] -> Text.pack "  new: " <> wording
        others -> Text.pack "  shared with " <> Text.intercalate (Text.pack ", ") (take 3 others) <> Text.pack ": " <> wording
   in Text.unlines (name : fmap line (abilitiesOf card))

-- One card read in full, with its file's bytes, or every reason it is not.
readOne :: (Map.Map (Text.Text, Text.Text) (Set.Set Text.Text), Map.Map Text.Text Text.Text) -> Map.Map Text.Text (Either Text.Text (Maybe Reading.Printed, (Layout.Layout, [Reading.Printed]))) -> Text.Text -> IO (Either (NonEmpty.NonEmpty Text.Text) (Card.Type.Card, ByteString.ByteString))
readOne known records name =
  let alone :: Either Text.Text a -> Either (NonEmpty.NonEmpty Text.Text) a
      alone = Bifunctor.first NonEmpty.singleton
   in case alone (Maybe.fromMaybe (Left (Text.pack "not in CANDIDATES")) (Map.lookup name records)) >>= uncurry Reading.card >>= alone . Ingest.stamp known of
        Left reasons -> fmap Left (traverse Exception.evaluate reasons)
        Right card -> fmap (\bytes -> Right (card, bytes)) (Exception.evaluate (cardBytes card))

-- What became of one card read, or not: Right with what was done and the card,
-- or Left with why not.
settleOne :: FilePath -> Maybe FilePath -> Text.Text -> Either (NonEmpty.NonEmpty Text.Text) (Card.Type.Card, ByteString.ByteString) -> IO (Either (NonEmpty.NonEmpty Text.Text) (String, Card.Type.Card))
settleOne root out name outcome =
  case outcome of
    Left reasons -> do
      Foldable.for_ reasons $ \reason -> TextIO.hPutStrLn IO.stderr (name <> Text.pack ": " <> reason)
      pure (Left reasons)
    Right (card, bytes) -> fmap (fmap (\done -> (done, card))) $ case out of
      Just dir -> Right "written" <$ ByteString.writeFile (Registry.cardPath dir (Registry.filedAs card)) bytes
      Nothing -> do
        let file = Registry.cardPath root (Registry.filedAs card)
        exists <- Directory.doesFileExist file
        if exists
          then do
            existing <- fmap Registry.parseCard (ByteString.readFile file)
            if existing == Right card
              then pure (Right "already in the pool, agreeing")
              else Right "already in the pool, differing" <$ IO.hPutStrLn IO.stderr (file <> ": differs from what its text says; the pool's file is kept")
          else Right "written" <$ ByteString.writeFile file bytes

-- Right True for a card written, Right False for one the pool already holds.
ingestOne :: FilePath -> Value.Value -> IO (Either Text.Text Bool)
ingestOne root record =
  let texts card =
        Map.fromList
          ( do
              face <- NonEmpty.toList (Card.Type.faces card)
              Just text <- [Face.oracleText face]
              pure (CardName.unwrap (Face.name face), text)
          )
   in case Ingest.candidate record of
        Left reason -> pure (Left reason)
        Right card -> do
          let file = Registry.cardPath root (Registry.filedAs card)
          exists <- Directory.doesFileExist file
          if exists
            then do
              existing <- fmap Registry.parseCard (ByteString.readFile file)
              Monad.unless ((existing >>= Ingest.stamp (Map.empty, texts card)) == Right card) $
                IO.hPutStrLn IO.stderr (file <> ": disagrees with MTGJSON; the pool's file is kept")
            else writeCard file card
          pure (Right (not exists))

-- A sticker sheet given MTGJSON's text (CR 123.2), as 'Ingest.stamp' gives a
-- card its: a sheet has one face, its own name, and a sheet MTGJSON has no
-- text for keeps the pool's.
stampSheet :: (Map.Map (Text.Text, Text.Text) (Set.Set Text.Text), Map.Map Text.Text Text.Text) -> StickerSheet.Type.StickerSheet -> Either Text.Text StickerSheet.Type.StickerSheet
stampSheet (exact, _) sheet =
  let name = StickerSheet.Type.name sheet
   in fmap (maybe sheet (\text -> sheet {StickerSheet.Type.oracleText = Just text})) (Ingest.exactText exact (name, name))

-- | Makes a directory of the data hold exactly one empty SLUG.txt per card
-- given: data/oracle-unrendered for those Parun.Oracle does not render, the list
-- Parun.IngestSpec checks, and data/oracle-reworded for those it reads and words
-- otherwise, the list Parun.OracleReadingSpec checks. Returns the slugs added
-- and removed.
syncMarkers :: DataRoot.DataRoot -> FilePath -> [Card.Type.Card] -> IO ([String], [String])
syncMarkers dataRoot name cards = do
  let directory = DataRoot.unwrap dataRoot <> "/" <> name
  -- Git keeps no empty directory.
  Directory.createDirectoryIfMissing False directory
  files <- Directory.listDirectory directory
  let listed = Map.fromList (fmap (\file -> (maybe file Text.unpack (Text.stripSuffix (Text.pack ".txt") (Text.pack file)), file)) files)
      marked = Set.fromList (fmap (Text.unpack . Slug.unwrap . Registry.filedAs) cards)
      added = Set.toList (Set.difference marked (Map.keysSet listed))
      removed = Map.withoutKeys listed marked
  Foldable.traverse_ (\slug -> writeFile (directory <> "/" <> slug <> ".txt") "") added
  Foldable.traverse_ (\file -> Directory.removeFile (directory <> "/" <> file)) removed
  pure (added, Map.keys removed)

reportMarkers :: String -> ([String], [String]) -> IO ()
reportMarkers name (added, removed) = do
  putStrLn $ name <> " markers added: " <> show (Foldable.length added) <> ", removed: " <> show (Foldable.length removed)
  Foldable.traverse_ (putStrLn . ("  + " <>)) added
  Foldable.traverse_ (putStrLn . ("  - " <>)) removed

writeCard :: FilePath -> Card.Type.Card -> IO ()
writeCard file = ByteString.writeFile file . cardBytes

-- A card's file, whole.
cardBytes :: Card.Type.Card -> ByteString.ByteString
cardBytes = fileBytes Card.codec

-- A corpus file, whole, in canonical form ('Pretty.encode').
fileBytes :: Codec.Codec a -> a -> ByteString.ByteString
fileBytes codec = LazyByteString.toStrict . Builder.toLazyByteString . Pretty.encode . Codec.encode codec

-- | `parun schema`: its command line read (Parun.CommandLine.Bare.Config),
-- then 'schema'.
schemaCommand :: (Stack.HasCallStack) => [String] -> IO ()
schemaCommand arguments =
  CommandLine.configured (Bare.Flag.usage Bare.Flag.flags "schema" "") Bare.Config.help (Bare.Flag.fromArguments Bare.Flag.flags arguments >>= uncurry (Bare.Config.fromFlags [] (Just 0))) >> schema

-- | Emits the JSON Schema of both file formats, a card or a scenario
-- (Parun.Codec.Schema), for an editor or a contributor writing one by hand;
-- otherwise reachable only from a REPL.
--
-- Emitted on demand rather than committed as a file: a committed copy would
-- need a test regenerating and comparing it, which is a second mechanism to
-- keep honest, and Parun.CardsSpec and Parun.ScenarioSpec already validate
-- the corpus against this exact value.
schema :: IO ()
schema =
  Builder.hPutBuilder IO.stdout $
    Value.encode (Define.toValue Codec.Schema.document) <> Builder.charUtf8 '\n'

-- | `parun scenario`: its command line read
-- (Parun.CommandLine.Scenario.Config), then 'scenario', 'perturbed' under
-- `--perturb`.
scenarioCommand :: (Stack.HasCallStack) => [String] -> IO ()
scenarioCommand arguments = do
  config <- CommandLine.configured Scenario.Flag.usage Scenario.Config.help (Scenario.Flag.fromArguments arguments >>= uncurry Scenario.Config.fromFlags >>= CommandLine.withData Scenario.Config.help Scenario.Config.dataRoot)
  scenario (Scenario.Config.dataRoot config) (if Scenario.Config.perturb config then perturbed else plainly) (Scenario.Config.files config)

-- | Runs each scenario file against the bundled cards and says how it went,
-- one line each: the first way to drive the engine that is not the test suite.
-- `after` says what else to report of a file that ran clean. Exits 1 if any
-- did not decode, did not run clean, or `after` reported a failure.
scenario :: (Stack.HasCallStack) => DataRoot.DataRoot -> (Registry.Registry IO -> Scenario.Type.Scenario -> IO [(Text.Text, Bool)]) -> [FilePath] -> IO ()
scenario dataRoot after paths = do
  registry <- Registry.loadDefault dataRoot
  outcomes <- traverse (runOne after registry) paths
  Monad.unless (Foldable.and outcomes) Exit.exitFailure

runOne :: (Registry.Registry IO -> Scenario.Type.Scenario -> IO [(Text.Text, Bool)]) -> Registry.Registry IO -> FilePath -> IO Bool
runOne after registry path = do
  let report (message, ok) = do
        TextIO.hPutStrLn (if ok then IO.stdout else IO.stderr) (Text.pack (path <> ": ") <> message)
        pure ok
  (_, decoded) <- Load.loadFile path
  case decoded of
    Left problem -> report (Text.pack "does not decode: " <> problem, False)
    Right parsed -> do
      result <- Scenario.run registry parsed
      case result of
        Left failure -> report (Scenario.render failure, False)
        Right _ -> do
          reported <- after registry parsed
          fmap Foldable.and (traverse report reported)

-- | A clean run, said plainly.
plainly :: Registry.Registry IO -> Scenario.Type.Scenario -> IO [(Text.Text, Bool)]
plainly _ _ = pure [(Text.pack "ok", True)]

-- | The scenario rerun with one check's expected value perturbed at a time
-- (Parun.Scenario.Perturb): a failure for every perturbation it still passes,
-- a note for every check it has no perturbation for.
perturbed :: Registry.Registry IO -> Scenario.Type.Scenario -> IO [(Text.Text, Bool)]
perturbed registry parsed = do
  let passes candidate = fmap (either (const False) (const True)) (Scenario.run registry candidate)
      pointer at = Text.pack $ case at of
        Perturb.InTimeline n -> "/timeline/" <> show n
        Perturb.InFinal n -> "/final/" <> show n
      checkText check = Scenario.renderEntry (Entry.Expect check)
      describe finding = case finding of
        Perturb.Survived change -> (pointer (Perturb.location change) <> Text.pack " still passes as " <> checkText (Perturb.perturbed change), False)
        Perturb.Skipped at check -> (pointer at <> Text.pack " has no perturbation, skipped: " <> checkText check, True)
  found <- Perturb.findings passes parsed
  let described = fmap describe (Foldable.toList found)
  pure (if Foldable.all snd described then described <> [(Text.pack "ok, no perturbation survived", True)] else described)
