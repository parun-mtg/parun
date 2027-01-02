{-# LANGUAGE Safe #-}

-- | What a Manabrew client calls: a match set up from its config, then each
-- view, response and directive, as JSON in and out.
module Parun.Web.Manabrew.Host where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Numeric
import qualified Numeric.Natural as Natural
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Play.Generator as Generator.Play
import qualified Parun.Play.Key as Key
import qualified Parun.Registry as Registry
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Format as Format
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.Generator as Generator
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Web.Manabrew.Match as Match
import qualified Parun.Web.Manabrew.View as View
import qualified Parun.Web.Manabrew.Wire as Wire

-- | What a client's calls read, and the match they play, once one starts.
data Host m = MkHost
  { registry :: Registry.Registry m,
    -- | Each format by its file's name.
    formats :: Map.Map Text.Text Format.Format,
    match :: Maybe (Match.Match m),
    -- | What `registry` answers Registry.characteristics from, as far as no
    -- "ahead" call has read it: shared, so that a call spares the first prompt
    -- to name a card the wait.
    unread :: [Either Text.Text Card.Card]
  }

-- | The protocol's major version.
protocolVersion :: Integer
protocolVersion = 7

-- Calls ----------------------------------------------------------------------

-- | A call as text: its arguments a JSON array, its result a JSON object
-- holding the @value@ or why it @throws@.
exchange :: (Monad m) => Host m -> Text.Text -> Text.Text -> m (Text.Text, Host m)
exchange host method args =
  let enveloped = Common.render . Value.object . pure . either (Value.pair "throws" . Value.text) (Value.pair "value")
   in case Common.parse args >>= Common.asArray of
        Left why -> pure (enveloped (Left why), host)
        Right values -> fmap (Bifunctor.first enveloped) (call host method values)

-- | A call by name: its result, or what it throws, and the host after it.
call :: (Monad m) => Host m -> Text.Text -> [Value.Value] -> m (Either Text.Text Value.Value, Host m)
call host method args =
  let throwing problem = (Left (Wire.message problem), host)
      during act = maybe (pure (Left (Text.pack "no match has started"), host)) act (match host)
      reached viewer next = (seen viewer Nothing next, host {match = Just next})
      settled pid current = either (\problem -> (seen (Just pid) (Just problem) current, host)) (reached (Just pid))
   in case (Text.unpack method, args) of
        ("register", [decks]) -> case Wire.reading (Common.asArray decks) >>= traverse listOf of
          Left problem -> pure (throwing problem)
          Right read' -> do
            built <- decksOf (registry host) (fmap ((,) Text.empty) read')
            pure (fmap (\(issues, _) -> Wire.fields [("failed", Just (Value.array (fmap issueValue issues)))]) built, host)
        ("validate", [config]) -> do
          ready <- prepare host config
          pure (fmap (\(issues, _) -> Wire.fields [("valid", Just (Value.boolean (Foldable.null issues))), ("issues", Just (Value.array (fmap issueValue issues)))]) ready, host)
        ("start", [config]) -> do
          ready <- prepare host config
          case ready of
            Left why -> pure (Left why, host)
            Right (issue : _, _) -> pure (Left (cardName issue <> Text.pack ": " <> reason issue), host)
            Right ([], setup) -> fmap (reached Nothing) (Match.start (registry host) setup)
        ("view", [viewer]) -> during $ \current ->
          pure (either throwing (\pid -> (seen pid Nothing current, host)) (if viewer == Value.null then Right Nothing else fmap Just (playerOf viewer)))
        ("respond", [seat, prompt, output]) -> during $ \current ->
          case (,) <$> playerOf seat <*> naturalOf prompt of
            Left problem -> pure (throwing problem)
            Right (pid, answered) -> fmap (settled pid current) (Match.respond pid answered output current)
        ("direct", [seat, directive]) -> during $ \current ->
          pure (either throwing (\pid -> settled pid current (Match.direct pid directive current)) (playerOf seat))
        -- Reads the next cards, a few milliseconds' work, and says whether more
        -- are left.
        ("ahead", []) ->
          let (now, later) = List.splitAt 100 (unread host)
           in pure (Right (seq (Foldable.foldl' (flip seq) () now) (Value.boolean (not (Foldable.null later)))), host {unread = later})
        _ -> pure (Left (Text.pack "no such call: " <> method), host)

-- | A match as a viewer sees it, with their prompt and what they were refused;
-- or why play stopped short of an end.
seen :: Maybe PlayerId.PlayerId -> Maybe Wire.Problem -> Match.Match m -> Either Text.Text Value.Value
seen viewer refused current = case Match.stopped current of
  Just why -> Left why
  Nothing ->
    Right $
      Wire.fields
        [ ("protocolVersion", Just (Value.integer protocolVersion)),
          ("state", Just (Wire.fields [("gameView", Just (Match.gameView viewer current))])),
          ("prompt", viewer >>= \pid -> Match.promptFor pid current),
          ("error", fmap (Wire.problem (Match.promptId current)) refused)
        ]

playerOf :: Value.Value -> Either Wire.Problem PlayerId.PlayerId
playerOf = fmap PlayerId.MkPlayerId . naturalOf

naturalOf :: Value.Value -> Either Wire.Problem Natural.Natural
naturalOf value = Wire.reading (Common.asInteger value) >>= maybe (Wire.invalid "expected a number from zero up") Right . Integer.toNatural

-- Setting up -----------------------------------------------------------------

-- | A deck card Parun can't play, and whose it is.
data Issue = MkIssue
  { player :: Natural.Natural,
    playerName :: Text.Text,
    section :: Text.Text,
    cardName :: Text.Text,
    reason :: Text.Text
  }
  deriving (Eq, Ord, Show)

issueValue :: Issue -> Value.Value
issueValue issue =
  Wire.fields
    [ ("playerIndex", Just (Wire.natural (player issue))),
      ("playerName", Just (Value.text (playerName issue))),
      ("section", Just (Value.text (section issue))),
      ("cardName", Just (Value.text (cardName issue))),
      ("error", Just (Value.text (reason issue)))
    ]

-- | A card a deck lists: its name, and the set code and collector number it
-- was picked at.
data Listed = MkListed
  { name :: Text.Text,
    print' :: Maybe (Text.Text, Text.Text)
  }
  deriving (Eq, Show)

-- | A deck's cards by section, under the protocol's name for each.
type List = [((String, DeckList.Section), [Listed])]

-- | A Deck's cards. Its tokens and maybeboard are no part of a game.
listOf :: Value.Value -> Either Wire.Problem List
listOf deck = do
  let cards (key, within) = fmap ((,) (key, within) . Maybe.fromMaybe []) (Wire.optional key (Wire.list listed) deck)
  main <- cards ("cards", DeckList.Main)
  side <- cards ("sideboard", DeckList.Side)
  commanders <- cards ("commanders", DeckList.Commander)
  companion <- fmap Maybe.maybeToList (Wire.optional "companion" listed deck)
  supplementary <-
    traverse
      cards
      [ ("attractions", DeckList.Supplementary SideDeck.Attraction),
        ("contraptions", DeckList.Supplementary SideDeck.Contraption),
        ("schemes", DeckList.Supplementary SideDeck.Scheme),
        ("planes", DeckList.Supplementary SideDeck.Planar)
      ]
  -- CR 702.139a: a companion is one of the sideboard's cards, whether the deck
  -- says so again or not.
  let apart = filter (\card -> Foldable.notElem (name card) (fmap name (snd side))) companion
  pure ([main, side, commanders, (("companion", DeckList.Companion), apart)] <> supplementary)

listed :: Value.Value -> Either Text.Text Listed
listed value = do
  identity <- Common.asObject value >>= Common.field "identity" >>= Common.asObject
  called <- Common.field "name" identity >>= Common.asText
  let given key = maybe (Right Text.empty) Common.asText (Common.optionalField key identity)
  set <- given "setCode"
  number <- given "cardNumber"
  pure MkListed {name = called, print' = if Text.null set || Text.null number then Nothing else Just (set, number)}

-- | CR 903.3: the list with this card its commander, taken from the main deck
-- where that lists it, unless the list names one itself.
commandedBy :: Text.Text -> List -> List
commandedBy leader list =
  let within wanted = foldMap snd (filter ((== wanted) . snd . fst) list)
      inMain = Foldable.find ((== leader) . name) (within DeckList.Main)
      command ((key, wanted), cards) = case wanted of
        DeckList.Main -> ((key, wanted), Foldable.foldr (List.deleteBy (\a b -> name a == name b)) cards inMain)
        DeckList.Commander -> ((key, wanted), [Maybe.fromMaybe (MkListed {name = leader, print' = Nothing}) inMain])
        _ -> ((key, wanted), cards)
   in if Foldable.null (within DeckList.Commander) then fmap command list else list

-- | Each player's deck, by name, and where each card's art is from; and every
-- card Parun can't play.
decksOf :: (Monad m) => Registry.Registry m -> [(Text.Text, List)] -> m (Either Text.Text ([Issue], [(Deck.Deck, Map.Map Text.Text (Text.Text, Text.Text))]))
decksOf reference seated = do
  read' <- Traversable.for (zip [0 ..] seated) $ \(seat, (called, list)) -> do
    -- Each card as the deck list's line naming it, one copy a line.
    lines' <- Traversable.for (zip [1 ..] (list >>= \(within, cards) -> fmap ((,) within) cards)) $ \(number, ((key, within), card)) -> do
      found <- DeckList.lineOf reference (Registry.firstPrinted reference) (number, within, Text.pack "1 " <> name card)
      pure (fmap (\(_, result) -> (key, within, card, number, result)) found)
    pure (fmap (deckOf seat called) (sequenceA lines'))
  pure (either (Left . Text.pack . List.intercalate "; " . InvalidCorpus.problems) (Right . \decks -> (foldMap fst decks, fmap snd decks)) (sequenceA read'))

-- | A seat's deck out of its rows, each its section, card, line and what
-- Parun's deck list reader made of it.
deckOf :: Natural.Natural -> Text.Text -> [(String, DeckList.Section, Listed, Natural.Natural, Either DeckList.Problem DeckList.Line)] -> ([Issue], (Deck.Deck, Map.Map Text.Text (Text.Text, Text.Text)))
deckOf seat called rows =
  let -- The reader's explanation, less the line number it opens with.
      explained = Text.drop 2 . snd . Text.breakOn (Text.pack ": ") . DeckList.explain (const Nothing)
      issues = do
        (key, _, card, _, Left problem) <- rows
        pure MkIssue {player = seat, playerName = called, section = Text.pack key, cardName = name card, reason = explained problem}
      prints = do
        (_, _, card, _, Right (DeckList.Entry _ _ printing)) <- rows
        at <- Maybe.maybeToList (print' card)
        pure (CardName.unwrap (Face.name (NonEmpty.head (Card.faces (Printing.card printing)))), at)
      entries = do
        (_, within, _, number, result) <- rows
        [(number, Right (DeckList.Header within)), (number, result)]
   in (ListUtils.nubOrd issues, (DeckList.deck (DeckList.assemble entries), Map.fromList prints))

-- | A match's setup from its config, beside the cards Parun can't play; or
-- why it can't be played at all.
--
-- Other than two players, a hand size other than seven and a life total other
-- than the rules' own are not implemented (#10207).
prepare :: (Monad m) => Host m -> Value.Value -> m (Either Text.Text ([Issue], Match.Setup))
prepare host config = case configOf config of
  Left problem -> pure (Left (Wire.message problem))
  Right read' -> do
    let names = playerNames read'
        led = zipWith (\list -> maybe list (\leader -> commandedBy leader list)) (lists read') (leaders read' <> repeat Nothing)
    decks <- decksOf (registry host) (zip names led)
    pure $ do
      (issues, built) <- decks
      settings <- settingsOf (formats host) (format read')
      key <- maybe (Left (Text.pack "the seed is too large")) Right (keyOf (seed read'))
      seated <- case zip3 (fmap PlayerId.MkPlayerId [0 ..]) names built of
        [one, two] | Foldable.length names == 2, Foldable.length built == 2 -> Right (one NonEmpty.:| [two])
        _ -> Left (Text.pack "Parun plays Manabrew matches of two players only")
      Monad.when (handSize read' /= 7) (Left (Text.pack "Parun deals opening hands of seven cards only"))
      let lives = fmap (\(_, _, (deck, _)) -> Setup.startingLife settings 2 (Deck.commander deck) 0) seated
      Monad.unless (Foldable.all (== life read') lives) $
        Left (Text.pack "this game starts at " <> Text.intercalate (Text.pack " and ") (fmap (Text.pack . show) (ListUtils.nubOrd (NonEmpty.toList lives))) <> Text.pack " life, not " <> Text.pack (show (life read')))
      pure
        ( issues,
          Match.MkSetup
            { Match.gameId = Text.pack "parun",
              Match.table =
                View.MkTable
                  { View.seats = fmap (\(pid, _, _) -> pid) seated,
                    View.naming = Naming.MkNaming (Map.fromList (fmap (\(pid, called, _) -> (pid, called)) (NonEmpty.toList seated))),
                    View.prints = Map.unions (fmap (\(pid, _, (_, prints)) -> Map.mapKeys ((,) pid) prints) seated)
                  },
              Match.decks = fmap (\(pid, _, (deck, _)) -> (pid, deck)) seated,
              Match.first = Nothing,
              Match.settings = settings {GameSettings.playerNames = Map.fromList (fmap (\(pid, called, _) -> (pid, called)) (NonEmpty.toList seated))},
              Match.limits = Limits.standard,
              Match.generator = key
            }
        )

-- | What a match config says that Parun reads.
data Config = MkConfig
  { playerNames :: [Text.Text],
    lists :: [List],
    -- | Each player's commander, named apart from their deck.
    leaders :: [Maybe Text.Text],
    format :: Maybe Text.Text,
    life :: Integer,
    handSize :: Integer,
    seed :: Natural.Natural
  }

configOf :: Value.Value -> Either Wire.Problem Config
configOf config = do
  declared <- Wire.optional "protocolVersion" Common.asInteger config
  Monad.when (Foldable.any (/= protocolVersion) declared) (Wire.invalid ("Parun speaks Manabrew protocol " <> show protocolVersion))
  names <- Wire.at "playerNames" (Wire.list Common.asText) config
  decks <- Wire.at "decks" Common.asArray config >>= traverse listOf
  leading <- Wire.optional "commanderNames" (Wire.list (\value -> if value == Value.null then Right Nothing else fmap Just (Common.asText value))) config
  under <- Wire.optional "format" Common.asText config
  starting <- Wire.at "startingLife" Common.asInteger config
  opening <- Wire.optional "openingHandSize" Common.asInteger config
  sown <- Wire.at "seed" Right config >>= naturalOf
  pure
    MkConfig
      { playerNames = names,
        lists = decks,
        leaders = Maybe.fromMaybe [] leading,
        format = under,
        life = starting,
        handSize = Maybe.fromMaybe 7 opening,
        seed = sown
      }

-- | The settings of a GameFormat, whose construction rules are the client's
-- to check.
--
-- Oathbreaker is not implemented (#10207).
settingsOf :: Map.Map Text.Text Format.Format -> Maybe Text.Text -> Either Text.Text GameSettings.GameSettings
settingsOf known under = case fmap Text.toLower under of
  Nothing -> Right GameSettings.plain
  Just called
    | called == Text.pack "any" -> Right GameSettings.plain
    | otherwise -> do
        let file = if Foldable.elem called (fmap Text.pack ["draft", "sealed"]) then Text.pack "limited" else called
        found <- maybe (Left (Text.pack "Parun has no format " <> Maybe.fromMaybe called under)) Right (Map.lookup file known)
        Right GameSettings.plain {GameSettings.format = Just found, GameSettings.brawl = called == Text.pack "brawl"}

-- | The one generator a seed names, so that every browser holding the match
-- plays the same game.
keyOf :: Natural.Natural -> Maybe Generator.Generator
keyOf sown = fmap Generator.Play.fromKey (Key.fromHex (Text.justifyRight 64 '0' (Text.pack (Numeric.showHex sown ""))))
