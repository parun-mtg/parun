{-# LANGUAGE Safe #-}

-- | The web client's last screen: how the game ended for the player, its
-- replay, another game, and everything the player saw happen.
module Parun.Web.Ending where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.PlayerId as Codec.PlayerId
import qualified Parun.Codec.TeamId as Codec.TeamId
import qualified Parun.Extra.Eq as Eq
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Offer as Offer
import qualified Parun.Play.Series as Series
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Result as Result
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.TeamId as TeamId
import qualified Parun.Types.Teams as Teams
import qualified Parun.Web.Change as Change
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Level as Level
import qualified Parun.Web.Log as Log
import qualified Parun.Web.Mana as Mana

-- | What a tap on the ending does.
data Event
  = -- | The same decks again, shuffled afresh.
    MkRematch
  | -- | The match's next game.
    MkNext
  | -- | The match given up for the way out asked about.
    MkGiveUp
  | -- | Not given up after all.
    MkStay
  | -- | Back to the home screen.
    MkNewGame
  | -- | Back to the event the match is one of.
    MkToEvent
  | -- | This game's replay, from its start.
    MkWatchReplay
  deriving (Eq, Show)

-- | How the game ended for the player the page plays, or who won where
-- more than one person played at its screen.
data Verdict
  = MkWon
  | MkLost
  | MkDrawn
  | -- | Won by these seats, at a screen more than one person played (shared).
    MkWonBy (NonEmpty.NonEmpty PlayerId.PlayerId)
  | -- | Won by this team (CR 104.2c), at a screen more than one person
    -- played (shared).
    MkTeamWonBy TeamId.TeamId
  | -- | Play stopped before the game ended.
    MkStopped
  deriving (Eq, Show)

-- | A verdict: a bare tag, or a seat's or a team's win at a shared screen
-- as @{"MkWonBy": seat}@, @{"MkWonByEach": [seat, seat]}@ where several won
-- (CR 104.2b), or @{"MkTeamWonBy": team}@.
verdictCodec :: Codec.Codec Verdict
verdictCodec =
  let tagOf v = case v of
        MkWon -> "MkWon"
        MkLost -> "MkLost"
        MkDrawn -> "MkDrawn"
        MkWonBy (_ :| []) -> "MkWonBy"
        MkWonBy _ -> "MkWonByEach"
        MkTeamWonBy _ -> "MkTeamWonBy"
        MkStopped -> "MkStopped"
   in Arm.keyed
        tagOf
        [ Arm.nullary "MkWon" MkWon,
          Arm.nullary "MkLost" MkLost,
          Arm.nullary "MkDrawn" MkDrawn,
          Arm.payload "MkWonBy" Codec.PlayerId.codec (MkWonBy . pure) (\v -> case v of MkWonBy (pid :| []) -> Just pid; _ -> Nothing),
          Arm.payload "MkWonByEach" (Common.nonEmpty Codec.PlayerId.codec) MkWonBy (\v -> case v of MkWonBy pids -> Just pids; _ -> Nothing),
          Arm.payload "MkTeamWonBy" Codec.TeamId.codec MkTeamWonBy (\v -> case v of MkTeamWonBy team -> Just team; _ -> Nothing),
          Arm.nullary "MkStopped" MkStopped
        ]

-- | How the game ended for this seat, or for no seat in particular: a
-- team's win is each member's (CR 104.2c).
verdictOf :: Maybe PlayerId.PlayerId -> Either a (Result.Result, GameState.GameState) -> Verdict
verdictOf told outcome = case outcome of
  Left _ -> MkStopped
  Right (Result.Won pids, _) -> maybe (MkWonBy pids) (\seat -> if Foldable.elem seat pids then MkWon else MkLost) told
  Right (Result.TeamWon team, gs) -> maybe (MkTeamWonBy team) (\seat -> if Teams.teamOf (GameSettings.teams (MatchScope.settings (GameState.match gs))) seat == Just team then MkWon else MkLost) told
  Right (Result.Drawn, _) -> MkDrawn

-- | How a game ended for `told`, of so many seats, or for no seat in
-- particular, as seat `leaver` left it before it was over, for the reason
-- `why` gives (a clock run out, Parun.Web.Clock; a concession that decides
-- the game, Parun.Web.Question.decisive): lost for that seat, won for the
-- other of two, and stopped for the rest; and what is said of it, a won or
-- lost game's result first, as `said` holds it.
leftEarly :: Naming.Naming -> Natural.Natural -> Text.Text -> PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> (Verdict, [Text.Text])
leftEarly naming count why leaver told =
  let others = do
        n <- [1 .. count]
        let p = Command.idOf n
        Monad.guard (p /= leaver)
        pure p
      left = Wording.player naming leaver <> Text.pack " " <> why <> Text.pack "."
      stopped = Text.pack "The game stopped: " <> left
   in case others of
        [winner] -> (maybe (MkWonBy (pure winner)) (\r -> if r == winner then MkWon else MkLost) told, [Wording.result naming told (Result.Won (pure winner)), left])
        _
          | told == Just leaver -> (MkLost, [Wording.acts naming told leaver "loses" <> Text.pack ".", stopped])
          | otherwise -> (MkStopped, [stopped])

-- | How a game the page played came out.
data Played
  = MkFinished Ending
  | -- | Given up from the home screen for another game, so no ending shows.
    MkAbandoned
  deriving (Eq, Show)

data Ending = MkEnding
  { verdict :: Verdict,
    -- | The result and how each player left (Wording.result,
    -- Wording.departures), or why play stopped first.
    said :: [Text.Text],
    -- | The game as a scenario file (Command.rendered).
    scenario :: Text.Text,
    -- | What the player saw happen, oldest first (Log.unseen).
    witnessed :: Seq.Seq Log.Entry,
    -- | The seat the page plays, whose log this is; none for a spectator's.
    viewer :: Maybe PlayerId.PlayerId,
    -- | More than one person played at this screen, so the ending takes no
    -- seat's side: it names every seat, the viewer's too.
    shared :: Bool,
    -- | Each seat's life as the game went, a sample whenever it or the turn
    -- changed (sampled), each beside the turn it was in.
    trail :: [(Natural.Natural, [(PlayerId.PlayerId, Integer)])]
  }
  deriving (Eq, Show)

-- | The trail with each seat's life at this turn added, where it or the
-- turn changed since the last sample, so the trail ends on the turn last
-- seen though no life changed in it.
sampled :: Natural.Natural -> [(PlayerId.PlayerId, Integer)] -> Seq.Seq (Natural.Natural, [(PlayerId.PlayerId, Integer)]) -> Seq.Seq (Natural.Natural, [(PlayerId.PlayerId, Integer)])
sampled turn now trail' =
  let sample = Eq.whole (turn, now)
   in seq sample (if Seq.lookup (Seq.length trail' - 1) trail' == Just sample then trail' else trail' |> sample)

-- | What a page has seen of a game, from the views its seats were shown. Held
-- for the whole game, so it is strict, and holds on to no view ('see').
data Seen = MkSeen
  { -- | How far each seat has read each game's log (Log.unseen), and under
    -- Nothing one watching with no seat.
    marks :: !(Map.Map (Maybe PlayerId.PlayerId, Natural.Natural) (Natural.Natural, Natural.Natural)),
    -- | The entries each has read so far, oldest first.
    logged :: !(Map.Map (Maybe PlayerId.PlayerId) (Seq.Seq Log.Entry)),
    -- | Each seat's life whenever it or the turn changed (sampled).
    sampledLives :: !(Seq.Seq (Natural.Natural, [(PlayerId.PlayerId, Integer)])),
    -- | Those whose log tells the news to come next in the line it ends on, a
    -- shortcut's (Change.MkRepeated); never sent, that news coming first.
    summed :: !(Set.Set (Maybe PlayerId.PlayerId))
  }
  deriving (Eq, Show)

-- | Nothing seen yet.
unseen :: Seen
unseen = MkSeen Map.empty Map.empty Seq.empty Set.empty

-- | What someone who starts watching at this view has seen, `seen` holding
-- what their log opens with: the turn before it still to read (Log.late).
late :: PlayerView.PlayerView -> Seen -> Seen
late shown seen =
  let (marks', heading) = Log.late shown
      viewer' = PlayerView.viewer shown
   in seen {marks = marks', logged = Map.insert viewer' (loggedFor viewer' seen <> Seq.fromList heading) (logged seen)}

-- | What was seen, with everything this view tells marked read and none of
-- it logged: how far a log is read counts entries, which a view from another
-- viewpoint has more or fewer of.
caughtUp :: Naming.Naming -> PlayerView.PlayerView -> Seen -> Seen
caughtUp naming shown seen = seen {marks = marks (see naming shown seen)}

-- | What was seen, the log and the marks of this seat, or of one watching
-- with none, those of that one instead: the same person's, elsewhere.
moved :: Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> Seen -> Seen
moved from to seen =
  let goes seat = if seat == from then to else seat
   in seen {marks = Map.mapKeys (Bifunctor.first goes) (marks seen), logged = Map.mapKeys goes (logged seen), summed = Set.map goes (summed seen)}

-- | What was seen, with the entries of the view its seat has not read yet
-- logged for that seat, unless its log sums them up already, and each seat's
-- life sampled, each read from the view at once, since a view holds the game it
-- is of. A view read again is no news, though its turn is told again.
see :: Naming.Naming -> PlayerView.PlayerView -> Seen -> Seen
see naming shown seen =
  let (marks', unread) = Log.unseen naming (marks seen) shown
      now = fmap (\s -> (SeatView.player s, SeatView.life s)) (PlayerView.seats shown)
      seat = PlayerView.viewer shown
      news = if Set.member seat (summed seen) then [] else Eq.whole unread
   in MkSeen (Eq.whole marks') (Map.alter (Just . flip Log.appended news . Maybe.fromMaybe Seq.empty) seat (logged seen)) (sampled (PlayerView.turn shown) now (sampledLives seen)) (if Foldable.all Log.isTurn unread then summed seen else Set.delete seat (summed seen))

-- | What was seen, with this change of who plays a seat logged for `seat`,
-- or for one watching with no seat, the seats called as `naming` names them;
-- what the host sees only where it last read otherwise, since a guest is told
-- it again as they rejoin. A shortcut's line stands for all it did, which
-- the next view brings.
note :: Naming.Naming -> Change.Change -> Maybe PlayerId.PlayerId -> Seen -> Seen
note naming change seat seen =
  let entry = Log.MkChanged . Change.sentence naming
      read' = loggedFor seat seen
      -- What the host sees at each level, as the log says it.
      levels = fmap (entry . Change.MkHostSees . fst) Level.levels
      again = Foldable.elem (entry change) levels && Foldable.find (\e -> Foldable.elem e levels) (Seq.reverse read') == Just (entry change)
      sums = case change of
        Change.MkRepeated {} -> Set.insert seat
        _ -> id
   in if again then seen else seen {logged = Map.insert seat (read' |> entry change) (logged seen), summed = sums (summed seen)}

-- | The entries a seat, or one watching with no seat, has read so far,
-- oldest first.
loggedFor :: Maybe PlayerId.PlayerId -> Seen -> Seq.Seq Log.Entry
loggedFor seat seen = Map.findWithDefault Seq.empty seat (logged seen)

-- | The ending seat `seat`, or one watching with no seat, is shown, from
-- what it saw, taking no seat's side where `shared'`.
endingOf :: Verdict -> [Text.Text] -> Text.Text -> Maybe PlayerId.PlayerId -> Bool -> Seen -> Ending
endingOf verdict' said' scenario' seat shared' seen = MkEnding verdict' said' scenario' (loggedFor seat seen) seat shared' (Foldable.toList (sampledLives seen))

-- | The seat the ending speaks to as "You": none where shared or watched.
reader :: Ending -> Maybe PlayerId.PlayerId
reader ending = if shared ending then Nothing else viewer ending

-- | How the game came out for the match it is one of.
outcomeOf :: Ending -> Series.Outcome
outcomeOf ending = case (verdict ending, viewer ending) of
  (MkWon, Just seat) -> Series.MkWonBy seat
  (MkLost, Just seat) -> Series.MkWonBy (Series.opponent seat)
  (MkWonBy (seat :| []), _) -> Series.MkWonBy seat
  (MkDrawn, _) -> Series.MkDrawn
  -- No team plays a game of two, whose two never both win, nor does no seat
  -- win or lose.
  (MkWonBy _, _) -> Series.MkStopped
  (MkTeamWonBy _, _) -> Series.MkStopped
  (MkWon, Nothing) -> Series.MkStopped
  (MkLost, Nothing) -> Series.MkStopped
  (MkStopped, _) -> Series.MkStopped

-- | The match this game was one of, if any, counting it.
counted :: Maybe Series.Series -> Ending -> Maybe Series.Series
counted match ending = Series.after Nothing (outcomeOf ending) <$> match

-- | Whether a match goes on after this many games of it.
goesOn :: Maybe Series.Series -> Bool
goesOn = maybe False Series.undecided

-- | What the one at the ending of a match's game may do besides start over,
-- while no one has won the match, or in an event.
data Between
  = -- | Go on to its next game.
    MkGoingOn
  | -- | Say whether to give it up.
    MkLeaving
  | -- | Wait for its players, watching from another browser.
    MkOnlooking
  | -- | Go back to the event the match is one of, which keeps its score, or on
    -- to its next game if there is one.
    MkEntered
  deriving (Eq, Show)

-- | The ending, `series` the match this game was one of, if any, counting it:
-- its score, and while no one has won it what `between` says; offering the game's replay where it was kept among
-- the replays (`kept`).
view :: Naming.Naming -> Maybe Series.Series -> Between -> Bool -> Ending -> Html.Html Event
view naming series between kept ending =
  let -- Who leads the match, or who won it.
      score = Series.standing naming (reader ending)
      deciding = Monad.mfilter (Maybe.isJust . Series.winner) series
      -- The headline says the result, so the lines under it leave it out
      -- (said holds it first), but for why play stopped.
      (headline, tone, told) = case verdict ending of
        MkWon -> ("You win!", "won", drop 1 (said ending))
        MkLost -> ("You lose", "lost", drop 1 (said ending))
        MkDrawn -> ("A draw", "drawn", drop 1 (said ending))
        MkWonBy pids -> (Text.unpack (Wording.whoWon naming Nothing pids) <> "!", "won", drop 1 (said ending))
        MkTeamWonBy team -> (Text.unpack (Wording.team team) <> " wins!", "won", drop 1 (said ending))
        MkStopped -> ("Game over", "stopped", said ending)
      again = if verdict ending == MkStopped then Text.pack " This game is played again." else Text.empty
      won = case verdict ending of
        MkWon -> True
        MkWonBy _ -> True
        MkTeamWonBy _ -> True
        _ -> False
      entries = Seq.mapWithIndex (,) (witnessed ending)
      next = Element.button ["primary"] MkNext [Element.string "Next game"]
      another = Element.button [] MkNewGame [Element.string "New game"]
   in Element.el
        "main"
        ["ending"]
        []
        $ ( do
              Monad.guard won
              [confetti]
          )
          <> [ Element.el "section" ["verdict", tone] [] $
                 Element.el "h1" [] [] [maybe (Element.string headline) (Element.text . Offer.capitalised . score) deciding]
                   : fmap (Element.el "p" [] [] . Mana.rich) told
                     <> ( do
                            Monad.guard (goesOn series)
                            match <- Maybe.maybeToList series
                            pure (Element.el "p" ["series-score"] [] [Element.text (Text.pack "Best of three: " <> score match <> Text.pack "." <> again)])
                        ),
               if between == MkLeaving
                 then
                   givingUp MkStay MkGiveUp
                 else
                   Element.el
                     "div"
                     ["ending-actions"]
                     []
                     ( ( case (between, goesOn series) of
                           (MkEntered, True) -> [next, Element.button [] MkToEvent [Element.string "Back to the event"]]
                           (MkEntered, False) -> [Element.button ["primary"] MkToEvent [Element.string "Back to the event"]]
                           (MkOnlooking, True) -> [Element.el "p" ["muted"] [] [Element.string "The next game starts once the players are ready."], another]
                           (_, True) -> [next, another]
                           (_, False) -> [Element.button ["primary"] MkRematch [Element.string "Rematch"], another]
                       )
                         <> (Monad.guard kept *> [Element.button [] MkWatchReplay [Element.string "Watch replay"]])
                     ),
               Element.el "h2" [] [] [Element.string "How it went"],
               summary naming (reader ending) (trail ending),
               -- A shared screen's log is the seat the page plays's, so its
               -- "You" is that seat.
               Element.el "h2" [] [] [Element.string (maybe "Game log" (\seat -> "Game log, as " <> Text.unpack (Wording.player naming seat) <> " saw it") (Monad.guard (shared ending) >> viewer ending))],
               -- Newest first under each turn's heading, as the log reads
               -- during play (Log.grouped).
               Element.el "section" ["game-log"] [] [Log.grouped naming (viewer ending) True (const Nothing) (const False) (Log.newestFirst entries)]
             ]

-- | Whether to leave a match under way, which gives it up.
givingUp :: msg -> msg -> Html.Html msg
givingUp stay leave =
  Element.el
    "section"
    ["panel", "confirm"]
    [Element.attr "role" (Text.pack "alertdialog"), Element.attr "aria-label" (Text.pack "Give up the match?")]
    [ Element.el "p" [] [] [Element.string "Leaving now gives up the match. The games already played stay in Replays."],
      Element.el "div" ["choices"] [] [Element.button ["primary"] stay [Element.string "Stay"], Element.button [] leave [Element.string "Give up the match"]]
    ]

-- | Each seat's life through the game as a line chart, its scale, its turns
-- and each seat's final life written on it, and the numbers it tells: turns
-- played, and each seat's final and lowest life and biggest single loss;
-- the seat `me` called "You", its line bolder.
summary :: Naming.Naming -> Maybe PlayerId.PlayerId -> [(Natural.Natural, [(PlayerId.PlayerId, Integer)])] -> Html.Html msg
summary naming me samples =
  let seats = ListUtils.nubOrd (Foldable.concatMap (fmap fst . snd) samples)
      lifeOf pid sample = Maybe.fromMaybe 0 (lookup pid (snd sample))
      lives = do
        sample <- samples
        pid <- seats
        pure (lifeOf pid sample)
      lo = Foldable.minimum (0 : lives)
      hi = Foldable.maximum (20 : lives)
      width = 320 :: Integer
      height = 120 :: Integer
      -- Room around the plot for the labels: the scale on the left, the
      -- final lives on the right, the turns below.
      margin = 28 :: Integer
      count = Foldable.length samples
      x i = if count <= 1 then 0 else div (toInteger i * width) (toInteger (count - 1))
      y life = height - div ((life - lo) * height) (max 1 (hi - lo))
      name pid = if Just pid == me then Text.pack "You" else Wording.player naming pid
      -- Each seat its own colour, by its seat; the viewer's line drawn bolder.
      hue pid =
        ["seat-" <> show (mod (PlayerId.unwrap pid) 6)] <> (Monad.guard (Just pid == me) *> ["you"])
      line pid =
        Element.el
          "polyline"
          ("life-line" : hue pid)
          [Element.attr "points" (Text.unwords (fmap (\(i, sample) -> Text.pack (show (x i) <> "," <> show (y (lifeOf pid sample)))) (zip [0 :: Int ..] samples))), Element.attr "fill" (Text.pack "none")]
          []
      final = Maybe.listToMaybe (reverse samples)
      turns = maybe 0 fst final
      label :: [String] -> (Integer, Integer) -> String -> String -> Html.Html msg
      label cls (lx, ly) anchor said' = Element.el "text" cls [Element.attr "x" (Text.pack (show lx)), Element.attr "y" (Text.pack (show ly)), Element.attr "text-anchor" (Text.pack anchor), Element.attr "dominant-baseline" (Text.pack "middle")] [Element.string said']
      -- The scale: the top, the baseline at 0 life, and the floor where life
      -- went below 0 and its label clears the baseline's.
      scale = fmap (\life -> label ["scale"] (-6, y life) "end" (show life)) (ListUtils.nubOrd ([hi, 0] <> (Monad.guard (y lo - y 0 >= 12) *> [lo])))
      -- Each seat's final life at its line's end, seats ending alike sharing
      -- one, each kept clear of the one above it.
      ends = List.sortOn (y . fst) (fmap (\life -> (life, filter (\pid -> maybe 0 (lifeOf pid) final == life) seats)) (ListUtils.nubOrd (fmap (\pid -> maybe 0 (lifeOf pid) final) seats)))
      spread at ends' = case ends' of
        [] -> []
        (life, whose) : rest -> let here = max at (y life) in (here, life, whose) : spread (here + 12) rest
      endLabel (ly, life, whose) = label ("value" : case whose of [pid] -> hue pid; _ -> []) (width + 6, ly) "start" (show life)
      -- Between "Start" and the last turn, the turns at a round step that
      -- keeps them to a handful, each where the turn's first sample is, each
      -- clear of its neighbours' labels.
      step = Maybe.fromMaybe 1 (Foldable.find (\s -> div turns s <= 5) (Foldable.concatMap (\p -> fmap (* p) [1, 2, 5]) (iterate (* 10) 1)))
      starts = fmap (\(i, turn, _) -> (turn, x i)) (filter (\(_, turn, before) -> Just turn /= before) (List.zip3 [0 :: Int ..] (fmap fst samples) (Nothing : fmap (Just . fst) samples)))
      clear at starts' = case starts' of
        [] -> []
        (turn, tx) : rest -> if tx >= at && tx <= width - 60 then (turn, tx) : clear (tx + 24) rest else clear at rest
      between =
        clear
          44
          (fmap (\(turn, tx) -> (turn, tx)) (filter (\(turn, _) -> (turn /= turns) && (mod turn step == 0)) starts))
      turnAxis = [label ["axis"] (0, height + 16) "start" "Start"] <> fmap (\(turn, tx) -> label ["axis"] (tx, height + 16) "middle" (show turn)) between <> [label ["axis"] (width, height + 16) "end" ("Turn " <> show turns)]
      drops pid = fmap (\(a, b) -> lifeOf pid a - lifeOf pid b) (zip samples (drop 1 samples))
      stat pid =
        Element.el
          "li"
          (hue pid)
          []
          [ Element.el "strong" [] [] [Element.text (name pid)],
            Element.text (Text.pack (": ended on " <> show (maybe 0 (lifeOf pid) final) <> " life, lowest " <> show (maybe 0 Foldable.minimum (NonEmpty.nonEmpty (fmap (lifeOf pid) samples))) <> ", biggest hit " <> show (Foldable.maximum (0 : drops pid))))
          ]
   in Element.el
        "section"
        ["summary"]
        []
        [ Element.el
            "svg"
            ["life-chart"]
            [Element.attr "viewBox" (Text.pack (show (-margin) <> " -8 " <> show (width + 2 * margin) <> " " <> show (height + 34))), Element.attr "role" (Text.pack "img"), Element.attr "aria-label" (Text.pack "Life totals over the game")]
            ( Element.el "line" ["zero"] [Element.attr "x1" (Text.pack "0"), Element.attr "x2" (Text.pack (show width)), Element.attr "y1" (Text.pack (show (y 0))), Element.attr "y2" (Text.pack (show (y 0)))] []
                : fmap line seats
                  <> scale
                  <> fmap endLabel (spread 0 ends)
                  <> turnAxis
            ),
          Element.el "ul" ["stats"] [] (fmap stat seats)
        ]

-- | Confetti for a win: the five colours' symbols bursting at once from the
-- middle of the screen, each thrown its own way, then falling, drifting,
-- swaying and tumbling at its own pace; the same every time.
confetti :: Html.Html msg
confetti =
  let colour n = case n of
        0 -> ("w", Mana.MkWhite)
        1 -> ("u", Mana.MkBlue)
        2 -> ("b", Mana.MkBlack)
        3 -> ("r", Mana.MkRed)
        _ -> ("g", Mana.MkGreen)
      piece i =
        -- Each property its own mix of the piece's number, so none moves in
        -- step with another.
        let r k = let h = i * 7919 + k * 104729 + i * k * 31 in mod (div (h * h) 13 + h) 1000
            (tint, motif) = colour (mod (r 4) 5)
            -- Thrown up and out (style.css turns the two into a place), a fan
            -- from straight left to straight right.
            angle = 180 + div (r 1 * 180) 1000
            reach = 22 + mod (r 10) 32
         in Element.el
              "span"
              ["fg-" <> tint]
              [Element.attr "style" (Text.pack ("--angle:" <> show angle <> "deg;--reach:" <> show reach <> "vmin;--delay:" <> show (div (r 2) 8) <> "ms;--spin:" <> show (r 3 - 500) <> "deg;--size:" <> show (14 + mod (r 5) 14) <> "px;--drift:" <> show (div (r 6) 33 - 15) <> "vw;--fall:" <> show (2800 + r 7 * 2) <> "ms;--sway:" <> show (6 + mod (r 8) 18) <> "px;--flutter:" <> show (450 + mod (r 9) 600) <> "ms"))]
              [Element.el "svg" [] [Element.attr "viewBox" (Text.pack "0 0 32 32")] [Element.el "use" [] [Element.attr "href" (Text.pack "#" <> Mana.motifId motif)] []]]
   in Element.el "div" ["confetti"] [Element.attr "aria-hidden" (Text.pack "true")] (fmap piece [1 .. 72 :: Integer])
