{-# LANGUAGE Safe #-}

-- | A seat played from another browser (#9185): the messages the hosting page
-- and a guest's page send each other over their data channel, each a line of
-- JSON tagged with its type and the build that sent it, and both ends of a
-- game played over them. The host runs the engine; the guest only answers
-- the requests its seat is sent, and a spectator's page answers nothing.
module Parun.Web.Link where

import Control.Monad ((>=>))
import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Codec.Color as Codec.Color
import qualified Parun.Codec.EventGroup as Codec.EventGroup
import qualified Parun.Codec.GameSettings as Codec.GameSettings
import qualified Parun.Codec.ObjectId as Codec.ObjectId
import qualified Parun.Codec.PlayerId as Codec.PlayerId
import qualified Parun.Codec.PlayerView as Codec.PlayerView
import qualified Parun.Codec.Reply as Codec.Reply
import qualified Parun.Codec.Request as Codec.Request
import qualified Parun.Codec.Viewpoint as Codec.Viewpoint
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.PlayerView as PlayerView.Engine
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Json.Pair as Pair
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Key as Key
import qualified Parun.Play.Opponent as Opponent
import qualified Parun.Play.Protocol as Protocol
import qualified Parun.Play.Series as Series
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Key as Key.Type
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.Observer as Observer
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Request as Request
import qualified Parun.Types.TeamId as TeamId
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.BotSettings as BotSettings
import qualified Parun.Web.Change as Change
import qualified Parun.Web.Clock as Clock
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Level as Level
import qualified Parun.Web.Log as Log
import qualified Parun.Web.Name as Name
import qualified Parun.Web.Rejoin as Rejoin
import qualified Parun.Web.Replay as Web.Replay
import qualified Parun.Web.Route as Route
import qualified Text.Read as Read

-- | What one page tells the other.
data Message
  = -- | The guest's name, if it is on the list (Parun.Web.Name.onList), and
    -- their deck's list, once chosen, its "Name:" header dropped both
    -- sending and receiving, so the host sees no text naming it; sent again
    -- on a change of either.
    MkHello (Maybe Text.Text) (Maybe Text.Text)
  | -- | The match-up as it stands and the game's options, each a label and
    -- its value as the host's lobby shows them (Lobby.told), sent to the
    -- guest at every change.
    MkMatchup [Place] [(Text.Text, Text.Text)]
  | -- | The guest is ready to start, or no longer, under these options, as
    -- last told: the host heeds no one ready under others (Lobby.heard).
    MkReady Bool [(Text.Text, Text.Text)]
  | -- | The game starts, or goes on after a rejoin, the guest playing the
    -- seat whose view it is shown, which has seen this so far (seeing): a page
    -- that reloaded starts its log from it; or a spectator watching, in no
    -- seat, shown one of the levels (Parun.Web.Level). The match it is one of
    -- so far, if any (Series.told).
    MkStart Viewpoint.Viewpoint Ending.Seen (Maybe Series.Series)
  | -- | A request the guest's seat answers, and each timed seat's time left
    -- (Clock.banks).
    MkAsk Request.Request Banks
  | -- | The seat whose decision the game now waits on, another's than the
    -- guest's, the game as the guest's seat, or a spectator, sees it then, at
    -- this depth (Request.depth), less whose priority it is (telling), and
    -- each timed seat's time left.
    MkDeciding PlayerId.PlayerId PlayerView.PlayerView Natural.Type.Natural Banks
  | -- | The guest's reply to the last request.
    MkAnswer R.Reply
  | -- | The guest's seat concedes at once: ending a game of two
    -- (Parun.Web.Question.decisive), whoever is asked, or leaving a game of
    -- more, or a subgame.
    MkConcede
  | -- | The host offers a spectator this seat, a bot's until they take it, or
    -- none any longer.
    MkOffer (Maybe PlayerId.PlayerId)
  | -- | The spectator takes the seat offered, or not.
    MkTakes PlayerId.PlayerId Bool
  | -- | Who plays another seat changed.
    MkChanged Change.Change
  | -- | The game ended: the guest's ending, its log and life trail built
    -- from what the host sent its seat (seeing), which a page that reloaded
    -- lost; and the match it was one of, if any, counting it (Series.told).
    MkEnd Ending.Ending (Maybe Series.Series)
  | -- | The next game of this match waits on both players: the guest is to
    -- sideboard, given the list the match started with and the one they last
    -- played, unless the host has theirs already.
    MkSideboards Series.Series (Maybe (Text.Text, Text.Text))
  | -- | The guest's list for the next game, "Name:" dropped as in 'MkHello'.
    MkSideboarded Text.Text
  | -- | The host refuses that list, and why.
    MkRefused [Text.Text]
  | -- | The sender leaves the match between its games, which ends it.
    MkLeaves
  deriving (Eq, Show)

-- | Each timed seat's time left, in seconds (Clock.banks).
type Banks = Map.Map PlayerId.PlayerId Double

-- | A match-up's options on the wire.
optionsCodec :: Codec.Codec [(Text.Text, Text.Text)]
optionsCodec = Common.list (Common.tuple Common.text Common.text)

-- | Time banks on the wire, in whole milliseconds.
banksCodec :: Codec.Codec Banks
banksCodec =
  let millis :: Codec.Codec Double
      millis = Codec.MkCodec {Codec.encode = Codec.encode Common.natural . round . (* 1000) . max 0, Codec.decode = fmap ((/ 1000) . Natural.toDouble) . Codec.decode Common.natural, Codec.schema = Codec.schema Common.natural}
   in Common.keyedList (Common.tuple Codec.PlayerId.codec millis)

-- | A seat of the match-up as the guest is shown it.
data Place = MkPlace
  { -- | Its name, if it is on the list (Parun.Web.Name.onList): nothing
    -- else crosses the wire, so a seat without one is called by its number.
    who :: Maybe Text.Text,
    -- | Whether it is the guest's own seat, which the guest calls "You".
    yours :: Bool,
    -- | Its team where the game has teams (CR 808.1), from zero, and whether
    -- it is its team's emperor (CR 809.2).
    team :: Maybe (Natural.Type.Natural, Bool),
    -- | Whether its deck is chosen: never its name, which its player wrote.
    deck :: Deck,
    -- | Whether the person playing it is ready; Nothing for a bot or a
    -- seat played on the host's screen.
    ready :: Maybe Bool,
    -- | Whether a bot plays it.
    bot :: Bool,
    -- | Its deck's colours, as the host reads them, for the guest's
    -- history; none while it is not chosen.
    colours :: Set.Set Color.Color
  }
  deriving (Eq, Show)

-- | Where a place's deck stands, as the guest is told it.
data Deck
  = -- | Its player is still to choose one.
    MkChoosing
  | -- | A bot's, drawn at random when the game starts.
    MkRandom
  | -- | Chosen.
    MkChosen
  deriving (Bounded, Enum, Eq, Show)

-- | Each place's name as the guest is shown it, in seat order: its own
-- "You", every other its name on the list (Parun.Web.Name.labels) or its
-- seat (Wording.player), and each its team where the game has teams.
placeLabels :: [Place] -> [Text.Text]
placeLabels places =
  let onTeam p label = case team p of
        Nothing -> label
        Just (n, crowned) -> label <> Text.pack ", " <> Wording.team (TeamId.MkTeamId n) <> Text.pack (if crowned then ", emperor" else "")
   in zipWith
        onTeam
        places
        ( Name.labels
            ( do
                (n, p) <- zip [0 :: Natural.Type.Natural ..] places
                let pid = PlayerId.MkPlayerId n
                pure (if yours p then (Text.pack "You", Nothing) else (Wording.player Wording.unnamed pid, who p >>= Name.listed))
            )
        )

-- | Another browser's deck as this one names it: by its seat, as `called`
-- names the seat, never by what its player wrote.
seatDeck :: Naming.Naming -> PlayerId.PlayerId -> Text.Text
seatDeck called pid = Wording.player called pid <> Text.pack "'s deck"

-- | A place's deck as the guest is shown it, the place seating `pid`:
-- another's by its seat, as `called` names it ('seatDeck').
deckLabel :: Naming.Naming -> PlayerId.PlayerId -> Deck -> Text.Text
deckLabel called pid d = case d of
  MkChoosing -> Text.pack "Choosing a deck"
  MkRandom -> Text.pack "Random deck"
  MkChosen -> seatDeck called pid

-- | A message as a line, stamped with the build that sends it.
encode :: Text.Text -> Message -> Text.Text
encode build message =
  let (tag, fields) = case message of
        MkHello name contents -> ("hello", fmap (Value.pair "name" . Value.text) (Maybe.maybeToList (name >>= Name.onList)) <> fmap (Value.pair "list" . Value.text . DeckList.unnamed) (Maybe.maybeToList contents))
        MkMatchup places options -> ("matchup", [Value.pair "seats" (Value.array (fmap place places)), optionsPair options])
        MkReady on options -> ("ready", [Value.pair "ready" (Value.boolean on), optionsPair options])
        MkStart viewpoint seen' match -> ("start", [Value.pair "series" (seriesValue match), Value.pair "viewpoint" (Codec.encode Codec.Viewpoint.codec viewpoint), Value.pair "seen" (seenValue seen')])
        MkAsk request clocks -> ("ask", [Value.pair "request" (Codec.encode Codec.Request.codec request), Value.pair "clocks" (Codec.encode banksCodec clocks)])
        MkDeciding seat shown depth clocks -> ("deciding", [Value.pair "seat" (Value.integer (toInteger (PlayerId.unwrap seat))), Value.pair "view" (Codec.encode Codec.PlayerView.codec shown), Value.pair "depth" (Codec.encode Common.natural depth), Value.pair "clocks" (Codec.encode banksCodec clocks)])
        MkAnswer reply -> ("answer", [Value.pair "reply" (Codec.Reply.toValue reply)])
        MkConcede -> ("concede", [])
        MkOffer seat -> ("offer", [Value.pair "seat" (Codec.encode (Common.maybe Codec.PlayerId.codec) seat)])
        MkTakes seat yes -> ("takes", [Value.pair "seat" (Codec.encode Codec.PlayerId.codec seat), Value.pair "yes" (Value.boolean yes)])
        MkChanged change -> ("changed", [Value.pair "change" (Codec.encode Change.codec change)])
        MkSideboards match lists -> ("sideboards", [Value.pair "series" (seriesValue (Just match)), Value.pair "lists" (Codec.encode (Common.maybe (Common.tuple Common.text Common.text)) (fmap (Bifunctor.bimap DeckList.unnamed DeckList.unnamed) lists))])
        MkSideboarded contents -> ("sideboarded", [Value.pair "list" (Value.text (DeckList.unnamed contents))])
        MkRefused why -> ("refused", [Value.pair "why" (Codec.encode (Common.list Common.text) why)])
        MkLeaves -> ("leaves", [])
        MkEnd ending' match ->
          ( "end",
            [ Value.pair "series" (seriesValue match),
              Value.pair "verdict" (Codec.encode Ending.verdictCodec (Ending.verdict ending')),
              Value.pair "said" (Value.array (fmap Value.text (Ending.said ending'))),
              Value.pair "scenario" (Value.text (Ending.scenario ending')),
              Value.pair "log" (Value.array (fmap entryValue (Foldable.toList (Ending.witnessed ending')))),
              Value.pair "seat" (Codec.encode (Common.maybe Codec.PlayerId.codec) (Ending.viewer ending')),
              Value.pair "shared" (Value.boolean (Ending.shared ending')),
              Value.pair "trail" (Codec.encode trail (Ending.trail ending'))
            ]
          )
      seriesValue = Codec.encode (Common.maybe Series.codec) . fmap Series.told
      optionsPair = Value.pair "options" . Codec.encode optionsCodec
      place p = Value.object [Value.pair "who" (maybe Value.null Value.text (who p >>= Name.onList)), Value.pair "yours" (Value.boolean (yours p)), Value.pair "team" (maybe Value.null (\(n, crowned) -> Value.array [Codec.encode Common.natural n, Value.boolean crowned]) (team p)), Value.pair "deck" (Codec.encode Arm.enum (deck p)), Value.pair "ready" (maybe Value.null Value.boolean (ready p)), Value.pair "bot" (Value.boolean (bot p)), Value.pair "colours" (Codec.encode (Common.set Codec.Color.codec) (colours p))]
   in Common.render (Value.object (Value.pair "type" (Value.string tag) : Value.pair "build" (Value.text build) : fields))

-- | What to warn of where this line came from a build other than `build`, the
-- one this page runs, its requests and replies perhaps not meaning the same:
-- which page runs the older. A build is its version, a slash and its engine's
-- file (engine.js); one that names no version is older than any that does.
drift :: Text.Text -> Text.Text -> Maybe Text.Text
drift build line = do
  theirs <- either (const Nothing) Just (Common.parse line >>= Common.asObject >>= Common.field "build" >>= Common.asText)
  Monad.guard (theirs /= build)
  let version stamp = case Text.breakOn (Text.pack "/") stamp of
        (named, file) | not (Text.null file) -> traverse ((Read.readMaybe :: String -> Maybe Natural.Type.Natural) . Text.unpack) (Text.splitOn (Text.pack ".") named)
        _ -> Nothing
      called = maybe (Text.pack "unknown") (Text.intercalate (Text.pack ".") . fmap (Text.pack . show)) . version
      older whose = whose <> Text.pack " runs an older version of Parun (this page " <> called build <> Text.pack ", the other " <> called theirs <> Text.pack "), so the game may go wrong. Reload that page to update it."
  Just $ case compare (version theirs) (version build) of
    LT -> older (Text.pack "The other player's page")
    GT -> older (Text.pack "This page")
    EQ -> Text.pack "The other player's page runs another build of this version of Parun, so the game may go wrong."

-- | A line's message, or why it does not read, whichever build sent it
-- (drift).
decode :: Text.Text -> Either Text.Text Message
decode line =
  let place value = do
        fields <- Common.asObject value
        MkPlace (named (Common.optionalField "who" fields))
          <$> (Common.field "yours" fields >>= Common.asBoolean)
          <*> maybe (Right Nothing) teamOf (Common.optionalField "team" fields)
          <*> (Common.field "deck" fields >>= Codec.decode Arm.enum)
          <*> maybe (Right Nothing) (\v -> if v == Value.null then Right Nothing else Just <$> Common.asBoolean v) (Common.optionalField "ready" fields)
          <*> (Common.field "bot" fields >>= Common.asBoolean)
          <*> (Common.field "colours" fields >>= Codec.decode (Common.set Codec.Color.codec))
      -- A name only where it is exactly one on this browser's list; anything
      -- else, a string or not, is no name.
      named :: Maybe Value.Value -> Maybe Text.Text
      named = (>>= either (const Nothing) Name.onList . Common.asText)
      teamOf v
        | v == Value.null = Right Nothing
        | otherwise =
            Common.asArray v >>= \items -> case items of
              [n, crowned] -> curry Just <$> Codec.decode Common.natural n <*> Common.asBoolean crowned
              _ -> Left (Text.pack "not a team")
      natural :: Integer -> Either Text.Text PlayerId.PlayerId
      natural = maybe (Left (Text.pack "not a seat")) (Right . PlayerId.MkPlayerId) . Integer.toNatural
   in do
        pairs <- Common.parse line >>= Common.asObject
        tag <- Common.field "type" pairs >>= Common.asText
        let text key = Common.field key pairs >>= Common.asText
            options = Common.field "options" pairs >>= Codec.decode optionsCodec
            series' = Common.field "series" pairs >>= Codec.decode (Common.maybe Series.codec)
            clocks = Common.field "clocks" pairs >>= Codec.decode banksCodec
        case Text.unpack tag of
          "hello" -> MkHello (named (Common.optionalField "name" pairs)) <$> traverse (fmap DeckList.unnamed . Common.asText) (Common.optionalField "list" pairs)
          "matchup" -> MkMatchup <$> (Common.field "seats" pairs >>= Common.asArray >>= traverse place) <*> options
          "ready" -> MkReady <$> (Common.field "ready" pairs >>= Common.asBoolean) <*> options
          "start" -> MkStart <$> (Common.field "viewpoint" pairs >>= Codec.decode Codec.Viewpoint.codec) <*> (Common.field "seen" pairs >>= seenOf) <*> series'
          "ask" -> MkAsk <$> (Common.field "request" pairs >>= Codec.decode Codec.Request.codec) <*> clocks
          "deciding" -> MkDeciding <$> (Common.field "seat" pairs >>= Common.asInteger >>= natural) <*> (Common.field "view" pairs >>= Codec.decode Codec.PlayerView.codec) <*> (Common.field "depth" pairs >>= Codec.decode Common.natural) <*> clocks
          "answer" -> MkAnswer <$> (Common.field "reply" pairs >>= Codec.Reply.fromValue)
          "concede" -> Right MkConcede
          "offer" -> MkOffer <$> (Common.field "seat" pairs >>= Codec.decode (Common.maybe Codec.PlayerId.codec))
          "takes" -> MkTakes <$> (Common.field "seat" pairs >>= Codec.decode Codec.PlayerId.codec) <*> (Common.field "yes" pairs >>= Common.asBoolean)
          "changed" -> MkChanged <$> (Common.field "change" pairs >>= Codec.decode Change.codec)
          "sideboards" -> do
            match <- series' >>= maybe (Left (Text.pack "no match to sideboard in")) Right
            MkSideboards match . fmap (Bifunctor.bimap DeckList.unnamed DeckList.unnamed) <$> (Common.field "lists" pairs >>= Codec.decode (Common.maybe (Common.tuple Common.text Common.text)))
          "sideboarded" -> MkSideboarded . DeckList.unnamed <$> text "list"
          "refused" -> MkRefused <$> (Common.field "why" pairs >>= Codec.decode (Common.list Common.text))
          "leaves" -> Right MkLeaves
          "end" ->
            flip MkEnd
              <$> series'
              <*> ( Ending.MkEnding
                      <$> (Common.field "verdict" pairs >>= Codec.decode Ending.verdictCodec)
                      <*> (Common.field "said" pairs >>= Common.asArray >>= traverse Common.asText)
                      <*> text "scenario"
                      <*> (Common.field "log" pairs >>= Common.asArray >>= fmap Seq.fromList . traverse entryOf)
                      <*> (Common.field "seat" pairs >>= Codec.decode (Common.maybe Codec.PlayerId.codec))
                      <*> (Common.field "shared" pairs >>= Common.asBoolean)
                      <*> (Common.field "trail" pairs >>= Codec.decode trail)
                  )
          other -> Left (Text.pack ("not a message: " <> other))

-- | A log entry on the wire.
entryValue :: Log.Entry -> Value.Value
entryValue e = case e of
  Log.MkPregame -> Value.object [Value.pair "pregame" (Value.boolean True)]
  Log.MkTurn n active -> Value.object [Value.pair "turn" (Value.integer (toInteger n)), Value.pair "active" (Codec.encode Codec.PlayerId.codec active)]
  Log.MkEvent weight said -> Value.object [Value.pair "event" (Value.text said), Value.pair "minor" (Value.boolean (weight == Log.MkMinor))]
  Log.MkMana pid sources -> Value.object [Value.pair "mana" (Codec.encode Codec.PlayerId.codec pid), Value.pair "from" (Value.array (fmap Value.text sources))]
  Log.MkDeed deed heading under ->
    Value.object
      [ case deed of
          Log.MkResolution oid -> Value.pair "resolution" (Codec.encode Codec.ObjectId.codec oid)
          Log.MkCombatDamage group -> Value.pair "combatDamage" (Codec.encode Codec.EventGroup.codec group),
        Value.pair "heading" (Value.text heading),
        Value.pair "entries" (Value.array (fmap entryValue under))
      ]
  Log.MkChanged said -> Value.object [Value.pair "changed" (Value.text said)]

-- | A log entry from the wire (entryValue).
entryOf :: Value.Value -> Either Text.Text Log.Entry
entryOf value = do
  fields <- Common.asObject value
  case (Common.optionalField "pregame" fields, Common.optionalField "turn" fields, Common.optionalField "mana" fields) of
    _ | Just said <- Common.optionalField "changed" fields -> Log.MkChanged <$> Common.asText said
    _ | Just oid <- Common.optionalField "resolution" fields -> Codec.decode Codec.ObjectId.codec oid >>= deedOf fields . Log.MkResolution
    _ | Just group <- Common.optionalField "combatDamage" fields -> Codec.decode Codec.EventGroup.codec group >>= deedOf fields . Log.MkCombatDamage
    (Just _, _, _) -> Right Log.MkPregame
    (Nothing, Just n, _) -> Log.MkTurn <$> Codec.decode Common.natural n <*> (Common.field "active" fields >>= Codec.decode Codec.PlayerId.codec)
    (Nothing, Nothing, Just pid) -> Log.MkMana <$> Codec.decode Codec.PlayerId.codec pid <*> (Common.field "from" fields >>= Common.asArray >>= traverse Common.asText)
    (Nothing, Nothing, Nothing) -> flip Log.MkEvent <$> (Common.field "event" fields >>= Common.asText) <*> (Common.field "minor" fields >>= Common.asBoolean >>= \minor -> pure (if minor then Log.MkMinor else Log.MkMajor))

-- | One deed's entries from the wire (entryValue), given the deed.
deedOf :: [Pair.Pair Value.Value] -> Log.Deed -> Either Text.Text Log.Entry
deedOf fields deed = Log.MkDeed deed <$> (Common.field "heading" fields >>= Common.asText) <*> (Common.field "entries" fields >>= Common.asArray >>= traverse entryOf)

-- | What a page has seen (Ending.Seen) on the wire.
seenValue :: Ending.Seen -> Value.Value
seenValue seen' =
  Value.object
    [ Value.pair "marks" (Codec.encode marks (Map.toAscList (Ending.marks seen'))),
      Value.pair "logged" (Value.array (fmap (\(seat, entries) -> Value.array [Codec.encode (Common.maybe Codec.PlayerId.codec) seat, Value.array (fmap entryValue (Foldable.toList entries))]) (Map.toAscList (Ending.logged seen')))),
      Value.pair "lives" (Codec.encode trail (Foldable.toList (Ending.sampledLives seen')))
    ]

-- | What a page has seen from the wire (seenValue).
seenOf :: Value.Value -> Either Text.Text Ending.Seen
seenOf value =
  let seatLog pair = do
        items <- Common.asArray pair
        case items of
          [seat, entries] -> (,) <$> Codec.decode (Common.maybe Codec.PlayerId.codec) seat <*> (Common.asArray entries >>= fmap Seq.fromList . traverse entryOf)
          _ -> Left (Text.pack "not a seat's log")
   in do
        fields <- Common.asObject value
        marks' <- Common.field "marks" fields >>= Codec.decode marks
        logged' <- Common.field "logged" fields >>= Common.asArray >>= traverse seatLog
        lives' <- Common.field "lives" fields >>= Codec.decode trail
        pure (Ending.MkSeen (Map.fromList marks') (Map.fromList logged') (Seq.fromList lives') Set.empty)

-- | How far each seat has read each game's log (Ending.marks) on the wire.
marks :: Codec.Codec [((Maybe PlayerId.PlayerId, Natural.Type.Natural), Log.Mark)]
marks = Common.list (Common.tuple (Common.tuple (Common.maybe Codec.PlayerId.codec) Common.natural) (Common.tuple Common.natural (Common.tuple Common.natural Common.natural)))

-- | A life trail (Ending.trail) on the wire.
trail :: Codec.Codec [(Natural.Type.Natural, [(PlayerId.PlayerId, Integer)])]
trail = Common.list (Common.tuple Common.natural (Common.list (Common.tuple Codec.PlayerId.codec Common.integer)))

-- | One end of a data channel: a message out, and the next one in, Nothing
-- once the channel closed or sent a line that does not read.
data Channel m = MkChannel
  { send :: Message -> m (),
    receive :: m (Maybe Message)
  }

-- | The host's side of a guest's seat (Protocol.Exchange): each request sent
-- with the time banks `clocks` reads then, answered by the reply that comes
-- back, or by what `conceded` gives where the guest concedes, any other message
-- skipped.
--
-- Once the channel closes, `rejoin` connects it anew and the guest is sent
-- `places`, without the options, its seat with what `seen` says it has seen,
-- the match it is one of, if any, and the request again, all of which a guest
-- whose page reloaded needs. Where it does not reconnect, the end of input:
-- `handOver` runs first where the seat is a bot's from now on, which answers
-- the request (Command.answerer), and else the game stops.
remote :: (Monad m) => m Rejoin.Outcome -> [Place] -> Maybe Series.Series -> m Ending.Seen -> m Banks -> m (Maybe (Either Text.Text R.Reply)) -> m () -> Channel m -> Protocol.Exchange m
remote rejoin places match seen clocks conceded handOver channel request =
  let asked = clocks >>= send channel . MkAsk request >> replied
      replied = do
        heard <- receive channel
        case heard of
          Just (MkAnswer reply) -> pure (Just (Right reply))
          Just MkConcede -> conceded >>= maybe replied (pure . Just)
          Just _ -> replied
          Nothing -> do
            outcome <- rejoin
            case outcome of
              Rejoin.MkBack -> seen >>= \seen' -> send channel (MkMatchup places []) >> send channel (MkStart (Viewpoint.Seat (Question.seat (Request.question request))) seen' match) >> asked
              Rejoin.MkGivenUp -> pure Nothing
              Rejoin.MkHandedOver -> Nothing <$ handOver
   in asked

-- | The view from here of the game as it ended, holding what happened after
-- the last decision seen (the killing blow, say); Nothing for a game that
-- stopped.
endView :: Viewpoint.Viewpoint -> Either a (b, GameState.GameState) -> Maybe PlayerView.PlayerView
endView viewpoint = either (const Nothing) (Just . PlayerView.Engine.viewFor viewpoint . snd)

-- | A seat's exchange, each request's view given to `sent` once answered:
-- what the host keeps of a guest's seat, whose page may reload and lose it.
-- Until then the guest rejoining is sent what it saw before the request
-- (remote), so the request, sent again, shows its news as fresh.
seeing :: (Monad m) => (PlayerView.PlayerView -> m ()) -> Protocol.Exchange m -> Protocol.Exchange m
seeing sent ask request = ask request <* Foldable.traverse_ sent (Request.view request)

-- | The ending of a seat or a spectator, from what it was shown, `seen`,
-- and its view of the end (endView), the killing blow, say, taking no seat's
-- side where `shared`.
ending :: Naming.Naming -> Ending.Verdict -> [Text.Text] -> Text.Text -> Viewpoint.Viewpoint -> Bool -> Either a (b, GameState.GameState) -> Ending.Seen -> Ending.Ending
ending naming verdict said scenario viewpoint shared outcome seen = Ending.endingOf verdict said scenario (PlayerView.Engine.viewerOf viewpoint) shared (maybe id (Ending.see naming) (endView viewpoint outcome) seen)

-- | Whether a spectator is still there, once its channel says something or
-- closes: whatever it says is dropped, since it has no seat to say it for.
stillThere :: (Functor m) => Channel m -> m Bool
stillThere = fmap Maybe.isJust . receive

-- | The ending as a spectator is told it: of a game stopped short, neither
-- why, which may say what no player may know, nor the scenario it replays as,
-- which holds every hidden card.
withheld :: Ending.Ending -> Ending.Ending
withheld ending'
  | Ending.verdict ending' == Ending.MkStopped = ending' {Ending.said = [Text.pack "The game stopped."], Ending.scenario = Text.empty}
  | otherwise = ending'

-- | What a guest or a spectator was last told, or a guest shown by a
-- request of its own: the seat deciding, and the game as they saw it then
-- (MkDeciding).
type Told = (PlayerId.PlayerId, PlayerView.PlayerView, Natural.Type.Natural)

-- | What each listener has seen, by its key, once also shown what it was
-- `told` (telling): a log each, so that none holds what only another was
-- shown.
witnessing :: (Ord k) => Naming.Naming -> Map.Map k Told -> Map.Map k Ending.Seen -> Map.Map k Ending.Seen
witnessing naming told seen' = Map.foldrWithKey (\k (_, shown, _) -> Map.alter (Just . Ending.see naming shown . Maybe.fromMaybe Ending.unseen) k) seen' told

-- | Tells each guest and spectator, over its channel in `listeners`, of the
-- seat `seat` deciding, another's than a guest's own, with the game `gs` at
-- depth `depth` as its viewpoint there sees it, and nothing above that (CR
-- 400.2), and the time banks `clocks`, unless `told` holds that already, its
-- clocks aside: a guest's own seat asked counts, since it is sent the
-- request. What each was told of then.
telling :: (Monad m, Ord k) => Map.Map k (Viewpoint.Viewpoint, Channel m) -> PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural -> Banks -> Map.Map k Told -> m (Map.Map k Told)
telling listeners seat gs depth clocks told =
  let -- Built once for all who share it.
      views = Map.fromSet (\viewpoint -> (PlayerView.Engine.viewFor viewpoint gs) {PlayerView.priority = Nothing}) (Set.fromList (fmap fst (Map.elems listeners)))
      tell k (viewpoint, channel) = Traversable.for (Map.lookup viewpoint views) $ \shown -> do
        let now = (seat, shown, depth)
        Monad.when (viewpoint /= Viewpoint.Seat seat && Map.lookup k told /= Just now) (send channel (MkDeciding seat shown depth clocks))
        pure now
   in Map.traverseMaybeWithKey tell listeners

-- | Each prompt's deciding seat given to `decides` before it is answered,
-- whoever answers it, a bot included, with the game then and its depth
-- (Protocol.depthOf).
deciding :: (Monad m) => (PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural -> m ()) -> Observer.Observer (Game.Play m)
deciding decides = Command.asking (\decider gs depth -> Foldable.traverse_ (\seat -> Game.underneath (decides seat gs depth)) decider)

-- | What the guest does with a message from the host once the game is under
-- way: a request is answered through `local`, its reply what to send back;
-- whose decision the game waits on is shown, on the board as the guest's seat
-- then sees it; a change of who plays a seat is logged, one missed while the
-- channel was down read off the match-up told as the guest rejoined
-- ('changesTo'); the level a spectator is shown from now on, or the seat they
-- took, is given with what they have seen, theirs to start from again; anything
-- not listed here is ignored.
data Heard
  = MkReply Message
  | MkWaitingOn PlayerId.PlayerId PlayerView.PlayerView Natural.Type.Natural Banks
  | MkNoted Change.Change
  | MkSeating [Place]
  | MkShown Viewpoint.Viewpoint Ending.Seen
  | MkOffered (Maybe PlayerId.PlayerId)
  | MkEnded Ending.Ending (Maybe Series.Series)
  | MkIgnored
  deriving (Eq, Show)

-- | The guest's side of its seat: each request the host sends answered by
-- `local`, the page's own exchange, given the clocks sent with it, and
-- nothing else ever answering it. A local exchange that ends (Nothing)
-- answers nothing: the host waits on until the channel closes, or tells the
-- game's end (Guest.play). A spectator's page reads the same messages, its
-- `local` answering none (Parun.Browser.Spectator).
guest :: (Monad m) => (Banks -> Protocol.Exchange m) -> Message -> m Heard
guest local message = case message of
  MkAsk request clocks -> maybe MkIgnored (either (const MkIgnored) (MkReply . MkAnswer)) <$> local clocks request
  MkEnd ending' match -> pure (MkEnded ending' match)
  MkChanged change -> pure (MkNoted change)
  MkMatchup places _ -> pure (MkSeating places)
  MkDeciding seat shown depth clocks -> pure (MkWaitingOn seat shown depth clocks)
  MkStart viewpoint seen' _ -> pure (MkShown viewpoint seen')
  MkOffer seat -> pure (MkOffered seat)
  _ -> pure MkIgnored

-- | The change, if any, a line from the host tells of: news a guest being
-- asked logs without giving its question up, as it would for any other line.
newsIn :: Text.Text -> Maybe Change.Change
newsIn line = case decode line of
  Right (MkChanged change) -> Just change
  _ -> Nothing

-- | The places with this seat's changed so.
placed :: PlayerId.PlayerId -> (Place -> Place) -> [Place] -> [Place]
placed seat change = zipWith (\n p -> if PlayerId.MkPlayerId n == seat then change p else p) [0 ..]

-- | The places after a change.
changedBy :: Change.Change -> [Place] -> [Place]
changedBy change = case change of
  Change.MkBotSeated seat -> placed seat (\p -> p {bot = True, ready = Nothing})
  Change.MkPlayerSeated seat name _ -> placed seat (\p -> p {bot = False, who = Foldable.asum [name, who p]})
  Change.MkHostSees _ -> id
  Change.MkSpectator {} -> id
  Change.MkRepeated {} -> id

-- | What someone in a game has seen as it starts, from this seat or none:
-- who watches it and what they see, the host among them, which a rejoining
-- guest, sent the match-up without its options (remote), reads there.
opening :: Naming.Naming -> [Change.Change] -> Maybe PlayerId.PlayerId -> Ending.Seen
opening naming watched seat = Foldable.foldl' (\seen' change -> Ending.note naming change seat seen') Ending.unseen watched

-- | A game as it last stood: the seat deciding, the game then, its depth
-- (Request.depth), and the time banks.
type Standing = (PlayerId.PlayerId, GameState.GameState, Natural.Type.Natural, Banks)

-- | What one who joins the game as it stands so, a spectator or the new
-- player of a seat, has seen, shown it from this viewpoint: its log opens on
-- these changes ('opening'), then the turn before, and nothing older.
joining :: Naming.Naming -> [Change.Change] -> Viewpoint.Viewpoint -> Maybe Standing -> Ending.Seen
joining naming watched level standing = maybe id (\(_, gs, _, _) -> Ending.late (PlayerView.Engine.viewFor level gs)) standing (opening naming watched (PlayerView.Engine.viewerOf level))

-- | What a spectator shown the level `before` until now has seen as they are
-- shown `level` instead: the same, where that shows more; else a log begun
-- again ('joining'), since the old one, sent as the game ends ('ending'),
-- may hold what this level hides (CR 400.2).
relevelled :: Naming.Naming -> [Change.Change] -> Viewpoint.Viewpoint -> Viewpoint.Viewpoint -> Maybe Standing -> Ending.Seen -> Ending.Seen
relevelled naming watched before level standing seen'
  | Level.above before level = maybe id (\(_, gs, _, _) -> Ending.caughtUp naming (PlayerView.Engine.viewFor level gs)) standing seen'
  | otherwise = joining naming watched level standing

-- | What a spectator at public has seen, as the player of this seat from now
-- on: the same, brought up to the game as it stands, since it holds nothing
-- the seat may not know.
seated :: Naming.Naming -> PlayerId.PlayerId -> Maybe Standing -> Ending.Seen -> Ending.Seen
seated naming seat standing seen' =
  let theirs = Ending.moved Nothing (Just seat)
      upTo (_, gs, _, _) = Ending.caughtUp naming (PlayerView.Engine.viewFor (Viewpoint.Seat seat) gs) . theirs . Ending.see naming (PlayerView.Engine.viewFor Viewpoint.Public gs)
   in maybe theirs upTo standing seen'

-- | Tells a spectator the level they are shown from now on, or a new player
-- their seat, having seen this, and the game as it stands there, at once,
-- unless it is theirs to decide: what they were told ('telling') and have
-- seen then.
showing :: (Monad m) => Naming.Naming -> Channel m -> Maybe Series.Series -> Viewpoint.Viewpoint -> Maybe Standing -> Ending.Seen -> m (Maybe Told, Ending.Seen)
showing naming channel match level standing seen' = do
  send channel (MkStart level seen' match)
  now <- maybe (pure Map.empty) (\(seat, gs, depth, clocks) -> telling (Map.singleton () (level, channel)) seat gs depth clocks Map.empty) standing
  pure (Map.lookup () now, Map.findWithDefault seen' () (witnessing naming now (Map.singleton () seen')))

-- | The ending one the host takes out of the game is told, from what they
-- have seen: the player of this seat, a bot's from now on, or a spectator.
removed :: Maybe PlayerId.PlayerId -> Ending.Seen -> Ending.Ending
removed seat = Ending.endingOf Ending.MkStopped [Text.pack (maybe "The host ended your watching." (const "The host gave your seat to a bot.") seat)] Text.empty seat False

-- | The changes that make the seats of `before` those of `after`: each a bot
-- took over, and each someone new did, a bot's before or under another name.
changesTo :: [Place] -> [Place] -> [Change.Change]
changesTo after before = do
  (n, now, was) <- List.zip3 [0 ..] after before
  let seat = PlayerId.MkPlayerId n
      someone = (bot was && not (bot now)) || (not (yours now) && who now /= who was)
  (Change.MkPlayerSeated seat (who now) Nothing <$ Monad.guard someone) <> (Change.MkBotSeated seat <$ Monad.guard (bot now && (someone || not (bot was))))

-- | A line of a kept game past its first ('saved').
data Step
  = -- | A seat's reply.
    MkReplied R.Reply
  | -- | Someone else plays this seat from here on.
    MkHanded PlayerId.PlayerId Taker
  | -- | This seat leaves the game (CR 104.3a) at the next question a seat
    -- answers, or who plays first at that one's.
    MkLeft PlayerId.PlayerId
  deriving (Eq, Show)

-- | Who takes a seat over during a game.
data Taker
  = -- | A bot, which plays so (Parun.Play.Opponent).
    MkBot (Difficulty.Difficulty, Persona.Persona)
  | -- | Someone new, from another browser, under this name, if any.
    MkPerson (Maybe Name.Name)
  deriving (Eq, Show)

-- | The seats taken over before the next reply, each with who by, in order,
-- and the steps from that reply on.
handovers :: [Step] -> ([(PlayerId.PlayerId, Taker)], [Step])
handovers left = case left of
  MkHanded seat taker : rest -> let (more, after) = handovers rest in ((seat, taker) : more, after)
  _ -> ([], left)

-- | The seats a bot took over and still plays after these steps.
botsAfter :: [Step] -> Set.Set PlayerId.PlayerId
botsAfter =
  let after held step = case step of
        MkHanded seat (MkBot _) -> Set.insert seat held
        MkHanded seat (MkPerson _) -> Set.delete seat held
        MkReplied _ -> held
        MkLeft _ -> held
   in Foldable.foldl' after Set.empty

-- | The next reply, if it is the next step, and the steps after it.
nextReply :: [Step] -> (Maybe R.Reply, [Step])
nextReply left = case left of
  MkReplied reply : rest -> (Just reply, rest)
  _ -> (Nothing, left)

-- | The seat leaving before the next reply, if it is the next step, and the
-- steps after it.
nextLeft :: [Step] -> (Maybe PlayerId.PlayerId, [Step])
nextLeft left = case left of
  MkLeft seat : rest -> (Just seat, rest)
  _ -> (Nothing, left)

-- | A game as the page playing it keeps it (the host's, for a game with
-- guests), to pick it up after a reload (Protocol.resumed): its seed, where
-- it began, how each bot plays by its slot (Parun.Play.Opponent;
-- Lobby.botAt), every step so far, each with every timed seat's time
-- left once it was made (Parun.Web.Clock.allBanks), and the clock running as the page was left, if
-- one was and no reply followed (Parun.Web.Clock.resumed).
data Saved = MkSaved
  { seed :: Key.Type.Key,
    origin :: Origin,
    bots :: Map.Map Int (Difficulty.Difficulty, Persona.Persona),
    steps :: [(Step, Banks)],
    running :: Maybe Clock.Kept
  }
  deriving (Eq, Show)

-- | Where a kept game began.
data Origin
  = -- | Dealt from the lobby.
    MkLobby Dealt
  | -- | Played on from a replay's position (Parun.Browser.Hotseat.MkBranched).
    MkReplayed PlayedOn
  deriving (Eq, Show)

-- | A game played on from a replay's position, as its lobby seats it
-- (Parun.Web.Lobby.PlayOn): where the host is, how each seat not the host's
-- is filled, each seat's name (Parun.Web.Name), if any, and the minutes
-- each seat a person plays has on its clock (Parun.Web.Clock), if timed.
data PlayedOn = MkPlayedOn
  { replayed :: Web.Replay.Source,
    position :: Natural.Type.Natural,
    host :: Host,
    -- | Each seat but the host's; 'defaultFilling' where absent
    -- ('fillingAt').
    fillings :: Map.Map PlayerId.PlayerId Filling,
    -- | By seat, as 'Dealt''s 'names'.
    seatNames :: [Maybe Name.Name],
    minutes :: Maybe Natural.Type.Natural
  }
  deriving (Eq, Show)

-- | A game played on from this position of this replay, the host at this
-- seat, every other filled by 'defaultFilling', no seat named, untimed.
playedOn :: Web.Replay.Source -> Natural.Type.Natural -> PlayerId.PlayerId -> PlayedOn
playedOn source at seat = MkPlayedOn source at (MkPlaying seat) Map.empty [] Nothing

-- | Where a game's host is.
data Host
  = -- | At this seat.
    MkPlaying PlayerId.PlayerId
  | -- | At none, watching at this level (Parun.Web.Level).
    MkWatching Viewpoint.Viewpoint
  deriving (Eq, Show)

-- | The host's seat, if any.
hostSeat :: Host -> Maybe PlayerId.PlayerId
hostSeat at = case at of
  MkPlaying seat -> Just seat
  MkWatching _ -> Nothing

-- | The level the host watches at, if it does.
hostSees :: Host -> Maybe Viewpoint.Viewpoint
hostSees at = case at of
  MkPlaying _ -> Nothing
  MkWatching level -> Just level

-- | How a seat but the host's of a game played on is filled.
data Filling
  = -- | By the search bot at this difficulty and persona (Parun.Play.Opponent).
    MkFilledByBot Difficulty.Difficulty Persona.Persona
  | -- | On the host's screen, as it sits there.
    MkFilledHere Sitting
  | -- | By a goldfish that only passes (Parun.Play.Game.goldfish).
    MkFilledByGoldfish
  | -- | By a player invited from another browser (Parun.Web.Lobby.invites).
    MkFilledByInvite
  deriving (Eq, Show)

-- | A seat not chosen for: the lobby's default bot (Parun.Web.BotSettings.defaultBot).
defaultFilling :: Filling
defaultFilling = uncurry MkFilledByBot BotSettings.defaultBot

-- | How this seat of a game played on is filled, but the host's.
fillingAt :: PlayedOn -> PlayerId.PlayerId -> Filling
fillingAt game seat = Map.findWithDefault defaultFilling seat (fillings game)

-- | The game with each seat an invited player fills filled by
-- 'defaultFilling' instead.
uninvited :: PlayedOn -> PlayedOn
uninvited game = withBots (Map.keysSet (Map.filter (== MkFilledByInvite) (fillings game))) game

-- | The game with each of these seats filled by 'defaultFilling' instead.
withBots :: Set.Set PlayerId.PlayerId -> PlayedOn -> PlayedOn
withBots handed game = game {fillings = Map.withoutKeys (fillings game) handed}

-- | The game with a player invited to each of these seats instead.
withGuests :: Set.Set PlayerId.PlayerId -> PlayedOn -> PlayedOn
withGuests came game = game {fillings = Map.fromSet (const MkFilledByInvite) came <> fillings game}

-- | A filling as a saved game names it: here, yours, goldfish, invited, or a bot as
-- bot, its difficulty and its persona (Parun.Play.Opponent), dash-separated.
fillingToken :: Filling -> Text.Text
fillingToken filling = Text.pack $ case filling of
  MkFilledHere MkHandedOver -> "here"
  MkFilledHere MkYours -> "yours"
  MkFilledByGoldfish -> "goldfish"
  MkFilledByInvite -> "invited"
  MkFilledByBot level style -> List.intercalate "-" ["bot", fst (Opponent.difficultyName level), fst (Opponent.personaName style)]

-- | The filling a saved game's token names ('fillingToken').
fillingFromToken :: Text.Text -> Maybe Filling
fillingFromToken token = case Text.unpack <$> Text.Extra.splitOn (pure '-') token of
  ["here"] -> Just (MkFilledHere MkHandedOver)
  ["yours"] -> Just (MkFilledHere MkYours)
  ["goldfish"] -> Just MkFilledByGoldfish
  ["invited"] -> Just MkFilledByInvite
  ["bot", level, style] -> MkFilledByBot <$> Opponent.named Opponent.difficultyName level <*> Opponent.named Opponent.personaName style
  _ -> Nothing

-- | A game dealt from the lobby: each seat's deck as a label and its list's text
-- (the host's first, if it plays), the level the host watches at from no seat,
-- if it does, each seat's name, if any, the slots (Parun.Web.Lobby.placeAt)
-- players were invited to, those played on the host's screen and how, the
-- options the game is played with (CR 800.2) but its format, which its lists'
-- headers name, the minutes each seat a person plays has on its clock, if
-- timed, the match before it (Parun.Play.Series), if it is one of a match's
-- games, and the round of the event (Parun.Play.Tournament) that match is, from
-- one, if it is one's.
data Dealt = MkDealt
  { seats :: NonEmpty.NonEmpty (Text.Text, Text.Text),
    watching :: Maybe Viewpoint.Viewpoint,
    names :: [Maybe Name.Name],
    invited :: [Int],
    locals :: Map.Map Int Sitting,
    settings :: GameSettings.GameSettings,
    clock :: Maybe Natural.Type.Natural,
    series :: Maybe Series.Series,
    inRound :: Maybe Natural.Type.Natural
  }
  deriving (Eq, Show)

-- | A match's next game once its players have sideboarded, these the lists of
-- those who swapped anything, by seat.
sideboarded :: Map.Map PlayerId.PlayerId Text.Text -> Dealt -> Dealt
sideboarded swapped dealt =
  dealt
    { seats = NonEmpty.zipWith (\seat (name, contents) -> (name, Map.findWithDefault contents seat swapped)) (fmap PlayerId.MkPlayerId (NonEmpty.iterate (+ 1) 0)) (seats dealt),
      series = fmap (\match -> match {Series.sideboards = False}) (series dealt)
    }

-- | The game a rematch deals: a match over again, from the decks it started
-- with, whatever its players swapped between its games.
afresh :: Dealt -> Dealt
afresh dealt = case series dealt of
  Nothing -> dealt
  Just match ->
    let began = Map.fromList (zip (fmap PlayerId.MkPlayerId [0 ..]) (Series.began match))
     in (sideboarded began dealt) {series = Just (Series.new (Series.began match))}

-- | How a bot's slot played on the host's screen is played.
data Sitting
  = -- | By another player there, handed the screen before each of their
    -- questions (Parun.Web.Question.handOff).
    MkHandedOver
  | -- | By the host too, with no hand-off between the host's seats: a
    -- goldfish game, one person deciding for every seat.
    MkYours
  deriving (Eq, Ord, Show)

-- | A saved game as the page keeps it, stamped with the build that played
-- it: a line for the game, then one per step (savedStep), so a step is
-- kept by adding its line, and last the clock running (savedRunning), if
-- any. A replay played on is kept by its route (Parun.Web.Route) and its
-- seating.
saved :: Text.Text -> Saved -> Text.Text
saved build game =
  let seat (name, contents) = Value.object [Value.pair "deck" (Value.text name), Value.pair "list" (Value.text contents)]
      begun = case origin game of
        MkLobby dealt ->
          let slots sitting =
                Value.array
                  (fmap (\(i, _) -> Value.integer (toInteger i)) (filter (\(_, how) -> how == sitting) (Map.toList (locals dealt))))
           in [ Value.pair "seats" (Value.array (fmap seat (NonEmpty.toList (seats dealt)))),
                Value.pair "watching" (Codec.encode (Common.maybe Codec.Viewpoint.codec) (watching dealt)),
                Value.pair "names" (namesValue (names dealt)),
                Value.pair "invited" (Value.array (fmap (Value.integer . toInteger) (invited dealt))),
                Value.pair "locals" (slots MkHandedOver),
                Value.pair "yours" (slots MkYours),
                Value.pair "settings" (Codec.encode Codec.GameSettings.codec (settings dealt)),
                Value.pair "clock" (Codec.encode (Common.maybe Common.natural) (clock dealt)),
                Value.pair "series" (Codec.encode (Common.maybe Series.codec) (series dealt)),
                Value.pair "round" (Codec.encode (Common.maybe Common.natural) (inRound dealt))
              ]
        MkReplayed game' ->
          [ Value.pair "replay" (Value.text (Route.render (Route.MkReplay Route.MkPlayingOn (replayed game') (position game')))),
            Value.pair "host" (Codec.encode hostCodec (host game')),
            Value.pair "fillings" (Value.array (fmap (\(seat', filling) -> Value.object [Value.pair "seat" (Codec.encode Codec.PlayerId.codec seat'), Value.pair "filling" (Value.text (fillingToken filling))]) (Map.toList (fillings game')))),
            Value.pair "names" (namesValue (seatNames game')),
            Value.pair "clock" (Codec.encode (Common.maybe Common.natural) (minutes game'))
          ]
      header =
        Value.object
          ( [ Value.pair "build" (Value.text build),
              Value.pair "seed" (Value.text (Key.toHex (seed game))),
              Value.pair
                "bots"
                ( Value.array
                    ( do
                        (i, how) <- Map.toList (bots game)
                        pure (Value.object (Value.pair "slot" (Value.integer (toInteger i)) : styleFields how))
                    )
                )
            ]
              <> begun
          )
   in Text.intercalate (Text.pack "\n") (Common.render header : fmap savedStep (steps game) <> foldMap (pure . savedRunning) (running game))

-- | Where the host is, as a saved game keeps it.
hostCodec :: Codec.Codec Host
hostCodec =
  Arm.keyed
    ( \at -> case at of
        MkPlaying _ -> "MkPlaying"
        MkWatching _ -> "MkWatching"
    )
    [ Arm.payload "MkPlaying" Codec.PlayerId.codec MkPlaying hostSeat,
      Arm.payload "MkWatching" Codec.Viewpoint.codec MkWatching hostSees
    ]

-- | How a bot plays, as a saved game keeps it.
styleFields :: (Difficulty.Difficulty, Persona.Persona) -> [Pair.Pair Value.Value]
styleFields (level, style) = [Value.pair "difficulty" (Value.string (fst (Opponent.difficultyName level))), Value.pair "persona" (Value.string (fst (Opponent.personaName style)))]

-- | Each seat's name as a saved game keeps it, by seat, a typed one too,
-- since the page keeps it.
namesValue :: [Maybe Name.Name] -> Value.Value
namesValue = Value.array . fmap (maybe Value.null (Value.text . Name.text))

-- | A step's line in a saved game, with the time banks then. A handover's
-- starts as page.js's keepGame reads it, which keeps it where a reply is
-- taken back.
savedStep :: (Step, Banks) -> Text.Text
savedStep (step, clocks) =
  let said = case step of
        MkReplied reply -> Value.pair "reply" (Codec.Reply.toValue reply)
        MkLeft seat -> Value.pair "left" (Codec.encode Codec.PlayerId.codec seat)
        MkHanded seat taker ->
          Value.pair "handover" . Value.object $
            Value.pair "seat" (Codec.encode Codec.PlayerId.codec seat) : case taker of
              MkBot how -> styleFields how
              MkPerson name -> [Value.pair "name" (maybe Value.null (Value.text . Name.text) name)]
   in Common.render (Value.object [said, Value.pair "clocks" (Codec.encode banksCodec clocks)])

-- | The running clock's line in a saved game (Parun.Web.Clock.Kept), which
-- the page adds, stamped with when it was left, as it hides or unloads
-- (page.js), and drops as the next step is added.
savedRunning :: Clock.Kept -> Text.Text
savedRunning kept =
  Common.render . Value.object . pure . Value.pair "running" . Value.object $
    [ Value.pair "seat" (Codec.encode Codec.PlayerId.codec (Clock.deciding kept)),
      Value.pair "bank" (Codec.encode Common.natural (round (1000 * max 0 (Clock.bankThen kept)))),
      Value.pair "started" (Value.integer (Clock.startedAt kept))
    ]
      <> foldMap (pure . Value.pair "left" . Value.integer) (Clock.leftAt kept)

-- | The game a page kept, or why it does not read: one another build played
-- is refused, since its replies may not replay the same game.
unsaved :: Text.Text -> Text.Text -> Either Text.Text Saved
unsaved build kept =
  let named :: (Bounded a, Enum a) => String -> (a -> (String, String)) -> Text.Text -> Either Text.Text a
      named what nameOf name = maybe (Left (Text.pack ("not " <> what <> ": ") <> name)) Right (Opponent.named nameOf (Text.unpack name))
      runningOf value = do
        fields <- Common.asObject value
        seat' <- Common.field "seat" fields >>= Codec.decode Codec.PlayerId.codec
        bank <- Common.field "bank" fields >>= Codec.decode Common.natural
        started <- Common.field "started" fields >>= Common.asInteger
        leaving <- traverse Common.asInteger (Common.optionalField "left" fields)
        pure (Clock.MkKept seat' (Natural.toDouble bank / 1000) started leaving)
      stepOf fields = (,) <$> maybe (maybe (MkReplied <$> (Common.field "reply" fields >>= Codec.Reply.fromValue)) (fmap MkLeft . Codec.decode Codec.PlayerId.codec) (Common.optionalField "left" fields)) handedOf (Common.optionalField "handover" fields) <*> (Common.field "clocks" fields >>= Codec.decode banksCodec)
      seat value = do
        fields <- Common.asObject value
        (,) <$> (Common.field "deck" fields >>= Common.asText) <*> (Common.field "list" fields >>= Common.asText)
      styleOf value = do
        fields <- Common.asObject value
        i <- Common.field "slot" fields >>= Common.asInteger >>= maybe (Left (Text.pack "not a slot")) Right . Integer.toInt
        how <- howOf fields
        pure (i, how)
      howOf fields = (,) <$> (Common.field "difficulty" fields >>= Common.asText >>= named "a difficulty" Opponent.difficultyName) <*> (Common.field "persona" fields >>= Common.asText >>= named "a persona" Opponent.personaName)
      handedOf value = do
        fields <- Common.asObject value
        let named' name = MkPerson . (>>= Name.chosen) <$> Codec.decode (Common.maybe Common.text) name
        MkHanded <$> (Common.field "seat" fields >>= Codec.decode Codec.PlayerId.codec) <*> maybe (MkBot <$> howOf fields) named' (Common.optionalField "name" fields)
      replayedFrom header value = do
        route <- Common.asText value
        case Route.parse route of
          Route.MkReplay Route.MkPlayingOn source at -> do
            seat' <- Common.field "host" header >>= Codec.decode hostCodec
            filled <- Common.field "fillings" header >>= Common.asArray >>= traverse fillingOf
            called <- namesOf header
            timed <- Common.field "clock" header >>= Codec.decode (Common.maybe Common.natural)
            pure (MkReplayed (MkPlayedOn source at seat' (Map.fromList filled) called timed))
          _ -> Left (Text.pack "not a replay played on: " <> route)
      fillingOf value = do
        fields <- Common.asObject value
        seat' <- Common.field "seat" fields >>= Codec.decode Codec.PlayerId.codec
        token <- Common.field "filling" fields >>= Common.asText
        filling <- maybe (Left (Text.pack "not a filling: " <> token)) Right (fillingFromToken token)
        pure (seat', filling)
      dealt header = do
        listed <- Common.field "seats" header >>= Common.asArray >>= traverse seat
        decks <- maybe (Left (Text.pack "no seats")) Right (NonEmpty.nonEmpty listed)
        level <- Common.field "watching" header >>= Codec.decode (Common.maybe Codec.Viewpoint.codec)
        called <- namesOf header
        let slotsAt name = Common.field name header >>= Common.asArray >>= traverse (Common.asInteger >=> maybe (Left (Text.pack "not a slot")) Right . Integer.toInt)
        slots <- slotsAt "invited"
        handed <- slotsAt "locals"
        played <- slotsAt "yours"
        options <- Common.field "settings" header >>= Codec.decode Codec.GameSettings.codec
        timed <- Common.field "clock" header >>= Codec.decode (Common.maybe Common.natural)
        match <- Common.field "series" header >>= Codec.decode (Common.maybe Series.codec)
        entered <- Common.field "round" header >>= Codec.decode (Common.maybe Common.natural)
        pure (MkLobby (MkDealt decks level called slots (Map.fromList (fmap (\i -> (i, MkHandedOver)) handed <> fmap (\i -> (i, MkYours)) played)) options timed match entered))
      namesOf header = fmap (>>= Name.chosen) <$> (Common.field "names" header >>= Codec.decode (Common.list (Common.maybe Common.text)))
   in case Text.lines kept of
        [] -> Left (Text.pack "no game")
        first : rest -> do
          pairs <- Common.parse first >>= Common.asObject
          theirs <- Common.field "build" pairs >>= Common.asText
          Monad.unless (theirs == build) . Left $ Text.pack "the game was played on another build of Parun"
          key <- Common.field "seed" pairs >>= Common.asText >>= maybe (Left (Text.pack "not a seed")) Right . Key.fromHex
          begun <- maybe (dealt pairs) (replayedFrom pairs) (Common.optionalField "replay" pairs)
          styles <- Common.field "bots" pairs >>= Common.asArray >>= traverse styleOf
          lines' <- traverse (Common.parse >=> Common.asObject) (filter (not . Text.null) rest)
          let (answered, final) = case List.unsnoc lines' of
                Just (before, end) | Just ran <- Common.optionalField "running" end -> (before, Just ran)
                _ -> (lines', Nothing)
          answers <- traverse stepOf answered
          pending <- traverse runningOf final
          pure (MkSaved key begun (Map.fromList styles) answers pending)
