{-# LANGUAGE Safe #-}

-- | The web client as one loop (#9075): the page, the screen it shows, and
-- the data loaded so far, built chunk by chunk (Parun.Web.Loading) one
-- batch at a time while no tap waits.
module Parun.Browser.Shell where

import qualified Control.Exception as Exception
import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.ByteString as ByteString
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.IORef as IORef
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Lazy as LazyMap
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Boosters as Boosters
import qualified Parun.Browser as Browser
import qualified Parun.Browser.Guest as Guest
import qualified Parun.Browser.Hotseat as Hotseat
import qualified Parun.Browser.Replay as Replay
import qualified Parun.Browser.Spectator as Browser.Spectator
import qualified Parun.DeckList as DeckList
import qualified Parun.Decks as Decks
import qualified Parun.Engine.PlayerView as PlayerView.Engine
import qualified Parun.Engine.Removal as Removal
import qualified Parun.Extra.Clock as Clock
import qualified Parun.Extra.Encoding as Encoding.Extra
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Legality as Legality
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Draft as Draft
import qualified Parun.Play.Key as Key
import qualified Parun.Play.Limited as Limited
import qualified Parun.Play.Removed as Removed
import qualified Parun.Play.Sealed as Sealed
import qualified Parun.Play.Series as Series
import qualified Parun.Play.Sideboarding as Sideboarding
import qualified Parun.Play.Tournament as Tournament
import qualified Parun.Play.Wording as Wording
import qualified Parun.Registry as Registry
import qualified Parun.Scenario as Scenario
import qualified Parun.Scenario.Puzzle as Puzzle
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.Booster as Booster.Type
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Key as Key
import qualified Parun.Types.LegalityTable as LegalityTable
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.Puzzle as Puzzle.Type
import qualified Parun.Types.Scenario as Scenario.Type
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Violation as Violation
import qualified Parun.Web.Bar as Bar
import qualified Parun.Web.BotSettings as BotSettings
import qualified Parun.Web.Builder as Builder
import qualified Parun.Web.CardIndex as CardIndex
import qualified Parun.Web.Cards as Web.Cards
import qualified Parun.Web.Change as Change
import qualified Parun.Web.DeckBrowser as DeckBrowser
import qualified Parun.Web.DeckFacts as DeckFacts
import qualified Parun.Web.Decks as Web.Decks
import qualified Parun.Web.Drafting as Drafting
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.History as History
import qualified Parun.Web.Home as Home
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Intermission as Intermission
import qualified Parun.Web.Join as Join
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Loading as Loading
import qualified Parun.Web.Lobby as Lobby
import qualified Parun.Web.Name as Name
import qualified Parun.Web.Navigate as Navigate
import qualified Parun.Web.Onlookers as Onlookers
import qualified Parun.Web.Packs as Packs
import qualified Parun.Web.Puzzle as Web.Puzzle
import qualified Parun.Web.Question as Web.Question
import qualified Parun.Web.Rejoin as Rejoin
import qualified Parun.Web.Replay as Web.Replay
import qualified Parun.Web.Route as Route
import qualified Parun.Web.Scenario as Web.Scenario
import qualified Parun.Web.Screen as Screen
import qualified Parun.Web.Seating as Seating
import qualified Parun.Web.Sideboarding as Web.Sideboarding
import qualified Parun.Web.Stops as Stops
import qualified Parun.Web.Table as Table
import qualified Parun.Web.Tournament as Web.Tournament
import qualified System.Environment as Environment

data Shell = MkShell
  { page :: Browser.Page Screen.Event,
    loaded :: IORef.IORef Loaded,
    -- | How much the page answers for the player (Parun.Web.Stops), as
    -- the last game left it.
    level :: IORef.IORef Stops.Stops,
    -- | The games finished in this browser, newest first (Parun.Web.History).
    finished :: IORef.IORef [History.Game],
    -- | How each bot plays by its slot, as the lobby last left it: its
    -- difficulty and its persona (Parun.Play.Opponent).
    opponent :: IORef.IORef (Map.Map Int (Difficulty.Difficulty, Persona.Persona)),
    -- | Your deck as the lobby last left it, which a lobby opened on no deck
    -- holds.
    yourDeck :: IORef.IORef (Maybe Text.Text),
    -- | The game's options as the lobby last left them (Lobby.Options).
    gameOptions :: IORef.IORef Lobby.Options,
    -- | Your name as the lobby or the join screen last left it, which the
    -- page keeps for later visits (Browser.keepName).
    yourName :: IORef.IORef (Maybe Name.Name),
    -- | The event in progress, or finished and not yet put away, which the
    -- page keeps for later visits (Browser.keepEvent).
    tournament :: IORef.IORef (Maybe Tournament.Tournament)
  }

-- | The data so far: which chunks arrived, and what has been built from
-- them, each absent until built.
data Loaded = MkLoaded
  { loading :: Loading.Loading,
    -- | Each deck's file, by its name (Lobby.deckName).
    deckFiles :: Maybe (Map.Map Text.Text FilePath),
    -- | The format each deck's header names, by name.
    formats :: Map.Map Text.Text Text.Text,
    -- | The name each deck's header gives it (DeckList.nameOf), by name.
    titles :: Map.Map Text.Text Text.Text,
    -- | Every card file, parsed only when looked up.
    cards :: Maybe (LazyMap.Map FilePath (Either Text.Text Card.Card)),
    -- | The files of the cards with several faces, the same parses as `cards`.
    severalFaced :: [(FilePath, Either Text.Text Card.Card)],
    -- | Every card file, read only as far as its characteristics
    -- (Registry.withCharacteristics).
    characteristics :: [(FilePath, Either Text.Text Card.Card)],
    -- | Every card file, read only as far as it is printed
    -- (Registry.parsePrinted), beside the whole card, until it is indexed.
    printed :: [(Either Text.Text Card.Card, Either Text.Text Card.Card)],
    -- | Each deck's colours, by name, as shipped (Web.DeckFacts) or read so far.
    palette :: Map.Map Text.Text (Set.Set Color.Color),
    -- | The decks whose colours are still to read: none of those shipped with
    -- their facts, once read.
    unread :: [(Text.Text, FilePath)],
    -- | Whether the shipped decks' facts have been read.
    factsRead :: Bool,
    -- | The deck last read as starting a game reads it.
    readAhead :: Maybe Text.Text,
    registry :: Maybe (Registry.Registry Identity.Identity),
    -- | The manifest's themes (or why the list does not decode), and every
    -- scenario's description and name, once listed.
    scenarioList :: Maybe (Either Text.Text (Map.Map Text.Text [Text.Text]), Map.Map Text.Text Text.Text, [Text.Text]),
    -- | Every puzzle by name, or why one does not decode, once listed.
    puzzleList :: Maybe (Either Text.Text [(Text.Text, Puzzle.Type.Puzzle)]),
    -- | The card search's index, once built, whether the builder or the
    -- Cards screen has asked for it, and whether one of them shows now.
    cardIndex :: Maybe (Seq.Seq CardIndex.Entry),
    indexWanted :: Bool,
    indexWaited :: Bool,
    -- | The index built so far, and when the build began, while it runs.
    indexing :: Maybe (Seq.Seq CardIndex.Entry, Double),
    -- | Why each saved deck breaks its format, by name, as checked so far.
    illegal :: Map.Map Text.Text [Text.Text],
    -- | The built formats each deck is legal in, by name, as checked so far.
    legalIn :: Map.Map Text.Text (Set.Set Text.Text),
    -- | The decks still to check, the saved first.
    unchecked :: [(Text.Text, FilePath)],
    -- | The legality table, once a check has loaded it (or why it did not).
    legalityTable :: Maybe (Either Text.Text LegalityTable.LegalityTable),
    -- | Each built format's check, by its name, once a check has loaded
    -- them (builtChecks).
    builtChecks :: Maybe [(Text.Text, Legality.Checker)],
    -- | Each set's whole card list, by the set's code, once the decks are read.
    setLists :: Map.Map Text.Text FilePath,
    -- | How many cards each deck's main deck holds, by name, as read so far.
    deckSizes :: Map.Map Text.Text Natural.Type.Natural,
    -- | Each deck's spells by mana value (DeckBrowser.curveOf), by name, as read
    -- so far.
    deckCurves :: Map.Map Text.Text [Natural.Type.Natural],
    -- | Each set's name and release, by its code, once the decks are read.
    releases :: Map.Map Text.Text DeckBrowser.Release,
    -- | The sets whose boosters may be opened, newest first, each with its
    -- file, once an event has asked for them.
    boosterSets :: Maybe [(Web.Tournament.Set, FilePath)]
  }

-- | What woke a screen's loop.
data Woke
  = MkTapped Screen.Event Text.Text
  | -- | The data changed; the screen redraws.
    MkChanged
  | -- | A data channel to another browser said something.
    MkHeard Browser.Linked

-- | The page mounted, the home screen drawn at once, and the loop run; an
-- exception that escapes is shown on the page.
start :: (Stack.HasCallStack) => IO ()
start = do
  chosen <- Maybe.fromMaybe Stops.standard . (>>= Stops.readStored . Text.pack) <$> Environment.lookupEnv "parun_level"
  built <- maybe (Text.pack "unknown") Text.pack <$> Environment.lookupEnv "parun_build"
  named <- (>>= Name.chosen . Text.pack) <$> Environment.lookupEnv "parun_name"
  -- A summary that does not read, or a game past the cap, is forgotten.
  (games, gone) <- History.loaded <$> Browser.playedGames
  Foldable.traverse_ Browser.forgetPlayed gone
  entered <- eventKept
  shell <- MkShell <$> Browser.mount built <*> IORef.newIORef (MkLoaded Loading.new Nothing Map.empty Map.empty Nothing [] [] [] Map.empty [] False Nothing Nothing Nothing Nothing Nothing False False Nothing Map.empty Map.empty [] Nothing Nothing Map.empty Map.empty Map.empty Map.empty Nothing) <*> IORef.newIORef chosen <*> IORef.newIORef games <*> IORef.newIORef (Lobby.bots Lobby.new) <*> IORef.newIORef Nothing <*> IORef.newIORef (Lobby.options Lobby.new) <*> IORef.newIORef named <*> IORef.newIORef entered
  Exception.catch (opening shell >>= \next -> Browser.locate Browser.MkReplace (Route.render (Navigate.routeOf next)) >> follow shell next) $ \problem ->
    Browser.display (page shell) $ message ["The page stopped on an error:", Exception.displayException (problem :: Exception.SomeException)]

-- | Where the page's link leads, read once (engine.js passes its query on):
-- another browser's game to join (parun_offer, the link's fragment); a replay
-- or the list of them, as the page's query names (parun_query,
-- Parun.Web.Route), but a replay played on that is the game the page kept picks
-- that up; else the game the page kept, played on this build; else the screen
-- the query names. A kept game that does not read is forgotten, as is one its
-- event has counted (Web.Tournament.stale).
opening :: Shell -> IO Navigate.Next
opening shell = do
  offered <- Environment.lookupEnv "parun_offer"
  route <- maybe Route.MkHome (Route.parse . Text.pack) <$> Environment.lookupEnv "parun_query"
  kept <- Browser.keptGame
  running <- IORef.readIORef (tournament shell)
  let forgetting why = Browser.logLine (Text.pack why) >> Browser.forgetGame >> pure (Navigate.nextOf route)
      -- A replay played on picks up the game kept only if it is that one.
      restoring game = case route of
        Route.MkReplay Route.MkPlayingOn source at | not (Navigate.playsOn source at (Link.origin game)) -> Navigate.nextOf route
        _ -> Navigate.MkToRestore game
  case (offered, route) of
    (Just code, Route.MkJoin stage) | not (Foldable.null code) -> pure (Navigate.MkToJoin stage (Text.pack code))
    (Just code, _) | not (Foldable.null code) -> pure (Navigate.MkToJoin Route.MkGathering (Text.pack code))
    (_, Route.MkReplays) -> pure (Navigate.MkToReplays Nothing)
    (_, Route.MkReplay Route.MkWatching source at) -> pure (Navigate.MkToReplay source at)
    _
      | Text.null kept -> pure (Navigate.nextOf route)
      | otherwise -> case Link.unsaved (Browser.build (page shell)) kept of
          Left problem -> forgetting ("The game kept does not read: " <> Text.unpack problem)
          Right game
            | Web.Tournament.stale running game -> forgetting "The game kept is over: its event has counted it."
            | otherwise -> pure (restoring game)

-- | The event the page kept, if any; one that does not read is forgotten.
eventKept :: IO (Maybe Tournament.Tournament)
eventKept = do
  kept <- Browser.keptEvent
  if Text.null kept
    then pure Nothing
    else case Web.Tournament.decode kept of
      Left problem -> Nothing <$ (Browser.logLine (Text.pack "The event kept does not read: " <> problem) >> Browser.keepEvent Text.empty)
      Right entered -> pure (Just entered)

-- | The event in progress changed so, and kept.
changeEvent :: Shell -> (Maybe Tournament.Tournament -> Maybe Tournament.Tournament) -> IO ()
changeEvent shell change = do
  entered <- change <$> IORef.readIORef (tournament shell)
  IORef.writeIORef (tournament shell) entered
  Browser.keepEvent (foldMap Web.Tournament.encode entered)

-- | Puts where a screen leads in the address bar, a new entry of the
-- browser's history.
located :: Navigate.Next -> IO ()
located = Browser.locate Browser.MkPush . Route.render . Navigate.routeOf

-- | Goes where a screen led, and on from there.
follow :: (Stack.HasCallStack) => Shell -> Navigate.Next -> IO ()
follow shell next =
  located next >> case next of
    Navigate.MkToHome -> home shell Home.new >>= follow shell . Navigate.afterHome
    Navigate.MkToPaused -> home shell Home.new >>= follow shell . Navigate.afterHome
    Navigate.MkToLobby deck -> lobbyHolding shell deck >>= \shown -> lobby shell shown [] Nothing >>= follow shell
    Navigate.MkToEvents -> lobbyForEvents shell >>= \shown -> lobby shell shown [] Nothing >>= follow shell
    Navigate.MkToRound -> nextRound shell >>= either pure (begin shell) >>= follow shell
    Navigate.MkToBuilding -> building shell >>= follow shell
    Navigate.MkToDecks deck -> decksScreen shell deck >>= follow shell
    Navigate.MkToCards card -> cardsScreen shell card >>= follow shell
    Navigate.MkToMatchup level' decks -> lobby shell (Navigate.matchup level' decks) [] Nothing >>= follow shell
    Navigate.MkToAbandoned shown event -> lobby shell shown [] (Just event) >>= follow shell
    Navigate.MkToBuilder deck back -> builder shell deck back >>= follow shell
    Navigate.MkToReplays shelf -> replays shell shelf >>= follow shell
    Navigate.MkToReplay source at -> replay shell source at >>= follow shell
    Navigate.MkToPlayOn game -> playOnLobby shell game Nothing >>= follow shell
    Navigate.MkToPlayedOn game -> playOnFrom shell game Map.empty (Table.new 0 Map.empty) Nothing >>= follow shell
    Navigate.MkToJoin stage code -> joinGame shell stage code >>= follow shell
    -- Every link of a game picked up is down, so any number serves.
    Navigate.MkToRestore kept -> case Link.origin kept of
      -- Kept between a match's games, so before anyone sideboarded.
      Link.MkLobby dealt
        | maybe False Series.sideboards (Link.series dealt) -> do
            Monad.when (Maybe.isNothing (Link.inRound dealt)) $ IORef.writeIORef (opponent shell) (Link.bots kept)
            begin shell dealt >>= follow shell
        | otherwise -> play shell dealt (Map.fromList (fmap (\i -> (i, i)) (Link.invited dealt))) (Table.new 0 Map.empty) (Just kept) >>= follow shell
      Link.MkReplayed game -> playOnFrom shell game Map.empty (Table.new 0 Map.empty) (Just kept) >>= follow shell

