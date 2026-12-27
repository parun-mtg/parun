{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- | CR 733.2: a shortcut that repeats a pass of a loop just played, or one that
-- passes priority until the stack is empty (`passing`). Each
-- decision at priority is recorded as it is made; a player whose latest pass
-- would repeat may propose repeating it, and each other player may shorten
-- that. The repeats are `Parun.Engine.Engine.priorityDecision` run on the
-- answers recorded, so they do to the game just what playing them by hand
-- would, and taking the shortcut is adopting the state one of them reached.
--
-- Reads what was answered and what the log says happened, never which cards
-- did it. A pass it can't tell is safe to repeat is not offered: the player
-- plays it by hand, as they would have.
module Parun.Engine.Shortcut where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Functor.Identity as Identity
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.AskedOf as AskedOf
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.ObjectIds as ObjectIds
import qualified Parun.Engine.Offered as Offered
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GraveyardArrangement as GraveyardArrangement
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.LoopTrail as LoopTrail
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayedDecision as PlayedDecision
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PriorityWindow as PriorityWindow
import qualified Parun.Types.Program as Program
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Response as Response
import qualified Parun.Types.RestartSignal as RestartSignal
import qualified Parun.Types.ShortcutPass as ShortcutPass
import qualified Parun.Types.ShortcutPoint as ShortcutPoint
import qualified Parun.Types.ShortcutProposal as ShortcutProposal
import qualified Parun.Types.ShortcutRepeat as ShortcutRepeat
import qualified Parun.Types.ShortcutStep as ShortcutStep
import qualified Parun.Types.StackTop as StackTop
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- | The snapshot one priority decision hands the next
-- (Parun.Engine.Engine.priorityDecision).
type Handed = Maybe (Snapshot.Snapshot, GameState.GameState)

-- | One priority decision, offering no shortcut of its own.
type Deciding = Handed -> LoopTrail.LoopTrail -> Game.Type.Game (PriorityWindow.PriorityWindow, Handed)

-- Recording -------------------------------------------------------------------

-- | What one decision was asked and answered.
data Heard = MkHeard
  { -- | What the player with priority chose.
    action :: Maybe Action.Action,
    -- | Each answer, latest first; none once `repeatable` is False.
    answers :: [Response.Response],
    -- | Who answered a question besides that one.
    asked :: Set.Set PlayerId.PlayerId,
    -- | Whether every answer can be given again: no concession, nothing
    -- random or looked up, and nothing one player answered for another.
    repeatable :: Bool
  }

-- | Run a decision, also handing back what it was asked. Forced as it goes,
-- since a decision can hold a whole subgame (CR 730).
hearing :: Game.Type.Game a -> Game.Type.Game (a, Heard)
hearing decided =
  let go :: Heard -> Program.Program (Asked.Asked GameState.GameState) (a, GameState.GameState) -> Program.Program (Asked.Asked GameState.GameState) ((a, Heard), GameState.GameState)
      go heard program = case program of
        Program.Return (a, gs) -> Program.Return ((a, heard {answers = reverse (answers heard)}), gs)
        Program.Then question k -> Program.Then question (\answer -> let next = hear (Asked.prompt question) answer heard in seq next (go next (k answer)))
   in State.StateT (go MkHeard {action = Nothing, answers = [], asked = Set.empty, repeatable = True} . State.runStateT decided)

hear :: Prompt.Prompt r -> r -> Heard -> Heard
hear prompt answer heard =
  let unrepeatable = heard {answers = [], asked = Set.empty, repeatable = False}
      keep = let response = Replay.encode prompt answer in seq response heard {answers = response : answers heard}
      own = maybe False ((== AskedOf.subjectOf prompt) . Just) (AskedOf.deciderOf prompt)
   in case prompt of
        Prompt.Concede _ -> case answer of
          Concession.Continues -> heard
          Concession.Concedes -> unrepeatable
        Prompt.ChooseAction {}
          | Maybe.isNothing (action heard) ->
              let noted = if repeatable heard && (own || answer == Action.Pass) then keep else unrepeatable
               in noted {action = Just answer}
        _
          | not (repeatable heard) -> heard
          | own, checkable prompt answer -> keep {asked = foldMap (\pid -> Set.insert pid (asked heard)) (AskedOf.subjectOf prompt)}
          | otherwise -> unrepeatable

-- | Whether Offered.withinOffer can tell that an answer still fits its prompt.
-- It passes these unread, leaving a misfit to the engine's own fallback, which
-- would make the player's choice for them.
checkable :: Prompt.Prompt r -> r -> Bool
checkable prompt answer = case prompt of
  Prompt.ArrangeGraveyardCards {} -> answer == GraveyardArrangement.AnyOrder
  Prompt.AllocateDamage {} -> False
  Prompt.AdjustDieRoll {} -> False
  Prompt.ChooseClash {} -> False
  Prompt.ChooseReadAheadChapter {} -> False
  _ -> True

-- | A decision's window with its trail noting what it was, from the state it
-- began in and the one it left. Nothing older than a decision that can't be
-- repeated can be either, a pass running up to now, so such a decision empties
-- the record. A shortcut's own decision is none: it left the trail as the
-- repeats do.
record :: GameState.GameState -> GameState.GameState -> LoopTrail.LoopTrail -> Heard -> PriorityWindow.PriorityWindow -> PriorityWindow.PriorityWindow
record before after was heard window = case (window, TurnRegisters.priority (GameState.turn before)) of
  (PriorityWindow.Open left, Just holder)
    | not (Foldable.any proposes (action heard)) ->
        let played = Maybe.fromMaybe Seq.empty $ do
              chosen <- action heard
              Monad.guard (repeatable heard && not (reversed holder))
              hands <- handsLeft before (Seq.drop (Seq.length (logOf before)) (logOf after))
              let decision =
                    PlayedDecision.MkPlayedDecision
                      { PlayedDecision.holder = holder,
                        PlayedDecision.action = chosen,
                        PlayedDecision.top = topOf before,
                        PlayedDecision.answers = answers heard,
                        PlayedDecision.involved = asked heard <> hands,
                        PlayedDecision.nextObject = nextObject before,
                        PlayedDecision.logged = Seq.length (logOf before)
                      }
              pure (seq decision (LoopTrail.played was |> decision))
            -- CR 734.1: a reversed action never happened. A mana ability of it
            -- can stand, so it is no pass to repeat either.
            reversed pid = Map.member pid (Bookkeeping.undone (GameState.bookkeeping after))
            -- CR 733.2c: shortening a shortcut asks for one other choice, made
            -- once an action stands, a mana ability kept from a reversed one
            -- included (CR 605.3a).
            stopping = case LoopTrail.stopping was of
              Just pid | pid == holder && Maybe.isJust (action heard) && not (reversedWhole before after pid) -> Nothing
              other -> other
         in seq played (PriorityWindow.Open left {LoopTrail.played = played, LoopTrail.stopping = stopping, LoopTrail.impassable = False})
  _ -> window

-- | Whether an action proposes a shortcut, which is no game choice itself.
proposes :: Action.Action -> Bool
proposes chosen = chosen == Action.RepeatPass || chosen == Action.PassUntilEmpty

-- | Whether CR 734.1 reversed the action `pid` took on `before` -- noted in
-- Bookkeeping.undone -- with no mana ability it activated kept.
reversedWhole :: GameState.GameState -> GameState.GameState -> PlayerId.PlayerId -> Bool
reversedWhole before after pid =
  let activations = Seq.length . TurnRegisters.activationsThisTurn . GameState.turn
   in Map.member pid (Bookkeeping.undone (GameState.bookkeeping after)) && activations after == activations before

logOf :: GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent
logOf = TurnRegisters.events . GameState.turn

topOf :: GameState.GameState -> Maybe StackTop.StackTop
topOf gs = do
  oid <- Maybe.listToMaybe (TurnRegisters.stack (GameState.turn gs))
  pure (if Game.isAbility oid gs then StackTop.Ability (Game.abilitySourceOf oid gs) else StackTop.Spell oid)

nextObject :: GameState.GameState -> ObjectId.ObjectId
nextObject = Bookkeeping.nextObjectId . GameState.bookkeeping

-- | Whose hands `events` took cards from, in a decision `before` began; Nothing
-- where they show a hidden card or a random result, which no repeat can count
-- on (docs/decisions/which-loops-a-shortcut-can-repeat.md).
handsLeft :: GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent -> Maybe (Set.Set PlayerId.PlayerId)
handsLeft before events =
  let hand change = case Game.lookupObject (ZoneChange.departed change) before of
        Just object -> Just (Set.singleton (Object.owner object))
        Nothing -> Nothing
      left entry = case LoggedEvent.event entry of
        GameEvent.Moved moved | ZoneChange.from (Moved.change moved) == Zone.Hand -> hand (Moved.change moved)
        event
          | unpredictable event -> Nothing
          | otherwise -> Just Set.empty
   in fmap Set.unions (traverse left (Foldable.toList events))

-- | Whether an event shows a card out of a hidden zone, or a random result.
unpredictable :: GameEvent.GameEvent -> Bool
unpredictable event = case event of
  GameEvent.Moved moved -> ZoneChange.from (Moved.change moved) == Zone.Library
  GameEvent.CardArrived change -> ZoneChange.from change == Zone.Library
  GameEvent.Milled {} -> True
  GameEvent.Drew {} -> True
  GameEvent.Revealed {} -> True
  GameEvent.KeptDrawUnrevealed {} -> True
  GameEvent.Looked {} -> True
  GameEvent.Voted {} -> True
  GameEvent.VoteFinished {} -> True
  GameEvent.ChoseSecretly {} -> True
  GameEvent.ChoiceRevealed {} -> True
  GameEvent.TurnedFaceUp {} -> True
  GameEvent.TurnedUpOffDeck {} -> True
  GameEvent.ManifestedDread {} -> True
  GameEvent.DieResultSettled {} -> True
  GameEvent.RolledToVisit {} -> True
  GameEvent.PlanarDieRolled {} -> True
  GameEvent.CoinFlipped {} -> True
  GameEvent.PickedToChooseStarter {} -> True
  GameEvent.PlayerActed acted -> hides (PlayerActed.action acted)
  GameEvent.CountedAct counted -> hides (CountedAct.action counted)
  GameEvent.DamageDealt {} -> False
  GameEvent.DamagePrevented {} -> False
  GameEvent.Regenerated {} -> False
  GameEvent.StepBegan {} -> False
  GameEvent.SpellCast {} -> False
  GameEvent.SpellCopied {} -> False
  GameEvent.AbilityPutOntoStack {} -> False
  GameEvent.BecameMonarch {} -> False
  GameEvent.TookInitiative {} -> False
  GameEvent.Discarded {} -> False
  GameEvent.AttackerDeclared {} -> False
  GameEvent.BecameAttacked {} -> False
  GameEvent.AttackersDeclared {} -> False
  GameEvent.BecameBlocking {} -> False
  GameEvent.AttackerBlocked {} -> False
  GameEvent.AttackerUnblocked {} -> False
  GameEvent.BlocksDeclared {} -> False
  GameEvent.Announced {} -> False
  GameEvent.SpellCountered {} -> False
  GameEvent.AbilityCountered {} -> False
  GameEvent.LifeLost {} -> False
  GameEvent.LifeGained {} -> False
  GameEvent.AbilityActivated {} -> False
  GameEvent.CountersPut {} -> False
  GameEvent.PlayerCountersPut {} -> False
  GameEvent.PlayerCountersRemoved {} -> False
  GameEvent.CountersRemoved {} -> False
  GameEvent.HalfUnlocked {} -> False
  GameEvent.Transformed {} -> False
  GameEvent.BecameDesignated {} -> False
  GameEvent.Mentored {} -> False
  GameEvent.Exploited {} -> False
  GameEvent.Convoked {} -> False
  GameEvent.Crewed {} -> False
  GameEvent.BecameCrewed {} -> False
  GameEvent.Saddled {} -> False
  GameEvent.Enlisted {} -> False
  GameEvent.PermanentSacrificed {} -> False
  GameEvent.AbilityTriggered {} -> False
  GameEvent.ControlChanged {} -> False
  GameEvent.VentureMarkerEntered {} -> False
  GameEvent.BecameTarget {} -> False
  GameEvent.BecameAttached {} -> False
  GameEvent.BecameUnattached {} -> False
  GameEvent.LeftTheGame {} -> False
  GameEvent.ArrivedUnseen {} -> True
  GameEvent.LostTheGame {} -> False
  GameEvent.LandPlayed {} -> False
  GameEvent.Instructed {} -> False
  GameEvent.CommittedCrime {} -> False
  GameEvent.Expended {} -> False
  GameEvent.ChaosEnsued {} -> False
  GameEvent.DaytimeChanged {} -> False
  GameEvent.GameBegan -> False
  GameEvent.ClassLevelSet {} -> False
  GameEvent.Plotted {} -> False
  GameEvent.BecameTapped {} -> False
  GameEvent.TappedToPay {} -> False
  GameEvent.BecameUntapped {} -> False
  GameEvent.TappedForMana {} -> False
  GameEvent.ManaAdded {} -> False
  GameEvent.ManaAbilityResolved {} -> False
  GameEvent.ActivatedAbilityResolved {} -> False
  GameEvent.TriggeredAbilityResolved {} -> False
  GameEvent.TriggeredAbilityFinished {} -> False
  GameEvent.PermanentActed {} -> False
  GameEvent.StickerPut {} -> False
  GameEvent.MulliganDeclared {} -> False
  GameEvent.StartingPlayerDetermined {} -> False

-- | `unpredictable` for what a player did.
hides :: PlayerAction.PlayerAction -> Bool
hides acted = case acted of
  PlayerAction.Scry -> True
  PlayerAction.Surveil -> True
  PlayerAction.RollDice -> True
  PlayerAction.OpenAttraction -> True
  PlayerAction.Shuffle -> True
  PlayerAction.Discover -> True
  PlayerAction.ScryToBottom -> True
  PlayerAction.SearchLibrary -> True
  PlayerAction.Clash -> True
  PlayerAction.WinClash -> True
  PlayerAction.Planeswalk -> True
  PlayerAction.FlipCoin -> True
  PlayerAction.DiscardAtRandom -> True
  PlayerAction.SelectTargetAtRandom -> True
  PlayerAction.ChooseModeAtRandom -> True
  PlayerAction.Proliferate -> False
  PlayerAction.ClaimPrize -> False
  PlayerAction.TemptedByRing -> False
  PlayerAction.Blight -> False
  PlayerAction.Forage -> False
  PlayerAction.Foretell -> False
  PlayerAction.CollectEvidence -> False
  PlayerAction.GiveGift -> False
  PlayerAction.Earthbend -> False
  PlayerAction.Waterbend -> False
  PlayerAction.Airbend -> False
  PlayerAction.Firebend -> False
  PlayerAction.CompleteDungeon -> False
  PlayerAction.Investigate -> False

-- Repeating -------------------------------------------------------------------

-- | A place where a player has priority, which is where a shortcut may end (CR
-- 733.2a): the game there, and what its decision is handed.
data Moment = MkMoment
  { game :: GameState.GameState,
    trail :: LoopTrail.LoopTrail,
    handed :: Handed
  }

-- | One repeat of a pass: each of its decisions, with whether its player could
-- have done anything but pass, and where it leaves the game.
data Lap = MkLap
  { moments :: NonEmpty.NonEmpty (Moment, Bool),
    end :: Moment
  }

-- | A pass played that repeats at least once: its decisions, and each repeat
-- after now, for as long as it repeats. Lazy, so a repeat nobody asks for is
-- never run.
data Pass = MkPass
  { decisions :: NonEmpty.NonEmpty PlayedDecision.PlayedDecision,
    -- | The first object id an answer names by its place (`renamed`).
    placed :: ObjectId.ObjectId,
    laps :: NonEmpty.NonEmpty Lap
  }

-- | How many starts of a pass are tried, newest first: a bound on the work
-- one menu can do.
starts :: Int
starts = 10

-- | The passes `pid` could repeat from `now`, on whose menu are `actions`,
-- newest start first (CR 733.2a). A pass runs from an earlier action of theirs
-- up to now, and depends on no one else.
--
-- A sequence nobody has played yet is not implemented (#16287); nor is one that
-- leaves its step (#16286), or a pass in which another player did more than
-- pass (#15460).
--
-- In a Grand Melee turn running beside another (CR 807.4b), a shortcut is not
-- implemented (#16267): the other stacks' decisions fall between its steps.
passes :: Deciding -> PlayerId.PlayerId -> [Action.Action] -> Moment -> [Pass]
passes deciding pid actions now =
  let alone decision =
        Set.isSubsetOf (PlayedDecision.involved decision) (Set.singleton pid)
          && (PlayedDecision.holder decision == pid || PlayedDecision.action decision == Action.Pass)
      played = LoopTrail.played (trail now)
      usable = Seq.takeWhileR alone played
      begins decision = PlayedDecision.holder decision == pid && PlayedDecision.action decision /= Action.Pass
      offered = Map.null (GameState.parkedTurns (game now)) && mostRepeats (game now) > 0 && LoopTrail.stopping (trail now) /= Just pid
   in do
        Monad.guard offered
        start <- take starts (Seq.findIndicesR begins usable)
        Just pass@(first NonEmpty.:| _) <- [NonEmpty.nonEmpty (Foldable.toList (Seq.drop start usable))]
        let earlier = Seq.take (Seq.length played - Seq.length usable + start) played
            repeating from = do
              Monad.guard (Foldable.elem (Identity.runIdentity (ObjectIds.action (Identity.Identity . renamed from first (game now)) (PlayedDecision.action first))) actions)
              repeated <- NonEmpty.nonEmpty (List.unfoldr (fmap (\l -> (l, end l)) . lap deciding pid from pass) now)
              pure MkPass {decisions = pass, placed = from, laps = repeated}
        take 1 (Maybe.mapMaybe repeating (PlayedDecision.nextObject first : Maybe.maybeToList (passBefore (nextObject (game now)) earlier pass)))

-- | The host's limit on the repeats one shortcut makes.
mostRepeats :: GameState.GameState -> Natural.Type.Natural
mostRepeats = Limits.repeats . MatchScope.limits . GameState.match

-- | Where the pass before `pass` began handing out object ids, if `earlier`,
-- the decisions up to `pass`, ends in one that handed them out as `pass` did,
-- up to `next`, and `pass` names an object it made: a loop can use up what its
-- last pass made
-- (docs/decisions/which-loops-a-shortcut-can-repeat.md).
passBefore :: ObjectId.ObjectId -> Seq.Seq PlayedDecision.PlayedDecision -> NonEmpty.NonEmpty PlayedDecision.PlayedDecision -> Maybe ObjectId.ObjectId
passBefore next earlier pass@(first NonEmpty.:| _) = do
  let size = Foldable.length pass
      before = Foldable.toList (Seq.drop (Seq.length earlier - size) earlier)
      made = PlayedDecision.nextObject first
      count = ObjectId.unwrap next - ObjectId.unwrap made
      alike was is =
        PlayedDecision.holder was == PlayedDecision.holder is
          && ObjectId.unwrap (PlayedDecision.nextObject was) + count == ObjectId.unwrap (PlayedDecision.nextObject is)
      named = foldMap (foldMap (Const.getConst . ObjectIds.response (Const.Const . Set.singleton)) . PlayedDecision.answers) pass
  from <- fmap PlayedDecision.nextObject (Maybe.listToMaybe before)
  Monad.guard (Foldable.length before == size && Foldable.and (zipWith alike before (NonEmpty.toList pass)))
  Monad.guard (Foldable.any (\oid -> from <= oid && oid < made) named)
  pure from

-- | An object an answer of a pass beginning with `first` names, as a repeat
-- begun at `gs` names it (CR 400.7): one with an id from `from` on, which the
-- pass or the one before it made, as the one made at the same place in this
-- repeat or the pass before it, ids being handed out in order; any other, as
-- what it has become since.
renamed :: ObjectId.ObjectId -> PlayedDecision.PlayedDecision -> GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId
renamed from first gs oid =
  let made = PlayedDecision.nextObject first
   in if oid >= from
        then ObjectId.MkObjectId (ObjectId.unwrap (nextObject gs) + ObjectId.unwrap oid - ObjectId.unwrap made)
        else became (Seq.drop (PlayedDecision.logged first) (logOf gs)) oid

-- | The object `oid` became, following each move of it `events` log, as each
-- makes it a new object (CR 400.7).
became :: Seq.Seq LoggedEvent.LoggedEvent -> ObjectId.ObjectId -> ObjectId.ObjectId
became events oid =
  let follow current entry = case LoggedEvent.event entry of
        GameEvent.Moved moved | ZoneChange.departed (Moved.change moved) == current -> ZoneChange.object (Moved.change moved)
        _ -> current
   in Foldable.foldl' follow oid events

-- | `pid`'s pass played once more from `now`; Nothing where it doesn't go as it
-- did: a decision falls to someone else, hands out another number of objects,
-- doesn't take the answers (`answering`), closes the window or can't itself be
-- repeated; or it leaves anyone but `pid` with priority, or the game over.
lap :: Deciding -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty PlayedDecision.PlayedDecision -> Moment -> Maybe Lap
lap deciding pid from pass@(first NonEmpty.:| _) now =
  let rename = renamed from first (game now)
      step at decision = do
        Monad.guard (TurnRegisters.priority (GameState.turn (game at)) == Just (PlayedDecision.holder decision))
        Monad.guard (nextObject (game at) == rename (PlayedDecision.nextObject decision))
        (next, free) <- answering deciding rename (PlayedDecision.answers decision) at
        _ <- predicted pid at next
        pure (next, (at, free))
      walk at remaining = case remaining of
        [] -> Just ([], at)
        decision : rest -> do
          (next, here) <- step at decision
          (others, final) <- walk next rest
          pure (here : others, final)
   in do
        (walked, final) <- walk now (NonEmpty.toList pass)
        Monad.guard (TurnRegisters.priority (GameState.turn (game final)) == Just pid)
        Monad.guard (goesOn final)
        reached <- NonEmpty.nonEmpty walked
        pure MkLap {moments = reached, end = final}

-- | The decision that led from one moment to the next, if it was one that can
-- be made again (`record`) and depended on no one but `pid`.
predicted :: PlayerId.PlayerId -> Moment -> Moment -> Maybe PlayedDecision.PlayedDecision
predicted pid at next = do
  _ Seq.:|> decision <- Just (LoopTrail.played (trail next))
  Monad.guard (Seq.length (LoopTrail.played (trail next)) == Seq.length (LoopTrail.played (trail at)) + 1)
  Monad.guard (Set.isSubsetOf (PlayedDecision.involved decision) (Set.singleton pid))
  pure decision

-- | Whether the game at a moment is neither over nor restarted.
goesOn :: Moment -> Bool
goesOn at = Maybe.isNothing (GameState.result (game at)) && GameState.restartSignal (game at) == RestartSignal.Playing

-- | The decision at a moment, given these answers, their objects
-- `rename`d: where it leaves the game, and whether its player was offered
-- anything but Pass. Nothing where an answer doesn't fit its prompt or isn't
-- on offer (checked here, since the engine reads an unoffered action as Pass),
-- where a question has none left or an answer no question, or where the window
-- closes. Every seat goes on playing (CR 104.3a).
answering :: Deciding -> (ObjectId.ObjectId -> ObjectId.ObjectId) -> [Response.Response] -> Moment -> Maybe (Moment, Bool)
answering deciding rename given at =
  let go :: [Response.Response] -> Bool -> Program.Program (Asked.Asked GameState.GameState) ((PriorityWindow.PriorityWindow, Handed), GameState.GameState) -> Maybe (Moment, Bool)
      go remaining free program = case program of
        Program.Return ((PriorityWindow.Open left, handing), gs) | Foldable.null remaining -> Just (MkMoment gs left handing, free)
        Program.Return _ -> Nothing
        Program.Then question k -> case (Asked.prompt question, remaining) of
          (Prompt.Concede _, _) -> go remaining free (k Concession.Continues)
          (prompt, next : rest) -> do
            answer <- Replay.decode prompt (Identity.runIdentity (ObjectIds.response (Identity.Identity . rename) next))
            Monad.guard (Offered.withinOffer prompt answer)
            go rest (free || beyondPass prompt) (k answer)
          (_, []) -> Nothing
      beyondPass :: Prompt.Prompt r -> Bool
      beyondPass prompt = case prompt of
        Prompt.ChooseAction _ _ menu -> Foldable.any (/= Action.Pass) menu
        _ -> False
   in go given False (State.runStateT (deciding (handed at) (trail at)) (game at))

-- Passing ---------------------------------------------------------------------

-- | Whether `pid`, with priority, may propose that every player passes until
-- the stack is empty (CR 733.2a). How far that goes is not worked out here,
-- this being read at every grant: one that goes nowhere is `impassable` once
-- proposed.
--
-- In a Grand Melee turn running beside another (CR 807.4b), a shortcut is not
-- implemented (#16267).
passable :: PlayerId.PlayerId -> Moment -> Bool
passable pid now =
  not (Foldable.null (TurnRegisters.stack (GameState.turn (game now))))
    && not (LoopTrail.impassable (trail now))
    && LoopTrail.stopping (trail now) /= Just pid
    && Map.null (GameState.parkedTurns (game now))
    && mostRepeats (game now) > 0

-- | Every player passing from `now`, for as long as something is on the stack,
-- as a pass played once, and whether that empties it. It ends sooner at the
-- last place a player has priority before anything but a pass is asked, a
-- hidden card or a random result is shown or the game ends, or once each
-- player has passed as often as the host lets a pass repeat. Nothing where the
-- first pass is one of those.
passing :: Deciding -> PlayerId.PlayerId -> Moment -> Maybe (Pass, Bool)
passing deciding pid now =
  let stackOf = TurnRegisters.stack . GameState.turn . game
      step at = do
        Monad.guard (not (Foldable.null (stackOf at)))
        (next, free) <- answering deciding id [Response.ChoseAction Action.Pass] at
        decision <- predicted pid at next
        Monad.guard (goesOn next && Maybe.isJust (TurnRegisters.priority (GameState.turn (game next))))
        pure ((decision, (at, free), next), next)
      longest = Natural.toIntSaturating (mostRepeats (game now) * Natural.length (Game.stillPlaying (game now)))
   in do
        walked <- NonEmpty.nonEmpty (take longest (List.unfoldr step now))
        let (_, _, final) = NonEmpty.last walked
            -- What is on top later may not exist yet, so a player is shown
            -- what it was, if anything, as the shortcut is proposed.
            sources = began (Seq.drop (Seq.length (logOf (game now))) (logOf (game final)))
            known oid = let was = sources oid in if Maybe.isJust (Game.lookupObject was (game now)) then Just was else Nothing
            named top = case top of
              StackTop.Spell oid -> StackTop.Spell (Maybe.fromMaybe oid (known oid))
              StackTop.Ability source -> StackTop.Ability (source >>= known)
            shown (decision, _, _) = decision {PlayedDecision.top = fmap named (PlayedDecision.top decision)}
        pure
          ( MkPass
              { decisions = fmap shown walked,
                placed = nextObject (game now),
                laps = NonEmpty.singleton MkLap {moments = fmap (\(_, at, _) -> at) walked, end = final}
              },
            Foldable.null (stackOf final)
          )

-- | The object that became `oid`, following each move `events` log back:
-- `became` the other way.
began :: Seq.Seq LoggedEvent.LoggedEvent -> ObjectId.ObjectId -> ObjectId.ObjectId
began events oid =
  let follow entry current = case LoggedEvent.event entry of
        GameEvent.Moved moved | ZoneChange.object (Moved.change moved) == current -> ZoneChange.departed (Moved.change moved)
        _ -> current
   in Foldable.foldr follow oid events

-- Proposing -------------------------------------------------------------------

-- | CR 733.2a: ask `pid` which of these passes to repeat from `now` and how
-- many times, again with the count it can do where that is fewer; then have
-- each other player review it (`reviewed`). Taken back, or answered with none
-- of these, it leaves the game as it was, `pid` to be asked for an action
-- again.
propose :: PlayerId.PlayerId -> NonEmpty.NonEmpty Pass -> Moment -> Game.Type.Game (PriorityWindow.PriorityWindow, Handed)
propose pid offered now =
  let gs = game now
      asking limits = do
        answer <- Game.choose (Prompt.ProposeShortcut (Decide.deciderFor pid gs) pid (fmap (\(pass, most) -> ShortcutPass.MkShortcutPass (stepsOf gs pass) most (most < mostRepeats gs)) limits))
        case answer of
          Just (ShortcutRepeat.MkShortcutRepeat which times)
            | Just (pass, most) <- lookup which (zip [0 ..] (NonEmpty.toList limits)),
              1 <= times,
              times <= most -> do
                let agreed = NonEmpty.take (Natural.toIntSaturating times) (laps pass)
                    able = Natural.length agreed
                if able < times
                  then asking (NonEmpty.zipWith (\i (other, limit) -> (other, if i == which then able else limit)) (NonEmpty.iterate (+ 1) 0) limits)
                  else reviewed pid pass agreed now
          _ -> adopt now
   in asking (fmap (\pass -> (pass, mostRepeats gs)) offered)

-- | CR 733.2a: ask `pid` whether to propose that every player passes from `now`
-- (`passing`), telling them where that leads and, with no reason given, whether
-- it stops short of an empty stack
-- (docs/decisions/what-a-proposer-learns-from-where-a-shortcut-ends.md); then
-- have each other player review it. Taken back, or where it goes nowhere, `pid`
-- is asked for an action again.
proposePassing :: Deciding -> PlayerId.PlayerId -> Moment -> Game.Type.Game (PriorityWindow.PriorityWindow, Handed)
proposePassing deciding pid now = case passing deciding pid now of
  Nothing -> adopt now {trail = (trail now) {LoopTrail.impassable = True}}
  Just (pass, empties) -> do
    let gs = game now
    answer <- Game.choose (Prompt.ProposeShortcut (Decide.deciderFor pid gs) pid (NonEmpty.singleton (ShortcutPass.MkShortcutPass (stepsOf gs pass) 1 (not empties))))
    if answer == Just (ShortcutRepeat.MkShortcutRepeat 0 1)
      then reviewed pid pass (NonEmpty.toList (laps pass)) now
      else adopt now

-- | A pass as a player is shown it: each object as it is now, or as the pass
-- named it where it has left the game since; one the pass before made, as the
-- one the first repeat names.
stepsOf :: GameState.GameState -> Pass -> NonEmpty.NonEmpty ShortcutStep.ShortcutStep
stepsOf gs pass =
  let first = NonEmpty.head (decisions pass)
      since = Seq.drop (PlayedDecision.logged first) (logOf gs)
      current oid
        | placed pass <= oid && oid < PlayedDecision.nextObject first = renamed (placed pass) first gs oid
        | otherwise = let now = became since oid in if Maybe.isJust (Game.lookupObject now gs) then now else oid
      topped top = case top of
        StackTop.Spell oid -> StackTop.Spell (current oid)
        StackTop.Ability source -> StackTop.Ability (fmap current source)
      shown decision =
        ShortcutStep.MkShortcutStep
          { ShortcutStep.player = PlayedDecision.holder decision,
            ShortcutStep.action = Identity.runIdentity (ObjectIds.action (Identity.Identity . current) (PlayedDecision.action decision)),
            ShortcutStep.top = fmap topped (PlayedDecision.top decision)
          }
   in fmap shown (decisions pass)

-- | CR 733.2b: each other player still in the game, in turn order from `pid`,
-- accepts what `pid` proposed, or stops it at a point where they have priority
-- and could do more than pass, each seeing it as already shortened
-- (docs/decisions/where-a-player-may-stop-a-shortcut.md). Then the game is
-- where that leaves it, the player who shortened it to choose otherwise there
-- (CR 733.2c).
reviewed :: PlayerId.PlayerId -> Pass -> [Lap] -> Moment -> Game.Type.Game (PriorityWindow.PriorityWindow, Handed)
reviewed pid pass agreed now =
  let gs = game now
      others = filter (\other -> other /= pid && Foldable.elem other (Game.stillPlaying gs)) (Game.turnOrderFrom pid gs)
      reached = do
        (n, repeated) <- zip [1 ..] agreed
        (i, (moment, free)) <- zip [0 ..] (NonEmpty.toList (moments repeated))
        pure (ShortcutPoint.MkShortcutPoint n i, moment, free)
      review stopped other = do
        let sooner point = Foldable.all ((point <) . snd) stopped
            points = do
              (point, moment, free) <- takeWhile (\(point, _, _) -> sooner point) reached
              Monad.guard (TurnRegisters.priority (GameState.turn (game moment)) == Just other && free)
              pure point
            proposal =
              ShortcutProposal.MkShortcutProposal
                { ShortcutProposal.proposer = pid,
                  ShortcutProposal.steps = stepsOf gs pass,
                  ShortcutProposal.times = Natural.length agreed,
                  ShortcutProposal.stopped = stopped
                }
        answer <- Game.choose (Prompt.ReviewShortcut (Decide.deciderFor other gs) other proposal points)
        pure $ case answer of
          Just point | Foldable.elem point points -> Just (other, point)
          _ -> stopped
   in do
        stopped <- Foldable.foldlM review Nothing others
        adopt . Maybe.fromMaybe now $ case stopped of
          Nothing -> fmap (end . snd) (List.unsnoc agreed)
          Just (other, point) -> do
            (_, moment, _) <- Foldable.find (\(at, _, _) -> at == point) reached
            pure moment {trail = (trail moment) {LoopTrail.stopping = Just other}}

-- | Go on from a moment.
adopt :: Moment -> Game.Type.Game (PriorityWindow.PriorityWindow, Handed)
adopt moment = (PriorityWindow.Open (trail moment), handed moment) <$ State.put (game moment)
