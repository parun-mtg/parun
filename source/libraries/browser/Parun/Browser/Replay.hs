{-# LANGUAGE Safe #-}

-- | A scenario replayed on the page (#8821): each position reached by
-- replaying the timeline from the board with the test runner's own run
-- (Parun.Scenario.replay), shown as a chosen seat sees it
-- (Parun.Web.Replay), and played on by hand from one (#8871). The shell
-- (Parun.Browser.Shell) lists them and moves between these.
module Parun.Browser.Replay where

import qualified Control.Exception as Exception
import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.ByteString as ByteString
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.IORef as IORef
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Browser as Browser
import qualified Parun.Engine.PlayerView as PlayerView.Engine
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Interpreter as Interpreter
import qualified Parun.Play.Wording as Wording
import qualified Parun.Registry as Registry
import qualified Parun.Scenario as Scenario
import qualified Parun.Scenario.Load as Load
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Puzzle as Puzzle
import qualified Parun.Types.Scenario as Scenario.Type
import qualified Parun.Types.Stop as Stop
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Web.Card as Web.Card
import qualified Parun.Web.History as History
import qualified Parun.Web.Question as Web.Question
import qualified Parun.Web.Replay as Web.Replay
import qualified Parun.Web.Scenario as Web.Scenario
import qualified Parun.Web.Screen as Screen
import qualified Parun.Web.Seat as Seat

-- | The scenarios' names, the manifest's themes (or why it does not
-- decode), and each scenario's description from the titles
-- (Parun.Scenario.Load.titlesPath), none where they are missing or do not
-- decode, once the scenarios have arrived.
listing :: IO (Either Text.Text (Map.Map Text.Text [Text.Text]), Map.Map Text.Text Text.Text, [Text.Text])
listing = do
  let root = Load.rootIn Browser.dataRoot
  paths <- Load.listRoot root
  themes <- Load.parseManifest <$> ByteString.readFile (Load.manifestPath Browser.dataRoot)
  titles <- Exception.try (ByteString.readFile (Load.titlesPath Browser.dataRoot))
  let described = either (const Map.empty) (Either.fromRight Map.empty . Load.parseTitles) (titles :: Either Exception.IOException ByteString.ByteString)
  pure (themes, described, fmap (Web.Scenario.nameOf root) paths)

-- | The scenario named (a file name beneath data/scenarios, less its
-- extension), or why it does not decode.
decode :: Text.Text -> IO (Either String Scenario.Type.Scenario)
decode name = do
  let root = Load.rootIn Browser.dataRoot
  (_, decoded) <- Load.loadFile (root <> "/" <> Text.unpack name <> ".json")
  pure (either (Left . Text.unpack) Right decoded)

-- | Every puzzle, by its name (a file name beneath data/puzzles, less its
-- extension), or why one does not decode, once the decks have arrived.
puzzles :: IO (Either Text.Text [(Text.Text, Puzzle.Puzzle)])
puzzles = do
  let root = Load.puzzlesIn Browser.dataRoot
      named path decoded =
        let name = Web.Scenario.nameOf root path
         in Bifunctor.bimap (\problem -> Text.pack "The puzzle " <> name <> Text.pack " does not decode: " <> problem) ((,) name) decoded
  paths <- Load.listRoot root
  sequenceA <$> traverse (\path -> named path . Load.parsePuzzle <$> ByteString.readFile path) paths

-- | Where the replay was left for.
data Exit
  = MkToList
  | -- | Plays on from this position, the host at the seat viewed as
    -- (Web.Replay.MkBranch).
    MkPlayOn Natural.Type.Natural PlayerId.PlayerId

-- | The scenario at a position as a seat sees it (the player's of a game
-- finished here, `played`, else the first), replayed afresh at each position
-- the page goes to, each told to `moved`, until the page leaves it, stepping on
-- by itself while played, until the end; a game finished here names each seat
-- by who played it (History.seatNames) and by its name (History.naming), and
-- says how it ended at the end; a scenario names each by its number, and its
-- lines name each as the table does (Web.Replay.tableNames). The state at each
-- position a turn begins is kept once reached, and the log each seat read
-- through it once read, for the log of every later position
-- (Web.Replay.earlier); so is what each run keeps for the next to resume from
-- (Scenario.replay). A puzzle's (`solution`) is not played on from. While no
-- tap waits, the runs go on ahead a few positions at a time, so a later
-- position is kept before it is asked for; a step's taps queued while the
-- engine works add up to one move.
viewer :: (Stack.HasCallStack) => Browser.Page Screen.Event -> (Natural.Type.Natural -> IO ()) -> Registry.Registry Identity.Identity -> Text.Text -> Maybe History.Game -> Bool -> Scenario.Type.Scenario -> Natural.Type.Natural -> IO Exit
viewer page moved registry name played solution scenario given = do
  kept <- IORef.newIORef Map.empty
  logs <- IORef.newIORef Map.empty
  resumable <- IORef.newIORef Scenario.keeping
  furthest <- IORef.newIORef 0
  let count = Natural.length (Scenario.Type.timeline scenario)
      labelled = Web.Scenario.seatsOf scenario
      names = foldMap History.seatNames played
      called = maybe Wording.unnamed History.naming played
      seats = Web.Replay.seatsNamed called names labelled
      -- A game finished here names its seats by who played them; a
      -- scenario's lines name them as the table does to the seat viewed as.
      lineNames viewing = if Maybe.isJust played then names else Web.Replay.tableNames called viewing labelled
      seen = played >>= History.viewerLabel
      lookUp = Identity.runIdentity . Interpreter.chosenCard registry
      starts = Web.Replay.turnStarts (Foldable.toList (Scenario.Type.timeline scenario))
      outcome = foldMap (Text.unwords . History.said) played
      -- The run to a position, its state kept where a turn begins, resumed
      -- from what the runs before it kept.
      run at = do
        before <- IORef.readIORef resumable
        (after, stop) <- Exception.evaluate (Identity.runIdentity $ Scenario.replay registry before (Just at) scenario)
        IORef.writeIORef resumable after
        Monad.when (Foldable.elem at starts) (either (const (pure ())) (IORef.modifyIORef' kept . Map.insert at . Stop.state) stop)
        -- A failure fails every later position too: none is left to run.
        IORef.modifyIORef' furthest (max (either (const count) (const at) stop))
        pure stop
      -- The turns' starts before it run first, so the run to it is the
      -- one paused there, which the next step goes on from.
      reach at = moved at >> Foldable.traverse_ stateAt (filter (< at) starts) >> run at
      -- The run a few positions past the furthest any reached, no further
      -- than the next turn's start (which it keeps), if one is left:
      -- whether it ran. Each run gives the page a turn after it, so runs
      -- of a few positions keep a tap's wait short at little cost.
      ahead = do
        reached <- IORef.readIORef furthest
        if reached >= count then pure False else True <$ run (min (reached + 8) (Web.Replay.stepTo starts count reached Web.Replay.MkTurnOn))
      -- The next tap, the runs going on ahead while none waits.
      awaiting = do
        waiting <- Browser.pending page
        ran <- if waiting then pure False else ahead
        if ran then Browser.pause >> awaiting else Browser.next page
      stepOf (event, _) = case event of
        Screen.MkReplay (Web.Replay.MkStep way) -> Just way
        _ -> Nothing
      scrubOf (event, v) = case event of
        Screen.MkReplay Web.Replay.MkScrub -> Just v
        _ -> Nothing
      -- The state at a position where a turn begins, unless the run failed first.
      stateAt s = do
        known <- Map.lookup s <$> IORef.readIORef kept
        maybe (fmap (either (const Nothing) (Just . Stop.state)) (run s)) (pure . Just) known
      -- The log as the seat read it at the positions before this one where
      -- a turn begins, each turn's read once.
      earlierOf viewing at = Foldable.foldlM (readTo viewing) Web.Replay.unread (filter (< at) starts)
      readTo viewing logged s = do
        known <- Map.lookup (viewing, s) <$> IORef.readIORef logs
        case known of
          Just through -> pure through
          Nothing -> do
            state <- stateAt s
            let through = maybe logged (Web.Replay.readOn called logged . pure . PlayerView.Engine.viewFor (Viewpoint.Seat viewing)) state
            through <$ IORef.modifyIORef' logs (Map.insert (viewing, s) through)
      go playing at stop viewing before = do
        earlier <- earlierOf viewing at
        held <- Browser.printed page
        let readingOf = Seat.readingIn held lookUp
            drawn = Web.Scenario.frameOf lookUp (lineNames viewing) name scenario seats count playing at stop viewing Nothing
            -- The printed texts may have come since it was read.
            reading = do
              r <- before
              board <- Web.Replay.board drawn
              again <- readingOf board (Web.Card.object r) (Web.Card.pinned r)
              pure again {Web.Card.choice = Web.Card.choice r}
            frame = drawn {Web.Replay.reading = reading, Web.Replay.earlier = earlier, Web.Replay.outcome = outcome, Web.Replay.kept = fmap History.key played, Web.Replay.solution = solution}
        Browser.display page . fmap Screen.MkReplay $ Web.Replay.view called frame
        (tapped, value) <- awaiting
        let moveTo target = if target == at then go playing at stop viewing Nothing else reach target >>= \next -> go (playing && target < count) target next viewing Nothing
            read' object pinned = Web.Replay.board frame >>= \board -> readingOf board object pinned
            tappedOpen = maybe False Web.Card.pinned reading
            askingPrinted event = Monad.when (Web.Question.showsPrinted event) (Browser.askPrinted page (Screen.MkReplay (Web.Replay.MkTable Web.Question.MkPrintedTexts)))
        case tapped of
          Screen.MkReplay event -> case event of
            Web.Replay.MkStep way -> do
              queued <- Browser.takeQueued page stepOf
              moveTo (Foldable.foldl' (Web.Replay.stepTo starts count) at (way : queued))
            Web.Replay.MkScrub -> do
              queued <- Browser.takeQueued page scrubOf
              maybe (go playing at stop viewing reading) (moveTo . min count) (Web.Replay.scrubbedTo (value : queued))
            Web.Replay.MkPlay on -> go (on && at < count) at stop viewing reading
            Web.Replay.MkSeat pid -> go playing at stop pid reading
            Web.Replay.MkTable event'@(Web.Question.MkRead object) -> askingPrinted event' >> go playing at stop viewing (Foldable.asum [read' object True, reading])
            Web.Replay.MkTable (Web.Question.MkPeek object) | not tappedOpen -> go playing at stop viewing (Foldable.asum [read' object False, reading])
            Web.Replay.MkTable Web.Question.MkUnpeek | not tappedOpen -> go playing at stop viewing Nothing
            Web.Replay.MkTable Web.Question.MkPrintedTexts -> go playing at stop viewing reading
            Web.Replay.MkTable event'@(Web.Question.MkSwitch v) -> askingPrinted event' >> go playing at stop viewing (fmap (\r -> r {Web.Card.choice = Just v}) reading)
            Web.Replay.MkTable Web.Question.MkClose -> go playing at stop viewing Nothing
            Web.Replay.MkDownload k -> Foldable.traverse_ (downloadPlayed k) played >> go playing at stop viewing reading
            Web.Replay.MkBranch -> pure (MkPlayOn at viewing)
            Web.Replay.MkBack -> pure MkToList
            _ -> go playing at stop viewing reading
          _ -> go playing at stop viewing reading
      first = min count given
  stop <- reach first
  go False first stop (maybe (PlayerId.MkPlayerId 0) fst (Maybe.listToMaybe (filter ((\x -> Foldable.elem x seen) . snd) labelled <> labelled))) Nothing

-- | Saves the scenario file of the game finished here of this key to the
-- player's device, named by when it ended (History.fileName).
downloadPlayed :: Text.Text -> History.Game -> IO ()
downloadPlayed k game = Browser.download (History.fileName game) =<< Browser.playedScenario k
