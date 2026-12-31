{-# LANGUAGE Safe #-}

-- | A page driven through the wasm backend's JavaScript FFI: Haskell shows
-- views and waits for the events their handlers take. The page's script
-- (@source/web/page.js@) applies the patches and reports events, through the
-- Web Worker the engine runs in (@source/web/engine.js@).
module Parun.Browser where

import qualified Control.Exception as Exception
import Control.Monad ((>=>))
import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.IORef as IORef
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence (ViewL ((:<)), (|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Exceptions.Expired as Expired
import qualified Parun.Exceptions.Interrupted as Interrupted
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Extra.Clock as Clock
import qualified Parun.Extra.Exception as Exception.Extra
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Interpreter as Interpreter
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.PrintedTexts as PrintedTexts
import qualified Parun.Registry as Registry
import qualified Parun.Trustworthy.Wasm as Prim
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Web.Catalog as Catalog
import qualified Parun.Web.Diff as Diff
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Patch as Patch
import qualified Parun.Web.Printed as Printed
import qualified Parun.Web.Route as Route
import qualified Parun.Web.Wire as Wire

-- | The data directory, which source/web/engine.js mounts at /data: a
-- reactor has no command line to name another. Absolute, so nothing hangs on
-- how WASI resolves a relative path.
dataRoot :: DataRoot.DataRoot
dataRoot = DataRoot.MkDataRoot "/data"

-- | What a card sheet reads, from this registry.
catalogOf :: Registry.Registry Identity.Identity -> Catalog.Catalog InvalidCorpus.InvalidCorpus
catalogOf registry = Catalog.MkCatalog {Catalog.cardNamed = Identity.runIdentity . Interpreter.chosenCard registry, Catalog.rarityOf = Registry.rarityAt registry}

-- | The views the page showed lately, the last the one it shows, the events
-- its handlers took that no one has waited for yet, each with the value of
-- the element it came from, the data chunks that arrived since last read,
-- what the page's data channels said since, what takes a tap while a
-- channel is waited on (meanwhile), whether what they say is held for a
-- game set aside (aside), when, on the monotonic clock in seconds, waiting
-- gives up (within), the data channel whose word gives it up (heeding), and
-- what reads each data channel heard while the page waits (hearing), what
-- it has of the printed texts (printed), the message that says their
-- chunk came or failed, with whether it came once it has, and the channels
-- minded for as long as a game lasts, with what takes all they say (minding),
-- the build the page runs (Parun.Web.Link), and the channels opened whose
-- first message, which tells the other page's build, is yet to come.
data Page msg = MkPage
  { shown :: IORef.IORef (Seq.Seq (Wire.Shown msg)),
    taken :: IORef.IORef (Seq.Seq (msg, Text.Text)),
    arrived :: IORef.IORef (Seq.Seq Arrival),
    heard :: IORef.IORef (Seq.Seq Linked),
    tapped :: IORef.IORef (Maybe ((msg, Text.Text) -> IO ())),
    held :: IORef.IORef Bool,
    due :: IORef.IORef (Maybe Double),
    heeded :: IORef.IORef (Maybe (Int, Text.Text -> IO Bool)),
    texts :: IORef.IORef Printed.Texts,
    texting :: IORef.IORef (Maybe msg, Maybe Bool),
    hearers :: IORef.IORef (IO (Map.Map Int (IO ()))),
    unheard :: IORef.IORef (Set.Set Int),
    minder :: IORef.IORef (Maybe (Int -> IO Bool, Linked -> IO ())),
    build :: Text.Text,
    unmet :: IORef.IORef (Set.Set Int)
  }

-- | What a data channel to another browser said (page.js), by the number
-- the engine gave it: "offer" with the link to send (linkHost), "reply"
-- with the code to send back (linkJoin), "open", "message" with a line, or
-- "closed".
data Linked = MkLinked
  { link :: Int,
    kind :: Text.Text,
    said :: Text.Text
  }
  deriving (Eq, Show)

-- | A chunk of the data directory (engine.js) merged into it, or failed:
-- "decks", "cards-0" to "cards-3", "rules", "scenarios", a shard of them
-- (Parun.Web.Loading.shardOf), "boosters" or "printed".
data Arrival
  = MkArrived Text.Text
  | MkFailed Text.Text
  deriving (Eq, Show)

-- | What woke the page's loop: a tap, a chunk, or a data channel.
data Input msg
  = MkTap msg Text.Text
  | MkArrival Arrival
  | MkLink Linked

-- | A page of this build showing nothing yet, its events listened for.
mount :: (Eq msg) => Text.Text -> IO (Page msg)
mount running = do
  page <- MkPage <$> IORef.newIORef Seq.empty <*> IORef.newIORef Seq.empty <*> IORef.newIORef Seq.empty <*> IORef.newIORef Seq.empty <*> IORef.newIORef Nothing <*> IORef.newIORef False <*> IORef.newIORef Nothing <*> IORef.newIORef Nothing <*> IORef.newIORef Printed.MkComing <*> IORef.newIORef (Nothing, Nothing) <*> IORef.newIORef (pure Map.empty) <*> IORef.newIORef Set.empty <*> IORef.newIORef Nothing <*> pure running <*> IORef.newIORef Set.empty
  listen =<< wrap (dispatch page)
  pure page

-- | Brings the page to the view, its version the next unless nothing changed
-- (Wire.nextVersion): the patches from the last one, or the whole view the
-- first time. Patches are sent even when there are none, which tells the page
-- the tap it shows busy is answered.
display :: Page msg -> Html.Html msg -> IO ()
display page html = do
  history <- IORef.readIORef $ shown page
  let before = latest history
      ps = maybe (Seq.singleton $ Patch.MkReplace Seq.empty html) ((\x -> Diff.diff x html) . Wire.view) before
      version = Wire.nextVersion (fmap Wire.version before) ps
  IORef.writeIORef (shown page) $ Wire.remember (Wire.MkShown version html ps) history
  json <- Exception.evaluate $ Wire.patches version ps
  applyJson $ Prim.toJSString json

-- | The view the page shows, if any.
showing :: Page msg -> IO (Maybe (Html.Html msg))
showing = fmap (fmap Wire.view . latest) . IORef.readIORef . shown

latest :: Seq.Seq a -> Maybe a
latest history = case Seq.viewr history of
  _ Seq.:> x -> Just x
  Seq.EmptyR -> Nothing

-- | The next event the shown view's handlers take, waiting for one, the
-- printed texts coming (askPrinted) among them.
next :: (Stack.HasCallStack) => Page msg -> IO (msg, Text.Text)
next page = do
  collect page
  queued <- IORef.atomicModifyIORef' (taken page) $ \events -> case Seq.viewl events of
    event :< rest -> (rest, Just event)
    Seq.EmptyL -> (events, Nothing)
  maybe (waitOn page >> next page) pure queued

-- | The next chunk arrived, else the next tap, else what a data channel
-- said, waiting for any.
nextInput :: (Stack.HasCallStack) => Page msg -> IO (Input msg)
nextInput page = do
  collect page
  chunk <- IORef.atomicModifyIORef' (arrived page) $ \chunks -> case Seq.viewl chunks of
    c :< rest -> (rest, Just c)
    Seq.EmptyL -> (chunks, Nothing)
  case chunk of
    Just c -> pure (MkArrival c)
    Nothing -> do
      queued <- pending page
      if queued
        then fmap (uncurry MkTap) (next page)
        else takeLinked page >>= maybe (waitOn page >> nextInput page) (pure . MkLink)

-- | The chunks arrived since last asked, without waiting.
arrivals :: Page msg -> IO [Arrival]
arrivals page = do
  collect page
  fmap Foldable.toList . IORef.atomicModifyIORef' (arrived page) $ \cs -> (Seq.empty, cs)

-- | Asks for the printed texts, unless the page has them, `msg` taken as an
-- event once they come or fail; asking again after they failed tries anew.
askPrinted :: Page msg -> msg -> IO ()
askPrinted page msg = do
  now <- printed page
  case now of
    Printed.MkHeld _ -> pure ()
    _ -> do
      IORef.writeIORef (texts page) Printed.MkComing
      IORef.modifyIORef' (texting page) (\(_, came) -> (Just msg, if came == Just False then Nothing else came))
      want printedChunk

-- | What the page has of the printed texts, read here once they have come.
printed :: Page msg -> IO Printed.Texts
printed page = do
  collect page
  now <- IORef.readIORef (texts page)
  (_, came) <- IORef.readIORef (texting page)
  case (now, came) of
    (Printed.MkComing, Just True) -> do
      began <- Clock.getMonotonicTime
      read' <- Exception.try (PrintedTexts.load (PrintedTexts.pathIn dataRoot))
      let failed problem = Printed.MkFailed <$ logLine (Text.pack "The printed texts did not load: " <> problem)
      loaded <- case read' of
        Left problem -> failed (Text.pack (Exception.displayException (problem :: Exception.IOException)))
        Right decoded -> either failed (pure . Printed.MkHeld) decoded
      IORef.writeIORef (texts page) loaded
      ended <- Clock.getMonotonicTime
      logLine (Text.pack ("Read the printed texts in " <> show (ended - began) <> " s"))
      pure loaded
    (Printed.MkComing, Just False) -> Printed.MkFailed <$ IORef.writeIORef (texts page) Printed.MkFailed
    _ -> pure now

-- | The printed texts' chunk (script/build-web.sh).
printedChunk :: Text.Text
printedChunk = Text.pack "printed"

-- | Asks the worker to fetch this chunk next (engine.js), the scenarios' list
-- and shards, the printed texts and the boosters only once asked for.
want :: Text.Text -> IO ()
want = wantChunk . Prim.toJSString . Text.unpack

-- | Has the worker take this shard of the scenarios out of the data directory.
release :: Text.Text -> IO ()
release = releaseChunk . Prim.toJSString . Text.unpack

-- | Saves a deck list under this slug: the worker writes it beneath the
-- deck root at once (engine.js), and the page keeps it for later visits.
saveDeck :: Text.Text -> Text.Text -> IO ()
saveDeck slug contents = saveJs (Prim.toJSString (Text.unpack slug)) (Prim.toJSString (Text.unpack contents))

-- | Keeps your name (Parun.Web.Name) for later visits, none for empty:
-- the page keeps it (page.js), and passes it on as parun_name (engine.js).
keepName :: Text.Text -> IO ()
keepName = keepNameJs . Prim.toJSString . Text.unpack

-- | Keeps the event in progress (Parun.Web.Tournament.encode) for later
-- visits, none for empty: the page keeps it (page.js), and passes it on as
-- parunKeptEvent (engine.js).
keepEvent :: Text.Text -> IO ()
keepEvent = keepEventJs . Prim.toJSString . Text.unpack

-- | Writes a line to the browser's console.
logLine :: Text.Text -> IO ()
logLine = logJs . Prim.toJSString . Text.unpack

-- | Deletes the deck list saved under this slug, from the worker and the
-- page alike.
forgetDeck :: Text.Text -> IO ()
forgetDeck = forgetJs . Prim.toJSString . Text.unpack

-- | Keeps a game as Parun.Web.Link.saved writes it, in place of
-- any kept before: the page keeps it for a reload to pick up (engine.js).
keepGame :: Text.Text -> IO ()
keepGame = keepGameJs . Prim.toJSString . Text.unpack

-- | Adds a step's line (Parun.Web.Link.savedStep) to the game kept.
keepStep :: Text.Text -> IO ()
keepStep = keepStepJs . Prim.toJSString . Text.unpack

-- | Takes the last reply's line back from the game kept, a handover's
-- after it kept.
retractReply :: IO ()
retractReply = retractReplyJs

-- | Tells the page the running clock's line (Parun.Web.Link.savedRunning),
-- which it adds to the game kept, stamped, as it hides or unloads, until
-- the next step is kept.
keepRunning :: Text.Text -> IO ()
keepRunning = keepRunningJs . Prim.toJSString . Text.unpack

-- | Forgets the game kept, once it is over.
forgetGame :: IO ()
forgetGame = forgetGameJs

-- | How the address bar moves to a screen's query (Parun.Web.Route).
data Moving
  = -- | A new entry of the browser's history, which back leaves.
    MkPush
  | -- | In place of the entry shown.
    MkReplace
  deriving (Eq, Show)

-- | Puts this query in the address bar, unless it is there already.
locate :: Moving -> Text.Text -> IO ()
locate moving query = case moving of
  MkPush -> pushJs (Prim.toJSString (Text.unpack query))
  MkReplace -> replaceJs (Prim.toJSString (Text.unpack query))

-- | The game the page kept when it loaded, empty if none.
keptGame :: IO Text.Text
keptGame = fmap (Text.pack . Prim.fromJSString) keptGameJs

-- | The event the page kept as it loaded (keepEvent), empty where it kept
-- none.
keptEvent :: IO Text.Text
keptEvent = fmap (Text.pack . Prim.fromJSString) keptEventJs

-- | The games this browser finished (Parun.Web.History), each its key and
-- its summary, as the worker read them when the page loaded and kept since.
playedGames :: IO [(Text.Text, Text.Text)]
playedGames = fmap (fmap (fmap (Text.drop 1) . Text.Extra.breakOn (Text.pack "\t")) . filter (not . Text.null) . Text.lines . Text.pack . Prim.fromJSString) playedJs

-- | The scenario file of the finished game of this key, empty if none.
playedScenario :: Text.Text -> IO Text.Text
playedScenario = fmap (Text.pack . Prim.fromJSString) . playedScenarioJs . Prim.toJSString . Text.unpack

-- | Keeps a finished game under its key: its summary line and its scenario
-- file, which the worker keeps for later visits (engine.js).
keepPlayed :: Text.Text -> Text.Text -> Text.Text -> IO ()
keepPlayed k summary scenario = keepPlayedJs (Prim.toJSString (Text.unpack k)) (Prim.toJSString (Text.unpack summary)) (Prim.toJSString (Text.unpack scenario))

-- | Saves this text to the player's device as a file of this name (page.js).
download :: Text.Text -> Text.Text -> IO ()
download name contents = downloadJs (Prim.toJSString (Text.unpack name)) (Prim.toJSString (Text.unpack contents))

-- | Forgets the finished game of this key.
forgetPlayed :: Text.Text -> IO ()
forgetPlayed = forgetPlayedJs . Prim.toJSString . Text.unpack

-- | Forgets every finished game, those another tab kept too.
clearPlayed :: IO ()
clearPlayed = clearPlayedJs

-- | The page's clock: milliseconds since the Unix epoch, and how many
-- minutes it runs ahead of UTC.
clock :: IO (Integer, Integer)
clock = (,) <$> fmap (round :: Double -> Integer) nowJs <*> fmap toInteger aheadJs

-- | Moves the chunks the worker named since last asked onto the page's own
-- queue, and takes the message waiting on the printed texts' (askPrinted) as
-- an event.
collect :: Page msg -> IO ()
collect page = do
  names <- fmap (Text.lines . Text.pack . Prim.fromJSString) takeArrivals
  let arrival n = maybe (MkArrived n) MkFailed (Text.stripPrefix (Text.pack "!") n)
  Monad.unless (Foldable.null names) . IORef.atomicModifyIORef' (arrived page) $ \cs -> (cs <> Seq.fromList (fmap arrival names), ())
  let came = Maybe.listToMaybe (Maybe.mapMaybe (\n -> if n == printedChunk then Just True else if n == Text.cons '!' printedChunk then Just False else Nothing) names)
  Foldable.for_ came $ \well -> do
    waiting <- IORef.atomicModifyIORef' (texting page) (\(msg, _) -> ((Nothing, Just well), msg))
    Foldable.for_ waiting $ \msg -> IORef.atomicModifyIORef' (taken page) $ \events -> (events |> (msg, Text.empty), ())

-- | What a data channel said first since last asked, without waiting;
-- nothing while a game is set aside (aside).
takeLinked :: Page msg -> IO (Maybe Linked)
takeLinked page = do
  holding <- IORef.readIORef (held page)
  if holding then pure Nothing else takeLinkedWith page (const True)

-- | What this data channel said first since last asked, waiting for it;
-- what the others say stays for later, and each tap taken meanwhile goes to
-- the handler 'meanwhile' gives, if any.
nextLinked :: (Stack.HasCallStack) => Page msg -> Int -> IO Linked
nextLinked page n =
  let waiting = do
        handler <- IORef.readIORef (tapped page)
        queued <- pending page
        case handler of
          Just handle | queued -> next page >>= handle
          _ -> waitOn page
        nextLinked page n
   in takeLinkedWith page ((== n) . link) >>= maybe waiting pure

-- | Runs `action`, each tap taken while it waits on a data channel
-- (nextLinked) given to `handle`: the page stays live while another
-- browser decides.
meanwhile :: Page msg -> ((msg, Text.Text) -> IO ()) -> IO a -> IO a
meanwhile page handle action = do
  before <- IORef.atomicModifyIORef' (tapped page) $ \h -> (Just handle, h)
  Exception.finally action (IORef.writeIORef (tapped page) before)

-- | Runs `action` with a game set aside: what every data channel says is
-- held for the game (takeLinked), and no tap goes to its waiting
-- (meanwhile), so the home screen can run while another browser decides.
aside :: Page msg -> IO a -> IO a
aside page action = do
  before <- IORef.atomicModifyIORef' (held page) (\h -> (True, h))
  waiter <- IORef.atomicModifyIORef' (tapped page) (\h -> (Nothing, h))
  Exception.finally action (IORef.writeIORef (held page) before >> IORef.writeIORef (tapped page) waiter)

takeLinkedWith :: Page msg -> (Linked -> Bool) -> IO (Maybe Linked)
takeLinkedWith page wanted = do
  gather page
  IORef.atomicModifyIORef' (heard page) $ \ls -> case Seq.findIndexL wanted ls of
    Just i -> (Seq.deleteAt i ls, Seq.lookup i ls)
    Nothing -> (ls, Nothing)

-- | Moves what the data channels said since last asked onto the page's own
-- queue, warning where one's first message is from another build (Link.drift).
gather :: Page msg -> IO ()
gather page =
  let linkedOf value = do
        fields <- Common.asObject value
        MkLinked
          <$> (Common.field "seat" fields >>= Common.asInteger >>= maybe (Left (Text.pack "not a channel")) Right . Integer.toInt)
          <*> (Common.field "kind" fields >>= Common.asText)
          <*> (Common.field "text" fields >>= Common.asText)
   in do
        received <- fmap (Text.lines . Text.pack . Prim.fromJSString) takeLinks
        let parsed = foldMap (either (const []) pure . (Common.parse >=> linkedOf)) received
        Monad.unless (Foldable.null parsed) . IORef.atomicModifyIORef' (heard page) $ \ls -> (ls <> Seq.fromList parsed, ())
        Foldable.for_ parsed $ \told -> case Text.unpack (kind told) of
          "open" -> IORef.modifyIORef' (unmet page) (Set.insert (link told))
          "message" -> do
            first <- Set.member (link told) <$> IORef.readIORef (unmet page)
            Monad.when first $ do
              IORef.modifyIORef' (unmet page) (Set.delete (link told))
              Foldable.traverse_ (warnJs . Prim.toJSString . Text.unpack) (Link.drift (build page) (said told))
          _ -> pure ()

-- | Data channel `n` as one end of a link (Parun.Web.Link), each message
-- stamped with this build.
channel :: (Stack.HasCallStack) => Page msg -> Int -> Link.Channel IO
channel page n =
  let receive = do
        heard' <- nextLinked page n
        case Text.unpack (kind heard') of
          "message" -> pure (either (const Nothing) Just (Link.decode (said heard')))
          "closed" -> pure Nothing
          _ -> receive
   in Link.MkChannel (linkSend n . Link.encode (build page)) receive

-- | Opens data channel `n`, for a seat a guest plays in a game at this
-- stage: page.js says "offer" with the link to send them once it is made,
-- naming the join screen for that stage (Parun.Web.Route).
linkHost :: Int -> Route.Stage -> IO ()
linkHost n stage = hostJs n (Prim.toJSString (Text.unpack (Route.render (Route.MkJoin stage))))

-- | Connects data channel `n` with the code its guest sent back.
linkAccept :: Int -> Text.Text -> IO ()
linkAccept n code = acceptJs n (Prim.toJSString (Text.unpack code))

-- | Answers a host's code on data channel `n`: page.js says "reply" with
-- the code to send back once it is made.
linkJoin :: Int -> Text.Text -> IO ()
linkJoin n code = joinJs n (Prim.toJSString (Text.unpack code))

-- | Sends a line over data channel `n`.
linkSend :: Int -> Text.Text -> IO ()
linkSend n line = sendJs n (Prim.toJSString (Text.unpack line))

-- | Closes data channel `n`, if open.
linkClose :: Int -> IO ()
linkClose = closeJs

-- | Whether an event taken waits to be read.
pending :: Page msg -> IO Bool
pending page = collect page >> not . Seq.null <$> IORef.readIORef (taken page)

-- | Gives the page a turn: its events reach the handlers before this returns.
pause :: IO ()
pause = pausePromise >>= \() -> pure ()

-- | The events taken that `wanted` takes (given each with its value), from
-- the first on until one it does not, without waiting: the page given a turn
-- first, so the taps sent while the engine worked have arrived.
takeQueued :: Page msg -> ((msg, Text.Text) -> Maybe a) -> IO [a]
takeQueued page wanted = do
  pause
  IORef.atomicModifyIORef' (taken page) $ \events ->
    let (front, rest) = Seq.spanl (Maybe.isJust . wanted) events
     in (rest, Maybe.mapMaybe wanted (Foldable.toList front))

-- | Each event taken that no one has waited for yet given to `handle`, in
-- the order taken, without waiting.
drain :: (Stack.HasCallStack) => Page msg -> ((msg, Text.Text) -> IO ()) -> IO ()
drain page handle = do
  queued <- pending page
  Monad.when queued (next page >>= handle >> drain page handle)

-- | Drops the events taken that no one has waited for yet, giving them in
-- the order taken.
flush :: Page msg -> IO [msg]
flush page = IORef.atomicModifyIORef' (taken page) $ \events -> (Seq.empty, fmap fst (Foldable.toList events))

-- | Takes the event the page sent, made on the view of the version it names
-- (Wire.eventAt). One that nothing takes now, its element gone or taking
-- something else, is dropped, and the page told, so it stops showing busy.
dispatch :: (Eq msg) => Page msg -> Prim.JSString -> Prim.JSString -> Prim.JSString -> Prim.JSString -> IO ()
dispatch page event version path value = do
  history <- IORef.readIORef $ shown page
  let text = Text.pack . Prim.fromJSString
  case Wire.eventAt (text event) (text version) (text path) history of
    Just msg -> do
      IORef.atomicModifyIORef' (taken page) $ \events -> (events |> (msg, Text.pack $ Prim.fromJSString value), ())
      wake
    Nothing -> dropped

-- | Waits for the next tap or chunk without taking it.
idle :: (Stack.HasCallStack) => Page msg -> IO ()
idle = waitOn

-- | Runs `action`, Nothing once the monotonic clock reaches `deadline`, in
-- seconds, while it waits on the page (waitOn): a timer wakes the wait
-- then, which gives up.
within :: Page msg -> Double -> IO a -> IO (Maybe a)
within page deadline action = do
  now <- Clock.getMonotonicTime
  before <- IORef.atomicModifyIORef' (due page) (\d -> (Just deadline, d))
  -- A little after, so the wait it wakes finds the deadline passed.
  timer <- armJs (max 0 (deadline - now) * 1000 + 10)
  Exception.finally (Exception.handle (\Expired.MkExpired -> pure Nothing) (fmap Just action)) (disarmJs timer >> IORef.writeIORef (due page) before)

-- | Runs `action`, Nothing once data channel `n` says something while it
-- waits on the page (waitOn), what it said kept for its next read, but a
-- line `skim` reads there and then, which `action` goes on past; not while a
-- game is set aside (aside).
heeding :: Page msg -> Int -> (Text.Text -> IO Bool) -> IO a -> IO (Maybe a)
heeding page n skim action = do
  before <- IORef.atomicModifyIORef' (heeded page) (\h -> (Just (n, skim), h))
  Exception.finally (Exception.handle (\Interrupted.MkInterrupted -> pure Nothing) (fmap Just action)) (IORef.writeIORef (heeded page) before)

-- | Has the page's screen take this event, as though tapped.
tapping :: Page msg -> msg -> IO ()
tapping page event = IORef.atomicModifyIORef' (taken page) (\events -> (events |> (event, Text.empty), ()))

-- | Runs `action`, each data channel `listening` names then read by what it
-- gives for it each time it says something while the page waits (hearNow),
-- but where `action` is 'deaf' to it: each may join or leave them meanwhile.
hearing :: Page msg -> IO (Map.Map Int (IO ())) -> IO a -> IO a
hearing page listening action = do
  before <- IORef.atomicModifyIORef' (hearers page) (\h -> (listening, h))
  Exception.finally action (IORef.writeIORef (hearers page) before)

-- | Runs `action`, data channel `n` not heard meanwhile (hearing): what
-- `action` waits on reads it.
deaf :: Page msg -> Int -> IO a -> IO a
deaf page n action = do
  before <- IORef.atomicModifyIORef' (unheard page) (\s -> (Set.insert n s, s))
  Exception.finally action (IORef.writeIORef (unheard page) before)

-- | Has what waits on data channel `n` find it closed, and no deadline
-- (within) give that wait up: the seat it was asked for is another's now.
hangUp :: Page msg -> Int -> IO ()
hangUp page n = do
  IORef.writeIORef (due page) Nothing
  IORef.atomicModifyIORef' (heard page) (\ls -> (ls |> MkLinked n (Text.pack "closed") Text.empty, ()))

-- | Runs `action`, everything the data channels `theirs` takes say given to
-- `hear` in order as the page waits or takes a turn (mindNow), a game set
-- aside (aside) or not, and nothing else hearing it: each may join or leave
-- them meanwhile.
minding :: Page msg -> (Int -> IO Bool) -> (Linked -> IO ()) -> IO a -> IO a
minding page theirs hear action = do
  before <- IORef.atomicModifyIORef' (minder page) (\m -> (Just (theirs, hear), m))
  Exception.finally action (IORef.writeIORef (minder page) before)

-- | What the channels minded said since given to what hears it, without
-- waiting.
mindNow :: Page msg -> IO ()
mindNow page = do
  minded <- IORef.readIORef (minder page)
  Foldable.for_ minded $ \(theirs, hear) -> do
    gather page
    spoke <- fmap link . Foldable.toList <$> IORef.readIORef (heard page)
    found <- Foldable.foldlM (\one n -> if Maybe.isJust one then pure one else (\yes -> if yes then Just n else Nothing) <$> theirs n) Nothing spoke
    said' <- maybe (pure Nothing) (\n -> takeLinkedWith page ((== n) . link)) found
    Foldable.for_ said' (\linked -> hear linked >> mindNow page)

-- | Whether data channel `n` closed, not read yet: one heard only once a
-- game set aside is taken up again.
closing :: Page msg -> Int -> IO Bool
closing page n = gather page >> Foldable.any (\l -> link l == n && kind l == Text.pack "closed") <$> IORef.readIORef (heard page)

-- | Each data channel heard (hearing) that said a line or closed since,
-- read by its hearer, without waiting; not while a game is set aside
-- (aside). Those minded first (mindNow).
hearNow :: Page msg -> IO ()
hearNow page = do
  mindNow page
  holding <- IORef.readIORef (held page)
  Monad.unless holding $ do
    gather page
    unheard' <- IORef.readIORef (unheard page)
    listening <- flip Map.withoutKeys unheard' <$> Monad.join (IORef.readIORef (hearers page))
    said' <- IORef.readIORef (heard page)
    let spoke n = Foldable.any (\l -> link l == n && Foldable.elem (kind l) [Text.pack "message", Text.pack "closed"]) said'
    Foldable.for_ (Map.toList listening) $ \(n, hear) -> Monad.when (spoke n) (deaf page n hear)

-- | Waits as 'wait' does, giving up (Expired) where the deadline 'within'
-- set has passed, before or after, and (Interrupted) where the data
-- channel 'heeding' names said something, each channel heard (hearing)
-- read meanwhile; not waiting where a line was only skimmed.
waitOn :: (Stack.HasCallStack) => Page msg -> IO ()
waitOn page =
  let expire = do
        deadline <- IORef.readIORef (due page)
        now <- Clock.getMonotonicTime
        Monad.when (Foldable.any (now >=) deadline) (Exception.Extra.throw Expired.MkExpired)
        hearNow page
        heed <- IORef.readIORef (heeded page)
        holding <- IORef.readIORef (held page)
        maybe (pure False) (skimmed False) (Monad.guard (not holding) *> heed)
      -- Whether a line was, those first said read until one is not.
      skimmed before (n, skim) = do
        gather page
        first <- Foldable.find ((== n) . link) <$> IORef.readIORef (heard page)
        case first of
          Nothing -> pure before
          Just linked -> do
            done <- if kind linked == Text.pack "message" then skim (said linked) else pure False
            Monad.unless done (Exception.Extra.throw Interrupted.MkInterrupted)
            Monad.void (takeLinkedWith page ((== n) . link))
            skimmed True (n, skim)
   in expire >>= \read' -> Monad.unless read' (wait >> Monad.void expire)

-- | Waits until 'wake' is called: the waiting thread is suspended, and the
-- page goes on. The import's result is a thunk, forced here.
wait :: IO ()
wait = waitPromise >>= \() -> pure ()

foreign import javascript unsafe "parunApply($1)"
  applyJson :: Prim.JSString -> IO ()

foreign import javascript unsafe "parunListen($1)"
  listen :: Prim.JSVal -> IO ()

foreign import javascript "wrapper"
  wrap :: (Prim.JSString -> Prim.JSString -> Prim.JSString -> Prim.JSString -> IO ()) -> IO Prim.JSVal

foreign import javascript unsafe "globalThis.parunDropped()"
  dropped :: IO ()

foreign import javascript safe "await new Promise((resolve) => { globalThis.parunWake = resolve; })"
  waitPromise :: IO ()

foreign import javascript safe "await new Promise((resolve) => setTimeout(resolve, 0))"
  pausePromise :: IO ()

foreign import javascript unsafe "globalThis.parunWake?.()"
  wake :: IO ()

foreign import javascript unsafe "setTimeout(() => globalThis.parunWake?.(), $1)"
  armJs :: Double -> IO Int

foreign import javascript unsafe "clearTimeout($1)"
  disarmJs :: Int -> IO ()

foreign import javascript unsafe "globalThis.parunTakeArrivals()"
  takeArrivals :: IO Prim.JSString

foreign import javascript unsafe "globalThis.parunWant($1)"
  wantChunk :: Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunRelease($1)"
  releaseChunk :: Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunSave($1, $2)"
  saveJs :: Prim.JSString -> Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunKeepName($1)"
  keepNameJs :: Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunKeepEvent($1)"
  keepEventJs :: Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunKeptEvent"
  keptEventJs :: IO Prim.JSString

foreign import javascript unsafe "console.log($1)"
  logJs :: Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunForget($1)"
  forgetJs :: Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunTakeLinks()"
  takeLinks :: IO Prim.JSString

foreign import javascript unsafe "globalThis.parunWarn($1)"
  warnJs :: Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunLink({ op: 'host', seat: $1, query: $2 })"
  hostJs :: Int -> Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunLink({ op: 'accept', seat: $1, code: $2 })"
  acceptJs :: Int -> Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunLink({ op: 'join', seat: $1, code: $2 })"
  joinJs :: Int -> Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunLink({ op: 'send', seat: $1, text: $2 })"
  sendJs :: Int -> Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunLink({ op: 'close', seat: $1 })"
  closeJs :: Int -> IO ()

foreign import javascript unsafe "globalThis.parunKeepGame({ start: $1 })"
  keepGameJs :: Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunKeepGame({ step: $1 })"
  keepStepJs :: Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunKeepGame({ retract: true })"
  retractReplyJs :: IO ()

foreign import javascript unsafe "globalThis.parunKeepGame({ running: $1 })"
  keepRunningJs :: Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunKeepGame({})"
  forgetGameJs :: IO ()

foreign import javascript unsafe "globalThis.parunLocate($1, true)"
  pushJs :: Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunLocate($1, false)"
  replaceJs :: Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunKeptGame"
  keptGameJs :: IO Prim.JSString

foreign import javascript unsafe "globalThis.parunPlayed()"
  playedJs :: IO Prim.JSString

foreign import javascript unsafe "globalThis.parunPlayedScenario($1)"
  playedScenarioJs :: Prim.JSString -> IO Prim.JSString

foreign import javascript unsafe "globalThis.parunKeepPlayed($1, $2, $3)"
  keepPlayedJs :: Prim.JSString -> Prim.JSString -> Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunDownload($1, $2)"
  downloadJs :: Prim.JSString -> Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunForgetPlayed($1)"
  forgetPlayedJs :: Prim.JSString -> IO ()

foreign import javascript unsafe "globalThis.parunClearPlayed()"
  clearPlayedJs :: IO ()

foreign import javascript unsafe "Date.now()"
  nowJs :: IO Double

foreign import javascript unsafe "-new Date().getTimezoneOffset()"
  aheadJs :: IO Int