-- | This game, dealt, from its start: once its players have sideboarded, if
-- they have yet to. Every guest's connection is down with the page.
begin :: (Stack.HasCallStack) => Shell -> Link.Dealt -> IO Navigate.Next
begin shell dealt
  | maybe False Series.sideboards (Link.series dealt) = do
      let guests = Map.fromList (fmap (\i -> (Lobby.seatOf (Link.watching dealt) i, i)) (Link.invited dealt))
      between <- betweenGames shell dealt guests (Map.keysSet guests)
      sideboarding shell (const (pure ())) between >>= either id (\(next', links) -> onward shell next' links (Table.new 0 Map.empty))
  | otherwise = play shell dealt Map.empty (Table.new 0 Map.empty) Nothing

-- | A new lobby against a bot with this deck yours, else the deck you chose
-- last, if any, and then as it opens (Lobby.opened).
lobbyHolding :: Shell -> Maybe Text.Text -> IO Lobby.Lobby
lobbyHolding shell deck = do
  last' <- IORef.readIORef (yourDeck shell)
  running <- IORef.readIORef (tournament shell)
  let held = Lobby.withEvent running (Lobby.againstBot (maybe Lobby.new Lobby.holding (Foldable.asum [deck, last'])))
  pure (if Maybe.isNothing deck then Lobby.opened held else held)

-- | A new lobby on its side for events.
lobbyForEvents :: Shell -> IO Lobby.Lobby
lobbyForEvents shell = Lobby.forEvents <$> lobbyHolding shell Nothing

-- | A screen under the top bar, in this section.
framed :: Bar.Section -> Html.Html Screen.Event -> Html.Html Screen.Event
framed section = Bar.framed Screen.MkNav (Just section)

-- | The home screen, from this one, until it leads somewhere, listing the
-- decks saved here as they are read.
home :: (Stack.HasCallStack) => Shell -> Home.Home -> IO Home.Outcome
home shell =
  let go shown = do
        now <- IORef.readIORef (loaded shell)
        games <- IORef.readIORef (finished shell)
        let current =
              shown
                { Home.problem = Loading.problem (loading now),
                  Home.finished = games,
                  Home.saved = fmap (\name -> Home.MkDeck name (snd (DeckBrowser.describe (titles now) name)) (Map.findWithDefault Set.empty name (palette now)) (Map.lookup name (deckSizes now))) (filter DeckBrowser.isSaved (foldMap Map.keys (deckFiles now)))
                }
        Browser.display (page shell) (framed Bar.MkHome (fmap Screen.MkHome (Home.view current)))
        woke <- await shell
        let tapped event = case Home.update event current of
              Home.MkStay next -> go next
              outcome -> pure outcome
        case woke of
          MkTapped (Screen.MkHome event) _ -> tapped event
          MkTapped (Screen.MkNav section) _ -> tapped (Home.navigate section)
          _ -> go current
   in go

-- | The lobby, from this one, filling in as decks, cards and players invited
-- from other browsers arrive (Parun.Web.Link), until it goes home or starts a
-- game; where the game then leads.
lobby :: (Stack.HasCallStack) => Shell -> Lobby.Lobby -> [Browser.Linked] -> Maybe (Lobby.Event, Text.Text) -> IO Navigate.Next
lobby shell initial said pending =
  let -- A game played on is reached from the replays.
      section = if Maybe.isJust (Lobby.playingOn initial) then Bar.MkReplays else Bar.MkPlay
      go' shown told = go'' shown told Nothing
      go'' shown told first = do
        current <- refreshed shell shown >>= eventRefreshed shell >>= Lobby.botsNamed randomBelow
        keepName shell (Lobby.yourName current)
        IORef.writeIORef (opponent shell) (Lobby.bots current)
        IORef.writeIORef (gameOptions shell) (Lobby.options current)
        -- A game played on or watched holds no deck of yours.
        Monad.when (Maybe.isNothing (Lobby.playingOn current) && (Lobby.eventful current || Maybe.isNothing (Lobby.hostSees current))) $ IORef.writeIORef (yourDeck shell) (Lobby.mine (Lobby.choosingDecks current))
        told' <- tellPlaces current told
        if Lobby.starts current
          then startWith current told'
          else do
            Browser.display (page shell) (framed section (fmap Screen.MkLobby (Lobby.view current)))
            woke <- maybe (await shell) (\(event, value) -> pure (MkTapped (Screen.MkLobby event) value)) first
            -- Every invite the lobby drops has its channel closed, and every
            -- one it makes a link made.
            let linksOf = Map.keysSet . Lobby.invitees
                go next = do
                  Foldable.traverse_ Browser.linkClose (Set.difference (linksOf current) (linksOf next))
                  Foldable.for_ (Map.toList (Map.withoutKeys (Lobby.invitees next) (linksOf current))) (\(n, (invitee, _)) -> Browser.linkHost n (Lobby.inviteStage next invitee))
                  go' next (Map.restrictKeys told' (linksOf next))
                leaving next = Foldable.traverse_ Browser.linkClose (linksOf current) >> pure next
                back = if Lobby.eventful current then Navigate.MkToEvents else Navigate.MkToLobby Nothing
                entered = Lobby.tournament current
            case woke of
              MkHeard heard' -> heardBy current heard' >>= go
              MkTapped (Screen.MkNav tapped) _
                | tapped /= section -> leaving (Navigate.sectionNext tapped)
              MkTapped (Screen.MkLobby event) value -> case event of
                Lobby.MkOpenBuilder -> leaving (Navigate.MkToBuilder Nothing back)
                Lobby.MkEdit name -> leaving (Navigate.MkToBuilder (Just name) back)
                Lobby.MkAbandon | Just (left, event') <- Lobby.abandoned current -> leaving (Navigate.MkToAbandoned left event')
                Lobby.MkResume -> leaving Navigate.MkToPaused
                Lobby.MkTournament Web.Tournament.MkEnter
                  | Lobby.enterable current,
                    Just set <- Monad.guard (Web.Tournament.listing entered) *> Web.Tournament.chosen entered ->
                      openPacks shell (Lobby.yourName current) (Web.Tournament.source entered) set (Web.Tournament.bots entered) >>= leaving
                  | Lobby.enterable current -> do
                      started' <- enter shell (Lobby.entering current) (Web.Tournament.bots entered)
                      changeEvent shell (Monad.mplus started')
                      go (Lobby.withEvent started' current)
                Lobby.MkTournament Web.Tournament.MkBuild -> leaving Navigate.MkToBuilding
                Lobby.MkTournament Web.Tournament.MkPlay
                  | Web.Tournament.underway entered -> leaving Navigate.MkToPaused
                  | not (Lobby.paused current) -> leaving Navigate.MkToRound
                Lobby.MkTournament ended
                  | Foldable.elem ended [Web.Tournament.MkDropOut, Web.Tournament.MkAnother] -> do
                      changeEvent shell (const Nothing)
                      let left = Lobby.withEvent Nothing current
                      -- The event's game set aside goes with it.
                      if Web.Tournament.underway entered
                        then leaving (Navigate.MkToAbandoned (Lobby.letGo left) (Lobby.MkCancel, Text.empty))
                        else go left
                Lobby.MkStart
                  | not (Lobby.paused current),
                    Map.null (Lobby.invites current),
                    Map.null (Lobby.spectators current),
                    Just game <- Lobby.playedOn current ->
                      leaving (Navigate.MkToPlayedOn game)
                Lobby.MkStart
                  | not (Lobby.paused current),
                    Lobby.startsOnTap current ->
                      startWith current told'
                Lobby.MkConnect invitee | Just invite <- Lobby.inviteOf invitee current -> do
                  Browser.linkAccept (Lobby.linkNumber invite) (Text.strip (Lobby.replyCode invite))
                  go current
                Lobby.MkBrowse DeckBrowser.MkSubmitImport -> do
                  (browsed, done) <- importDeck shell (\shown' -> Browser.display (page shell) . framed Bar.MkPlay . fmap Screen.MkLobby $ Lobby.view current {Lobby.browser = shown'}) (Lobby.browser current)
                  go (maybe id Lobby.imported done current {Lobby.browser = browsed})
                Lobby.MkBrowse (DeckBrowser.MkDelete name) | DeckBrowser.isSaved name -> do
                  forgetSaved shell name
                  go (Lobby.deleted name current)
                Lobby.MkBrowse (DeckBrowser.MkExport name) -> do
                  contents <- Maybe.fromMaybe Text.empty <$> deckText shell name
                  go (Lobby.browsed (\b -> b {DeckBrowser.exporting = Just (name, contents)}) current)
                Lobby.MkRandom -> do
                  picked <- randomOf (Seq.fromList (Lobby.shown (Lobby.choosingDecks current)))
                  go (maybe current (\name -> Lobby.update (Lobby.MkPick name) Text.empty current) picked)
                _ -> go (Lobby.update event value current)
              _ -> go current
      -- What an invitee's channel said: its link, its opening, a message, or
      -- its closing, which makes a new link to send.
      heardBy current heard' = case Map.lookup (Browser.link heard') (Lobby.invitees current) of
        Nothing -> pure current
        Just (i, _) -> case Text.unpack (Browser.kind heard') of
          "offer" -> pure (Lobby.linked i (\invite -> invite {Lobby.link = Just (Browser.said heard')}) current)
          "open" -> pure (Lobby.linked i (\invite -> invite {Lobby.connected = True, Lobby.inviteProblem = Nothing}) current)
          "message" -> case Link.decode (Browser.said heard') of
            Right told -> pure (Lobby.heard i told current)
            Left problem -> reinvite i (Lobby.capitalised problem <> Text.pack ".") current
          "closed" -> reinvite i connectionClosed current
          _ -> pure current
      -- Each connected player and spectator told the match-up and the game's
      -- options where they changed since, by link number.
      tellPlaces current told = do
        (named, listed) <- deckColouring shell
        fmap Map.fromList
          . Traversable.for
            (fmap (fmap (\(invitee, _) -> Link.MkMatchup (Lobby.placesFor named listed (Lobby.slotOf invitee) current) (Lobby.told invitee current))) (filter (Lobby.connected . snd . snd) (Map.toList (Lobby.invitees current))))
          $ \(n, news) -> do
            Monad.when (Map.lookup n told /= Just news) $ Link.send (Browser.channel (page shell) n) news
            pure (n, news)
      -- Every player is ready: the game starts, each player invited told
      -- their seat, and each spectator connected that it watches; in a game
      -- played on, as its lobby seats it; else each bot without a deck given
      -- one at random, and each seat its planar and scheme decks
      -- (sideDealtFor), or the lobby says why not.
      startWith current told
        | Just game <- Lobby.playedOn current = do
            watching <- watchingIn Nothing current told
            let invited = Map.fromList (fmap (\(place, invite) -> (PlayerId.MkPlayerId (Int.toNaturalSaturating place), Lobby.linkNumber invite)) (Map.toList (Lobby.invites current)))
            Foldable.for_ (Map.toList invited) $ \(seat, n) -> started Nothing current (Link.hostSees (Link.host game)) n (Viewpoint.Seat seat)
            playOnFrom shell game invited watching Nothing
        | otherwise = do
            others <- dealtFor shell current
            files <- Maybe.fromMaybe Map.empty <$> decksRead shell
            let invited = Lobby.invites current
                host = Lobby.hostSees current
                slot (i, name) = case Map.lookup i invited >>= Lobby.guestDeck of
                  Just contents -> pure (Just (Lobby.guestSeat (Lobby.seatOf host i) contents))
                  Nothing -> traverse (\(held, path) -> (,) held . Encoding.Extra.decodeUtf8Lenient <$> ByteString.readFile path) (name >>= \held -> (,) held <$> Map.lookup held files)
            mineFile <- traverse (\name -> traverse (fmap Encoding.Extra.decodeUtf8Lenient . ByteString.readFile) (Map.lookup name files)) (Lobby.mine current)
            seated <- traverse slot (zip [0 ..] others)
            dealt <- traverse (sideDealtFor shell current) (sequenceA ((Monad.guard (Maybe.isNothing host) *> [(,) <$> Lobby.mine current <*> Monad.join mineFile]) <> seated) >>= NonEmpty.nonEmpty)
            case dealt of
              Just (Left why) -> go' current {Lobby.ready = False, Lobby.refusal = Just why} told
              Just (Right seats) | Right chosen <- Lobby.settings current -> do
                -- The match-up told again holds every bot's deck drawn, which the
                -- history of each of their games names (Join.places).
                let match = if Lobby.playsSeries current then Just (Series.new (fmap snd (NonEmpty.toList seats))) else Nothing
                watching <- watchingIn match current {Lobby.theirs = others} told
                Foldable.for_ (Map.toList invited) $ \(i, invite) -> started match current host (Lobby.linkNumber invite) (Viewpoint.Seat (Lobby.seatOf host i))
                -- The game's record, which a player may share, holds its settings,
                -- so a name typed here stays out of them: that player has none
                -- for Stet, Draconic Proofreader to read.
                play shell (Link.MkDealt seats host (Lobby.seatNames current) (Map.keys invited) (Lobby.locals current) chosen {GameSettings.playerNames = Naming.unwrap (Name.wiredNaming (Lobby.seatNames current))} (Lobby.clock (Lobby.options current)) match Nothing) (fmap Lobby.linkNumber invited) watching Nothing
              -- A bot with no deck to play, or a table the variant refuses
              -- (Lobby.settings), keeps the lobby up.
              _ -> go' current {Lobby.ready = False} told
      -- The spectators as the game starts, those not connected yet still
      -- invited, everyone told the match-up as it now is and each spectator
      -- connected that it starts.
      watchingIn match current told = do
        Monad.void (tellPlaces current told)
        Foldable.for_ (Map.toList (Map.filter Lobby.connected (Lobby.spectators current))) (\(n, invite) -> started match current (Lobby.hostSees current) n (Lobby.sees invite))
        pure (Table.new (Lobby.nextLink current) (Lobby.spectators current))
      started match current = tellStart shell match (Lobby.seatNames current)
   in do
        need shell Loading.MkDecks
        need shell Loading.MkCards
        styles <- IORef.readIORef (opponent shell)
        chosenOptions <- IORef.readIORef (gameOptions shell)
        saved <- IORef.readIORef (yourName shell)
        running <- IORef.readIORef (tournament shell)
        heard' <- Foldable.foldlM heardBy (Lobby.withYourName saved . Lobby.withEvent running $ initial {Lobby.bots = styles, Lobby.options = chosenOptions}) said
        go'' heard' Map.empty pending

-- | An event with the deck chosen in this lobby yours (Lobby.entering), its
-- bots playing so, every deck read as it is now; none where a deck does not
-- read.
enter :: (Stack.HasCallStack) => Shell -> Lobby.Lobby -> (Difficulty.Difficulty, Persona.Persona) -> IO (Maybe Tournament.Tournament)
enter shell chooser styles = do
  key <- Key.fresh
  yours <- maybe (pure 0) (deckSize shell) (Lobby.mine chooser)
  drawn <- Lobby.botsDrawn key (fmap (>= Lobby.fewestDealt yours) . deckSize shell) chooser
  let entrant (name, deck) = fmap (\list -> Tournament.MkEntrant (fmap Name.text name) deck list [] Map.empty) <$> deckText shell deck
  entrants <- traverse entrant (fmap ((,) (Lobby.yourName chooser)) (Maybe.maybeToList (Lobby.mine chooser)) <> fmap (Bifunctor.first Just) drawn)
  pure (Tournament.new key Tournament.MkConstructed styles <$> (sequenceA entrants >>= \everyone -> everyone <$ Monad.guard (Foldable.length everyone == Tournament.size)))

-- | An event of this kind of this set's packs, the player called so and its
-- bots playing so, the player's packs opened, and every bot's to draft; where
-- that leads.
openPacks :: (Stack.HasCallStack) => Shell -> Maybe Name.Name -> Web.Tournament.Source -> Text.Text -> (Difficulty.Difficulty, Persona.Persona) -> IO Navigate.Next
openPacks shell you source set styles =
  withBoosters shell set $ \reg booster coloured named -> do
    key <- Key.fresh
    began <- Clock.getMonotonicTime
    let drafting = source == Web.Tournament.MkDraft
        (kind, count) = if drafting then (Tournament.MkDraft set, Draft.count) else (Tournament.MkSealed set, Sealed.count)
        packs i = if i == 0 || drafting then Sealed.opened count coloured booster key i else []
        entrant i name = Tournament.MkEntrant (Name.text <$> name) (Web.Tournament.called source named) Text.empty (packs i) Map.empty
        started = Tournament.new key kind styles (zipWith entrant [0 ..] (you : fmap Just (Lobby.botsNamedFor key you)))
        -- A pack for each card that may add one, and one for each of theirs.
        known = Either.fromRight Map.empty (Identity.runIdentity (Draft.known reg (Tournament.cards started)))
        extra = 2 * Draft.adders known (Tournament.cards started)
    changeEvent shell (const (Just (Tournament.stocked (Sealed.opened extra coloured booster key Tournament.size) started)))
    timed "Opened your packs" began
    pure Navigate.MkToBuilding

-- | Says on the console how long something took since then.
timed :: String -> Double -> IO ()
timed what began = Clock.getMonotonicTime >>= \ended -> Browser.logLine (Text.pack (what <> " in " <> show (ended - began) <> " s"))

-- | The registry, once it has loaded, or why it did not.
registryBuilt :: (Stack.HasCallStack) => Shell -> IO (Either Text.Text (Registry.Registry Identity.Identity))
registryBuilt shell = untilBuilt shell (loadingScreen shell) [Loading.MkCards, Loading.MkRules] (registry <$> IORef.readIORef (loaded shell))

-- | What this makes of the registry, once it has loaded; else a screen saying
-- why it did not.
withRegistry :: (Stack.HasCallStack) => Shell -> (Registry.Registry Identity.Identity -> IO Navigate.Next) -> IO Navigate.Next
withRegistry shell use = registryBuilt shell >>= either (notice shell . pure) use

-- | What this makes of the registry, the boosters of the set with this code,
-- their printings' colours (Sealed.colouring), and the set's name, once they
-- have loaded; else a screen saying why they did not.
withBoosters :: (Stack.HasCallStack) => Shell -> Text.Text -> (Registry.Registry Identity.Identity -> Booster.Type.Booster -> (PrintingIdentity.PrintingIdentity -> Set.Set Color.Color) -> Text.Text -> IO Navigate.Next) -> IO Navigate.Next
withBoosters shell set use = do
  built <- registryBuilt shell
  listed <- untilBuilt shell (loadingScreen shell) [Loading.MkDecks, Loading.MkBoosters] (boosterSets <$> IORef.readIORef (loaded shell))
  let ofSet sets = maybe (Left (Text.pack "No boosters of the set are here: " <> set)) Right (Foldable.find ((== set) . Web.Tournament.code . fst) sets)
  opened' <- either (pure . Left) (\(named, path) -> fmap ((,) named) <$> Boosters.load path) (listed >>= ofSet)
  case (,) <$> built <*> opened' of
    Left problem -> notice shell [problem]
    Right (reg, (named, booster)) -> case Identity.runIdentity (Sealed.colouring reg booster) of
      Left corpus -> notice shell [Text.pack (Exception.displayException corpus)]
      Right coloured -> use reg booster coloured (Web.Tournament.setName named)

-- | The event's next game, the deck of the bot to meet built first where it
-- is still to be; else where to go instead: the event's page where there is
-- none to play, or a card of it is missing.
nextRound :: (Stack.HasCallStack) => Shell -> IO (Either Navigate.Next Link.Dealt)
nextRound shell = do
  running <- IORef.readIORef (tournament shell)
  let dealt = maybe (Left Navigate.MkToEvents) Right . (>>= Web.Tournament.dealt)
  case running of
    Just event
      | Just set <- Tournament.setOf (Tournament.kind event),
        Just bot <- Tournament.unbuilt event -> do
          onwards <- withBoosters shell set $ \reg booster coloured _ -> do
            began <- Clock.getMonotonicTime
            -- A drafter's pool is its picks, which the event keeps.
            let picked = foldMap Tournament.packs (Tournament.entrantAt event bot)
                noted = foldMap Tournament.notes (Tournament.entrantAt event bot)
                packs = if Foldable.null picked then Sealed.opened Sealed.count coloured booster (Tournament.seed event) bot else picked
            case (,) <$> Identity.runIdentity (Sealed.missing reg event) <*> Identity.runIdentity (Sealed.built reg noted packs) of
              Left corpus -> notice shell [Text.pack (Exception.displayException corpus)]
              Right (_ : _, _) -> pure Navigate.MkToEvents
              Right ([], list) -> do
                changeEvent shell (fmap (Tournament.built packs list))
                timed "Built a bot's deck" began
                pure Navigate.MkToRound
          if onwards == Navigate.MkToRound then dealt <$> IORef.readIORef (tournament shell) else pure (Left onwards)
    _ -> pure (dealt running)

-- | The deck of the event in progress, still to build: its draft while under
-- way, a sealed pool's packs until the player goes on from them, then the
-- builder on it; where they lead. The event's page where none is, or a card of
-- it is missing.
building :: (Stack.HasCallStack) => Shell -> IO Navigate.Next
building shell = do
  running <- IORef.readIORef (tournament shell)
  case running >>= \event -> (,) event <$> Tournament.entrantAt event 0 of
    Just (event, you)
      | Just draft <- Tournament.draft event ->
          withRegistry shell $ \reg ->
            case (,) <$> Identity.runIdentity (Sealed.missing reg event) <*> Identity.runIdentity (Draft.known reg (Tournament.cards event)) of
              Left corpus -> notice shell [Text.pack (Exception.displayException corpus)]
              Right (_ : _, _) -> pure Navigate.MkToEvents
              Right ([], known) -> draftScreen shell (Drafting.new (Tournament.deck you) (fmap (Maybe.fromMaybe Text.empty . Tournament.called) (Tournament.entrants event)) (Map.mapMaybeWithKey (\identity _ -> Registry.rarityAt reg identity) known) known draft)
      | Maybe.isJust (Tournament.setOf (Tournament.kind event)),
        Tournament.building event ->
          withRegistry shell $ \reg ->
            let pooled = Identity.runIdentity . Limited.pool reg
                rarityOf = Registry.rarityAt reg
                cardsOf identity = either (const []) (fmap (\printing -> (Printing.card printing, rarityOf identity)) . Map.keys . fst) (pooled [identity])
                -- Only the pool and the basic lands are indexed: every card
                -- takes seconds.
                screen held list =
                  let lands = either (const []) Map.elems (Identity.runIdentity (Limited.basics reg))
                      entries = Maybe.mapMaybe (CardIndex.entryOf . Printing.card) (Map.keys held <> lands)
                      each = Map.elems (Map.fromList (fmap (\e -> (CardIndex.name e, e)) entries))
                   in Builder.withIndex (Seq.fromList each) (Builder.forEvent (Tournament.deck you) (Builder.raritiesOf rarityOf (Map.keys held)) list (Builder.new []))
                unbegun = Sealed.unbegun reg (Tournament.notes you)
             in case pooled (Foldable.concat (Tournament.packs you)) of
                  Left corpus -> notice shell [Text.pack (Exception.displayException corpus)]
                  Right (_, _ : _) -> pure Navigate.MkToEvents
                  Right (held, [])
                    | Text.null (Tournament.list you), Tournament.MkDraft _ <- Tournament.kind event -> deckBuilder shell (screen held (unbegun held)) Navigate.MkToEvents
                    | Text.null (Tournament.list you) -> do
                        onwards <- packsScreen shell (Packs.MkPacks (Tournament.deck you) (fmap (Foldable.concatMap cardsOf) (Tournament.packs you)) 0)
                        if onwards == Navigate.MkToBuilding
                          then do
                            changeEvent shell (fmap (Tournament.rebuilt (unbegun held)))
                            deckBuilder shell (screen held (unbegun held)) Navigate.MkToEvents
                          else pure onwards
                    | otherwise -> deckBuilder shell (screen held (Tournament.list you)) Navigate.MkToEvents
    _ -> pure Navigate.MkToEvents

-- | The draft, the event keeping it after each pick, until it is over, which
-- leads on to building, or the player goes elsewhere.
draftScreen :: (Stack.HasCallStack) => Shell -> Drafting.Drafting -> IO Navigate.Next
draftScreen shell shown = do
  Browser.display (page shell) (framed Bar.MkPlay (fmap Screen.MkDrafting (Drafting.view shown)))
  woke <- await shell
  case woke of
    MkTapped (Screen.MkNav section) _ -> pure (Navigate.sectionNext section)
    MkTapped (Screen.MkDrafting Drafting.MkBack) _ -> pure Navigate.MkToEvents
    MkTapped (Screen.MkDrafting event) _ -> do
      let after = Drafting.update event shown
          now = Drafting.draft after
      Monad.when (now /= Drafting.draft shown) $ changeEvent shell (fmap (Tournament.drafted now))
      if Draft.over now then pure Navigate.MkToBuilding else draftScreen shell after
    _ -> draftScreen shell shown

-- | The packs opened, one at a time, until the player goes on to build with
-- them, or elsewhere.
packsScreen :: (Stack.HasCallStack) => Shell -> Packs.Packs -> IO Navigate.Next
packsScreen shell shown = do
  Browser.display (page shell) (framed Bar.MkPlay (fmap Screen.MkPacks (Packs.view shown)))
  woke <- await shell
  case woke of
    MkTapped (Screen.MkNav section) _ -> pure (Navigate.sectionNext section)
    MkTapped (Screen.MkPacks event) _ -> case event of
      Packs.MkBuild -> pure Navigate.MkToBuilding
      Packs.MkBack -> pure Navigate.MkToEvents
      _ -> packsScreen shell (Packs.update event shown)
    _ -> packsScreen shell shown

-- | Tells the browser over this link that a game between seats named so
-- starts, one of this match, if any, seen from there, and what the host
-- watching from no seat sees.
tellStart :: Shell -> Maybe Series.Series -> [Maybe Name.Name] -> Maybe Viewpoint.Viewpoint -> Int -> Viewpoint.Viewpoint -> IO ()
tellStart shell match names host n viewpoint = Link.send (Browser.channel (page shell) n) (Link.MkStart viewpoint (Link.opening (Name.wiredNaming names) (foldMap (pure . Change.MkHostSees) host) (PlayerView.Engine.viewerOf viewpoint)) match)

-- | The lobby with this invitee's invite made afresh, a new link made for it
-- under its number, saying why.
reinvite :: Lobby.Invitee -> Text.Text -> Lobby.Lobby -> IO Lobby.Lobby
reinvite i problem current = case Lobby.inviteOf i current of
  Nothing -> pure current
  Just invite -> do
    Browser.linkHost (Lobby.linkNumber invite) (Lobby.inviteStage current i)
    pure (Lobby.linked i (Lobby.renewed problem) current)

-- | Why an invited slot was made afresh once its channel closed.
connectionClosed :: Text.Text
connectionClosed = Text.pack "The connection closed: send them the new link."

-- | Each deck's name and its list's text.
listsOf :: NonEmpty.NonEmpty (Text.Text, FilePath) -> IO (NonEmpty.NonEmpty (Text.Text, Text.Text))
listsOf = traverse (\(name, path) -> (,) name . Encoding.Extra.decodeUtf8Lenient <$> ByteString.readFile path)

-- | The browser once its pasted deck list is imported under the name
-- typed, and the deck's name once saved: checked (Command.check) once the
-- registry is built, `showing` the panel "Checking" meanwhile, then saved
-- (rememberSaved); else the panel says why not.
importDeck :: (Stack.HasCallStack) => Shell -> (DeckBrowser.DeckBrowser -> IO ()) -> DeckBrowser.DeckBrowser -> IO (DeckBrowser.DeckBrowser, Maybe Text.Text)
importDeck shell showing current = case DeckBrowser.importing current of
  Nothing -> pure (current, Nothing)
  Just panel ->
    let contents = DeckBrowser.importText panel
        refuse problems = (current {DeckBrowser.importing = Just panel {DeckBrowser.importProblems = problems, DeckBrowser.checking = False}}, Nothing)
     in case DeckBrowser.nameProblems (DeckBrowser.decks current) (DeckBrowser.importName panel) of
          problems@(_ : _) -> pure (refuse problems)
          [] -> do
            showing current {DeckBrowser.importing = Just panel {DeckBrowser.checking = True, DeckBrowser.importProblems = []}}
            built <- untilBuilt shell quiet [Loading.MkDecks, Loading.MkCards, Loading.MkRules] (registry <$> IORef.readIORef (loaded shell))
            -- The name again, against the saved decks read meanwhile.
            listed <- IORef.readIORef (loaded shell)
            let named = DeckBrowser.nameProblems (Seq.fromList (foldMap Map.keys (deckFiles listed))) (DeckBrowser.importName panel)
            problems <- case built of
              Left problem -> pure [problem]
              Right reg
                | Maybe.isNothing (deckFiles listed) -> pure [Text.pack "The decks did not load: reload to try again."]
                | Foldable.null named -> Command.check Browser.dataRoot reg contents
                | otherwise -> pure named
            case problems of
              _ : _ -> pure (refuse problems)
              [] -> do
                let name = DeckBrowser.savedPrefix <> DeckBrowser.slugOf (DeckBrowser.importName panel)
                rememberSaved shell name (DeckBrowser.importName panel) contents
                now <- IORef.readIORef (loaded shell)
                pure (DeckBrowser.withDecks (Seq.fromList (foldMap Map.keys (deckFiles now))) (formats now) (titles now) current, Just name)

-- | Saves a deck list as this saved deck, over any of that name, headed by
-- the name typed for it (DeckList.withName): written to the deck root and the
-- page (Browser.saveDeck), listed under the format and name it gives, and
-- queued to be read and checked afresh.
rememberSaved :: Shell -> Text.Text -> Text.Text -> Text.Text -> IO ()
rememberSaved shell name typed listed = do
  let contents = DeckList.withName typed listed
  let deckRoot = Decks.rootIn Browser.dataRoot
  let path = deckRoot <> "/" <> Text.unpack name <> ".txt"
  Browser.saveDeck (Text.drop (Text.length DeckBrowser.savedPrefix) name) contents
  IORef.modifyIORef' (loaded shell) $ \l ->
    l
      { deckFiles = fmap (Map.insert name path) (deckFiles l),
        formats = Map.alter (const (DeckList.formatOf contents)) name (formats l),
        titles = Map.alter (const (DeckList.nameOf contents)) name (titles l),
        palette = Map.delete name (palette l),
        deckCurves = Map.delete name (deckCurves l),
        deckSizes = Map.delete name (deckSizes l),
        unread = (name, path) : filter ((/= name) . fst) (unread l),
        illegal = Map.delete name (illegal l),
        legalIn = Map.delete name (legalIn l),
        unchecked = (name, path) : filter ((/= name) . fst) (unchecked l)
      }

-- | Deletes this saved deck from the page (Browser.forgetDeck) and from all
-- that was read of it.
forgetSaved :: Shell -> Text.Text -> IO ()
forgetSaved shell name = do
  Browser.forgetDeck (Text.drop (Text.length DeckBrowser.savedPrefix) name)
  IORef.modifyIORef' (yourDeck shell) (Monad.mfilter (/= name))
  IORef.modifyIORef' (loaded shell) $ \l -> l {deckFiles = fmap (Map.delete name) (deckFiles l), formats = Map.delete name (formats l), titles = Map.delete name (titles l), palette = Map.delete name (palette l), deckCurves = Map.delete name (deckCurves l), deckSizes = Map.delete name (deckSizes l), unread = filter ((/= name) . fst) (unread l), illegal = Map.delete name (illegal l), legalIn = Map.delete name (legalIn l), unchecked = filter ((/= name) . fst) (unchecked l)}

-- | A deck's list, as its file holds it, if the deck is held.
deckText :: Shell -> Text.Text -> IO (Maybe Text.Text)
deckText shell name = do
  files <- Maybe.fromMaybe Map.empty . deckFiles <$> IORef.readIORef (loaded shell)
  traverse (fmap Encoding.Extra.decodeUtf8Lenient . ByteString.readFile) (Map.lookup name files)

-- | The lobby with what has loaded since: the decks once read, and what
-- is read of them (catalogued), the lists of the decks chosen among it.
refreshed :: Shell -> Lobby.Lobby -> IO Lobby.Lobby
refreshed shell shown = do
  now <- IORef.readIORef (loaded shell)
  let withDecks = case deckFiles now of
        Just files | DeckBrowser.reading (Lobby.browser shown) -> Lobby.withDecks (Seq.fromList (Map.keys files)) (formats now) (titles now) shown
        _ -> shown
  browsed <- catalogued shell (Maybe.catMaybes (Lobby.mine withDecks : Lobby.mine (Lobby.choosingDecks withDecks) : Lobby.theirs withDecks)) (Lobby.browser withDecks)
  pure withDecks {Lobby.browser = browsed}

-- | The lobby with what an event waits on: the sets whose boosters may be
-- opened, asked for once their list is shown, and the cards of the one in
-- progress that this build has none of, once the registry is built.
eventRefreshed :: Shell -> Lobby.Lobby -> IO Lobby.Lobby
eventRefreshed shell shown = do
  let screen = Lobby.tournament shown
  before <- IORef.readIORef (loaded shell)
  Monad.when (Lobby.eventful shown && Web.Tournament.listing screen && Foldable.notElem Loading.MkBoosters (Loading.wanted (loading before))) $ need shell Loading.MkBoosters
  now <- IORef.readIORef (loaded shell)
  let sets = case boosterSets now of
        Just listed -> Just (Right (fmap fst listed))
        Nothing -> Left <$> Foldable.asum (fmap (\wanted -> Loading.problemFor wanted (loading now)) [Loading.MkBoosters, Loading.MkDecks])
      lost = do
        event <- Web.Tournament.running screen
        reg <- registry now
        either (const Nothing) (Just . fmap (\(PrintingIdentity.MkPrintingIdentity set number) -> set <> Text.singleton ' ' <> number)) (Identity.runIdentity (Sealed.missing reg event))
  pure shown {Lobby.tournament = screen {Web.Tournament.sets = sets, Web.Tournament.missing = Monad.mplus (Web.Tournament.missing screen) lost}}

-- | A deck browser with what has loaded since: why the decks did not load,
-- their colours, legality, sizes and curves so far, and the lists of the
-- decks `wanted` not yet previewed, once the cards are read.
catalogued :: Shell -> [Text.Text] -> DeckBrowser.DeckBrowser -> IO DeckBrowser.DeckBrowser
catalogued shell wanted browsed = do
  now <- IORef.readIORef (loaded shell)
  games <- IORef.readIORef (finished shell)
  read' <- case (cards now, deckFiles now) of
    (Just byFile, Just files) -> do
      let root = Registry.rootIn Browser.dataRoot
      Traversable.for (filter (\name -> Map.notMember name (DeckBrowser.previews browsed)) wanted) $ \name -> do
        contents <- maybe (pure Text.empty) (fmap Encoding.Extra.decodeUtf8Lenient . ByteString.readFile) (Map.lookup name files)
        pure
          ( name,
            do
              (section, n, card) <- Lobby.sectioned contents
              let line = Lobby.lineOf root byFile n card
              pure (if section == DeckList.Main then line else line {DeckBrowser.kind = DeckBrowser.MkBeside section})
          )
    _ -> pure []
  pure
    browsed
      { DeckBrowser.problem = Loading.problemFor Loading.MkDecks (loading now),
        DeckBrowser.palette = palette now,
        DeckBrowser.illegal = illegal now,
        DeckBrowser.legalIn = legalIn now,
        DeckBrowser.sizes = deckSizes now,
        DeckBrowser.curves = deckCurves now,
        DeckBrowser.previews = Map.union (DeckBrowser.previews browsed) (Map.fromList read'),
        DeckBrowser.releases = releases now,
        DeckBrowser.played = History.lastPlayed games
      }

-- | A deck list's colours, of the cards read so far (Lobby.deckColours).
listColours :: Shell -> IO (Text.Text -> Set.Set Color.Color)
listColours shell = do
  now <- IORef.readIORef (loaded shell)
  let root = Registry.rootIn Browser.dataRoot
  pure (maybe (const Set.empty) (Lobby.deckColours . Lobby.colourIn root) (cards now))

-- | A deck's colours by its name in this browser, and a deck list's own
-- (listColours).
deckColouring :: Shell -> IO (Text.Text -> Set.Set Color.Color, Text.Text -> Set.Set Color.Color)
deckColouring shell = do
  palette' <- palette <$> IORef.readIORef (loaded shell)
  listed <- listColours shell
  pure (\name -> Map.findWithDefault Set.empty name palette', listed)

-- | The Decks screen, this deck selected if any, until it leads elsewhere,
-- filling in as the decks and cards arrive, the selected deck's list read
-- for its detail: a deck imported, renamed, duplicated or deleted here is
-- saved or forgotten as the builder's are (rememberSaved, forgetSaved).
decksScreen :: (Stack.HasCallStack) => Shell -> Maybe Text.Text -> IO Navigate.Next
decksScreen shell chosen =
  let display screen = Browser.display (page shell) (framed Bar.MkDecks (fmap Screen.MkDecks (Web.Decks.view screen)))
      go shown = do
        current <- refreshedDecks shown
        display current
        woke <- await shell
        now' <- IORef.readIORef (loaded shell)
        let unread' = Text.pack "The decks did not load: reload to try again."
        case woke of
          MkTapped (Screen.MkNav section) _
            | section /= Bar.MkDecks -> pure (Navigate.sectionNext section)
          MkTapped (Screen.MkDecks event) value -> case event of
            Web.Decks.MkNewDeck -> pure (Navigate.MkToBuilder Nothing (Navigate.MkToDecks (Web.Decks.selected current)))
            Web.Decks.MkEdit name -> pure (Navigate.MkToBuilder (Just name) (Navigate.MkToDecks (Just name)))
            Web.Decks.MkPlay name -> pure (Navigate.MkToLobby (Just name))
            Web.Decks.MkSubmitRename -> case Web.Decks.renameTarget current of
              Left problems -> go (Web.Decks.refused problems current)
              Right _ | Maybe.isNothing (deckFiles now') -> go (Web.Decks.refused [unread'] current)
              Right (old, renamed) -> do
                let typed = maybe Text.empty fst (Web.Decks.renaming current)
                read' <- deckText shell old
                case read' of
                  Nothing -> go (Web.Decks.refused [Text.pack "That deck could not be read."] current)
                  -- The same file, its name as typed.
                  Just contents
                    | old == renamed -> do
                        rememberSaved shell old typed contents
                        go (Web.Decks.update Web.Decks.MkCancelRename Text.empty current)
                    | otherwise -> do
                        rememberSaved shell renamed typed contents
                        forgetSaved shell old
                        go (Web.Decks.savedAs renamed (Web.Decks.deleted old current))
            Web.Decks.MkDuplicate name
              | DeckBrowser.isSaved name,
                Just files <- deckFiles now' -> do
                  read' <- deckText shell name
                  case read' of
                    Nothing -> go current
                    Just contents -> do
                      let copy = Web.Decks.copyName (Seq.fromList (Map.keys files)) name
                      rememberSaved shell copy (Web.Decks.copyTitle (DeckBrowser.titles (Web.Decks.browser current)) name copy) contents
                      go (Web.Decks.savedAs copy current)
            Web.Decks.MkBrowse DeckBrowser.MkSubmitImport -> do
              (browsed, done) <- importDeck shell (\shown' -> display current {Web.Decks.browser = shown'}) (Web.Decks.browser current)
              go (maybe id Web.Decks.savedAs done current {Web.Decks.browser = browsed})
            Web.Decks.MkBrowse (DeckBrowser.MkDelete name) | DeckBrowser.isSaved name -> do
              forgetSaved shell name
              go (Web.Decks.deleted name current)
            Web.Decks.MkBrowse (DeckBrowser.MkExport name) -> do
              contents <- Maybe.fromMaybe Text.empty <$> deckText shell name
              go (Web.Decks.browsed (\b -> b {DeckBrowser.exporting = Just (name, contents)}) current)
            _ -> go (Web.Decks.update event value current)
          _ -> go current
      -- The decks as read so far, and what is read of them.
      refreshedDecks shown = do
        now <- IORef.readIORef (loaded shell)
        let withDecks = maybe shown (\files -> Web.Decks.withDecks (Seq.fromList (Map.keys files)) (formats now) (titles now) shown) (deckFiles now)
        browsed <- catalogued shell (Maybe.maybeToList (Web.Decks.selected withDecks)) (Web.Decks.browser withDecks)
        pure withDecks {Web.Decks.browser = browsed}
   in do
        need shell Loading.MkDecks
        need shell Loading.MkCards
        go (Web.Decks.new chosen)

-- | The deck builder until it leads back where `back` says, or elsewhere
-- from the top bar, on this deck if any (a saved one to save over, any
-- other as a copy).
builder :: (Stack.HasCallStack) => Shell -> Maybe Text.Text -> Navigate.Next -> IO Navigate.Next
builder shell deck back = do
  files <- Maybe.fromMaybe Map.empty <$> decksRead shell
  listed <- IORef.readIORef (loaded shell)
  initial <- case deck >>= \name -> (,) name <$> Map.lookup name files of
    Just (name, path) -> do
      contents <- Encoding.Extra.decodeUtf8Lenient <$> ByteString.readFile path
      pure (Builder.open (if DeckBrowser.isSaved name then Just name else Nothing) (snd (DeckBrowser.describe (titles listed) name)) contents (Builder.new []))
    Nothing ->
      pure
        (Builder.new [])
          { Builder.notices = Monad.guard (Maybe.isJust deck) *> [Text.pack "That deck could not be opened, so this is a new one."]
          }
  deckBuilder shell initial back

-- | The builder, from this one until it leads back where `back` says, or
-- elsewhere from the top bar: its cards indexed as they load, its list checked
-- after each change once the registry is built, and saved as a lobby deck.
-- Leaving with changes unsaved asks first; an event's deck is kept with the
-- event at each change instead, until it enters.
deckBuilder :: (Stack.HasCallStack) => Shell -> Builder.Builder -> Navigate.Next -> IO Navigate.Next
deckBuilder shell initial back =
  let -- The builder, and where leaving it leads.
      go shown leaving = do
        now <- IORef.readIORef (loaded shell)
        named <- if Foldable.null (Builder.formats shown) then Legality.builtFormats Browser.dataRoot else pure (Builder.formats shown)
        least <- maybe (fmap (fmap (\(n, counted, _) -> (n, counted))) (Legality.sizesFor Browser.dataRoot (Builder.format shown))) (pure . Just) (Builder.least shown)
        let indexed = if Maybe.isNothing (Builder.index shown) then maybe id Builder.withIndex (cardIndex now) shown else shown
            filled = indexed {Builder.formats = named, Builder.least = least, Builder.sets = Builder.setsNamed (releases now) (Map.keys (setLists now)), Builder.loadProblem = Loading.problem (loading now)}
            -- Checked again whenever the list it saves would change.
            key = Builder.listText filled
        Monad.when (Maybe.isJust (Builder.event filled)) $ do
          before <- (>>= \event -> Tournament.entrantAt event 0) <$> IORef.readIORef (tournament shell)
          Monad.when (fmap Tournament.list before /= Just key) $ changeEvent shell (fmap (Tournament.rebuilt key))
        -- Taps waiting go first: the list is checked once they are done.
        waiting <- Browser.pending (page shell)
        current <- case registry now of
          Just reg
            | not waiting,
              Builder.checkedAt filled /= Just key,
              Loading.ready Loading.MkRules (loading now) -> do
                (found, cards') <- deckProblems shell reg key
                pure (Builder.checked found cards' filled)
          _ -> pure filled
        Browser.display (page shell) (framed (if Maybe.isJust (Builder.event current) then Bar.MkPlay else Bar.MkDecks) (fmap Screen.MkBuilder (Builder.view current)))
        woke <- await shell
        let -- Leaves for `next`, asking first while changes are unsaved.
            leave next
              | Builder.dirty current = go (Builder.update Builder.MkBack Text.empty current) next
              | otherwise = pure (Navigate.returnTo current next)
        case woke of
          MkTapped (Screen.MkNav section) _ -> leave (Navigate.sectionNext section)
          MkTapped (Screen.MkBuilder event) value -> case event of
            Builder.MkBack -> leave back
            -- Where it leads as the builder now stands: a save since the
            -- question was asked selects the deck saved.
            Builder.MkLeave -> pure (Navigate.returnTo current leaving)
            Builder.MkEnter
              | Foldable.null (Builder.refusals current) -> Navigate.MkToEvents <$ changeEvent shell (fmap Tournament.entered)
            Builder.MkSave -> do
              saved' <- saveBuilt shell current
              go saved' leaving
            Builder.MkFormat -> go (Builder.update event value current) {Builder.least = Nothing} leaving
            Builder.MkPoolChoice
              | Just code <- Text.stripPrefix (Text.pack "set:") value -> do
                  listed <- setCards shell code
                  go (either (\problem -> current {Builder.poolProblems = [problem]}) (\names -> Builder.setPool code names current) listed) leaving
            _ -> go (Builder.update event value current) leaving
          _ -> go current leaving
   in do
        need shell Loading.MkDecks
        need shell Loading.MkCards
        (if Maybe.isNothing (Builder.index initial) then awaitingIndex shell else id) (go initial back)

-- | The cards a set's list names, by the set's code, or why they were not
-- read.
setCards :: Shell -> Text.Text -> IO (Either Text.Text [CardName.CardName])
setCards shell code = do
  listed <- setLists <$> IORef.readIORef (loaded shell)
  read' <- traverse (Exception.try . ByteString.readFile) (Map.lookup code listed)
  pure $ case read' of
    Just (Right bytes) -> Right (fmap snd (Lobby.entries (Encoding.Extra.decodeUtf8Lenient bytes)))
    Just (Left problem) -> Left (Text.pack ("The set's cards did not load: " <> Exception.displayException (problem :: Exception.IOException)))
    Nothing -> Left (Text.pack "No such set: " <> code)

-- | The Cards screen, on the card of this name if any, until the top bar
-- leads elsewhere, the cards indexed as they load, the address bar naming
-- the card read in place, so Back leaves the screen.
cardsScreen :: (Stack.HasCallStack) => Shell -> Maybe Text.Text -> IO Navigate.Next
cardsScreen shell chosen =
  let go shown = do
        now <- IORef.readIORef (loaded shell)
        let indexed = if Maybe.isNothing (Web.Cards.index shown) then maybe id Web.Cards.withIndex (cardIndex now) shown else shown
            current = indexed {Web.Cards.sets = Builder.setsNamed (releases now) (Map.keys (setLists now)), Web.Cards.loadProblem = Loading.problem (loading now)}
        Browser.display (page shell) (framed Bar.MkCards (fmap Screen.MkCards (Web.Cards.view current)))
        woke <- await shell
        case woke of
          MkTapped (Screen.MkNav section) _
            | section /= Bar.MkCards -> pure (Navigate.sectionNext section)
          MkTapped (Screen.MkCards Web.Cards.MkSet) code
            | not (Text.null code) -> setCards shell code >>= \listed -> go (Web.Cards.ofSet code listed current)
          MkTapped (Screen.MkCards event) value -> do
            let next = Web.Cards.update event value current
            Monad.when (Web.Cards.reading next /= Web.Cards.reading current) $
              Browser.locate Browser.MkReplace (Route.render (Navigate.routeOf (Navigate.MkToCards (Web.Cards.reading next))))
            go next
          _ -> go current
   in do
        need shell Loading.MkCards
        need shell Loading.MkDecks
        awaitingIndex shell (go (Web.Cards.new chosen))

-- | Runs a screen that searches the cards, their index built ahead of the
-- decks' colours and the registry until the screen is left.
awaitingIndex :: Shell -> IO a -> IO a
awaitingIndex shell screen = do
  IORef.modifyIORef' (loaded shell) $ \l -> l {indexWanted = True, indexWaited = True}
  left <- screen
  IORef.modifyIORef' (loaded shell) $ \l -> l {indexWaited = False}
  pure left

-- | The builder once its deck is saved under the name it was saved as, or
-- the name typed (Builder.saveTarget), as rememberSaved saves it; refused
-- while the saved decks it may clash with are unread.
saveBuilt :: Shell -> Builder.Builder -> IO Builder.Builder
saveBuilt shell built = do
  listed <- IORef.readIORef (loaded shell)
  case maybe (Left [Text.pack "The decks did not load: reload to try again."]) (\files -> Builder.saveTarget (Seq.fromList (Map.keys files)) built) (deckFiles listed) of
    Left problems -> pure built {Builder.saveProblems = problems}
    Right name -> do
      -- A name left blank keeps the one the deck had.
      let typed = if Text.null (Text.strip (Builder.saveName built)) then snd (DeckBrowser.describe (titles listed) name) else Builder.saveName built
      rememberSaved shell name typed (Builder.listText built)
      pure (Builder.saved name built)

-- | Why a deck list breaks the format its header names, as lines, and the
-- cards those lines are about (Legality.namedCard). No card pool is given:
-- a pooled list writes its pool's other cards as its sideboard (CR 100.4b),
-- so the pool is the list's own, and the builder caps each card at it.
deckProblems :: Shell -> Registry.Registry Identity.Identity -> Text.Text -> IO ([Text.Text], Set.Set CardName.CardName)
deckProblems shell reg contents = do
  (lines', violations) <- deckViolations shell reg Nothing contents
  pure (lines' <> fmap Legality.explain violations, Set.fromList (Maybe.mapMaybe Legality.namedCard violations))

-- | 'deckProblems' with the violations unexplained: the list's own problems,
-- then those. `asked` is the format checked, if not the one the list names.
deckViolations :: Shell -> Registry.Registry Identity.Identity -> Maybe Text.Text -> Text.Text -> IO ([Text.Text], [Violation.Violation])
deckViolations shell reg asked contents = case Command.loadText reg "deck" contents of
  Left problems -> pure (fmap (Command.unlabelled "deck") problems, [])
  Right listed -> do
    table <- tableOf shell
    let lookUp = either (const . pure . Left) (Legality.namedIn Browser.dataRoot) table
    (_, lines', violations) <- Legality.assess lookUp GameSettings.plain asked Nothing listed
    pure (lines', violations)

-- | Each built format's check, loaded at the first ask and kept: none where
-- the legality table did not load, and none for a format that did not.
checksOf :: Shell -> IO [(Text.Text, Legality.Checker)]
checksOf shell = do
  kept <- builtChecks <$> IORef.readIORef (loaded shell)
  case kept of
    Just checks -> pure checks
    Nothing -> do
      table <- tableOf shell
      checks <- case table of
        Left _ -> pure []
        Right t -> Legality.builtChecks Browser.dataRoot t
      IORef.modifyIORef' (loaded shell) $ \l -> l {builtChecks = Just checks}
      pure checks

-- | The legality table, loaded at the first ask and kept.
tableOf :: Shell -> IO (Either Text.Text LegalityTable.LegalityTable)
tableOf shell = do
  kept <- legalityTable <$> IORef.readIORef (loaded shell)
  case kept of
    Just t -> pure t
    Nothing -> do
      t <- Right <$> Legality.loadBundle (Legality.bundlePath Browser.dataRoot)
      IORef.modifyIORef' (loaded shell) $ \l -> l {legalityTable = Just t}
      pure t

-- | Your name kept, and the page told it for later visits where it changed.
keepName :: Shell -> Maybe Name.Name -> IO ()
keepName shell name = do
  kept <- IORef.readIORef (yourName shell)
  Monad.unless (kept == name) $ do
    IORef.writeIORef (yourName shell) name
    Browser.keepName (maybe Text.empty Name.text name)

-- | One of these decks at random.
randomOf :: (Stack.HasCallStack) => Seq.Seq Text.Text -> IO (Maybe Text.Text)
randomOf among = (\x -> Seq.lookup x among) <$> randomBelow (Seq.length among)

-- | A number from zero to one less than this, at random; zero for none.
randomBelow :: (Stack.HasCallStack) => Int -> IO Int
randomBelow n = do
  key <- Key.fresh
  let roll = Foldable.foldr (\w acc -> acc * 4294967296 + toInteger w) 0 (Key.unwrap key)
  pure (Maybe.fromMaybe 0 (Integer.toInt (mod roll (toInteger (max 1 n)))))

-- | The seats' lists as Start deals them (Lobby.planarDealt,
-- Lobby.schemeDealt), each planar deck shuffled at random from the pool's
-- planes and phenomena, and the archenemy's scheme deck from its schemes.
sideDealtFor :: (Stack.HasCallStack) => Shell -> Lobby.Lobby -> NonEmpty.NonEmpty (Text.Text, Text.Text) -> IO (Either Text.Text (NonEmpty.NonEmpty (Text.Text, Text.Text)))
sideDealtFor shell current seats = do
  parsed <- Either.rights . foldMap LazyMap.elems . cards <$> IORef.readIORef (loaded shell)
  planar <- Lobby.planarDealt (Lobby.shuffledBy randomBelow) (Lobby.options current) (Maybe.mapMaybe Lobby.planarCardOf parsed) seats
  either (pure . Left) (Lobby.schemeDealt (Lobby.shuffledBy randomBelow) (Lobby.options current) (Maybe.mapMaybe Lobby.schemeCardOf parsed)) planar

-- | Each bot's deck, a bot left to a random one dealt from its
-- 'Lobby.opponents' holding at least 'Lobby.fewestDealt' cards against
-- the 'Lobby.leading' one, itself dealt at random where none is chosen.
dealtFor :: (Stack.HasCallStack) => Shell -> Lobby.Lobby -> IO [Maybe Text.Text]
dealtFor shell current = do
  -- The first bot's, drawn first where the host watches and none is chosen.
  let first = Foldable.find (\i -> Map.notMember i (Lobby.invites current)) [0 .. Foldable.length (Lobby.theirs current) - 1]
  drawn <- if Maybe.isJust (Lobby.leading current) then pure Nothing else randomOf (Seq.filter Lobby.playable (Lobby.decks current))
  let against = current {Lobby.theirs = fmap (\(i, held) -> if Just i == first then Foldable.asum [held, drawn] else held) (zip [0 ..] (Lobby.theirs current))}
  yours <- maybe (pure 0) (deckSize shell) (Lobby.leading against >>= Lobby.chosen against)
  let keeps name = (>= Lobby.fewestDealt yours) <$> deckSize shell name
  traverse (maybe (Lobby.dealt randomOf keeps (Lobby.opponents against)) (pure . Just)) (Lobby.theirs against)

-- | How many cards a deck's main deck holds: as read so far, else read now;
-- none for a deck with no file.
deckSize :: Shell -> Text.Text -> IO Natural.Type.Natural
deckSize shell name = do
  known <- Map.lookup name . deckSizes <$> IORef.readIORef (loaded shell)
  case known of
    Just size -> pure size
    Nothing -> maybe 0 Lobby.mainCount <$> deckText shell name

-- | The deck files, once read; nothing if the decks failed to load.
decksRead :: (Stack.HasCallStack) => Shell -> IO (Maybe (Map.Map Text.Text FilePath))
decksRead shell = either (const Nothing) Just <$> untilBuilt shell quiet [Loading.MkDecks] (deckFiles <$> IORef.readIORef (loaded shell))

-- | Waits, loading meanwhile, until the value is built, taps waiting,
-- showing each change in what has loaded as `waiting` says; or why one of
-- the needs it is built from did not load.
untilBuilt :: (Stack.HasCallStack) => Shell -> (Loading.Loading -> IO ()) -> [Loading.Need] -> IO (Maybe a) -> IO (Either Text.Text a)
untilBuilt shell waiting needs built = do
  Foldable.traverse_ (need shell) needs
  let go before = do
        done <- built
        now <- loading <$> IORef.readIORef (loaded shell)
        case done of
          Just a -> pure (Right a)
          Nothing
            | problem : _ <- Maybe.mapMaybe (\x -> Loading.problemFor x now) needs -> pure (Left problem)
            | otherwise -> do
                Monad.when (before /= Just now) (waiting now)
                progressed <- awaitWork shell
                Monad.unless progressed (Browser.idle (page shell))
                go (Just now)
  go Nothing

-- | Nothing shown while waiting (untilBuilt): the screen already says so.
quiet :: Loading.Loading -> IO ()
quiet = const (pure ())

-- | The loading screen shown while waiting (untilBuilt).
loadingScreen :: Shell -> Loading.Loading -> IO ()
loadingScreen shell = Browser.display (page shell) . Loading.view

-- | The game `dealt`, until it is over, then where it leads: each bot's slot in
-- `invited` played from another browser over the link of its number, `watching`
-- its spectators by link number, or that game picked up where `resuming`
-- stopped. Kept until it is over (Link.saved), for a reload to pick up, every
-- guest then asked to rejoin (rejoin). A Rematch with guests goes back to the
-- lobby on their open channels (Lobby.rematch); an undecided match leads to its
-- next game.
play :: (Stack.HasCallStack) => Shell -> Link.Dealt -> Map.Map Int Int -> Table.Table -> Maybe Link.Saved -> IO Navigate.Next
play shell dealt invited watching resuming = do
  let seats = Link.seats dealt
      host = Link.watching dealt
      here = Link.locals dealt
      clock = Link.clock dealt
      starting = Browser.display (page shell) (if Maybe.isJust resuming then message ["Picking the game up where it stopped\x2026"] else Hotseat.starting seats)
  starting
  built <- registryBuilt shell
  -- A rejoining guest is told the match-up played, every bot's deck drawn.
  let shown = placesOf shell dealt invited
      hosted = maybe (Link.MkPlaying (PlayerId.MkPlayerId 0)) Link.MkWatching host
      locals = Map.mapKeys (Lobby.seatOf host) here
      begun = seatingOf dealt invited
      entered = Maybe.isJust (Link.inRound dealt)
  guests <- guestsOver shell begun shown (Link.series dealt) watching (Maybe.isJust resuming) host
  let stopped = stoppedFor guests
  case built of
    Left problem -> stopped [problem] >> notice shell [problem]
    Right reg -> do
      -- Again, should the loading screen have replaced it meanwhile.
      starting
      chosen <- IORef.newIORef Navigate.MkToHome
      running <- Monad.mfilter (const entered) <$> IORef.readIORef (tournament shell)
      -- An event's games are dealt from its seed.
      seed <- case (resuming, Tournament.dealing <$> running) of
        (Just game, _) -> pure (Link.seed game)
        (Nothing, Just (key, after)) -> key <$ changeEvent shell (const (Just after))
        (Nothing, Nothing) -> Key.fresh
      -- A game picked up plays its bots as it was kept, and the lobby a
      -- Rematch leads to offers that.
      Monad.unless entered . Foldable.for_ resuming $ \game -> IORef.writeIORef (opponent shell) (Link.bots game)
      -- An event's bots play as it has them, whatever the lobby's do.
      bots <- case (resuming, running) of
        (Nothing, Just entered') -> pure (Map.singleton 0 (Tournament.bots entered'))
        (Just game, _) | entered -> pure (Link.bots game)
        _ -> IORef.readIORef (opponent shell)
      Monad.when (Maybe.isNothing resuming) . Browser.keepGame $ Link.saved (Browser.build (page shell)) (Link.MkSaved seed (Link.MkLobby dealt) bots [] Nothing)
      parsed <- foldMap LazyMap.elems . cards <$> IORef.readIORef (loaded shell)
      ended <-
        hearingSpectators shell guests $
          Hotseat.game
            (page shell)
            reg
            parsed
            (tableOf shell)
            (level shell)
            bots
            (Hotseat.MkDealt (Link.series dealt) (Link.settings dealt) (fmap (Bifunctor.first Text.unpack) seats))
            clock
            hosted
            Set.empty
            (elsewhere guests)
            locals
            seed
            (foldMap Link.steps resuming)
            (resuming >>= Link.running)
            (\step clocks -> Browser.keepStep (Link.savedStep (step, clocks)))
            Browser.retractReply
            (Browser.keepRunning . Link.savedRunning)
            (decides guests)
            (tellAll guests (Link.series dealt))
            ( leaveHosting
                shell
                entered
                guests
                chosen
                ( do
                    seat@(name, _) <- NonEmpty.toList seats
                    pure (DeckBrowser.label (DeckBrowser.titleIn seat) name)
                )
                (Table.holders (Natural.length seats) locals)
            )
      case ended of
        Left problems -> Browser.forgetGame >> stopped problems >> notice shell problems
        Right (Ending.MkAbandoned, _, _) -> Browser.forgetGame >> stopped [Text.pack "The host gave the game up."] >> IORef.readIORef chosen
        Right (played@(Ending.MkFinished ending), picked, last') -> do
          -- Who holds each seat now: the slots played from other browsers,
          -- by link, those invited a bot took over, and those someone new
          -- came to, whose deck is the one the seat had.
          final <- seatingNow guests
          down <- downSeats guests
          -- What the game removed from the match, where it counted.
          let removed = fmap Removed.fromGame (Monad.guard (Ending.outcomeOf ending /= Series.MkStopped) *> last')
              less game = maybe game (\x -> Intermission.without (namesIn reg game) x game) removed
              after = less dealt
              match = Series.after picked (Ending.outcomeOf ending) <$> Link.series after
              -- The guests the match goes on with, by seat: those it began
              -- with who still play.
              stay = Map.filterWithKey (\seat n -> Map.lookup seat (Seating.remote begun) == Just n) (Seating.remote final)
              next = after {Link.series = match, Link.invited = filter (\i -> Map.member (Lobby.seatOf host i) stay) (Link.invited after)}
          -- Counted before the game kept is forgotten, which a reload would
          -- otherwise play again.
          Monad.when entered $ changeEvent shell (fmap (Web.Tournament.reported after picked (Ending.outcomeOf ending)))
          between <- betweenGames shell next stay (if Ending.goesOn match then down else Map.keysSet stay)
          if Ending.goesOn match
            then Key.fresh >>= \key -> Browser.keepGame (Link.saved (Browser.build (page shell)) (Link.MkSaved key (Link.MkLobby next) bots [] Nothing))
            else Browser.forgetGame
          (named', listed') <- deckColouring shell
          -- Where the host gave its seat away, that is a slot now, before
          -- every other, as in a game it watches from the start.
          sees <- levelNow guests
          let watched = Monad.mplus host sees
              slotNow i = if Maybe.isNothing host && Maybe.isJust watched then i + 1 else i
              asked = Map.mapKeys slotNow invited
              sitting' = Map.mapKeys slotNow here
              far =
                Map.fromList
                  ( do
                      i <- [0 .. Foldable.length seats - 1]
                      n <- Maybe.maybeToList (Map.lookup (Lobby.seatOf watched i) (Seating.remote final))
                      pure (i, n)
                  )
              handed = Set.difference (Map.keysSet asked) (Map.keysSet far)
              came = Map.keysSet (Map.filterWithKey (\i n -> Map.lookup i asked /= Just n) far)
              called' = Seating.naming final
              seatOf' (slot, (seat@(name, contents), called))
                | Nothing <- slot = History.MkSeat History.MkYou (DeckBrowser.label (DeckBrowser.titleIn seat) name) (Just name) (named' name) called
                -- A guest's deck, which may share a name with another of
                -- this browser's, is coloured by its own list, and named
                -- by its seat.
                | Just i <- slot, Map.member i asked = History.MkSeat (if Set.member i handed then History.MkBot else History.MkPerson) (Link.seatDeck called' (Lobby.seatOf watched i)) Nothing (listed' contents) called
                | Just sitting <- slot >>= \i -> Map.lookup i sitting' = History.MkSeat (if sitting == Link.MkHandedOver then History.MkHere else History.MkPerson) (DeckBrowser.label (DeckBrowser.titleIn seat) name) (Just name) (named' name) called
                | otherwise = History.MkSeat (if Foldable.any (\i -> Map.member i far) slot then History.MkPerson else History.MkBot) (DeckBrowser.label (DeckBrowser.titleIn seat) name) (Just name) (named' name) called
          kept <- remember shell (fmap seatOf' (zip ((Monad.guard (Maybe.isNothing watched) *> [Nothing]) <> fmap Just [0 ..]) (zip (NonEmpty.toList seats) (Seating.names final <> repeat Nothing)))) (Foldable.asum (fmap (DeckList.formatOf . snd) seats)) played
          -- The spectators still connected or invited, whom a Rematch keeps.
          still <- tableNow guests
          let again = Link.afresh dealt
              lost = filter (\i -> Set.member (Lobby.seatOf watched i) down) (Map.keys far)
              -- What the spectators said since, and where leaving a match
              -- under way leads, once asked about.
              go said leaving = do
                Browser.display (page shell) (endingScreen called' match (if entered then Ending.MkEntered else if Maybe.isJust leaving then Ending.MkLeaving else Ending.MkGoingOn) kept ending)
                woke <- await shell
                let away to
                      -- An event keeps the match's score.
                      | entered = leaveMatch shell between >> closeAll guests >> pure to
                      | Ending.goesOn match = go said (Just to)
                      | otherwise = closeAll guests >> pure to
                case woke of
                  MkTapped (Screen.MkNav section) _ -> away (Navigate.sectionNext section)
                  MkTapped (Screen.MkEnding Ending.MkGiveUp) _ | Just to <- leaving -> leaveMatch shell between >> closeAll guests >> pure to
                  MkTapped (Screen.MkEnding Ending.MkStay) _ -> go said Nothing
                  MkTapped (Screen.MkEnding Ending.MkNext) _ -> do
                    Monad.unless entered $ IORef.writeIORef (opponent shell) bots
                    links <- IORef.readIORef (linking between)
                    Foldable.traverse_ Browser.linkClose (filter (\n -> Foldable.notElem n links) (Map.elems far))
                    sideboarding shell (hearSpectator guests) between
                      >>= either (closeAll guests >>) (\(readied, links') -> tableNow guests >>= onward shell readied links')
                  MkTapped (Screen.MkEnding Ending.MkRematch) _ -> do
                    -- One a bot took over is the default bot's.
                    IORef.modifyIORef' (opponent shell) (\styles -> Map.withoutKeys (Map.mapKeys slotNow styles) handed)
                    if Map.null asked && Map.null far && Map.null (Table.spectators still)
                      then play shell again {Link.watching = watched, Link.locals = sitting'} Map.empty still Nothing
                      else do
                        -- A slot whose channel closed in the game is invited afresh.
                        back <- Foldable.foldlM (\l i -> reinvite (Lobby.MkPlayer i) connectionClosed l) (Lobby.rematch watched (Link.seats again) (far <> asked) handed came sitting' (Table.nextLink still, Table.spectators still)) lost
                        lobby shell back (reverse said) Nothing
                  MkTapped (Screen.MkEnding Ending.MkNewGame) _ -> away Navigate.MkToHome
                  MkTapped (Screen.MkEnding Ending.MkToEvent) _ -> away Navigate.MkToEvents
                  MkTapped (Screen.MkEnding Ending.MkWatchReplay) _ -> away (maybe (Navigate.MkToReplays Nothing) Navigate.replayOf kept)
                  MkHeard heard'
                    | Ending.goesOn match -> do
                        told <- heardBetween shell reg between heard'
                        case told of
                          MkElse -> hearSpectator guests heard' >> go said leaving
                          MkOver -> closeAll guests >> matchOver shell
                          MkCarryOn -> go said leaving
                          -- Asked to rejoin once the host goes on.
                          MkDropped _ -> go said leaving
                    | otherwise -> go (heard' : said) leaving
                  _ -> go said leaving
          go [] Nothing

-- | The match-up a guest rejoining this game is told, these of its slots
-- played from other browsers, every bot's deck drawn.
placesOf :: Shell -> Link.Dealt -> Map.Map Int Int -> IO [Link.Place]
placesOf shell dealt invited = do
  (named, listed) <- deckColouring shell
  pure (Lobby.placesFor named listed Nothing (Lobby.rematch (Link.watching dealt) (Link.seats dealt) invited Set.empty Set.empty (Link.locals dealt) (0, Map.empty)))

-- | Who plays each seat as this game starts, these of its slots played from
-- other browsers.
seatingOf :: Link.Dealt -> Map.Map Int Int -> Seating.Seating
seatingOf dealt invited =
  let host = Link.watching dealt
   in Seating.new
        (Link.names dealt)
        (Set.fromList (PlayerId.MkPlayerId 0 <$ Monad.guard (Maybe.isNothing host)) <> Map.keysSet (Map.mapKeys (Lobby.seatOf host) (Link.locals dealt)))
        (Map.mapKeys (Lobby.seatOf host) invited)

-- | A match between two of its games, on the host's page.
data Between = MkBetween
  { intermission :: IORef.IORef Intermission.Intermission,
    -- | The link each seat still in the match is played over from another
    -- browser.
    linking :: IORef.IORef (Map.Map PlayerId.PlayerId Int),
    -- | Those of them whose connection is down.
    unlinked :: IORef.IORef (Set.Set PlayerId.PlayerId)
  }

-- | What came of a line heard between games.
data Told
  = -- | It came from none of the match's guests.
    MkElse
  | MkCarryOn
  | -- | This seat's guest is no longer connected.
    MkDropped PlayerId.PlayerId
  | -- | The guest left the match.
    MkOver

-- | The match waiting on this game next, these of its seats played over
-- these links and these of those down: each connected guest asked for their
-- list at once, but one with nothing to swap, who is done.
betweenGames :: Shell -> Link.Dealt -> Map.Map PlayerId.PlayerId Int -> Set.Set PlayerId.PlayerId -> IO Between
betweenGames shell next links down = do
  let settled seat state = case Intermission.listsOf seat next of
        Just (_, current) | not (Sideboarding.swappable current) -> Intermission.done seat current state
        _ -> state
  between <- MkBetween <$> IORef.newIORef (Foldable.foldr settled (Intermission.new next) (Map.keys links)) <*> IORef.newIORef links <*> IORef.newIORef down
  Foldable.for_ (Map.toList (Map.withoutKeys links down)) $ \(seat, n) ->
    IORef.readIORef (intermission between) >>= Foldable.traverse_ (Link.send (Browser.channel (page shell) n)) . Intermission.request seat
  pure between

-- | What a guest of the match, or anyone else, said between its games.
heardBetween :: Shell -> Registry.Registry Identity.Identity -> Between -> Browser.Linked -> IO Told
heardBetween shell reg between linked = do
  links <- IORef.readIORef (linking between)
  let n = Browser.link linked
      dropped seat = MkDropped seat <$ IORef.modifyIORef' (unlinked between) (Set.insert seat)
  case fst <$> Foldable.find ((== n) . snd) (Map.toList links) of
    Nothing -> pure MkElse
    Just seat -> case Text.unpack (Browser.kind linked) of
      "closed" -> dropped seat
      "message" -> case Link.decode (Browser.said linked) of
        Left _ -> Browser.linkClose n >> dropped seat
        Right message' -> do
          state <- IORef.readIORef (intermission between)
          let judge sent = case Intermission.listsOf seat (Intermission.next state) of
                Nothing -> pure (Left [])
                Just (first, current) -> do
                  let check = deckViolations shell reg (Just (Sideboarding.formatOf first))
                  already <- check first
                  Sideboarding.judged check already (Sideboarding.open (basicsIn (entriesFor reg [first, current])) first current) sent
          heard' <- Intermission.heard judge seat message' state
          case heard' of
            Intermission.MkLeft -> pure MkOver
            Intermission.MkAnswered state' replies -> do
              IORef.writeIORef (intermission between) state'
              Foldable.traverse_ (Link.send (Browser.channel (page shell) n)) replies
              pure MkCarryOn
      _ -> pure MkCarryOn

-- | The match given up from this page between its games, each guest told.
leaveMatch :: Shell -> Between -> IO ()
leaveMatch shell between = do
  Browser.forgetGame
  links <- IORef.readIORef (linking between)
  down <- IORef.readIORef (unlinked between)
  Foldable.for_ (Map.withoutKeys links down) (\n -> Link.send (Browser.channel (page shell) n) Link.MkLeaves)
  Foldable.traverse_ Browser.linkClose links

-- | The match over, the other player having left it between its games.
matchOver :: (Stack.HasCallStack) => Shell -> IO Navigate.Next
matchOver shell = Browser.forgetGame >> notice shell [Text.pack "The other player left, so the match is over."]

-- | The match's next game, its players' decks as they left them: each guest,
-- by seat, and each spectator still connected told it starts, over the link
-- they have.
onward :: (Stack.HasCallStack) => Shell -> Link.Dealt -> Map.Map PlayerId.PlayerId Int -> Table.Table -> IO Navigate.Next
onward shell dealt links onlooking = do
  let host = Link.watching dealt
      invited = Map.fromList (Maybe.mapMaybe (\i -> (,) i <$> Map.lookup (Lobby.seatOf host i) links) (Link.invited dealt))
      spectators = Table.spectators onlooking
      begun = seatingOf dealt invited
      started seat n viewpoint = do
        places <- Seating.places seat begun <$> placesOf shell dealt invited
        Link.send (Browser.channel (page shell) n) (Link.MkMatchup places [])
        tellStart shell (Link.series dealt) (Link.names dealt) host n viewpoint
  Foldable.for_ (Map.toList links) (\(seat, n) -> started (Just seat) n (Viewpoint.Seat seat))
  Foldable.for_ (Map.toList (Map.filter Lobby.connected spectators)) (\(n, invite) -> started Nothing n (Lobby.sees invite))
  play shell dealt invited (Table.new (Table.nextLink onlooking) spectators) Nothing

-- | The next game of a match, and the link each guest plays it over, once every
-- person has swapped cards with their sideboard (CR 100.4), those at this screen
-- in seat order and each guest on their own page; or where leaving the match
-- leads. `hear` heeds the spectators meanwhile. The game stays kept as it was
-- until every player is done, so a reload starts this over.
sideboarding :: (Stack.HasCallStack) => Shell -> (Browser.Linked -> IO ()) -> Between -> IO (Either (IO Navigate.Next) (Link.Dealt, Map.Map PlayerId.PlayerId Int))
sideboarding shell hear between = do
  built <- registryBuilt shell
  dealt <- Intermission.next <$> IORef.readIORef (intermission between)
  let host = Link.watching dealt
      locals = Map.mapKeys (Lobby.seatOf host) (Link.locals dealt)
      yours = Set.fromList (PlayerId.MkPlayerId 0 <$ Monad.guard (Maybe.isNothing host)) <> Map.keysSet (Map.filter (== Link.MkYours) locals)
      sharing = Foldable.elem Link.MkHandedOver locals
      called = Name.naming (Link.names dealt)
      number = maybe 1 Series.number (Link.series dealt)
      seated = do
        seat <- zipWith const (fmap PlayerId.MkPlayerId [0 ..]) (NonEmpty.toList (Link.seats dealt))
        Monad.guard (Set.member seat yours || Map.member seat locals)
        (first, current) <- Maybe.maybeToList (Intermission.listsOf seat dealt)
        (seat, first, current) <$ Monad.guard (Sideboarding.swappable current)
      -- Told before anything closes the links.
      leaving to = Left (pure to) <$ leaveMatch shell between
      -- What a line heard ends the match with, if it does.
      heeding reg linked = do
        told <- heardBetween shell reg between linked
        case told of
          MkElse -> Nothing <$ hear linked
          MkCarryOn -> pure Nothing
          MkDropped seat -> relink seat
          MkOver -> pure (Just (matchOver shell))
      -- What was said while no screen here listened.
      caughtUp reg = Browser.takeLinked (page shell) >>= maybe (pure Nothing) (heeding reg Monad.>=> maybe (caughtUp reg) (pure . Just))
      relink seat = do
        links <- IORef.readIORef (linking between)
        case Map.lookup seat links of
          Nothing -> pure Nothing
          Just n -> do
            back <- rejoin shell n (Rejoin.host (Wording.player called seat))
            IORef.modifyIORef' (unlinked between) (Set.delete seat)
            case back of
              Rejoin.MkBack -> do
                state <- IORef.readIORef (intermission between)
                let now = Intermission.next state
                    slots = Map.fromList (Maybe.mapMaybe (\i -> (,) i <$> Map.lookup (Lobby.seatOf host i) links) (Link.invited now))
                places <- Seating.places (Just seat) (seatingOf now slots) <$> placesOf shell now slots
                Foldable.traverse_ (Link.send (Browser.channel (page shell) n)) (Intermission.rejoined places seat state)
                pure Nothing
              Rejoin.MkGivenUp -> Just (pure Navigate.MkToHome) <$ leaveMatch shell between
              Rejoin.MkHandedOver -> do
                Browser.linkClose n
                IORef.modifyIORef' (linking between) (Map.delete seat)
                IORef.modifyIORef' (intermission between) (Intermission.handedOver seat)
                now <- Intermission.next <$> IORef.readIORef (intermission between)
                bots <- IORef.readIORef (opponent shell)
                key <- Key.fresh
                Nothing <$ Browser.keepGame (Link.saved (Browser.build (page shell)) (Link.MkSaved key (Link.MkLobby now) bots [] Nothing))
      relinked :: IO (Maybe (IO Navigate.Next))
      relinked = do
        down <- IORef.readIORef (unlinked between)
        case Set.lookupMin down of
          Nothing -> pure Nothing
          Just seat -> relink seat >>= maybe relinked (pure . Just)
      -- Each in turn, `facing` the one last at the screen.
      each reg facing waiting = case waiting of
        [] -> untilDone reg Nothing
        (seat, first, current) : more -> do
          handed <-
            if sharing && Web.Question.handsOver yours facing seat
              then do
                Browser.display (page shell) (fmap Screen.MkSideboarding (Web.Question.passScreen called seat (Text.pack "sideboard") Web.Sideboarding.MkReady))
                untilReady reg
              else pure Nothing
          case handed of
            Just over -> pure (Left over)
            Nothing -> do
              screen <- swapScreen shell reg number (Wording.player called seat <$ Monad.guard (Foldable.length seated > 1 || sharing)) first current
              swapped <- swapping shell (Maybe.isNothing (Link.inRound dealt)) reg (heeding reg) screen
              case swapped of
                MkAway to -> leaving to
                MkBrokenOff over _ -> pure (Left over)
                MkSwapped now -> do
                  IORef.modifyIORef' (intermission between) (Intermission.done seat (Sideboarding.listText (Web.Sideboarding.deck now)))
                  each reg (Just seat) more
      untilReady reg = do
        woke <- await shell
        case woke of
          MkTapped (Screen.MkSideboarding Web.Sideboarding.MkReady) _ -> pure Nothing
          MkHeard linked -> heeding reg linked >>= maybe (untilReady reg) (pure . Just)
          _ -> untilReady reg
      untilDone reg asked = do
        links <- IORef.readIORef (linking between)
        ready <- Intermission.ready (Map.keysSet links) <$> IORef.readIORef (intermission between)
        case ready of
          Just next -> pure (Right (next, links))
          Nothing -> do
            waited <- waitingScreen shell (heeding reg) number asked
            case waited of
              Left (Left to) -> leaving to
              Left (Right over) -> pure (Left over)
              Right asked' -> untilDone reg asked'
  case built of
    Left problem -> Left (notice shell [problem]) <$ leaveMatch shell between
    Right reg -> do
      behind <- caughtUp reg
      over <- maybe relinked (pure . Just) behind
      maybe (each reg Nothing seated) (pure . Left) over

-- | How the sideboarding screen ended.
data Swapped a
  = -- | The player goes on with the deck it shows.
    MkSwapped Web.Sideboarding.Screen
  | -- | They gave the match up, and where that leads.
    MkAway Navigate.Next
  | -- | What was heard ends it, the screen as it was.
    MkBrokenOff a Web.Sideboarding.Screen

-- | Each card these lists name, and each basic land offered, by name.
entriesFor :: Registry.Registry Identity.Identity -> [Text.Text] -> Map.Map CardName.CardName CardIndex.Entry
entriesFor reg lists = Map.fromList $ do
  name <- foldMap (fmap Sideboarding.nameOf . Map.keys . Sideboarding.countsOf) lists <> Sideboarding.offered
  Right (Right card) <- [Identity.runIdentity (DeckList.resolve reg 1 name)]
  entry <- Maybe.maybeToList (CardIndex.entryOf card)
  pure (name, entry)

-- | Every name of the card of this name in a game's lists, or the name alone
-- where no card has it.
namesIn :: Registry.Registry Identity.Identity -> Link.Dealt -> CardName.CardName -> Set.Set CardName.CardName
namesIn reg game =
  let named = Map.fromList $ do
        contents <- foldMap Series.started (Link.series game) <> fmap snd (NonEmpty.toList (Link.seats game))
        (_, raw, _) <- Sideboarding.linesOf contents
        name <- foldMap (pure . Sideboarding.nameOf . fst) (Sideboarding.cardIn raw)
        Right (Right card) <- [Identity.runIdentity (DeckList.resolve reg 1 name)]
        pure (name, Removal.namesOf card)
   in \name -> Map.findWithDefault (Set.singleton name) name named

basicsIn :: Map.Map CardName.CardName CardIndex.Entry -> Set.Set CardName.CardName
basicsIn = Map.keysSet . Map.filter CardIndex.basic

-- | The screen on which a player of this game of a match, called `whose`
-- where that is in doubt, swaps cards in the deck they started the match
-- with and last played so.
swapScreen :: Shell -> Registry.Registry Identity.Identity -> Natural.Type.Natural -> Maybe Text.Text -> Text.Text -> Text.Text -> IO Web.Sideboarding.Screen
swapScreen shell reg number whose first current = do
  limits <- Legality.sizesFor Browser.dataRoot (Sideboarding.formatOf first)
  let known = entriesFor reg [first, current]
  checkedDeck
    shell
    reg
    Web.Sideboarding.MkScreen
      { Web.Sideboarding.deck = Sideboarding.open (basicsIn known) first current,
        Web.Sideboarding.game = number,
        Web.Sideboarding.whose = whose,
        Web.Sideboarding.entries = known,
        Web.Sideboarding.limits = limits,
        Web.Sideboarding.problems = [],
        Web.Sideboarding.reading = Nothing,
        Web.Sideboarding.leaving = False
      }

-- | The screen with what is wrong with its deck that was not with the one the
-- match started with. A move changes no line's card, so the lines' own
-- problems are that list's.
checkedDeck :: Shell -> Registry.Registry Identity.Identity -> Web.Sideboarding.Screen -> IO Web.Sideboarding.Screen
checkedDeck shell reg screen = do
  let first = Sideboarding.started (Web.Sideboarding.deck screen)
      check = deckViolations shell reg (Just (Sideboarding.formatOf first))
  (_, already) <- check first
  (_, found) <- check (Sideboarding.listText (Web.Sideboarding.deck screen))
  pure screen {Web.Sideboarding.problems = fmap Legality.explain (Sideboarding.broken already found)}

-- | The sideboarding screen until the player goes on or gives the match up,
-- asked about first where `asks`,
-- or `hear` makes something of what a data channel says.
swapping :: (Stack.HasCallStack) => Shell -> Bool -> Registry.Registry Identity.Identity -> (Browser.Linked -> IO (Maybe a)) -> Web.Sideboarding.Screen -> IO (Swapped a)
swapping shell asks reg hear =
  let go leaving screen = do
        Browser.display (page shell) (framed Bar.MkPlay (fmap Screen.MkSideboarding (Web.Sideboarding.view screen)))
        woke <- await shell
        case woke of
          MkTapped (Screen.MkNav section) _
            | asks -> go (Navigate.sectionNext section) screen {Web.Sideboarding.leaving = True}
            | otherwise -> pure (MkAway (Navigate.sectionNext section))
          MkTapped (Screen.MkSideboarding event) _ -> case event of
            Web.Sideboarding.MkGiveUp -> pure (MkAway leaving)
            Web.Sideboarding.MkPlay
              | Foldable.null (Web.Sideboarding.problems screen) -> pure (MkSwapped screen)
              | otherwise -> go leaving screen
            _ -> do
              let moved = Web.Sideboarding.update event screen
              (if Web.Sideboarding.deck moved == Web.Sideboarding.deck screen then pure moved else checkedDeck shell reg moved) >>= go leaving
          MkHeard linked -> hear linked >>= maybe (go leaving screen) (\over -> pure (MkBrokenOff over screen))
          _ -> go leaving screen
   in go Navigate.MkToHome

-- | One turn of the screen on which a player done sideboarding waits for the
-- other, `asked` where leaving leads, if that is being asked about: what is
-- asked about after it, or where they left for, or what `hear` made of what
-- a data channel said.
waitingScreen :: (Stack.HasCallStack) => Shell -> (Browser.Linked -> IO (Maybe a)) -> Natural.Type.Natural -> Maybe Navigate.Next -> IO (Either (Either Navigate.Next a) (Maybe Navigate.Next))
waitingScreen shell hear number asked = do
  Browser.display (page shell) (framed Bar.MkPlay (fmap Screen.MkSideboarding (Web.Sideboarding.waiting number (Maybe.isJust asked))))
  woke <- await shell
  case woke of
    MkTapped (Screen.MkNav section) _ -> pure (Right (Just (Navigate.sectionNext section)))
    MkTapped (Screen.MkSideboarding Web.Sideboarding.MkGiveUp) _ | Just to <- asked -> pure (Left (Left to))
    MkTapped (Screen.MkSideboarding Web.Sideboarding.MkStay) _ -> pure (Right Nothing)
    MkHeard linked -> maybe (Right asked) (Left . Right) <$> hear linked
    _ -> pure (Right asked)

-- | How a game ended, its seats called as `called` names them, under the
-- top bar with Play, where games start, current, with the match it is one of,
-- if any, and what may be done between its games, offering its replay where
-- it was kept by this key (remember).
endingScreen :: Naming.Naming -> Maybe Series.Series -> Ending.Between -> Maybe Text.Text -> Ending.Ending -> Html.Html Screen.Event
endingScreen called match between kept = Bar.framed Screen.MkNav (Just Bar.MkPlay) . fmap Screen.MkEnding . Ending.view called match between (Maybe.isJust kept)

-- | Keeps a game this page played among these seats, under this format, if
-- known, once it is over with a result (History.recordOf), dropping the
-- oldest kept past the cap; the key it is kept by, if it is.
remember :: Shell -> [History.Seat] -> Maybe Text.Text -> Ending.Played -> IO (Maybe Text.Text)
remember shell seats format played = do
  (at, ahead) <- Browser.clock
  Traversable.for (History.recordOf at ahead (Browser.build (page shell)) seats format played) $ \(game, scenario) -> do
    (kept, dropped) <- History.adding game <$> IORef.readIORef (finished shell)
    Browser.keepPlayed (History.key game) (History.encode game) scenario
    Foldable.traverse_ (Browser.forgetPlayed . History.key) dropped
    IORef.writeIORef (finished shell) kept
    pure (History.key game)

-- | Keeps a replay or scenario file imported (#10658) as a game kept here
-- (Web.Scenario.importedOf), dropping the oldest kept past the cap: the
-- games kept then, or why the file does not decode.
importFile :: Shell -> Text.Text -> IO (Either Text.Text (History.Game, [History.Game]))
importFile shell file = case History.scenarioOf file of
  Left problem -> pure (Left (Text.pack "That file is not a replay or a scenario: " <> problem))
  Right scenario -> do
    (at, ahead) <- Browser.clock
    let game = Web.Scenario.importedOf at ahead (Browser.build (page shell)) scenario
    (kept, dropped) <- History.adding game <$> IORef.readIORef (finished shell)
    Browser.keepPlayed (History.key game) (History.encode game) file
    Foldable.traverse_ (Browser.forgetPlayed . History.key) dropped
    IORef.writeIORef (finished shell) kept
    pure (Right (game, kept))

-- | The seats of a game played from other browsers (Parun.Web.Link), and its
-- spectators, as the game reaches them, the Table screen and what comes after
-- the game.
data Guests = MkGuests
  { elsewhere :: Hotseat.Others,
    decides :: PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural -> Link.Banks -> IO (),
    tellAll :: Maybe Series.Series -> (PlayerId.PlayerId -> Ending.Ending) -> (Viewpoint.Viewpoint -> Ending.Seen -> Ending.Ending) -> IO (),
    seatingNow :: IO Seating.Seating,
    levelNow :: IO (Maybe Viewpoint.Viewpoint),
    closeAll :: IO (),
    downSeats :: IO (Set.Set PlayerId.PlayerId),
    seatedNow :: IO (Map.Map PlayerId.PlayerId Bool),
    tableNow :: IO Table.Table,
    changeTable :: (Table.Table -> (Table.Table, [Table.Ask])) -> IO ()
  }

-- | The guests of a game seated so, each seat another browser plays over the
-- data channel of its number. A guest rejoining (rejoin), or coming to a seat
-- during the game, is shown the match-up `matchup` gives as the seats are then
-- held (Seating.places) and the match it is one of, `match`. Every channel is
-- down at first where `resumed`, so each guest is asked to rejoin when next
-- asked. The spectators `watching`, and those invited since, are each over the
-- channel of their number and shown their level and nothing above it
-- (Parun.Web.Onlookers).
--
-- In a game picked up, each guest is told what the host watching from no seat
-- sees (`host`), as it was at the start.
guestsOver :: (Stack.HasCallStack) => Shell -> Seating.Seating -> IO [Link.Place] -> Maybe Series.Series -> Table.Table -> Bool -> Maybe Viewpoint.Viewpoint -> IO Guests
guestsOver shell started matchup match watching resumed host = do
  seatingRef <- IORef.newIORef started
  let linked = Set.fromList (Map.elems (Seating.remote started))
      -- What a guest whose page reloaded has yet to be told.
      untold :: Maybe Viewpoint.Viewpoint -> [Change.Change]
      untold = foldMap (pure . Change.MkHostSees)
  -- The links whose channel is down, and what each guest there is to be told
  -- once back.
  down <- IORef.newIORef (if resumed then linked else Set.empty)
  missed <- IORef.newIORef (if resumed then Map.fromSet (const (untold host)) linked else Map.empty)
  -- Every link past those the guests' seats have.
  watchers <- IORef.newIORef (Onlookers.new (Seating.wiredNaming started) host match watching {Table.nextLink = Foldable.foldl' (\next n -> max next (n + 1)) (Table.nextLink watching) linked})
  attached <- IORef.newIORef Hotseat.MkRunning {Hotseat.logs = const (pure ()), Hotseat.banksNow = pure Map.empty, Hotseat.hands = \_ _ _ -> pure ()}
  let now = IORef.readIORef seatingRef
      channelAt = Browser.channel (page shell)
      naming = Seating.wiredNaming <$> now
      placesFor seat = Seating.places seat <$> now <*> matchup
      overWatchers act = IORef.readIORef watchers >>= act >>= IORef.writeIORef watchers
      channelOf n = tracked down n (channelAt n)
      -- A seat handed to a bot while its guest was asked is one no longer.
      rejoinSeat seat n = do
        seating <- now
        if Map.lookup seat (Seating.remote seating) /= Just n
          then pure Rejoin.MkHandedOver
          else do
            back <- rejoin shell n (Rejoin.host (Wording.player (Seating.naming seating) seat))
            Monad.when (back == Rejoin.MkBack) $ do
              IORef.modifyIORef' down (Set.delete n)
              late <- Map.lookup n <$> IORef.readIORef missed
              IORef.modifyIORef' missed (Map.delete n)
              Foldable.for_ late (Foldable.traverse_ (Link.send (channelOf n) . Link.MkChanged))
            pure back
      -- The links whose channel is down, or closed with that not read yet.
      downNow = do
        links <- Map.elems . Seating.remote <$> now
        closes <- Monad.filterM (Browser.closing (page shell)) links
        (<> Set.fromList closes) <$> IORef.readIORef down
      -- Every guest told, one whose connection is down once back.
      tellSeats change = do
        links <- Set.fromList . Map.elems . Seating.remote <$> now
        closed <- downNow
        IORef.modifyIORef' missed (\late -> Map.unionWith (<>) late (Map.fromSet (const [change]) (Set.intersection links closed)))
        Foldable.for_ (Set.difference links closed) $ \n -> Link.send (channelOf n) (Link.MkChanged change)
      -- The table changed, and what that asks done (Table.Ask): what is sent
      -- the spectators first, so that one removed is told why.
      changed f = do
        running <- IORef.readIORef attached
        clocks <- Hotseat.banksNow running
        places <- placesFor Nothing
        called <- naming
        after@(_, asks) <- f . Onlookers.table <$> IORef.readIORef watchers
        overWatchers (Onlookers.act called channelAt places clocks after)
        Foldable.for_ asks $ \ask -> case ask of
          Table.MkOffers n stage -> Browser.linkHost n stage
          Table.MkConnects n code -> Browser.linkAccept n code
          Table.MkCloses n -> Browser.linkClose n
          Table.MkEnds n -> Browser.linkClose n
          Table.MkTells change -> tellSeats change >> Hotseat.logs running change
          Table.MkSits n seat name -> Hotseat.hands running seat (Link.MkPerson name) (Just n)
          Table.MkGives seat -> Hotseat.hands running seat (Link.MkBot BotSettings.defaultBot) Nothing
          Table.MkShows _ _ -> pure ()
          Table.MkAdmits _ -> pure ()
          Table.MkProposes _ _ -> pure ()
      -- Those invited to a seat who do not play it yet let go.
      letGo = do
        offered <- Map.elems . Table.offers . Onlookers.table <$> IORef.readIORef watchers
        arriving <- Maybe.mapMaybe (\(_, _, n) -> n) . Seating.waiting <$> now
        Foldable.traverse_ Browser.linkClose (fmap Lobby.linkNumber offered <> arriving)
  pure
    MkGuests
      { elsewhere =
          Hotseat.MkOthers
            { Hotseat.seating = seatingRef,
              Hotseat.remote = \seat n seen clocks conceded handOver request -> do
                places <- placesFor (Just seat)
                Link.remote (rejoinSeat seat n) places match seen clocks conceded handOver (channelOf n) request,
              -- Anything else said is dropped, as the guest's exchange would
              -- (Link.remote); nothing read while its connection is down.
              Hotseat.heeds = \n -> do
                closed <- Set.member n <$> IORef.readIORef down
                if closed then pure False else (== Just Link.MkConcede) <$> Link.receive (channelOf n),
              Hotseat.present = Onlookers.present <$> IORef.readIORef watchers,
              Hotseat.formerly = \n -> Onlookers.formerly n <$> IORef.readIORef watchers,
              Hotseat.downLink = do
                before <- IORef.readIORef watchers
                let n = Table.nextLink (Onlookers.table before)
                IORef.modifyIORef' watchers (\w -> w {Onlookers.table = (Onlookers.table w) {Table.nextLink = n + 1}})
                IORef.modifyIORef' down (Set.insert n)
                IORef.modifyIORef' missed (Map.insert n (untold (Onlookers.hostSees before)))
                pure n,
              Hotseat.dismiss = \n ending asked -> do
                Link.send (channelAt n) (Link.MkEnd ending Nothing)
                Browser.linkClose n
                IORef.modifyIORef' down (Set.insert n)
                IORef.modifyIORef' missed (Map.delete n)
                Monad.when asked (Browser.hangUp (page shell) n),
              Hotseat.welcome = \seat n seen -> do
                places <- placesFor (Just seat)
                clocks <- Hotseat.banksNow =<< IORef.readIORef attached
                called <- naming
                overWatchers (Onlookers.welcome called channelAt places clocks seat n seen),
              Hotseat.announce = \called change -> tellSeats change >> overWatchers (Onlookers.tell called channelAt change),
              Hotseat.attach = IORef.writeIORef attached
            },
        -- Each guest and spectator is told whose decision the game waits on
        -- (Link.telling), by link number, and no one is invited any longer to
        -- a seat that left the game.
        decides = \seat gs depth clocks -> do
          links <- Seating.remote <$> now
          called <- naming
          overWatchers (Onlookers.stand called channelAt (Map.fromList (fmap (\(g, n) -> (n, (g, channelOf n))) (Map.toList links))) (seat, gs, depth, clocks))
          out <- Table.out . Onlookers.table <$> IORef.readIORef watchers
          let left = Table.departures gs
          Monad.when (depth == 0 && left /= out) (changed (Table.departed left)),
        tellAll = \told endingFor endingFrom -> do
          links <- Seating.remote <$> now
          Foldable.for_ (Map.toList links) $ \(seat, n) -> do
            -- One who came to the seat during the game plays no more of the
            -- match, whose next is dealt as its first was (play).
            let ending = endingFor seat
                theirs = Monad.guard (Map.lookup seat (Seating.remote started) == Just n) *> told
            Link.send (channelOf n) (Link.MkEnd ending (Ending.counted theirs ending))
          IORef.readIORef watchers >>= Onlookers.end channelAt told endingFrom
          letGo,
        seatingNow = now,
        levelNow = Onlookers.hostSees <$> IORef.readIORef watchers,
        closeAll = do
          links <- Map.elems . Seating.remote <$> now
          onlooking <- Map.keys . Table.spectators . Onlookers.table <$> IORef.readIORef watchers
          Foldable.traverse_ Browser.linkClose (links <> onlooking),
        downSeats = do
          closed <- downNow
          Map.keysSet . Map.filter (\n -> Set.member n closed) . Seating.remote <$> now,
        seatedNow = do
          closed <- downNow
          fmap (\n -> Set.notMember n closed) . Seating.remote <$> now,
        tableNow = Onlookers.table <$> IORef.readIORef watchers,
        changeTable = changed
      }

-- | Runs the game with each spectator's channel minded (Browser.minding),
-- one invited since among them, and that of each player invited to a seat
-- until they play it, whatever screen the game shows.
hearingSpectators :: Shell -> Guests -> IO a -> IO a
hearingSpectators shell guests =
  Browser.minding (page shell) (\n -> Table.invites n <$> tableNow guests) (hearSpectator guests)

-- | What a spectator's channel, or that of a player invited to a seat, said.
hearSpectator :: Guests -> Browser.Linked -> IO ()
hearSpectator guests linked =
  let n = Browser.link linked
   in case Text.unpack (Browser.kind linked) of
        "offer" -> changeTable guests (\table -> (Table.offered n (Browser.said linked) table, []))
        "message" -> changeTable guests $ case Link.decode (Browser.said linked) of
          Right message' -> Table.heard n message'
          Left problem -> Table.dropped n (Lobby.capitalised problem <> Text.pack ".")
        "closed" -> changeTable guests (Table.dropped n connectionClosed)
        _ -> pure ()

-- | Every guest told the game stopped, saying this, every spectator only
-- that it did (Link.withheld), and their channels closed.
stoppedFor :: Guests -> [Text.Text] -> IO ()
stoppedFor guests said =
  let stopped seat = Ending.endingOf Ending.MkStopped said Text.empty seat False
   in tellAll guests Nothing (\seat -> stopped (Just seat) Ending.unseen) (\_ seen -> Link.withheld (stopped Nothing seen)) >> closeAll guests

-- | A guest's channel, closed at once while `down` holds its key, and held
-- there once it closes.
tracked :: (Ord k) => IORef.IORef (Set.Set k) -> k -> Link.Channel IO -> Link.Channel IO
tracked down i channel =
  channel
    { Link.receive = do
        closed <- Set.member i <$> IORef.readIORef down
        if closed
          then pure Nothing
          else do
            heard' <- Link.receive channel
            Monad.when (Maybe.isNothing heard') (IORef.modifyIORef' down (Set.insert i))
            pure heard'
    }

-- | The screen a game with a guest shows once their connection over data
-- channel `n` drops (Parun.Web.Rejoin), until a new pair of codes connects
-- the pages again, or the host hands the seat to a bot, the screen the game
-- showed back, or the game is given up. The host's page makes a new link at
-- once, and again whenever the code pasted does not connect; the guest's
-- makes its reply from the link pasted.
rejoin :: (Stack.HasCallStack) => Shell -> Int -> Rejoin.Rejoin -> IO Rejoin.Outcome
rejoin shell n initial =
  let hosting = Rejoin.side initial /= Rejoin.MkGuest
   in do
        before <- Browser.showing (page shell)
        Monad.when hosting (Browser.linkHost n Route.MkUnderWay)
        let restored = Foldable.traverse_ (Browser.display (page shell)) before
            go shown = do
              Browser.display (page shell) (fmap Screen.MkRejoin (Rejoin.view shown))
              woke <- awaitLink shell n
              case woke of
                MkHeard heard' -> case Text.unpack (Browser.kind heard') of
                  kind | kind == (if hosting then "offer" else "reply") -> go shown {Rejoin.code = Just (Browser.said heard')}
                  "open" -> restored >> pure Rejoin.MkBack
                  "closed" -> do
                    Monad.when hosting (Browser.linkHost n Route.MkUnderWay)
                    go shown {Rejoin.code = Nothing, Rejoin.typed = Text.empty, Rejoin.problem = Just (Text.pack (if hosting then "That code did not connect: send them the new link." else "That link did not connect: ask the host for a new one."))}
                  _ -> go shown
                MkTapped (Screen.MkRejoin Rejoin.MkConnect) _
                  | hosting -> Browser.linkAccept n (Text.strip (Rejoin.typed shown)) >> go shown {Rejoin.problem = Nothing}
                  | otherwise -> Browser.linkJoin n (Rejoin.offerIn (Rejoin.typed shown)) >> go shown {Rejoin.problem = Nothing}
                MkTapped (Screen.MkRejoin Rejoin.MkGiveUp) _ -> Browser.linkClose n >> pure Rejoin.MkGivenUp
                MkTapped (Screen.MkRejoin Rejoin.MkHandOver) _ | hosting -> restored >> pure Rejoin.MkHandedOver
                MkTapped (Screen.MkRejoin event) value -> go (Rejoin.update event value shown)
                _ -> go shown
        go initial

-- | A tap waiting, else what data channel `n` said, waiting for either; what
-- the others say stays for later.
awaitLink :: (Stack.HasCallStack) => Shell -> Int -> IO Woke
awaitLink shell n = do
  waiting <- Browser.pending (page shell)
  if waiting
    then uncurry MkTapped <$> Browser.next (page shell)
    else Browser.takeLinkedWith (page shell) ((== n) . Browser.link) >>= maybe (Browser.idle (page shell) >> awaitLink shell n) (pure . MkHeard)

-- | The screen another browser's link opens, joining its game over channel
-- 0 with the code the link carries: the player's deck chosen and sent
-- unless the game is under way, the reply code made, and the match-up shown
-- as the host tells it, until the game starts, played from a seat or
-- watched, or the player goes home.
joinGame :: (Stack.HasCallStack) => Shell -> Route.Stage -> Text.Text -> IO Navigate.Next
joinGame shell stage offer =
  let n :: Int
      n = 0
      hostChannel = Browser.channel (page shell) n
      go shown = do
        loaded' <- IORef.readIORef (loaded shell)
        let withDecks = case deckFiles loaded' of
              Just named | DeckBrowser.reading (Join.browser shown) -> shown {Join.browser = DeckBrowser.withDecks (Seq.fromList (Map.keys named)) (formats loaded') (titles loaded') (Join.browser shown)}
              _ -> shown
        browsed <- catalogued shell (Maybe.maybeToList (Join.picked withDecks)) (Join.browser withDecks)
        let current = withDecks {Join.browser = browsed}
        Browser.display (page shell) (framed Bar.MkPlay (fmap Screen.MkJoin (Join.view current)))
        woke <- await shell
        case woke of
          MkTapped (Screen.MkNav section) _
            | section /= Bar.MkPlay -> Browser.linkClose n >> pure (Navigate.sectionNext section)
          MkHeard heard' | Browser.link heard' == n -> case Text.unpack (Browser.kind heard') of
            "reply" -> go current {Join.reply = Just (Browser.said heard')}
            "open" -> hello current >> go current {Join.connected = True, Join.problem = Nothing}
            "message" -> case Link.decode (Browser.said heard') of
              Left problem -> Browser.linkClose n >> go (lost (Lobby.capitalised problem <> Text.pack ".") current)
              Right (Link.MkMatchup places options) -> matched current {Join.places = places, Join.options = options}
              Right (Link.MkStart viewpoint seen match) -> guestGame current {Join.series = match} viewpoint seen
              Right (Link.MkSideboards match lists) -> between current Nothing match lists
              Right _ -> go current
            "closed" -> go (lost hostClosed current)
            _ -> go current
          MkTapped (Screen.MkJoin event) value -> case event of
            Join.MkMakeReply | Join.canReply current -> Browser.linkJoin n offer >> go current
            Join.MkReady | Join.connected current -> Link.send hostChannel (Link.MkReady (not (Join.isReady current)) (Join.options current)) >> go current
            _ -> do
              let next = Join.update event value current
              keepName shell (Join.yourName next)
              Monad.when (Join.connected next && (Join.picked next, Join.yourName next) /= (Join.picked current, Join.yourName current)) (hello next)
              go next
          _ -> go current
      hostClosed = Text.pack "The connection to the host closed: ask them for a new link."
      lost problem current = current {Join.connected = False, Join.reply = Nothing, Join.places = [], Join.options = [], Join.problem = Just problem}
      -- The match-up the host told, your name told it again where its lobby
      -- lost it (Join.retell).
      matched current = Monad.when (Join.retell current) (hello current) >> go current
      -- Your name, where it is on the list, and the deck chosen, sent to the
      -- host.
      hello current = do
        contents <- maybe (pure Nothing) (deckText shell) (Join.picked current)
        Link.send hostChannel (Link.MkHello (Join.yourName current >>= Name.onWire) contents)
      -- The game as this seat, or watched from none at this level, its log starting from
      -- what the host says it has seen, once the registry is built for the
      -- cards' text; then its ending, the channel kept open, until the host's
      -- Rematch tells the match-up again, the player's Rematch goes back to
      -- it, or the player goes home.
      guestGame current viewpoint seen = do
        -- The offer is answered, so a reload goes home rather than reply again.
        Browser.locate Browser.MkReplace (Route.render Route.MkHome)
        Browser.display (page shell) (message ["Loading the cards\x2026"])
        built <- registryBuilt shell
        case built of
          Left problem -> Browser.linkClose n >> notice shell [problem]
          Right reg -> do
            chosen <- IORef.newIORef Navigate.MkToHome
            placesRef <- IORef.newIORef (Join.places current)
            matchRef <- IORef.newIORef (Join.series current)
            let catalog = Browser.catalogOf reg
                naming seated = Name.naming (Join.seatNames current {Join.places = seated})
                -- Only the host's page leads to the table's screen.
                leave _ board = IORef.readIORef placesRef >>= \seated -> leaveFor shell False (naming seated) chosen (Join.labels current {Join.places = seated}) board
                playing pid from = Guest.play (page shell) catalog (level shell) hostChannel n (fmap (== Rejoin.MkBack) (rejoin shell n Rejoin.guest)) naming pid from placesRef matchRef leave
            -- A spectator who took a seat plays it from there on.
            (joined, played) <- case viewpoint of
              Viewpoint.Seat pid -> (,) current <$> playing pid seen
              _ -> Browser.Spectator.play (page shell) catalog hostChannel naming viewpoint seen placesRef matchRef leave >>= either (fmap ((,) current {Join.stage = Route.MkUnderWay}) . uncurry playing) (pure . (,) current)
            case played of
              Ending.MkAbandoned -> Browser.linkClose n >> IORef.readIORef chosen
              Ending.MkFinished ending -> do
                palette' <- palette <$> IORef.readIORef (loaded shell)
                seated <- IORef.readIORef placesRef
                match <- IORef.readIORef matchRef
                -- The game's format, as your own deck's header names it.
                format <- DeckList.formatOf . Maybe.fromMaybe Text.empty <$> maybe (pure Nothing) (deckText shell) (Join.picked current)
                let placed (place, (deck, called))
                      | Link.yours place = History.MkSeat History.MkYou deck (Join.picked current) (maybe Set.empty (\name -> Map.findWithDefault Set.empty name palette') (Join.picked current)) called
                      | Link.bot place = History.MkSeat History.MkBot deck Nothing (Link.colours place) called
                      | otherwise = History.MkSeat History.MkPerson deck Nothing (Link.colours place) called
                kept <- remember shell (fmap placed (zip seated (zip (Join.labels current {Join.places = seated}) (Join.seatNames current {Join.places = seated})))) format played
                let back = Join.rematched joined
                    onlooking = Join.watches joined
                    goesOn = Ending.goesOn match
                    -- Whether the connection is down, the host's request to
                    -- sideboard, once heard, and where leaving a match under
                    -- way leads, once asked about.
                    ended closed asked leaving = do
                      let between'
                            | Maybe.isJust leaving = Ending.MkLeaving
                            | onlooking = Ending.MkOnlooking
                            | otherwise = Ending.MkGoingOn
                      Browser.display (page shell) (endingScreen (naming seated) match between' kept ending)
                      woke <- await shell
                      let away to
                            | goesOn && not onlooking = ended closed asked (Just to)
                            | otherwise = Browser.linkClose n >> pure to
                      case woke of
                        MkTapped (Screen.MkNav section) _ -> away (Navigate.sectionNext section)
                        MkHeard heard' | Browser.link heard' == n -> case Text.unpack (Browser.kind heard') of
                          "message" -> case Link.decode (Browser.said heard') of
                            Right (Link.MkMatchup places options)
                              -- The next game, a player with nothing to swap
                              -- not waited for.
                              | goesOn && not onlooking -> waitForHost joined {Join.places = places} Nothing match Nothing
                              | otherwise -> matched back {Join.places = places, Join.options = options}
                            Right (Link.MkSideboards match' lists) -> ended closed (Just (match', lists)) leaving
                            Right Link.MkLeaves -> hostLeft
                            _ -> ended closed asked leaving
                          "closed"
                            | goesOn && onlooking -> notice shell [hostClosed]
                            | otherwise -> ended True asked leaving
                          _ -> ended closed asked leaving
                        MkTapped (Screen.MkEnding Ending.MkGiveUp) _ | Just to <- leaving -> leaveHost to
                        MkTapped (Screen.MkEnding Ending.MkStay) _ -> ended closed asked Nothing
                        MkTapped (Screen.MkEnding Ending.MkNext) _
                          | closed -> relink joined {Join.places = seated} Nothing match
                          | Just (match', lists) <- asked -> between joined {Join.places = seated} Nothing match' lists
                          | otherwise -> waitForHost joined {Join.places = seated} Nothing match Nothing
                        MkTapped (Screen.MkEnding Ending.MkRematch) _
                          | closed -> go (lost hostClosed back)
                          | otherwise -> go back
                        MkTapped (Screen.MkEnding Ending.MkWatchReplay) _ -> away (maybe (Navigate.MkToReplays Nothing) Navigate.replayOf kept)
                        MkTapped (Screen.MkEnding Ending.MkNewGame) _ -> away Navigate.MkToHome
                        _ -> ended closed asked leaving
                -- A game stopped on a dropped connection left it closed.
                ended (Ending.verdict ending == Ending.MkStopped) Nothing Nothing
      leaveHost to = Link.send hostChannel Link.MkLeaves >> Browser.linkClose n >> pure to
      hostLeft = Browser.linkClose n >> notice shell [Text.pack "The other player left, so the match is over."]
      -- Between this match's games: the player's deck to swap cards in, as
      -- `kept` had it if they were at it before, unless the host has it.
      between current kept match lists = case lists of
        Nothing -> waitForHost current kept (Just match) Nothing
        Just (first, last') -> adjusting current match (\reg -> maybe (swapScreen shell reg (Series.number match) Nothing first last') pure kept)
      adjusting current match opening' = do
        built <- registryBuilt shell
        case built of
          Left problem -> Browser.linkClose n >> notice shell [problem]
          Right reg -> do
            -- As a game's page, one reloaded goes home (guestGame).
            Browser.locate Browser.MkReplace (Route.render Route.MkHome)
            swapped <- opening' reg >>= swapping shell True reg fromHost
            case swapped of
              MkAway to -> leaveHost to
              MkBrokenOff said now -> told current (Just now) (Just match) said
              MkSwapped now -> do
                Link.send hostChannel (Link.MkSideboarded (Sideboarding.listText (Web.Sideboarding.deck now)))
                waitForHost current (Just now) (Just match) Nothing
      waitForHost current kept match asked = do
        waited <- waitingScreen shell fromHost (maybe 1 Series.number match) asked
        case waited of
          Left (Left to) -> leaveHost to
          Left (Right said) -> told current kept match said
          Right asked' -> waitForHost current kept match asked'
      -- What the host said that bears on the match, Nothing within for its
      -- channel closing.
      fromHost linked
        | Browser.link linked /= n = pure Nothing
        | otherwise = case Text.unpack (Browser.kind linked) of
            "closed" -> pure (Just Nothing)
            "message" -> pure $ case Link.decode (Browser.said linked) of
              Left _ -> Just Nothing
              Right said | heeded said -> Just (Just said)
              Right _ -> Nothing
            _ -> pure Nothing
      heeded said = case said of
        Link.MkStart {} -> True
        Link.MkSideboards _ _ -> True
        Link.MkRefused _ -> True
        Link.MkLeaves -> True
        Link.MkMatchup _ _ -> True
        _ -> False
      told current kept match said = case said of
        Nothing -> relink current kept match
        Just (Link.MkStart viewpoint seen match') -> guestGame current {Join.series = match'} viewpoint seen
        Just (Link.MkSideboards match' lists) -> between current kept match' lists
        Just (Link.MkRefused why) | Just screen <- kept, Just played <- match -> adjusting current played (const (pure screen {Web.Sideboarding.problems = why}))
        Just Link.MkLeaves -> hostLeft
        Just (Link.MkMatchup places _) -> waitForHost current {Join.places = places} kept match Nothing
        Just _ -> waitForHost current kept match Nothing
      relink current kept match = do
        outcome <- rejoin shell n Rejoin.guest
        if outcome == Rejoin.MkBack then waitForHost current kept match Nothing else pure Navigate.MkToHome
   in do
        need shell Loading.MkDecks
        need shell Loading.MkCards
        need shell Loading.MkRules
        saved <- IORef.readIORef (yourName shell)
        go (Join.new stage) {Join.yourName = saved}

-- | The home screen with a game between these decks (in seat order), one of
-- the event's where `entered`, paused
-- at this board, its seats called as `called` names them, the replays, the decks, the cards, the builder and the lobby reachable from it,
-- until the player resumes the game or gives it up for another, recorded
-- in `chosen`, which the lobby asks about at its Start. What the game's data
-- channels say meanwhile is kept for it (Browser.aside).
leaveFor :: (Stack.HasCallStack) => Shell -> Bool -> Naming.Naming -> IORef.IORef Navigate.Next -> [Text.Text] -> Maybe PlayerView.PlayerView -> IO Hotseat.Leave
leaveFor shell entered called chosen played board =
  let paused = Home.new {Home.paused = Just (Home.pausedOn called played board)}
      go shown = do
        located Navigate.MkToHome
        outcome <- home shell shown
        case outcome of
          Home.MkGo _ -> visit (Navigate.afterHome outcome)
          _ -> pure Hotseat.MkResume
      visit next = case next of
        Navigate.MkToReplays shelf -> located next >> replays shell shelf >>= visit
        Navigate.MkToReplay source at -> located next >> replay shell source at >>= visit
        Navigate.MkToMatchup level' decks -> located next >> lobby shell (Lobby.setAside entered (Navigate.matchup level' decks)) [] Nothing >>= visit
        Navigate.MkToBuilder deck back -> located next >> builder shell deck back >>= visit
        Navigate.MkToBuilding -> located next >> building shell >>= visit
        Navigate.MkToPlayOn game -> located next >> playOnLobby shell game (Just entered) >>= visit
        Navigate.MkToDecks deck -> located next >> decksScreen shell deck >>= visit
        Navigate.MkToCards card -> located next >> cardsScreen shell card >>= visit
        Navigate.MkToLobby deck -> located next >> lobbyHolding shell deck >>= \shown -> lobby shell (Lobby.setAside entered shown) [] Nothing >>= visit
        Navigate.MkToEvents -> located next >> lobbyForEvents shell >>= \shown -> lobby shell (Lobby.setAside entered shown) [] Nothing >>= visit
        Navigate.MkToAbandoned _ _ -> IORef.writeIORef chosen next >> pure Hotseat.MkAbandon
        -- A puzzle, with no lobby to ask in.
        Navigate.MkToPlayedOn game -> do
          abandon <- abandons shell
          if abandon then IORef.writeIORef chosen next >> pure Hotseat.MkAbandon else visit (Navigate.listOf (Link.replayed game))
        Navigate.MkToPaused -> pure Hotseat.MkResume
        _ -> go paused
   in Browser.aside (page shell) (go paused)

-- | Whether to give up the game in progress for a puzzle, asked.
abandons :: (Stack.HasCallStack) => Shell -> IO Bool
abandons shell = do
  Browser.display (page shell) . fmap Screen.MkReplay $ Web.Replay.abandoning
  let go = do
        woke <- await shell
        case woke of
          MkTapped (Screen.MkReplay Web.Replay.MkBranch) _ -> pure True
          MkTapped (Screen.MkReplay Web.Replay.MkBack) _ -> pure False
          _ -> go
  go

-- | Where the menu of a game this page hosts leads: the home screen
-- (leaveFor), or who is at the table (Parun.Web.Table), whose seats' holders
-- are `holders` given how they are seated and its guests, until the host closes
-- it. The spectators' channels are minded there as in the game (hearingSpectators).
leaveHosting :: (Stack.HasCallStack) => Shell -> Bool -> Guests -> IORef.IORef Navigate.Next -> [Text.Text] -> (Seating.Seating -> Map.Map PlayerId.PlayerId Bool -> [(PlayerId.PlayerId, Table.Holder)]) -> Web.Question.Away -> Maybe PlayerView.PlayerView -> IO Hotseat.Leave
leaveHosting shell entered guests chosen played holders away board =
  let go = do
        seating <- seatingNow guests
        seats <- holders seating <$> seatedNow guests
        table <- tableNow guests
        Browser.display (page shell) (fmap Screen.MkTable (Table.view (Seating.naming seating) seats table))
        waiting <- Browser.pending (page shell)
        if waiting
          then do
            (event, value) <- Browser.next (page shell)
            case event of
              Screen.MkTable Table.MkClose -> pure Hotseat.MkResume
              Screen.MkTable event' -> changeTable guests (Table.update event' value) >> go
              _ -> go
          else Browser.idle (page shell) >> go
   in case away of
        Web.Question.MkHome -> seatingNow guests >>= \seating -> leaveFor shell entered (Seating.naming seating) chosen played board
        Web.Question.MkTable -> Browser.aside (page shell) go

-- | The replays screen, opened on this list if any, until a replay is
-- opened and left for a game or the home screen, or a puzzle played: the
-- games finished here, each to watch, play again, download or delete,
-- deleting asked about first; the scenarios, fetched once shown; and the
-- puzzles.
replays :: (Stack.HasCallStack) => Shell -> Maybe Web.Replay.Shelf -> IO Navigate.Next
replays shell wanted = do
  let go shown = do
        -- What the list shown is read from, which the others don't wait on.
        Foldable.for_ (Web.Replay.needs (Web.Replay.shelf shown)) (need shell)
        now <- IORef.readIORef (loaded shell)
        listed <- case scenarioList now of
          Just known -> pure (Just known)
          Nothing
            | Just problem <- Loading.problemFor Loading.MkScenarios (loading now) -> pure (Just (Left problem, Map.empty, []))
            -- Tens of thousands of titles, so read only to be shown.
            | Web.Replay.shelf shown == Web.Replay.MkScenarios,
              Loading.ready Loading.MkScenarios (loading now) -> do
                known <- Replay.listing
                IORef.modifyIORef' (loaded shell) $ \l -> l {scenarioList = Just known}
                pure (Just known)
            | otherwise -> pure Nothing
        puzzles <- puzzlesRead shell
        let watching = watchingFrom shown
            watchingFrom back source = do
              located (Navigate.MkToReplay source 0)
              next <- replay shell source 0
              case next of
                Navigate.MkToReplays _ -> located next >> go back
                _ -> pure next
            imported file = do
              result <- importFile shell file
              case result of
                Left problem -> go shown {Web.Replay.refused = Just problem}
                Right (game, kept) -> watchingFrom (Web.Replay.importing kept shown) (Web.Replay.MkPlayed (History.key game))
        case listed of
          Just (Left problem, _, []) | Web.Replay.shelf shown == Web.Replay.MkScenarios -> notice shell [problem]
          Just (Left problem, _, _) | Web.Replay.shelf shown == Web.Replay.MkScenarios -> notice shell [Text.pack "The scenario manifest does not decode:", problem]
          _ | Just (Left problem) <- puzzles, Web.Replay.shelf shown == Web.Replay.MkPuzzles -> notice shell [problem]
          _ -> do
            Browser.display (page shell) . framed Bar.MkReplays . fmap Screen.MkReplay $ Web.Replay.picker shown (fmap (\(themes, described, names) -> (Either.fromRight Map.empty themes, described, names)) listed) (fmap (Either.fromRight []) puzzles)
            woke <- await shell
            case woke of
              MkTapped (Screen.MkNav section) _
                | section /= Bar.MkReplays -> pure (Navigate.sectionNext section)
              MkTapped (Screen.MkReplay (Web.Replay.MkOpen name)) _ -> watching (Web.Replay.MkScenario name)
              MkTapped (Screen.MkReplay (Web.Replay.MkWatch k)) _ -> watching (Web.Replay.MkPlayed k)
              MkTapped (Screen.MkReplay (Web.Replay.MkSolve name)) _ -> pure (Navigate.solving name)
              MkTapped (Screen.MkReplay (Web.Replay.MkSolution name)) _ -> watching (Web.Replay.MkPuzzle name)
              MkTapped (Screen.MkReplay Web.Replay.MkImport) _ -> imported (Web.Replay.pasted shown)
              MkTapped (Screen.MkReplay Web.Replay.MkImportFile) file -> imported file
              MkTapped (Screen.MkReplay (Web.Replay.MkPlayAgain k)) _
                | Just next <- Foldable.find ((== k) . History.key) (Web.Replay.games shown) >>= Navigate.playAgain -> pure next
              MkTapped (Screen.MkReplay (Web.Replay.MkDownload k)) _ -> Foldable.traverse_ (Replay.downloadPlayed k) (Foldable.find ((== k) . History.key) (Web.Replay.games shown)) >> go shown
              MkTapped (Screen.MkReplay Web.Replay.MkConfirmForget) _ -> do
                case Web.Replay.forgetting shown of
                  Just (Web.Replay.MkForgetGame k) -> Browser.forgetPlayed k >> IORef.modifyIORef' (finished shell) (filter ((/= k) . History.key))
                  Just Web.Replay.MkForgetAll -> Browser.clearPlayed >> IORef.writeIORef (finished shell) []
                  Nothing -> pure ()
                go (Web.Replay.forgot shown)
              MkTapped (Screen.MkReplay event) value -> go (Web.Replay.listed event value shown)
              _ -> go shown
  go . (\shown -> maybe shown (\shelf -> shown {Web.Replay.shelf = shelf}) wanted) . Web.Replay.listing =<< IORef.readIORef (finished shell)

-- | Every puzzle, read once the decks have arrived with them, or why not;
-- Nothing until then.
puzzlesRead :: Shell -> IO (Maybe (Either Text.Text [(Text.Text, Puzzle.Type.Puzzle)]))
puzzlesRead shell = do
  now <- IORef.readIORef (loaded shell)
  case puzzleList now of
    Just known -> pure (Just known)
    Nothing
      | Just problem <- Loading.problemFor Loading.MkDecks (loading now) -> pure (Just (Left problem))
      | Loading.ready Loading.MkDecks (loading now) -> do
          known <- Replay.puzzles
          IORef.modifyIORef' (loaded shell) (\l -> l {puzzleList = Just known})
          pure (Just known)
      | otherwise -> pure Nothing

-- | The replay, once it and the cards have loaded, from this position until
-- the page leaves it.
replay :: (Stack.HasCallStack) => Shell -> Web.Replay.Source -> Natural.Type.Natural -> IO Navigate.Next
replay shell source at = opened shell source $ \reg title seen puzzle scenario -> do
  let moved = Browser.locate Browser.MkReplace . Route.render . Navigate.routeOf . Navigate.MkToReplay source
  exit <- Replay.viewer (page shell) moved reg title seen (Maybe.isJust puzzle) scenario at
  pure $ case exit of
    Replay.MkToList -> Navigate.listOf source
    Replay.MkPlayOn from seat -> Navigate.MkToPlayOn (Link.playedOn source from seat)

-- | The lobby of a game played on from a replay's position (Lobby.PlayOn),
-- seated as `game` seats it, each seat's deck as the replay names it
-- (Web.Scenario.placesOf), a link made for each seat invited, with a game in
-- progress set aside where `aside` says whether it is an event's
-- (Lobby.setAside), whose data channels a link needs (Lobby.abandons), so
-- each seat invited is the default bot's; where it leads.
playOnLobby :: (Stack.HasCallStack) => Shell -> Link.PlayedOn -> Maybe Bool -> IO Navigate.Next
playOnLobby shell game aside = opened shell (Link.replayed game) $ \_ _ played _ scenario -> do
  let shown = maybe id Lobby.setAside aside (Lobby.playingOnFrom (if Maybe.isJust aside then Link.uninvited game else game) (Web.Scenario.placesOf played scenario))
  Foldable.for_ (Map.toList (Lobby.invites shown)) (\(i, invite) -> Browser.linkHost (Lobby.linkNumber invite) (Lobby.inviteStage shown (Lobby.MkPlayer i)))
  lobby shell shown [] Nothing

-- | A game played on from a position of the replay (Hotseat.MkBranched), or one
-- picked up where `resuming` stopped, then how it ended, or the game chosen on
-- the home screen instead. A seat invited is played over the link of its number
-- in `invited`, else of its own; `watching` its spectators by link number. Kept
-- until it is over (Link.saved), with how each seat is filled, so no lobby bots.
playOnFrom :: (Stack.HasCallStack) => Shell -> Link.PlayedOn -> Map.Map PlayerId.PlayerId Int -> Table.Table -> Maybe Link.Saved -> IO Navigate.Next
playOnFrom shell game invited watching resuming = opened shell (Link.replayed game) $ \reg _ played puzzle described -> do
  chosen <- IORef.newIORef Navigate.MkToHome
  key <- maybe Key.fresh (pure . Link.seed) resuming
  Monad.when (Maybe.isNothing resuming) . Browser.keepGame $ Link.saved (Browser.build (page shell)) (Link.MkSaved key (Link.MkReplayed game) Map.empty [] Nothing)
  parsed <- foldMap LazyMap.elems . cards <$> IORef.readIORef (loaded shell)
  let host = Link.host game
      -- A puzzle's board, without its solution.
      scenario = maybe described Puzzle.played puzzle
      seats = filter ((/= Link.hostSeat host) . Just) (zipWith const (fmap PlayerId.MkPlayerId [0 ..]) (Scenario.seatsOf scenario))
      filled = fmap (\pid -> (pid, Link.fillingAt game pid)) seats
      locals =
        Map.fromList
          ( do
              (pid, Link.MkFilledHere sitting) <- filled
              pure (pid, sitting)
          )
      goldfish =
        Set.fromList
          ( do
              (pid, Link.MkFilledByGoldfish) <- filled
              pure pid
          )
      -- Each bot in its slot, as the lobby numbers them (Lobby.botAt).
      bots =
        Map.fromList
          ( do
              (slot, (_, Link.MkFilledByBot difficulty persona)) <- zip [0 :: Int ..] filled
              pure (slot, (difficulty, persona))
          )
      -- A rejoining guest is told the seats as the lobby showed them.
      shown = Lobby.playingOnFrom game (Web.Scenario.placesOf played scenario)
      seated =
        Map.fromList
          ( do
              (pid, Link.MkFilledByInvite) <- filled
              pure (pid, Map.findWithDefault (Natural.toIntSaturating (PlayerId.unwrap pid)) pid invited)
          )
  guests <-
    guestsOver
      shell
      (Seating.new (Link.seatNames game) (Set.fromList (Maybe.maybeToList (Link.hostSeat host)) <> Map.keysSet locals) seated)
      (pure (Lobby.placesFor (const Set.empty) (const Set.empty) Nothing shown))
      Nothing
      watching
      (Maybe.isJust resuming)
      (Link.hostSees host)
  ended <- hearingSpectators shell guests $ Hotseat.game (page shell) reg parsed (tableOf shell) (level shell) bots (Hotseat.MkBranched scenario (Link.position game) puzzle) (Link.minutes game) host goldfish (elsewhere guests) locals key (foldMap Link.steps resuming) (resuming >>= Link.running) (\step clocks -> Browser.keepStep (Link.savedStep (step, clocks))) Browser.retractReply (Browser.keepRunning . Link.savedRunning) (decides guests) (tellAll guests Nothing) (leaveHosting shell False guests chosen (foldMap (fmap History.deck . History.seats) played) (Table.holders (Natural.length (Scenario.seatsOf scenario)) locals))
  Browser.forgetGame
  final <- seatingNow guests
  sees <- levelNow guests
  let -- Seated again as its seats are held now.
      again = (Link.withGuests (Seating.newcomers seated final) (Link.withBots (Set.difference (Map.keysSet seated) (Map.keysSet (Seating.remote final))) game)) {Link.seatNames = Seating.names final, Link.host = maybe host Link.MkWatching (Monad.mplus (Link.hostSees host) sees)}
      over verdict said' = do
        let said = foldMap (Maybe.maybeToList . History.drift (Browser.build (page shell))) played <> said'
            go = do
              Browser.display (page shell) . fmap Screen.MkReplay $ if Maybe.isJust puzzle then Web.Replay.puzzled verdict said else Web.Replay.ended said
              woke <- await shell
              case woke of
                MkTapped (Screen.MkReplay Web.Replay.MkResumeReplay) _ -> closeAll guests >> pure (Navigate.MkToReplay (Link.replayed game) (Link.position game))
                MkTapped (Screen.MkReplay Web.Replay.MkBranch) _ -> closeAll guests >> pure (if Maybe.isJust puzzle then Navigate.MkToPlayedOn again else Navigate.MkToPlayOn again)
                MkTapped (Screen.MkReplay Web.Replay.MkBack) _ -> closeAll guests >> pure (Navigate.listOf (Link.replayed game))
                _ -> go
        go
  case ended of
    Right (Ending.MkAbandoned, _, _) -> stoppedFor guests [Text.pack "The host gave the game up."] >> IORef.readIORef chosen
    Right (Ending.MkFinished ending, _, _) -> over (Ending.verdict ending) (Ending.said ending)
    Left problems -> stoppedFor guests problems >> over Ending.MkStopped problems

-- | The registry and the replay, its title, the game finished here it is, if it
-- is one, and its scenario, handed on once loaded, a message shown meanwhile;
-- else why either did not load. A game finished here waits on no scenarios, and
-- is described by a note where another build played it (History.drift); how it
-- ended waits for the replay's end (Replay.viewer). A puzzle is handed on too,
-- its solution as written the scenario, described by its goal.
opened :: (Stack.HasCallStack) => Shell -> Web.Replay.Source -> (Registry.Registry Identity.Identity -> Text.Text -> Maybe History.Game -> Maybe Puzzle.Type.Puzzle -> Scenario.Type.Scenario -> IO Navigate.Next) -> IO Navigate.Next
opened shell source continue = do
  Browser.display (page shell) (message ["Loading the cards\x2026"])
  let needs =
        [Loading.MkCards, Loading.MkRules] <> case source of
          Web.Replay.MkScenario name -> [Loading.MkScenario name]
          Web.Replay.MkPlayed _ -> Web.Replay.needs Web.Replay.MkYourGames
          Web.Replay.MkPuzzle _ -> Web.Replay.needs Web.Replay.MkPuzzles
  built <- untilBuilt shell (loadingScreen shell) needs $ do
    now <- IORef.readIORef (loaded shell)
    pure (if Foldable.all (\x -> Loading.ready x (loading now)) needs then registry now else Nothing)
  case built of
    Left problem -> notice shell [problem]
    Right reg -> case source of
      Web.Replay.MkScenario name -> do
        decoded <- Replay.decode name
        either (\problem -> notice shell [Text.pack ("The scenario " <> Text.unpack name <> " does not decode:"), Text.pack problem]) (\scenario -> let (title, rules) = Web.Replay.titled name (Scenario.Type.description scenario) in continue reg title Nothing Nothing scenario {Scenario.Type.description = rules}) decoded
      Web.Replay.MkPuzzle name -> do
        listed <- puzzlesRead shell
        case fmap (lookup name) <$> listed of
          Just (Left problem) -> notice shell [problem]
          Just (Right (Just puzzle)) ->
            let scenario = Puzzle.Type.scenario puzzle
             in continue reg (Scenario.Type.description scenario) Nothing (Just puzzle) scenario {Scenario.Type.description = Web.Puzzle.goal puzzle}
          _ -> notice shell [Text.pack "There is no puzzle called " <> name <> Text.pack "."]
      Web.Replay.MkPlayed k -> do
        game <- Foldable.find ((== k) . History.key) <$> IORef.readIORef (finished shell)
        file <- Browser.playedScenario k
        case (game, History.scenarioOf file) of
          (Nothing, _) -> notice shell [Text.pack "That game is no longer kept here."]
          (_, Left problem) -> notice shell [Text.pack "The game kept does not decode:", problem]
          (Just g, Right scenario)
            | History.imported g -> continue reg (History.title g) (Just g) Nothing scenario
            | otherwise -> continue reg (History.title g) (Just g) Nothing scenario {Scenario.Type.description = Maybe.fromMaybe Text.empty (History.drift (Browser.build (page shell)) g)}

-- | Why a game could not be played, until the player goes home.
notice :: (Stack.HasCallStack) => Shell -> [Text.Text] -> IO Navigate.Next
notice shell said = do
  Browser.display (page shell) . Element.el "main" ["message"] [] $
    fmap (\t -> Element.el "p" [] [] [Element.text t]) said <> [Element.button ["primary"] (Screen.MkEnding Ending.MkNewGame) [Element.string "Home"]]
  let go = do
        woke <- await shell
        case woke of
          MkTapped (Screen.MkEnding Ending.MkNewGame) _ -> pure Navigate.MkToHome
          _ -> go
  go

-- | A tap waiting, else what a data channel said, else a chunk arrived,
-- else one batch of loading work, else whatever comes next: a waiting tap
-- is never kept behind work.
await :: (Stack.HasCallStack) => Shell -> IO Woke
await shell = do
  waiting <- Browser.pending (page shell)
  if waiting
    then uncurry MkTapped <$> Browser.next (page shell)
    else do
      heard' <- Browser.takeLinked (page shell)
      case heard' of
        Just linked -> pure (MkHeard linked)
        Nothing -> do
          progressed <- awaitWork shell
          if progressed
            then pure MkChanged
            else do
              input <- Browser.nextInput (page shell)
              case input of
                Browser.MkTap event value -> pure (MkTapped event value)
                Browser.MkArrival a -> arrived shell [a] >> pure MkChanged
                Browser.MkLink linked -> pure (MkHeard linked)

-- | Folds in the chunks arrived, else does one batch of work and yields to
-- the page; whether either happened.
awaitWork :: (Stack.HasCallStack) => Shell -> IO Bool
awaitWork shell = do
  chunks <- Browser.arrivals (page shell)
  if not (Foldable.null chunks)
    then arrived shell chunks >> pure True
    else do
      worked <- work shell
      Monad.when worked Browser.pause
      pure worked

arrived :: Shell -> [Browser.Arrival] -> IO ()
arrived shell chunks =
  let arrival a = case a of
        Browser.MkArrived name -> Right name
        Browser.MkFailed name -> Left name
   in IORef.modifyIORef' (loaded shell) $ \l -> l {loading = Foldable.foldr (Loading.arrive . arrival) (loading l) chunks}

-- | Asks the worker for what a screen waits on, first, letting go of what it
-- need no longer hold (Loading.release).
need :: Shell -> Loading.Need -> IO ()
need shell wanted = do
  now <- IORef.readIORef (loaded shell)
  let (kept, spare) = Loading.release wanted (loading now)
      (next, chunks) = Loading.demand wanted kept
  IORef.writeIORef (loaded shell) now {loading = next}
  Foldable.traverse_ Browser.release spare
  Foldable.traverse_ Browser.want chunks

-- | One batch of loading work, if any is ready to do: the deck list, the
-- card list, the registry, which a game waits on, the shipped decks' facts, a
-- deck read ahead, eight other decks' colours, or the card search's index, which
-- goes before the registry while a screen waits on it.
work :: (Stack.HasCallStack) => Shell -> IO Bool
work shell =
  let readDecks = do
        let deckRoot = Decks.rootIn Browser.dataRoot
        paths <- Decks.listRoot deckRoot
        let files = Lobby.playableIn deckRoot paths
        texts <- traverse (fmap Encoding.Extra.decodeUtf8Lenient . ByteString.readFile) files
        let lists =
              Map.fromList
                ( do
                    path <- paths
                    Just code <- [Text.stripPrefix (Text.pack "sets/") (Lobby.deckName deckRoot path) >>= Text.stripSuffix (Text.pack "/all")]
                    pure (Decks.setCode code, path)
                )
        sets <- DeckBrowser.releasesOf . Encoding.Extra.decodeUtf8Lenient <$> ByteString.readFile (Decks.setsPath Browser.dataRoot)
        Foldable.for_ (Either.lefts [sets]) $ \problem -> Browser.logLine (Text.pack "The sets did not decode: " <> problem)
        IORef.modifyIORef' (loaded shell) $ \l -> l {deckFiles = Just files, formats = Map.mapMaybe DeckList.formatOf texts, titles = Map.mapMaybe DeckList.nameOf texts, unread = Map.toList files, unchecked = List.sortOn (not . DeckBrowser.isSaved . fst) (Map.toList files), setLists = lists, releases = Either.fromRight Map.empty sets}
      -- The shipped decks' facts, a batch of their own so that the decks are
      -- listed first; script/dev-web.sh ships none.
      readFacts = do
        let path = DeckFacts.bundlePath Browser.dataRoot
        shipped <- Directory.doesFileExist path
        facts <- if shipped then DeckFacts.unpack <$> ByteString.readFile path else pure Map.empty
        let without = filter (\(name, _) -> Map.notMember name facts)
        IORef.modifyIORef' (loaded shell) $ \l ->
          l
            { factsRead = True,
              palette = Map.union (palette l) (fmap DeckFacts.colours facts),
              deckSizes = Map.union (deckSizes l) (fmap DeckFacts.size facts),
              deckCurves = Map.union (deckCurves l) (fmap DeckFacts.curve facts),
              legalIn = Map.union (legalIn l) (fmap DeckFacts.legalIn facts),
              unread = without (unread l),
              unchecked = without (unchecked l)
            }
      -- The sets an event opens, each named as the decks' sets are, else by
      -- its own file.
      readSets = do
        paths <- Boosters.listRoot (Boosters.rootIn Browser.dataRoot)
        named <- releases <$> IORef.readIORef (loaded shell)
        let setOf code booster = Web.Tournament.MkSet code (Booster.Type.name booster) (Booster.Type.releaseDate booster)
        others <- Map.traverseWithKey (\code path -> either (const Nothing) (Just . setOf code) <$> Boosters.load path) (Map.difference paths named)
        let listed = Web.Tournament.setsOf named (Map.mapMaybe id others) (Map.keys paths)
        IORef.modifyIORef' (loaded shell) $ \l -> l {boosterSets = Just (Maybe.mapMaybe (\set -> (,) set <$> Map.lookup (Web.Tournament.code set) paths) listed)}
      readCards = do
        let root = Registry.rootIn Browser.dataRoot
        bundles <- traverse ByteString.readFile (Registry.bundlePaths Browser.dataRoot)
        let files = Registry.readBundles root bundles
            byFile = LazyMap.fromList (fmap (fmap Registry.parseCard) files)
        _ <- Exception.evaluate (LazyMap.size byFile)
        IORef.modifyIORef' (loaded shell) $ \l -> l {cards = Just byFile, severalFaced = fmap (\(path, _) -> (path, Map.findWithDefault (Left Text.empty) path byFile)) (Registry.readBundles root (take 1 bundles)), characteristics = fmap (fmap Registry.parseCharacteristics) files, printed = fmap (\(path, bytes) -> (Registry.parsePrinted bytes, Map.findWithDefault (Left Text.empty) path byFile)) files}
   in do
        now <- IORef.readIORef (loaded shell)
        chosen <- IORef.readIORef (yourDeck shell)
        let ready n = Loading.ready n (loading now)
            -- The deck chosen, else any, read and checked ahead of Start, which
            -- builds the indexes every deck's reading shares.
            lookAhead = do
              reg <- registry now
              files <- deckFiles now
              (name, path) <- Monad.mplus (chosen >>= \name -> fmap ((,) name) (Map.lookup name files)) (Map.lookupMin files)
              Monad.guard (ready Loading.MkRules && readAhead now /= Just name)
              pure $ do
                contents <- Encoding.Extra.decodeUtf8Lenient <$> ByteString.readFile path
                checks <- checksOf shell
                _ <- Exception.evaluate (Set.size (DeckFacts.legalFormats reg checks contents))
                IORef.modifyIORef' (loaded shell) $ \l -> l {readAhead = Just name}
            buildRegistry = case cards now of
              Just byFile
                | ready Loading.MkRules,
                  Maybe.isNothing (registry now) -> Just $ do
                    let files = LazyMap.toList byFile
                    built <- Registry.bundledRegistry Browser.dataRoot files
                    IORef.modifyIORef' (loaded shell) $ \l -> l {registry = Just (Registry.withCharacteristics (Registry.rootIn Browser.dataRoot) (severalFaced now) files (characteristics now) built)}
              _ -> Nothing
            readColours = case (cards now, unread now) of
              (Just byFile, _ : _) -> Just $ do
                let root = Registry.rootIn Browser.dataRoot
                let (batch, rest) = splitAt 8 (unread now)
                    colours = Lobby.colourIn root byFile
                read' <- Traversable.for batch $ \(name, path) -> do
                  contents <- Encoding.Extra.decodeUtf8Lenient <$> ByteString.readFile path
                  size <- Exception.evaluate (Lobby.mainCount contents)
                  shape <- Exception.evaluate (DeckFacts.curveOf root byFile contents)
                  _ <- Exception.evaluate (Foldable.sum shape)
                  Exception.evaluate . (,) name . (,,) size shape $! Lobby.deckColours colours contents
                IORef.modifyIORef' (loaded shell) $ \l ->
                  l
                    { palette =
                        Map.union
                          ( Map.fromList
                              ( do
                                  (name, (_, _, colours')) <- read'
                                  pure (name, colours')
                              )
                          )
                          (palette l),
                      deckSizes =
                        Map.union
                          ( Map.fromList
                              ( do
                                  (name, (size, _, _)) <- read'
                                  pure (name, size)
                              )
                          )
                          (deckSizes l),
                      deckCurves =
                        Map.union
                          ( Map.fromList
                              ( do
                                  (name, (_, shape, _)) <- read'
                                  pure (name, shape)
                              )
                          )
                          (deckCurves l),
                      unread = rest
                    }
              _ -> Nothing
            -- The card search's index, 500 cards a batch, timed to the console.
            buildIndex = case (cards now, indexing now) of
              (Just _, Nothing)
                | indexWanted now,
                  Maybe.isNothing (cardIndex now) -> Just $ do
                    began <- Clock.getMonotonicTime
                    IORef.modifyIORef' (loaded shell) $ \l -> l {indexing = Just (Seq.empty, began)}
              (_, Just (built, began)) -> Just $ do
                let (batch, rest) = splitAt 500 (printed now)
                    entries = Seq.fromList (Maybe.mapMaybe (uncurry CardIndex.entryRead) batch)
                _ <- Exception.evaluate (Foldable.foldr (\e n -> Text.length (CardIndex.folded e) + n) 0 entries)
                if Foldable.null rest
                  then do
                    ended <- Clock.getMonotonicTime
                    let done = built <> entries
                    Browser.logLine (Text.pack ("Indexed " <> show (Seq.length done) <> " cards in " <> show (ended - began) <> " s"))
                    IORef.modifyIORef' (loaded shell) $ \l -> l {indexing = Nothing, cardIndex = Just done, printed = []}
                  else IORef.modifyIORef' (loaded shell) $ \l -> l {indexing = Just (built <> entries, began), printed = rest}
              _ -> Nothing
            -- The legality table and the built formats' checks the deck
            -- checks read, a batch of their own.
            loadChecks = case (registry now, unchecked now, builtChecks now) of
              (Just _, _ : _, Nothing) | ready Loading.MkRules -> Just (Monad.void (checksOf shell))
              _ -> Nothing
            -- One deck a batch checked against every built format, and a
            -- saved one against its header's.
            checkDecks = case (registry now, unchecked now) of
              (Just reg, _ : _) | ready Loading.MkRules -> Just $ do
                let (batch, rest) = splitAt 1 (unchecked now)
                found <- Traversable.for batch $ \(name, path) -> do
                  contents <- Encoding.Extra.decodeUtf8Lenient <$> ByteString.readFile path
                  problems <- if DeckBrowser.isSaved name then fst <$> deckProblems shell reg contents else pure []
                  legal <- (\checks -> DeckFacts.legalFormats reg checks contents) <$> checksOf shell
                  _ <- Exception.evaluate (Set.size legal)
                  pure (name, (problems, legal))
                IORef.modifyIORef' (loaded shell) $ \l ->
                  l
                    { illegal = Map.union (Map.filter (not . Foldable.null) (fmap fst (Map.fromList found))) (Foldable.foldr (Map.delete . fst) (illegal l) batch),
                      legalIn = Map.union (fmap snd (Map.fromList found)) (legalIn l),
                      unchecked = rest
                    }
              _ -> Nothing
            steps =
              [ Monad.guard (ready Loading.MkDecks && Maybe.isNothing (deckFiles now)) >> Just readDecks,
                Monad.guard (ready Loading.MkCards && Maybe.isNothing (cards now)) >> Just readCards,
                Monad.guard (ready Loading.MkBoosters && Maybe.isJust (deckFiles now) && Maybe.isNothing (boosterSets now)) >> Just readSets
              ]
                <> (Monad.guard (indexWaited now) *> [buildIndex])
                <> [buildRegistry, Monad.guard (Maybe.isJust (deckFiles now) && not (factsRead now)) >> Just readFacts, lookAhead, readColours, buildIndex, loadChecks, checkDecks]
        case Maybe.catMaybes steps of
          step : _ -> step >> pure True
          [] -> pure False

message :: [String] -> Html.Html msg
message said = Element.el "main" ["message"] [] (fmap (\t -> Element.el "p" [] [] [Element.string t]) said)
