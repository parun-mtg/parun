{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- | A played game as a scenario: its decks, and each answer as the timeline
-- entry `parun scenario` replays it from.
module Parun.Play.Record where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Data.Version as Version
import qualified Numeric.Natural as Natural.Type
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.AskedOf as AskedOf
import qualified Parun.Engine.Game as Game
import qualified Parun.Extra.Eq as Eq
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Registry as Registry
import qualified Parun.Scenario as Scenario
import qualified Parun.Scenario.Prompt as Scenario.Prompt
import qualified Parun.Scenario.Reply as Reply
import qualified Parun.Types.Answer as Answer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Entrant as Entrant
import qualified Parun.Types.Entry as Entry
import qualified Parun.Types.Existence as Existence
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GraveyardOrder as GraveyardOrder
import qualified Parun.Types.Label as Label
import qualified Parun.Types.Move as Move
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Observer as Observer
import qualified Parun.Types.Pilot as Pilot
import qualified Parun.Types.Played as Played
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Reference as Reference
import qualified Parun.Types.Scenario as Scenario.Type
import qualified Parun.Types.Sitting as Sitting
import qualified Parun.Types.Start as Start
import qualified Parun.Types.Timed as Timed
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.When as When
import qualified Paths_parun as Paths

-- | Hands each answer's entry to `sink` as it is taken, so a game cut short
-- keeps every entry up to the cut, each evaluated first, so that none holds on
-- to the game it was made in.
recording :: (Applicative m) => Map.Map PlayerId.PlayerId Label.Label -> (Timed.Timed -> m ()) -> Observer.Observer m
recording seats sink =
  Observer.MkObserver
    { Observer.before = \_ -> pure (),
      Observer.after = \asked answer -> maybe (pure ()) (\entry -> let made = Eq.whole entry in seq made (sink made)) (entryFor seats asked answer)
    }

-- | An answer as the entry that replays it: an Answer move at the moment of
-- its seat, or the active player's for chance (where the runner looks), CR
-- 104.3a's Concede move when a seat concedes, and nothing for a standing
-- refusal to concede or the interpreter's questions.
entryFor :: Map.Map PlayerId.PlayerId Label.Label -> Asked.Asked GameState.GameState r -> r -> Maybe Timed.Timed
entryFor seats asked answer =
  let prompt = Asked.prompt asked
      gs = Asked.game asked
      at = timedAt seats gs (Natural.length (Asked.enclosing asked))
   in case prompt of
        Prompt.Concede pid
          | answer == Concession.Concedes -> Just (at pid Move.Concede)
          | otherwise -> Nothing
        _
          | Scenario.recorded prompt ->
              let replied = Reply.encode (Reply.shapeOf prompt) (namer seats gs) answer
               in Just (at (Maybe.fromMaybe (TurnRegisters.activePlayer (GameState.turn gs)) (AskedOf.deciderOf prompt)) (Move.Answer (Answer.MkAnswer (Scenario.Prompt.kindOf prompt) replied False)))
          | otherwise -> Nothing

-- | CR 104.3a: seat `pid` conceding while a prompt is pending, asked in `gs`
-- at that depth (CR 730.1a), so leaving there: a Concede move at `pid`'s
-- moment then, which a replay takes at that prompt
-- (Parun.Scenario.concededNow).
conceding :: Map.Map PlayerId.PlayerId Label.Label -> GameState.GameState -> Natural.Type.Natural -> PlayerId.PlayerId -> Timed.Timed
conceding seats gs depth pid = timedAt seats gs depth pid Move.Concede

-- | A move made for seat `pid` at its moment in `gs`, at that depth.
timedAt :: Map.Map PlayerId.PlayerId Label.Label -> GameState.GameState -> Natural.Type.Natural -> PlayerId.PlayerId -> Move.Move -> Timed.Timed
timedAt seats gs depth pid move = Timed.MkTimed (When.MkWhen (TurnRegisters.turnNumber (GameState.turn gs)) (TurnRegisters.phase (GameState.turn gs)) (labelOf seats pid) depth) Nothing (Entry.Do move)

-- | Objects by card name and creation order, as the runner reads them back
-- on the same state, a departed one (CR 400.7) among the departed, and an
-- object with no card, an ability on the stack (CR 405.1), by its place from
-- the top; players by their seat's label.
namer :: Map.Map PlayerId.PlayerId Label.Label -> GameState.GameState -> Reply.Namer
namer seats gs =
  Reply.MkNamer
    { Reply.nameObject = \oid ->
        let printed existence card =
              let name = Face.name (NonEmpty.head (Card.faces card))
               in Reference.Printed existence name (maybe 0 ((+ 1) . Int.toNaturalSaturating) (List.elemIndex oid (Scenario.namedObjects existence name gs)))
         in case Game.cardOf oid gs of
              Just card -> printed Existence.Live card
              Nothing -> case List.elemIndex oid (TurnRegisters.stack (GameState.turn gs)) of
                Just index -> Reference.OnStack (Int.toNaturalSaturating index + 1)
                Nothing -> case Game.cardOfWithLastKnown oid gs of
                  Just card -> printed Existence.Departed card
                  Nothing -> Reference.Labelled (Label.MkLabel (Text.pack ("object " <> show (ObjectId.unwrap oid)))),
      Reply.namePlayer = labelOf seats
    }

labelOf :: Map.Map PlayerId.PlayerId Label.Label -> PlayerId.PlayerId -> Label.Label
labelOf seats pid = Maybe.fromMaybe (Label.MkLabel (Text.pack ("player " <> show (PlayerId.unwrap pid)))) (Map.lookup pid seats)

-- | Each seat's sittings, latest first, as a game starts with these pilots.
seated :: Map.Map PlayerId.PlayerId Pilot.Pilot -> Map.Map PlayerId.PlayerId (NonEmpty.NonEmpty Sitting.Sitting)
seated = Map.map (pure . Sitting.MkSitting 0)

-- | The sittings, latest first, once these pilots gave the answer `count`
-- entries came before: a new one for each seat whose pilot changed, in place
-- of one that began at the same entry.
reseated :: Natural.Type.Natural -> Map.Map PlayerId.PlayerId Pilot.Pilot -> Map.Map PlayerId.PlayerId (NonEmpty.NonEmpty Sitting.Sitting) -> Map.Map PlayerId.PlayerId (NonEmpty.NonEmpty Sitting.Sitting)
reseated count pilots =
  let sat pid sittings = case Map.lookup pid pilots of
        Just pilot
          | pilot /= Sitting.pilot (NonEmpty.head sittings) ->
              let sitting = Sitting.MkSitting count pilot
               in maybe (pure sitting) (NonEmpty.cons sitting) (NonEmpty.nonEmpty (NonEmpty.dropWhile ((== count) . Sitting.from) sittings))
        _ -> sittings
   in Map.mapWithKey sat

-- | The scenario a game played from these decks under `settings` (CR 800.2,
-- 100.2), each seat by its number, label and graveyard order, in turn order,
-- replays as, each printing named as `registry` names it: the seats in their
-- numbers' order, so a replay numbers each as the game did, and the turn
-- order's head its starting player (CR 103.1) where not the first of them,
-- the seat `picked` at random to choose it named, if one was; played by this
-- version of Parun, each seat by its `sittings`, latest first.
scenario :: Registry.Registry m -> Text.Text -> GameSettings.GameSettings -> Maybe PlayerId.PlayerId -> NonEmpty.NonEmpty (PlayerId.PlayerId, Label.Label, GraveyardOrder.GraveyardOrder, Deck.Deck) -> Map.Map PlayerId.PlayerId (NonEmpty.NonEmpty Sitting.Sitting) -> Seq.Seq Timed.Timed -> Scenario.Type.Scenario
scenario registry description settings picked turnOrder sittings timeline =
  let seats = NonEmpty.sortWith (\(pid, _, _, _) -> pid) turnOrder
      label (_, l, _, _) = l
      chooser = picked >>= \pid -> fmap label (Foldable.find (\(seat, _, _, _) -> seat == pid) turnOrder)
      starter = if label (NonEmpty.head turnOrder) == label (NonEmpty.head seats) then Nothing else Just (label (NonEmpty.head turnOrder))
   in Scenario.Type.MkScenario
        { Scenario.Type.description = description,
          Scenario.Type.start = Start.FromDecks settings (fmap (\(_, l, order, deck) -> Entrant.MkEntrant l (Text.lines (DeckList.render registry Nothing deck)) order) seats) starter chooser,
          Scenario.Type.timeline = timeline,
          Scenario.Type.final = Seq.empty,
          Scenario.Type.played =
            Just
              Played.MkPlayed
                { Played.version = Text.pack (Version.showVersion Paths.version),
                  Played.seats = Map.fromList (Maybe.mapMaybe (\(pid, l, _, _) -> fmap ((,) l . NonEmpty.reverse) (Map.lookup pid sittings)) (NonEmpty.toList seats))
                }
        }
