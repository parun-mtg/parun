{-# LANGUAGE Safe #-}

-- | The web client's game log: what a seat saw happen, as Wording.events
-- tells it, headed by each turn as it began, the bookkeeping the board
-- already shows set apart as minor.
module Parun.Web.Log where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence (ViewL ((:<)), ViewR ((:>)), (<|), (|>))
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.EndedGame as EndedGame
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.ResolutionMoment as ResolutionMoment
import qualified Parun.Types.Resolving as Resolving
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Mana as Mana

-- | A line of the log.
data Entry
  = -- | CR 103: the game began, before its first turn.
    MkPregame
  | -- | A turn began: its number, and whose it is.
    MkTurn Natural.Type.Natural PlayerId.PlayerId
  | -- | Something happened; minor when the board already shows it.
    MkEvent Weight Text.Text
  | -- | CR 605.1a: a run of one player's mana abilities, by their sources' names.
    MkMana PlayerId.PlayerId [Text.Text]
  | -- | One thing that did all of these, under a heading saying whose and what
    -- (Wording.resolution), and what became of it where that is not plain.
    MkDeed Deed Text.Text [Entry]
  | -- | Who plays a seat or watches changed, as it was said then
    -- (Parun.Web.Change.sentence).
    MkChanged Text.Text
  deriving (Eq, Show)

-- | What an entry's lines are all the doing of.
data Deed
  = -- | CR 608: the resolution of the spell or ability of this id on the stack.
    MkResolution ObjectId.ObjectId
  | -- | CR 510.2: one step's combat damage, dealt as this one event.
    MkCombatDamage EventGroup.EventGroup
  deriving (Eq, Ord, Show)

data Weight
  = MkMajor
  | MkMinor
  deriving (Eq, Show)

-- | How far a seat has read a game's log: the turn, how many of that turn's
-- entries, and the last of them's event group.
type Mark = (Natural.Type.Natural, (Natural.Type.Natural, Natural.Type.Natural))

-- | A mark past every one of these entries of this turn.
markOf :: Natural.Type.Natural -> [LoggedEvent.LoggedEvent] -> Mark
markOf turn entries = (turn, (Natural.length entries, maybe 0 (EventGroup.unwrap . LoggedEvent.group) (Maybe.listToMaybe (reverse entries))))

-- | How many of a turn's entries were read: a game gone back from where it was
-- read to, as a player left (Parun.Engine.Restart), holds the later of them no
-- more, but others, of groups after any before.
readOf :: (Natural.Type.Natural, Natural.Type.Natural) -> [LoggedEvent.LoggedEvent] -> Natural.Type.Natural
readOf (n, latest) entries = min n (Natural.length (takeWhile ((<= latest) . EventGroup.unwrap . LoggedEvent.group) entries))

-- | The entries of the view the seat has not read yet, and its marks moved past them: the rest of each game's that ended into this one,
-- the rest of last turn's, where the seat last read during it,
-- then a heading for this turn and its entries, those the turn's log holds
-- from before the first turn (CR 103) under a heading of their own.
unseen :: Naming.Naming -> Map.Map (Maybe PlayerId.PlayerId, Natural.Type.Natural) Mark -> PlayerView.PlayerView -> (Map.Map (Maybe PlayerId.PlayerId, Natural.Type.Natural) Mark, [Entry])
unseen naming seen view =
  let less a b = if a > b then a - b else 0
   in let mark = (PlayerView.viewer view, PlayerView.game view)
          turn = PlayerView.turn view
          entries = PlayerView.witnessed view
          before = pregame view
          (opening, played) = List.genericSplitAt before entries
          -- This turn's entries from the nth on, its heading where the turn began.
          from n =
            told naming view n opening
              <> ( do
                     Monad.guard (PlayerView.begun view)
                     Monad.guard (n <= before)
                     [MkTurn turn (PlayerView.active view)]
                 )
              <> told naming view (less n before) played
          missed = case Map.lookup mark seen of
            Just (t, n)
              | t == turn -> from (readOf n entries)
              | t + 1 == turn -> told naming view (readOf n (PlayerView.witnessedLastTurn view)) (PlayerView.witnessedLastTurn view) <> from 0
            _ -> (Monad.guard (before > 0 || not (PlayerView.begun view)) *> [MkPregame]) <> from 0
          -- CR 728.1 / 730.1a: the rest of the final turn of each game that
          -- ended into this one, its end-of-game reveals (CR 708.9) there; all
          -- of it for a seat that has read this game but never that one.
          final ended =
            let logged = Foldable.toList (EndedGame.events ended)
             in case Map.lookup (PlayerView.viewer view, EndedGame.game ended) seen of
                  Just (t, n) | t == EndedGame.turn ended -> told naming view (readOf n logged) logged
                  Nothing | Map.notMember mark seen -> []
                  _ -> told naming view 0 logged
          finals = Map.fromList (fmap (\ended -> ((PlayerView.viewer view, EndedGame.game ended), markOf (EndedGame.turn ended) (Foldable.toList (EndedGame.events ended)))) (Foldable.toList (PlayerView.endedGames view)))
       in (Map.insert mark (markOf turn entries) (Map.union finals seen), foldMap final (PlayerView.endedGames view) <> missed)

-- | How far someone who starts watching at this view has read, and the
-- heading their log starts under: the turn before this one still to read,
-- from its first step on, and nothing older. In the first turn, nothing read
-- yet (unseen).
late :: PlayerView.PlayerView -> (Map.Map (Maybe PlayerId.PlayerId, Natural.Type.Natural) Mark, [Entry])
late view =
  let begun logged = case LoggedEvent.event logged of
        GameEvent.StepBegan step -> Just (StepBegan.player step)
        _ -> Nothing
      (before, rest) = List.span (Maybe.isNothing . begun) (PlayerView.witnessedLastTurn view)
      (read', _) = unseen (Naming.MkNaming Map.empty) Map.empty view
   in case Maybe.mapMaybe begun rest of
        active : _
          | PlayerView.turn view > 1 ->
              let n = PlayerView.turn view - 1
               in (Map.insert (PlayerView.viewer view, PlayerView.game view) (markOf n before) read', [MkTurn n active])
        _ -> (Map.empty, [])

-- | How many of the turn's entries are from before the first turn (CR 103.8,
-- as Turn.pregame reads it): all of them until it begins, then those ahead
-- of its first step's.
pregame :: PlayerView.PlayerView -> Natural.Type.Natural
pregame view =
  let isStep e = case e of
        GameEvent.StepBegan {} -> True
        _ -> False
   in if not (PlayerView.begun view)
        then Natural.length (PlayerView.witnessed view)
        else Natural.length (takeWhile (not . isStep . LoggedEvent.event) (PlayerView.witnessed view))

-- | The log with entries read after it, a run of one player's mana
-- abilities joined across the reads, as Wording.events joins it in one: the
-- seat taps each land in a decision of its own, so each tap is read alone. So
-- is a deed the seat was asked something in the middle of, wherever this turn's
-- entries hold it, under the heading it was last given.
appended :: Seq.Seq Entry -> [Entry] -> Seq.Seq Entry
appended =
  let deedOf entry = case entry of
        MkDeed deed _ _ -> Just deed
        _ -> Nothing
      add logged entry = case (Seq.viewr logged, entry) of
        (earlier :> MkMana pid sources, MkMana pid' more) | pid == pid' -> earlier |> MkMana pid (sources <> more)
        (_, MkDeed deed heading more)
          | Just at <- Seq.findIndexR (\e -> isTurn e || deedOf e == Just deed) logged,
            Just (MkDeed _ _ lines') <- Seq.lookup at logged ->
              Seq.update at (MkDeed deed heading (Foldable.toList (appended (Seq.fromList lines') more))) logged
        _ -> logged |> entry
   in Foldable.foldl' add

-- | The entries past the first `n` as Wording.events tells them, those of one
-- deed under its heading, and in either each run of minor or major ones told
-- together so draws still group. A deed is found, and headed, by all it has
-- logged, those the seat has read included.
told :: Naming.Naming -> PlayerView.PlayerView -> Natural.Type.Natural -> [LoggedEvent.LoggedEvent] -> [Entry]
told naming view n logged =
  let reader = PlayerView.viewer view
      done = deeds logged
      whole = Map.fromListWith (flip (<>)) (Maybe.mapMaybe (\(deed, event) -> fmap (\d -> (d, [event])) deed) done)
      heading deed =
        let its = Map.findWithDefault [] deed whole
            named = case deed of
              MkResolution _ -> Foldable.foldMap (Wording.resolution naming reader view) (Maybe.listToMaybe (Maybe.mapMaybe (resolving . LoggedEvent.event) its))
              MkCombatDamage _ -> Text.pack "Combat damage"
         in case Wording.outcomes view its of
              [] -> named
              said -> named <> Text.pack ": " <> Text.intercalate (Text.pack ", ") said
      under run = case run of
        (Just deed, _) : _ -> [MkDeed deed (heading deed) (plain (fmap snd run))]
        _ -> plain (fmap snd run)
      plain = Foldable.concatMap tell . List.groupBy (\a b -> minor a == minor b)
      tell run = case run of
        first : _ -> Foldable.concatMap (entries (minor first)) (Wording.runs naming reader view run)
        [] -> []
      entries weight run = case Wording.manaRun view run of
        Just (pid, sources) -> [MkMana pid sources]
        Nothing -> fmap (MkEvent weight) (Wording.sentences naming reader view run)
   in Foldable.concatMap under (List.groupBy (\a b -> fst a == fst b) (List.genericDrop n done))

-- | A resolution's mark, if the event is one.
resolving :: GameEvent.GameEvent -> Maybe Resolving.Resolving
resolving event = case event of
  GameEvent.Resolving r -> Just r
  _ -> Nothing

-- | A turn's events, each with the deed it is part of: whatever is logged
-- while a spell or ability resolves (CR 608), a cast or a mana ability then
-- included, but not what another spell it makes resolve does; and in a combat damage step the damage dealt as one event (CR
-- 510.2) with the life lifelink gains from it, which is logged after (CR
-- 702.15e). A state-based action or a trigger that follows is part of neither.
deeds :: [LoggedEvent.LoggedEvent] -> [(Maybe Deed, LoggedEvent.LoggedEvent)]
deeds logged =
  let damages e = case e of
        GameEvent.DamageDealt d -> DamageEvent.kind d == DamageKind.Combat
        GameEvent.DamagePrevented _ -> True
        _ -> False
      gains e = case e of
        GameEvent.LifeGained _ -> True
        _ -> False
      -- The deed under way, the resolutions it is within, and whether it is a
      -- combat damage step, before an event and after it, beside the deed the
      -- event is part of.
      step (current, around, striking) l =
        let part next deed = ((next, around, striking), (deed, l))
         in case LoggedEvent.event l of
              GameEvent.Resolving r ->
                let deed = MkResolution (Resolving.object r)
                    after = case (Resolving.moment r, current) of
                      (ResolutionMoment.Ends, _) -> (Maybe.listToMaybe around, drop 1 around, striking)
                      (ResolutionMoment.Begins, Just outer@(MkResolution _)) -> (Just deed, outer : around, striking)
                      _ -> (Just deed, around, striking)
                 in (after, (Just deed, l))
              GameEvent.StepBegan began -> ((Nothing, [], StepBegan.phase began == Phase.Combat CombatStep.CombatDamage), (Nothing, l))
              event -> case current of
                Just (MkResolution _) -> part current current
                Just (MkCombatDamage group) | LoggedEvent.group l == group || gains event -> part current current
                _ | striking && damages event -> let deed = Just (MkCombatDamage (LoggedEvent.group l)) in part deed deed
                _ -> part Nothing Nothing
   in snd (Traversable.mapAccumL step (Nothing, [], False) logged)

-- | Minor: a resolving spell's move off the stack, which the board shows as
-- it lands.
minor :: LoggedEvent.LoggedEvent -> Weight
minor logged = case LoggedEvent.event logged of
  GameEvent.Moved m | ZoneChange.from (Moved.change m) == Zone.Stack -> MkMinor
  _ -> MkMajor

-- | The entries' sentences, for the end of the game and the newest-first
-- summary; headings as "Turn 5: Player 2".
sentence :: Naming.Naming -> Maybe PlayerId.PlayerId -> Entry -> Text.Text
sentence naming viewer entry = case entry of
  MkPregame -> Text.pack "Before the first turn"
  MkTurn n active -> Text.pack ("Turn " <> show n <> ": ") <> (if Just active == viewer then Text.pack "your turn" else Wording.player naming active <> Text.pack "'s turn")
  MkEvent _ t -> t
  MkMana pid sources -> Wording.gotMana naming viewer pid sources
  MkDeed _ heading _ -> heading
  MkChanged t -> t

-- | The entries less each heading with no event under it: a turn nothing
-- has happened in yet, or one whose events a cut left out.
headed :: (x -> Entry) -> [x] -> [x]
headed entry xs = fmap fst (filter (\(x, next) -> not (isTurn (entry x)) || maybe False (not . isTurn . entry) next) (zip xs (fmap Just (drop 1 xs) <> [Nothing])))

-- | Whether an entry is a heading.
isTurn :: Entry -> Bool
isTurn entry = case entry of
  MkPregame -> True
  MkTurn _ _ -> True
  MkEvent _ _ -> False
  MkMana _ _ -> False
  MkDeed {} -> False
  MkChanged _ -> False

-- | An entry as a list item; where `linked` names the objects the seat can
-- read and what tapping one sends, each name in the entry becomes a link
-- to that object's sheet. A deed's lines are folded under its heading, or
-- where not `folding` listed under it.
item :: Naming.Naming -> Maybe PlayerId.PlayerId -> Maybe (Map.Map Text.Text ObjectId.ObjectId, ObjectId.ObjectId -> msg) -> Bool -> Bool -> Entry -> Html.Html msg
item naming viewer linked folding fresh entry =
  let line isMinor = Element.el "li" ((Monad.guard fresh *> ["fresh"]) <> (Monad.guard isMinor *> ["minor"])) []
      said isMinor t = line isMinor (maybe (Mana.rich t) (\(known, reading) -> linking known reading t) linked)
      lines' = Element.el "ul" ["log-list"] [] . fmap (item naming viewer linked folding False)
   in case entry of
        MkPregame -> Element.el "li" ["turn"] [] [Element.text (sentence naming viewer entry)]
        MkTurn _ _ -> Element.el "li" ["turn"] [] [Element.text (sentence naming viewer entry)]
        MkEvent w t -> said (w == MkMinor) t
        MkMana _ _ -> said False (sentence naming viewer entry)
        -- Its heading links nothing: it is one button already.
        MkDeed _ heading under
          | Foldable.null under -> line False (Mana.rich heading)
          | folding -> line False [Element.el "details" ["log-deed"] [] [Element.el "summary" [] [] (Mana.rich heading), lines' under]]
          | otherwise -> line False (Mana.rich heading <> [lines' under])
        MkChanged _ -> said False (sentence naming viewer entry)

-- | Entries in the order given, each beside its place in the log, as a list
-- per turn under that turn's heading ("Turn 5 · You"), a turn with no
-- entries left out (headed); `linked` says by an
-- entry's position here what its names link to (item), `lit` by its place
-- whether it is fresh, and `folding` whether a deed is folded (item).
grouped :: Naming.Naming -> Maybe PlayerId.PlayerId -> Bool -> (Int -> Maybe (Map.Map Text.Text ObjectId.ObjectId, ObjectId.ObjectId -> msg)) -> (Int -> Bool) -> Seq.Seq (Int, Entry) -> Html.Html msg
grouped naming viewer folding linked lit entries =
  let numbered = headed (\(_, _, e) -> e) (Foldable.toList (Seq.mapWithIndex (\j (i, e) -> (j, i, e)) entries))
      -- Runs each starting at a heading, the first perhaps without one.
      runs = List.groupBy (\_ (_, _, e) -> not (isTurn e)) numbered
      heading e = case e of
        MkPregame -> [Element.el "h3" ["log-turn-heading"] [] [Element.text (sentence naming viewer e)]]
        MkTurn n active -> [Element.el "h3" ["log-turn-heading"] [] [Element.text (Text.pack ("Turn " <> show n <> " \x00b7 ") <> (if Just active == viewer then Text.pack "You" else Wording.player naming active))]]
        MkEvent _ _ -> []
        MkMana _ _ -> []
        MkDeed {} -> []
        MkChanged _ -> []
      run items = case items of
        (_, i, first) : _ ->
          [ ( Text.pack (show i),
              Element.el "section" ["log-turn"] [] $
                heading first
                  <> [ Element.keyed
                         "ul"
                         ["log-list"]
                         []
                         (fmap (\(j, i', e) -> (Text.pack (show i'), item naming viewer (linked j) folding (lit i') e)) (filter (\(_, _, e) -> not (isTurn e)) items))
                     ]
            )
          ]
        [] -> []
   in Element.keyed "div" ["log-turns"] [] (Foldable.concatMap run runs)

-- | The text, each name it holds a link (the longest where two start
-- together), the rest drawn as Mana.rich draws it.
linking :: Map.Map Text.Text ObjectId.ObjectId -> (ObjectId.ObjectId -> msg) -> Text.Text -> [Html.Html msg]
linking known reading t =
  let found = do
        (name, oid) <- Map.toList known
        Monad.guard (not (Text.null name))
        let (before, after) = Text.Extra.breakOn name t
        Monad.guard (not (Text.null after))
        pure (Text.length before, name, oid)
   in case List.sortOn (\(at, name, _) -> (at, negate (Text.length name))) found of
        [] -> Mana.rich t
        (at, name, oid) : _ ->
          Mana.rich (Text.take at t)
            <> [Element.el "button" ["log-card", "reads"] [Element.attr "type" (Text.pack "button"), Element.on "click" (reading oid)] [Element.text name]]
            <> linking known reading (Text.drop (at + Text.length name) t)

-- | The names of the objects the view shows, each to one object, a card on
-- the battlefield or the stack before one elsewhere, and any of them before
-- one only a witnessed move, look or reveal showed (Wording.recalled).
linkable :: PlayerView.PlayerView -> Map.Map Text.Text ObjectId.ObjectId
linkable view =
  let shown = PlayerView.battlefield view <> PlayerView.stack view <> Foldable.concatMap (\seat -> SeatView.hand seat <> SeatView.knownHand seat <> SeatView.graveyard seat <> SeatView.exile seat <> SeatView.ante seat) (PlayerView.seats view)
      remembered = do
        oid <- Map.keys (Wording.snapshots view)
        Monad.guard (Map.notMember oid (Wording.objects view))
        Just name <- [Wording.knownName view oid]
        pure (name, oid)
   in Map.fromListWith
        (\_ first -> first)
        ( ( do
              o <- shown
              Monad.guard (Maybe.isNothing (ObjectView.ability o))
              Monad.guard (Maybe.isJust (ObjectView.characteristics o))
              pure (Wording.cardName o, ObjectView.object o)
          )
            <> remembered
        )

-- | Entries, each beside something (its place), newest turn first, each
-- turn's heading above its entries and those newest first.
newestFirst :: Seq.Seq (a, Entry) -> Seq.Seq (a, Entry)
newestFirst entries =
  let turns = Foldable.foldl' (\acc x -> if isTurn (snd x) then Seq.singleton x <| acc else case Seq.viewl acc of current :< rest -> (current |> x) <| rest; Seq.EmptyL -> Seq.singleton (Seq.singleton x)) Seq.empty entries
      ordered turn = case Seq.viewl turn of
        first :< rest | isTurn (snd first) -> first <| Seq.reverse rest
        _ -> Seq.reverse turn
   in Foldable.fold (fmap ordered turns)

-- | The events among the entries, oldest first, to the viewer, a deed's in
-- place of its heading.
events :: Naming.Naming -> Maybe PlayerId.PlayerId -> Seq.Seq Entry -> [Text.Text]
events naming viewer =
  let lines' entry = case entry of
        MkDeed _ _ under -> Foldable.concatMap lines' under
        _ -> [sentence naming viewer entry]
   in Foldable.concatMap lines' . filter (not . isTurn) . Foldable.toList
