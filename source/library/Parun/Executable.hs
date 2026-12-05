{-# LANGUAGE Safe #-}

module Parun.Executable where

import qualified Control.Exception as Exception
import Control.Monad ((>=>))
import qualified Control.Monad as Monad
import qualified Data.ByteString as ByteString
import qualified Data.ByteString.Builder as Builder
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Text.Encoding as Encoding
import qualified Data.Text.IO as TextIO
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Benchmark
import qualified Parun.Benchmark.Config
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.Scenario as Codec.Scenario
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
import qualified Parun.CommandLine.Scenario.Config as Scenario.Config
import qualified Parun.CommandLine.Scenario.Flag as Scenario.Flag
import qualified Parun.CommandLine.Translate.Config as Translate.Config
import qualified Parun.CommandLine.Translate.Flag as Translate.Flag
import qualified Parun.DeckList as DeckList
import qualified Parun.Exceptions.InvalidOption as InvalidOption
import qualified Parun.Exceptions.UnexpectedArgument as UnexpectedArgument
import qualified Parun.Extra.Exception as Exception.Extra
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Ingest as Ingest
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonSchema.Define as Define
import qualified Parun.Legality as Legality
import qualified Parun.Mtgish as Mtgish
import qualified Parun.Oracle as Oracle
import qualified Parun.Oracle.Normalise as Normalise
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
import qualified Parun.Test
import qualified Parun.Test.Config
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Entry as Entry
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.LegalityTable as LegalityTable
import qualified Parun.Types.Scenario as Scenario.Type
import qualified Parun.Types.StickerSheet as StickerSheet.Type
import qualified System.Environment as Environment
import qualified System.Exit as Exit
import qualified System.IO as IO
import qualified Text.Read as Read

-- | Every entry point the package has, behind one dispatch through
-- 'subcommands'. The `parun` executable, the test suite and the benchmark are
-- all thin `Main.hs` wrappers around this module and the two it delegates to,
-- so importing this and calling 'main' is exactly the installed binary.
--
-- Both delegates parse their own arguments (the test runner and the benchmark harness each read
-- 'Environment.getArgs' themselves), so the subcommand is stripped with
-- 'Environment.withArgs' rather than passed along.
--
-- `__complete` is the hidden one, answering a shell's tab completion
-- (Parun.CommandLine.Completion); the shims `parun completion` prints call it.
main :: (Stack.HasCallStack) => IO ()
main = do
  arguments <- Environment.getArgs
  case arguments of
    "__complete" : index : typed -> completeCommand index typed
    named : rest | Just subcommand <- List.find ((== named) . Command.name . command) subcommands -> run subcommand rest
    [help] | elem help ["-h", "--help"] -> Environment.getProgName >>= putStr . overview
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
  [ MkSubcommand ((Command.new "schema" Bare.Flag.flags) {Command.positionals = [Completion.Value.MkChoices schemaArguments]}) schemaCommand,
    MkSubcommand Deck.Config.command deckCommand,
    MkSubcommand ((Command.new "ingest" Bare.Flag.reading) {Command.values = [("data", Completion.Value.MkFiles)], Command.positionals = [Completion.Value.MkFiles]}) ingestCommand,
    MkSubcommand ((Command.new "oracle" Bare.Flag.reading) {Command.values = [("data", Completion.Value.MkFiles)]}) oracleCommand,
    MkSubcommand Translate.Config.command translateCommand,
    MkSubcommand Scenario.Config.command scenarioCommand,
    MkSubcommand Parun.Play.Command.Config.command Parun.Play.Command.main,
    MkSubcommand Parun.Play.Match.Config.command Parun.Play.Match.main,
    MkSubcommand Parun.Play.Meta.command Parun.Play.Meta.main,
    MkSubcommand Parun.Play.Fit.command Parun.Play.Fit.main,
    MkSubcommand Parun.Benchmark.Config.command (\x -> Environment.withArgs x Parun.Benchmark.main),
    MkSubcommand Parun.Test.Config.command (\x -> Environment.withArgs x Parun.Test.main),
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
    Monad.unless (Bare.Config.help config) . mapM_ (Exception.Extra.throw . InvalidOption.MkInvalidOption . ("not a shell, bash, zsh or fish: " <>)) $ filter (\x -> notElem x (fmap fst Shim.shells)) (Bare.Config.arguments config)
    pure config
  mapM_ putStr (Maybe.listToMaybe (Bare.Config.arguments config) >>= (\x -> lookup x Shim.shells))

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
    [] -> TextIO.putStr (DeckList.render (Registry.printings registry) checked (DeckList.deck listed))
    reported -> do
      mapM_ (TextIO.hPutStrLn IO.stderr) reported
      Exit.exitFailure

-- The deck list a file holds, or a stop naming why it holds none.
readDeckList :: Registry.Registry IO -> FilePath -> IO DeckList.Listed
readDeckList registry path = do
  bytes <- ByteString.readFile path
  case Encoding.decodeUtf8' bytes of
    Left err -> do
      IO.hPutStrLn IO.stderr $ path <> ": not valid UTF-8: " <> show err
      Exit.exitFailure
    Right contents -> do
      result <- DeckList.parse registry contents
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
-- `parun oracle` syncs it. Files are written compact;
-- `script/format-json.sh fix` puts them in canonical form.
--
-- Prints what it did, and why the cards it did not write were left out, by the
-- kind of word that disqualified them.
ingest :: DataRoot.DataRoot -> FilePath -> IO ()
ingest dataRoot path = do
  bytes <- ByteString.readFile path
  let parsed = do
        contents <- either (\err -> Left (Text.pack ("not valid UTF-8: " <> show err))) Right (Encoding.decodeUtf8' bytes)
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
      outcomes <- mapM (ingestOne root) records
      loaded <- Registry.loadRoot root
      let pool = Maybe.mapMaybe (\entry@(file, _) -> fmap ((,) file) (Registry.referenceCard entry)) loaded
      stamped <- fmap length . Monad.filterM (stampOne known) $ pool
      let tableFile = Legality.tablePath dataRoot
          table = everyCard {LegalityTable.cards = Map.restrictKeys (LegalityTable.cards everyCard) (Set.fromList (fmap (Ingest.cardKey . snd) pool))}
      ByteString.writeFile tableFile (Encoding.encodeUtf8 (Legality.renderTable table))
      sheets <- StickerSheets.loadRoot (StickerSheets.rootIn dataRoot)
      sheetsStamped <-
        fmap
          length
          ( Monad.filterM
              (stampSheet known)
              ( do
                  (file, Right sheet) <- sheets
                  pure (file, sheet)
              )
          )
      markers <- syncUnrendered dataRoot (fmap snd pool)
      let reasons =
            Map.fromListWith
              (+)
              ( do
                  Left reason <- outcomes
                  pure (Text.takeWhile (/= ':') reason, 1 :: Int)
              )
      putStrLn $ "written: " <> show (length (filter (== Right True) outcomes))
      putStrLn $ "already in the pool: " <> show (length (filter (== Right False) outcomes))
      putStrLn $ "pool files given Oracle text: " <> show stamped
      putStrLn $ "sticker sheets given Oracle text: " <> show sheetsStamped
      reportMarkers markers
      putStrLn $ "pool cards with legality data: " <> show (Map.size (LegalityTable.cards table)) <> " of " <> show (length pool)
      putStrLn $ "left out: " <> show (sum reasons)
      mapM_ (\(kind, n) -> TextIO.putStrLn (Text.pack "  " <> kind <> Text.pack (": " <> show n))) (Map.toDescList reasons)

-- | Prints how much of the pool Parun.Oracle renders, by card and by ability:
-- the coverage the Oracle check measures (#5477). Parun.IngestSpec checks the
-- cards it renders in full; an ability rendered on any other card is counted
-- but not checked. Also syncs data/oracle-unrendered ('syncUnrendered').
oracle :: DataRoot.DataRoot -> IO ()
oracle dataRoot = do
  let root = Registry.rootIn dataRoot
  loaded <- Registry.loadRoot root
  let cards = Maybe.mapMaybe Registry.referenceCard loaded
      rendered = filter (Maybe.isJust . Oracle.render) cards
      abilities = concatMap Oracle.abilities cards
      whole = concatMap Oracle.abilities rendered
  syncUnrendered dataRoot cards >>= reportMarkers
  putStrLn $ "rendered: " <> show (length rendered) <> " of " <> show (length cards)
  putStrLn $ "abilities rendered: " <> show (length (filter (not . null) abilities)) <> " of " <> show (length abilities) <> ", " <> show (length whole) <> " of them on cards rendered in full"
  -- Every face, whatever its layout: what the web client words (#9868).
  let described = concatMap (concatMap Oracle.described . Card.Type.faces) cards
      ranked = List.sortOn (\(name, (alone, _)) -> (negate alone, name)) (Map.toList (Oracle.blockers described))
  putStrLn "abilities with a wording, by kind, on every face:"
  Foldable.for_ [minBound .. maxBound] $ \k -> do
    let these = filter ((== k) . Oracle.kind) described
    Monad.unless (null these) . putStrLn $ "  " <> show k <> ": " <> show (length (filter (not . null . Oracle.wordings) these)) <> " of " <> show (length these)
  putStrLn $ "constructors only abilities with no wording hold: " <> show (length ranked) <> "; the 20 that alone block the most (alone, held by):"
  Foldable.for_ (take 20 ranked) $ \(name, (alone, held)) -> putStrLn $ "  " <> name <> ": " <> show alone <> ", " <> show held

-- | `parun translate`: its command line read
-- (Parun.CommandLine.Translate.Config), then 'translate'.
translateCommand :: (Stack.HasCallStack) => [String] -> IO ()
translateCommand arguments = do
  config <- CommandLine.configured Translate.Flag.usage Translate.Config.help (Translate.Flag.fromArguments arguments >>= uncurry Translate.Config.fromFlags >>= CommandLine.withData Translate.Config.help Translate.Config.dataRoot)
  Foldable.for_ (Translate.Config.sources config) $ \(mtgish, candidates) ->
    translate (Translate.Config.dataRoot config) mtgish candidates (Translate.Config.out config) (Translate.Config.set config) (Translate.Config.names config)

-- | Translates the named cards, or a set's, from mtgish's AST file (one card
-- per line) and writes a card file for each that renders back to its Oracle
-- text, which CANDIDATES (script/ingest/candidates.jq's output) supplies, as
-- `parun ingest` stamps it (#5478). A card the pool already holds is never
-- overwritten; it is named on stderr if its translation differs. With --out
-- every accepted card is written to DIR instead, the pool's included. A name
-- written @FILE stands for the names FILE lists, one a line. Each
-- card rejected is named on stderr with why: the node kind not translated, or
-- what it renders as. A card's printed characteristics are CANDIDATES', not
-- mtgish's ('Ingest.reprint'). Each card accepted is listed with its
-- abilities, each marked new or named with a pool card that shares its
-- wording.
translate :: DataRoot.DataRoot -> FilePath -> FilePath -> Maybe FilePath -> Maybe Text.Text -> [Text.Text] -> IO ()
translate dataRoot mtgishPath candidatesPath out set requested =
  let inSet code value = do
        fields <- Common.asObject value
        name <- Common.field "name" fields >>= Common.asText
        sets <- maybe (Right []) (Common.asArray >=> traverse Common.asText) (Common.optionalField "printings" fields)
        pure
          (Monad.guard (elem code sets) *> [name])
   in do
        bytes <- ByteString.readFile candidatesPath
        let parsed = do
              contents <- either (Left . Text.pack . show) Right (Encoding.decodeUtf8' bytes)
              fields <- Common.parse contents >>= Common.asObject
              known <- Common.field "texts" fields >>= Ingest.texts
              records <- Common.field "cards" fields >>= Common.asArray
              printed <- case set of
                Nothing -> Right []
                Just code -> fmap concat (traverse (inSet code) records)
              named <- traverse (\record -> fmap (\name -> (name, Ingest.printedFaces record)) (Common.asObject record >>= Common.field "name" >>= Common.asText)) records
              pure (known, Map.fromList named, printed)
        case parsed of
          Left problem -> do
            TextIO.hPutStrLn IO.stderr (Text.pack (candidatesPath <> ": ") <> problem)
            Exit.exitFailure
          Right (known, records, printed) -> do
            listed <- traverse (\name -> maybe (pure [name]) (fmap (filter (not . Text.null) . Text.lines) . readUtf8 . Text.unpack) (Text.stripPrefix (Text.pack "@") name)) requested
            let wanted = Set.fromList (concat listed <> printed)
            contents <- readUtf8 mtgishPath
            let asts =
                  Map.fromListWith
                    (<>)
                    ( do
                        line <- Text.lines contents
                        Just name <- [lineName line]
                        Monad.guard (Set.member name wanted)
                        pure (name, [line])
                    )
            let root = Registry.rootIn dataRoot
            pool <- fmap (Maybe.mapMaybe (either (const Nothing) Just . snd)) (Registry.loadRoot root)
            outcomes <- mapM (translateOne root out known records asts) (Set.toList wanted)
            -- A node kind is its own reason; anything else, the words before its colon.
            let grouped reason = if Text.isPrefixOf (Text.pack "_") reason then reason else Text.takeWhile (/= ':') reason
                reasons =
                  Map.fromListWith
                    (+)
                    ( do
                        Left reason <- outcomes
                        pure (grouped reason, 1 :: Int)
                    )
            putStrLn $
              "translated: "
                <> show
                  ( length
                      ( do
                          Right _ <- outcomes
                          pure ()
                      )
                  )
            mapM_
              (\(kind, n) -> putStrLn ("  " <> kind <> ": " <> show n))
              ( Map.toList
                  ( Map.fromListWith
                      (+)
                      ( do
                          Right (kind, _) <- outcomes
                          pure (kind, 1 :: Int)
                      )
                  )
              )
            mapM_
              (TextIO.putStrLn . sharing pool)
              ( do
                  Right (_, card) <- outcomes
                  pure card
              )
            putStrLn $ "rejected: " <> show (sum reasons)
            mapM_ (\(kind, n) -> TextIO.putStrLn (Text.pack "  " <> kind <> Text.pack (": " <> show n))) (List.sortOn (negate . snd) (Map.toList reasons))

-- A file's text, or an exit naming it when it is not UTF-8.
readUtf8 :: FilePath -> IO Text.Text
readUtf8 path = do
  bytes <- ByteString.readFile path
  case Encoding.decodeUtf8' bytes of
    Right text -> pure text
    Left err -> do
      IO.hPutStrLn IO.stderr $ path <> ": not valid UTF-8: " <> show err
      Exit.exitFailure

-- The card name an mtgish AST line is for, read without parsing the line, a
-- vanguard card's (CR 313), a scheme card's (CR 314) and a plane or
-- phenomenon card's (CR 311, CR 312) included; a preparation card's (CR 723)
-- joins its prepare spell's, as MTGJSON names it, read from the parsed line,
-- which is one of few.
lineName :: Text.Text -> Maybe Text.Text
lineName line = case Foldable.asum (fmap (\kind -> Text.stripPrefix (Text.pack ("{\"_OracleCard\":\"" <> kind <> "\",\"Name\":")) line) ["Card", "Vanguard", "Scheme", "Planar"]) of
  Just rest -> do
    let (quoted, _) = Text.Extra.breakOn (Text.pack ",\"Typeline\"") rest
    either (const Nothing) Just (Common.parse quoted >>= Common.asText)
  Nothing -> do
    Monad.guard (Text.isPrefixOf (Text.pack "{\"_OracleCard\":\"Preparer\",") line)
    let named fields = Common.field "Name" fields >>= Common.asText
    either (const Nothing) Just $ do
      fields <- Common.parse line >>= Common.asObject
      name <- named fields
      spell <- Common.field "Prepared" fields >>= Common.asObject >>= named
      pure (name <> Text.pack " // " <> spell)

-- One line per ability of a translated card: whether another pool card has an
-- ability its wording matches, modulo 'Normalise.normalise', and which. Cards
-- sharing an ability's wording share its scenarios (CLAUDE.md), so an ability
-- marked new is one that owes a scenario of its own.
sharing :: [Card.Type.Card] -> Card.Type.Card -> Text.Text
sharing pool card =
  let joined = CardName.join . fmap Face.name . Card.Type.faces
      nameOf = CardName.unwrap . joined
      wordings c = do
        Just faces <- [Oracle.renderable c]
        face <- NonEmpty.toList faces
        wording : _ <- Oracle.faceAbilities face
        pure (Normalise.normalise (Face.name face) wording, wording)
   in let name = nameOf card
          line (key, wording) = case Set.toList (Set.delete name (Map.findWithDefault Set.empty key byWording)) of
            [] -> Text.pack "  new: " <> wording
            others -> Text.pack "  shared with " <> Text.intercalate (Text.pack ", ") (take 3 others) <> Text.pack ": " <> wording
          byWording =
            Map.fromListWith
              Set.union
              ( do
                  other <- pool
                  (key, _) <- wordings other
                  pure (key, Set.singleton (nameOf other))
              )
       in Text.unlines (name : fmap line (wordings card))

-- What became of one card: Right with what was done and the card, or Left
-- with why not.
translateOne :: FilePath -> Maybe FilePath -> (Map.Map (Text.Text, Text.Text) Text.Text, Map.Map Text.Text Text.Text) -> Map.Map Text.Text (Either Text.Text [(Face.Face Card.Type.Card, Maybe Text.Text, Maybe Text.Text)]) -> Map.Map Text.Text [Text.Text] -> Text.Text -> IO (Either Text.Text (String, Card.Type.Card))
translateOne root out known records asts name = do
  let result = case (Map.findWithDefault [] name asts, Map.lookup name records) of
        ([line], Just record) -> Common.parse line >>= Mtgish.card >>= \card -> record >>= Mtgish.accepted . Ingest.stamp known . flip Ingest.reprint card
        ([_], Nothing) -> Left (Text.pack "not in CANDIDATES")
        ([], _) -> Left (Text.pack "not in mtgish")
        _ -> Left (Text.pack "several mtgish cards")
  case result of
    Left reason -> do
      TextIO.hPutStrLn IO.stderr (name <> Text.pack ": " <> reason)
      pure (Left reason)
    Right card -> fmap (fmap (\done -> (done, card))) $ case out of
      Just dir -> Right "written" <$ writeCard (Registry.cardPath dir (Registry.filedAs card)) card
      Nothing -> do
        let file = Registry.cardPath root (Registry.filedAs card)
        exists <- Directory.doesFileExist file
        if exists
          then do
            existing <- fmap Registry.parseCard (ByteString.readFile file)
            if existing == Right card
              then pure (Right "already in the pool, agreeing")
              else Right "already in the pool, differing" <$ IO.hPutStrLn IO.stderr (file <> ": differs from its translation; the pool's file is kept")
          else Right "written" <$ writeCard file card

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
              Monad.unless (fmap (Ingest.stamp (Map.empty, texts card)) existing == Right card) $
                IO.hPutStrLn IO.stderr (file <> ": disagrees with MTGJSON; the pool's file is kept")
            else writeCard file card
          pure (Right (not exists))

-- True when the card's file changed.
stampOne :: (Map.Map (Text.Text, Text.Text) Text.Text, Map.Map Text.Text Text.Text) -> (FilePath, Card.Type.Card) -> IO Bool
stampOne known (file, card) =
  let stamped = Ingest.stamp known card
   in if stamped == card then pure False else True <$ writeCard file stamped

-- True when the sheet's file changed: CR 123.2's sheet given MTGJSON's text,
-- stampOne's posture for a sheet. A sheet has one face, its own name.
stampSheet :: (Map.Map (Text.Text, Text.Text) Text.Text, Map.Map Text.Text Text.Text) -> (FilePath, StickerSheet.Type.StickerSheet) -> IO Bool
stampSheet (exact, _) (file, sheet) =
  let name = StickerSheet.Type.name sheet
      stamped = sheet {StickerSheet.Type.oracleText = Map.lookup (name, name) exact}
   in if stamped == sheet || Maybe.isNothing (StickerSheet.Type.oracleText stamped)
        then pure False
        else True <$ ByteString.writeFile file (Encoding.encodeUtf8 (Common.render (Codec.encode StickerSheet.codec stamped)))

-- | Makes data/oracle-unrendered hold exactly one empty SLUG.txt per card
-- Parun.Oracle does not render, the list Parun.IngestSpec checks: a card that
-- stops rendering gains its marker and one that starts loses it. Returns the
-- slugs added and removed.
syncUnrendered :: DataRoot.DataRoot -> [Card.Type.Card] -> IO ([String], [String])
syncUnrendered dataRoot cards = do
  let directory = DataRoot.unwrap dataRoot <> "/oracle-unrendered"
  files <- Directory.listDirectory directory
  let listed = Map.fromList (fmap (\file -> (maybe file Text.unpack (Text.stripSuffix (Text.pack ".txt") (Text.pack file)), file)) files)
      unrendered =
        Set.fromList
          (fmap (Text.unpack . Slug.unwrap . Registry.filedAs) (filter (Maybe.isNothing . Oracle.render) cards))
      added = Set.toList (Set.difference unrendered (Map.keysSet listed))
      removed = Map.withoutKeys listed unrendered
  mapM_ (\slug -> writeFile (directory <> "/" <> slug <> ".txt") "") added
  mapM_ (\file -> Directory.removeFile (directory <> "/" <> file)) removed
  pure (added, Map.keys removed)

reportMarkers :: ([String], [String]) -> IO ()
reportMarkers (added, removed) = do
  putStrLn $ "unrendered markers added: " <> show (length added) <> ", removed: " <> show (length removed)
  mapM_ (putStrLn . ("  + " <>)) added
  mapM_ (putStrLn . ("  - " <>)) removed

writeCard :: FilePath -> Card.Type.Card -> IO ()
writeCard file = ByteString.writeFile file . Encoding.encodeUtf8 . Common.render . Codec.encode Card.codec

-- | `parun schema`: its command line read (Parun.CommandLine.Bare.Config),
-- then 'scenarioSchema' for a `scenario` argument and 'schema' for none.
schemaCommand :: (Stack.HasCallStack) => [String] -> IO ()
schemaCommand arguments = do
  let usage = Bare.Flag.usage Bare.Flag.flags "schema" "[scenario]"
  config <- CommandLine.configured usage Bare.Config.help $ do
    config <- Bare.Flag.fromArguments Bare.Flag.flags arguments >>= uncurry (Bare.Config.fromFlags [] (Just 1))
    Monad.unless (Bare.Config.help config) $ mapM_ (Exception.Extra.throw . UnexpectedArgument.MkUnexpectedArgument) (filter (\x -> notElem x schemaArguments) (Bare.Config.arguments config))
    pure config
  if null (Bare.Config.arguments config) then schema else scenarioSchema

-- | The arguments `parun schema` takes.
schemaArguments :: [String]
schemaArguments = ["scenario"]

-- | Emits the card format's JSON Schema, which is otherwise reachable only
-- from a REPL. Card rather than Printing because Parun.Registry.parseCard is what reads
-- a committed file and it decodes a Card; the two write the same wire.
--
-- Emitted on demand rather than committed as a file: a committed copy would
-- need a test regenerating and comparing it, which is a second mechanism to
-- keep honest, and Parun.CardsSpec already validates the corpus against this
-- exact value.
schema :: IO ()
schema =
  Builder.hPutBuilder IO.stdout $
    Value.encode (Define.toValue (Define.run (Codec.schema Card.codec))) <> Builder.charUtf8 '\n'

-- | The scenario format's JSON Schema, for an editor or a contributor writing
-- one by hand. Emitted on demand for 'schema''s reason.
scenarioSchema :: IO ()
scenarioSchema =
  Builder.hPutBuilder IO.stdout $
    Value.encode (Define.toValue (Define.run (Codec.schema Codec.Scenario.codec))) <> Builder.charUtf8 '\n'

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
  outcomes <- mapM (runOne after registry) paths
  Monad.unless (and outcomes) Exit.exitFailure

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
          fmap and (mapM report reported)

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
  pure (if all snd described then described <> [(Text.pack "ok, no perturbation survived", True)] else described)
