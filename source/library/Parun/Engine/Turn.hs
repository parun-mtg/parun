{-# LANGUAGE Safe #-}

module Parun.Engine.Turn where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((<|))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AddPhases as AddPhases
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Drew as Drew
import qualified Parun.Types.EndedGame as EndedGame
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.ExtraPhase as ExtraPhase
import qualified Parun.Types.ExtraTurn as ExtraTurn
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.History as History
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PastActivation as PastActivation
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseAnchor as PhaseAnchor
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnMarker as TurnMarker
import qualified Parun.Types.TurnOpening as TurnOpening
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnTrait as TurnTrait

allPhases :: [Phase.Phase]
allPhases =
  [ Phase.Beginning BeginningStep.Untap,
    Phase.Beginning BeginningStep.Upkeep,
    Phase.Beginning BeginningStep.DrawStep,
    Phase.PrecombatMain,
    Phase.Combat CombatStep.BeginningOfCombat,
    Phase.Combat CombatStep.DeclareAttackers,
    Phase.Combat CombatStep.DeclareBlockers,
    Phase.Combat CombatStep.CombatDamage,
    Phase.Combat CombatStep.EndOfCombat,
    Phase.PostcombatMain,
    Phase.Ending EndingStep.EndStep,
    Phase.Ending EndingStep.Cleanup
  ]

-- | CR 805.4: do these two players take their turns together -- the same
-- player, or teammates in a game using the shared team turns option?
sharesTurn :: GameState.GameState -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
sharesTurn gs = sharesTurnUnder (MatchScope.settings (GameState.match gs))

-- | sharesTurn, read off the game's options alone, for a state still being
-- built.
sharesTurnUnder :: GameSettings.GameSettings -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
sharesTurnUnder settings one other =
  one == other
    || (GameSettings.sharedTeamTurns settings && Teams.sameTeam (GameSettings.teams settings) one other)

-- CR 102.1: does this turn belong to the scope? `active` is "the player whose
-- turn it is", and `own` is the seat a relation is read against -- the player
-- Parun.Types.TurnScope deliberately names none of, since each reader supplies
-- its own: CR 109.5's "you" for a triggered ability (CR 603.3a), the CR 602.2
-- activator for an activated one.
--
-- The turn is the scope's when it is the turn of a seat the scope names
-- ('scopeNames'), so under CR 805.4 the active team's turn is each of its
-- members' turn. "Your turn" is sharesTurn with `own`; "an opponent's turn" is
-- CR 102.3's relation, which in a two-player game (CR 102.2) and a Free-for-All
-- (CR 806.1) is any other seat, and in a game between teams is a seat on another
-- team. A reference no reader can answer admits no turn. The game's first
-- turn is turn number 1 (Parun.Engine.Setup), whoever is active, and in Grand
-- Melee every opening marker's turn too ('isFirstTurn').
turnScopeAdmits :: (PlayerRef.PlayerRef -> Maybe [PlayerId.PlayerId]) -> GameState.GameState -> TurnScope.TurnScope -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
turnScopeAdmits named gs scope active own = case scope of
  TurnScope.FirstTurnOfGame -> isFirstTurn gs
  TurnScope.PlayersTurn ref -> case ref of
    PlayerRef.Relative _ -> Foldable.any (\player -> sharesTurn gs active player && scopeNames named gs scope own player) (GameState.seating gs)
    _ -> maybe False (Foldable.any (sharesTurn gs active)) (named ref)

-- CR 103.8 / 807.4b: is this a turn the game began with -- its first turn, or
-- in Grand Melee any opening marker's, those turns starting together and
-- numbered 1 up to the marker count (Parun.Engine.Engine.newTurn), which CR
-- 807.4 never raises.
-- docs/decisions/which-upkeep-is-the-first-of-a-grand-melee-game.md.
isFirstTurn :: GameState.GameState -> Bool
isFirstTurn gs =
  let n = TurnRegisters.turnNumber (GameState.turn gs)
   in n >= 1 && n <= max 1 (Natural.length (GameState.turnMarkers gs))

-- CR 102.1: does the scope name this seat, read against `own`? A relation (CR
-- 102.2 / 102.3) is judged between the two seats directly, over no roster:
-- naming a turn affects nobody, so neither CR 801's range nor a departure cuts
-- it, and "at the beginning of each upkeep" sees an out-of-range player's
-- upkeep. Any other reference names the seats `named` answers for it
-- (Parun.Engine.Count.scopePlayers, from the reader's source).
scopeNames :: (PlayerRef.PlayerRef -> Maybe [PlayerId.PlayerId]) -> GameState.GameState -> TurnScope.TurnScope -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
scopeNames named gs scope own player = case scope of
  -- Whoever takes it.
  TurnScope.FirstTurnOfGame -> isFirstTurn gs
  TurnScope.PlayersTurn ref -> case ref of
    PlayerRef.Relative relation -> PlayerRelation.holds (GameSettings.teams (MatchScope.settings (GameState.match gs))) relation own player
    _ -> maybe False (Foldable.elem player) (named ref)

-- | CR 109.5 / 603.3a: is the scope "your turn" as such -- the controller's own,
-- and no other seat's? The turn-scope classification
-- (Parun.Engine.Event.Delayed.controllerTurnScoped) asks only this.
isControllersTurn :: TurnScope.TurnScope -> Bool
isControllersTurn scope = scope == TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)

-- | Can a reader with no CR 109.5 "you" answer the scope? Only a
-- perspective-free relation, "each turn" (PlayerRelation.perspectiveFree),
-- which then admits every turn, or the game's first turn, which names no
-- player.
perspectiveFree :: TurnScope.TurnScope -> Bool
perspectiveFree scope = case scope of
  TurnScope.FirstTurnOfGame -> True
  TurnScope.PlayersTurn ref -> case ref of
    PlayerRef.Relative relation -> PlayerRelation.perspectiveFree relation
    _ -> False

-- | CR 805.4a / 805.9: is this player an active player -- the active player, or
-- under the shared team turns option a member of the active team? In Grand
-- Melee, of GameState.turn, an anchor read
-- (docs/decisions/which-turn-a-grand-melee-read-of-the-active-player-means.md);
-- hasTurnRunning is the relation read.
isActive :: GameState.GameState -> PlayerId.PlayerId -> Bool
isActive gs = sharesTurn gs (TurnRegisters.activePlayer (GameState.turn gs))

-- | CR 807.4b: every running turn's active player and step,
-- GameState.turn first, then each parked Grand Melee turn by marker
-- number; that one turn outside Grand Melee.
runningTurns :: GameState.GameState -> [(PlayerId.PlayerId, Phase.Phase)]
runningTurns gs =
  (Monad.guard (Foldable.null (GameState.turnMarkers gs) || Maybe.isJust (workedMarker gs)) *> [(TurnRegisters.activePlayer (GameState.turn gs), TurnRegisters.phase (GameState.turn gs))])
    <> fmap (\r -> (TurnRegisters.activePlayer r, TurnRegisters.phase r)) (Map.elems (GameState.parkedTurns gs))

-- | CR 807.4b: the Grand Melee marker whose turn is GameState.turn --
-- the one under way that is not parked. Nothing outside the variant, and once
-- that turn has ended and before another is worked.
workedMarker :: GameState.GameState -> Maybe Natural.Type.Natural
workedMarker gs = fmap TurnMarker.number (Foldable.find (\m -> TurnMarker.underWay m && Map.notMember (TurnMarker.number m) (GameState.parkedTurns gs)) (GameState.turnMarkers gs))

-- | CR 807.4b: every running turn's registers, GameState.turn first, then each
-- parked Grand Melee turn by marker number. A history read ("this turn") reads
-- them all
-- (docs/decisions/what-this-turn-and-last-turn-read-in-grand-melee.md); a
-- positional one (a watermark, a before/after window, a stack's own record)
-- reads GameState.turn alone.
runningRegisters :: GameState.GameState -> [TurnRegisters.TurnRegisters]
runningRegisters gs = GameState.turn gs : Map.elems (GameState.parkedTurns gs)

-- | CR 608.2i: what happened this turn, every running turn's log merged in
-- event order, EventGroup being game-wide (Bookkeeping.nextEventGroup). The
-- first turn's log also holds what came before it, dropped here (duringTurn).
eventsThisTurn :: GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent
eventsThisTurn =
  let during registers
        | TurnRegisters.turnNumber registers == 1 = duringTurn (TurnRegisters.events registers)
        | otherwise = TurnRegisters.events registers
   in mergedLogs during

-- | The running turns' logs whole, the first turn's with what came before it:
-- for a reader of the game's history rather than the turn's, or of one event
-- group.
runningLog :: GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent
runningLog = mergedLogs TurnRegisters.events

mergedLogs :: (TurnRegisters.TurnRegisters -> Seq.Seq LoggedEvent.LoggedEvent) -> GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent
mergedLogs logOf gs
  | Map.null (GameState.parkedTurns gs) = logOf (GameState.turn gs)
  | otherwise = mergedOn LoggedEvent.group (fmap logOf (runningRegisters gs))

-- | CR 103.8 / 728.4: a turn's log from the turn's beginning. The game's first
-- turn's opens with rule 103's steps, up to GameEvent.GameBegan, and a restart's
-- additional instructions, up to the first step's beginning; every other log is
-- the turn's whole.
duringTurn :: Seq.Seq LoggedEvent.LoggedEvent -> Seq.Seq LoggedEvent.LoggedEvent
duringTurn logged =
  let isStep entry = case LoggedEvent.event entry of
        GameEvent.StepBegan _ -> True
        _ -> False
   in case Seq.findIndexL ((== GameEvent.GameBegan) . LoggedEvent.event) logged of
        Nothing -> logged
        Just began ->
          let since = Seq.drop (began + 1) logged
           in maybe since (\step -> Seq.drop step since) (Seq.findIndexL isStep since)

-- | Per-turn tallies, the log and its watermarks aside, as a turn begins with
-- them: at each handoff (Engine.closeTurn), and before the first turn (CR
-- 103.8), which nothing done in rule 103's steps is part of (Setup.beginGame).
clearTallies :: TurnRegisters.TurnRegisters -> TurnRegisters.TurnRegisters
clearTallies registers =
  registers
    { -- CR 121.1's per-turn draw tally, cleared for EVERY player: a player
      -- draws on turns that are not theirs, so "each turn" is the whole map.
      TurnRegisters.drawsThisTurn = Map.empty,
      -- CR 508.1: who could have attacked is asked of THIS turn's
      -- declare attackers steps.
      TurnRegisters.couldAttackThisTurn = Set.empty,
      -- CR 614.1a's "the first time ... each turn", for every player.
      TurnRegisters.wouldCreateTokens = Set.empty,
      TurnRegisters.wouldDraw = Set.empty,
      -- CR 602.5b's "Activate only once each turn", cleared for every
      -- object rather than the active player's: the rider is about the
      -- object, and a permanent whose controller is not the active player
      -- gets its activation back here just the same.
      TurnRegisters.activatedThisTurn = Map.empty,
      -- CR 602.2's activation history, which "the first activated ability
      -- you activate each turn" reads: a turn's, for every player.
      TurnRegisters.activationsThisTurn = Seq.empty,
      -- CR 601.3's "Once each turn, you may cast ..." (Johann, Apprentice
      -- Sorcerer), cleared for every object beside the activation-side
      -- rider above and for its reason: the budget is the permission's
      -- rather than a player's, so a permanent whose controller is not the
      -- active player gets its use back here just the same.
      TurnRegisters.castPermissionsUsedThisTurn = Map.empty,
      -- Night Shift of the Living Dead's "Do this only once each turn", the
      -- budget on a CR 706.2 modifier, cleared for every object for its reason.
      TurnRegisters.rollModifiersUsedThisTurn = Map.empty,
      -- Warped Space's "Once each turn", the budget on a CR 118.9
      -- grant, cleared for every object for its reason.
      TurnRegisters.freeCastsUsedThisTurn = Map.empty,
      -- CR 603.2h's "that turn": a taken instruction frees its ability at
      -- the next turn, for every object.
      TurnRegisters.instructionsTakenThisTurn = Seq.empty,
      TurnRegisters.rollsThisTurn = Seq.empty,
      -- CR 607.2e's "noted for it this turn", for every object.
      TurnRegisters.notedThisTurn = Map.empty
    }

-- | CR 728.1 / 730.1a: the games that ended into this one this turn or last
-- (History.endedGames), oldest first; one it restarted, while on its first turn.
lately :: GameState.GameState -> Seq.Seq EndedGame.EndedGame
lately gs =
  Foldable.fold (Map.filterWithKey (\ended _ -> ended + 1 >= TurnRegisters.turnNumber (GameState.turn gs)) (History.endedGames (GameState.history gs)))

-- | The same as this game ends: those, which no seat may have been asked
-- anything since, then this one. What the game it ends into keeps.
endings :: GameState.GameState -> Seq.Seq EndedGame.EndedGame
endings gs =
  lately gs
    Seq.|> EndedGame.MkEndedGame
      { EndedGame.game = MatchScope.gameNumber (GameState.match gs),
        EndedGame.turn = TurnRegisters.turnNumber (GameState.turn gs),
        EndedGame.events = runningLog gs
      }

-- | CR 506.1 / 511.3: the suffix of eventsThisTurn since the latest beginning
-- of combat step of GameState.turn's own began (CR 807.4b: another running Grand
-- Melee turn's combat is not this one); empty outside a combat phase, whose end
-- CR 511.3 marks.
eventsThisCombat :: GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent
eventsThisCombat gs =
  let logged = eventsThisTurn gs
      combatBegan entry = case LoggedEvent.event entry of
        GameEvent.StepBegan began -> StepBegan.phase began == Phase.Combat CombatStep.BeginningOfCombat
        _ -> False
      ownBegan = Foldable.find combatBegan (List.reverse (Foldable.toList (TurnRegisters.events (GameState.turn gs))))
   in case TurnRegisters.phase (GameState.turn gs) of
        Phase.Combat _ -> Seq.reverse (Seq.takeWhileL (\entry -> Just entry /= ownBegan) (Seq.reverse logged))
        _ -> Seq.empty

-- | CR 103.8: whether the game's first turn is yet to begin: the players
-- mulligan (CR 103.5) and take opening-hand actions (CR 103.6), the turn
-- registers waiting at its untap step.
pregame :: GameState.GameState -> Bool
pregame gs =
  let began logged = case LoggedEvent.event logged of
        GameEvent.StepBegan _ -> True
        _ -> False
   in let registers = GameState.turn gs
       in TurnRegisters.turnNumber registers == 1
            && TurnRegisters.phase registers == Phase.Beginning BeginningStep.Untap
            && not (Foldable.any began (TurnRegisters.events registers))

-- | CR 121.1: the cards each player has drawn this turn, in draw order. Each
-- running turn's entries take the groups of that log's GameEvent.Drew for the
-- player, which Event.drawCard writes beside each entry, to merge by.
drawsThisTurn :: GameState.GameState -> Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId)
drawsThisTurn gs =
  let stamped r = Map.mapWithKey (\pid draws -> [Seq.zip (aligned (Seq.length draws) (drewIn pid r)) draws]) (TurnRegisters.drawsThisTurn r)
      -- The newest draws' groups: CR 103.5's opening hands log draws the tally
      -- no longer holds (Parun.Engine.Mulligan).
      aligned n tags
        | Seq.length tags >= n = Seq.drop (Seq.length tags - n) tags
        | otherwise = Seq.replicate (n - Seq.length tags) (Maybe.fromMaybe (EventGroup.MkEventGroup 0) (Seq.lookup 0 tags)) <> tags
      drewIn pid r =
        Seq.fromList
          ( do
              logged <- Foldable.toList (TurnRegisters.events r)
              GameEvent.Drew drew <- [LoggedEvent.event logged]
              Monad.guard (Drew.player drew == pid)
              pure (LoggedEvent.group logged)
          )
   in if Map.null (GameState.parkedTurns gs)
        then TurnRegisters.drawsThisTurn (GameState.turn gs)
        else fmap (fmap snd . mergedOn fst) (Map.unionsWith (<>) (fmap stamped (runningRegisters gs)))

-- | CR 602.2: every activated ability begun this turn, oldest first.
activationsThisTurn :: GameState.GameState -> Seq.Seq PastActivation.PastActivation
activationsThisTurn gs
  | Map.null (GameState.parkedTurns gs) = TurnRegisters.activationsThisTurn (GameState.turn gs)
  | otherwise = mergedOn PastActivation.loggedAt (fmap TurnRegisters.activationsThisTurn (runningRegisters gs))

-- | A per-turn tally no reader orders, every running turn's together.
tallyThisTurn :: (Monoid a) => (TurnRegisters.TurnRegisters -> a) -> GameState.GameState -> a
tallyThisTurn field = foldMap field . runningRegisters

-- | A per-turn tally keyed by object, every running turn's together, the
-- entries for one object combined by `both`.
keyedThisTurn :: (v -> v -> v) -> (TurnRegisters.TurnRegisters -> Map.Map ObjectId.ObjectId v) -> GameState.GameState -> Map.Map ObjectId.ObjectId v
keyedThisTurn both field = Map.unionsWith both . fmap field . runningRegisters

-- Sequences each in order merged into one, by key; a tie keeps the earlier
-- sequence's entry first.
mergedOn :: (Ord k) => (a -> k) -> [Seq.Seq a] -> Seq.Seq a
mergedOn key =
  let merge left right = case (left, right) of
        (xs, []) -> xs
        ([], ys) -> ys
        (x : xs, y : ys)
          | key y < key x -> y : merge left ys
          | otherwise -> x : merge xs right
   in Seq.fromList . Foldable.foldr (merge . Foldable.toList) []

-- | CR 102.1 / 807.4: is it this player's turn -- an active player of some
-- running turn? The relation read
-- (docs/decisions/which-turn-a-grand-melee-read-of-the-active-player-means.md);
-- isActive outside Grand Melee.
hasTurnRunning :: GameState.GameState -> PlayerId.PlayerId -> Bool
hasTurnRunning gs pid = Foldable.any (\(active, _) -> sharesTurn gs active pid) (runningTurns gs)

-- | CR 102.1 / 500.1 / 807.4: does some running turn belong to the scope, and
-- stand in the window when one is named? Both read off the same turn
-- (docs/decisions/which-turn-a-grand-melee-read-of-the-active-player-means.md);
-- `own` is turnScopeAdmits' own.
duringRunningTurn :: (PlayerRef.PlayerRef -> Maybe [PlayerId.PlayerId]) -> GameState.GameState -> Maybe PhaseSelector.PhaseSelector -> TurnScope.TurnScope -> PlayerId.PlayerId -> Bool
duringRunningTurn named gs window scope own =
  Foldable.any (\(active, phase) -> maybe True (\x -> inWindow x phase) window && turnScopeAdmits named gs scope active own) (runningTurns gs)

-- | CR 103.1 / glossary "Starting Player": is the turn being worked the game's
-- first, the starting player's, numbered 1 at setup? In Grand Melee the other
-- opening markers' turns are not (CR 807.4b), though 'isFirstTurn' admits them
-- for "the first upkeep of the game". An anchor read
-- (docs/decisions/which-turn-a-grand-melee-read-of-the-active-player-means.md):
-- "it" is the turn the question arises in, as a step paired with its player is,
-- not any running turn; an end step's trigger is checked and resolved (CR
-- 603.4) during that step's own turn.
isFirstTurnOfGame :: GameState.GameState -> Bool
isFirstTurnOfGame gs = TurnRegisters.turnNumber (GameState.turn gs) == 1

-- | CR 103.8 / 500.7 / 807.4: whether the turn has that trait. FirstOfGame is
-- an anchor read (isFirstTurnOfGame); Extra a relation read, holding while any
-- running turn is an extra turn
-- (docs/decisions/which-turn-a-grand-melee-read-of-the-active-player-means.md).
-- Parun.GrandMeleeSpec's "CR 807.4 Medomai can't attack while another marker's
-- extra turn runs" proves it.
hasTrait :: TurnTrait.TurnTrait -> GameState.GameState -> Bool
hasTrait trait gs = case trait of
  TurnTrait.FirstOfGame -> isFirstTurnOfGame gs
  TurnTrait.Extra -> Foldable.any (Maybe.isJust . TurnRegisters.extraTurnUnderWay) (runningRegisters gs)

-- | CR 500.7: how many turns of this kind this player has begun this game.
turnsBegun :: TurnKind.TurnKind -> PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural
turnsBegun kind pid gs = maybe 0 (Map.findWithDefault 0 pid) (Map.lookup kind (GameState.turnsBegun gs))

-- | CR 500.7 / 805.4: GameState.turnsBegun once a turn begins, counted for
-- every player who takes it: as TurnKind.AnyTurn, and as `kind` too, the
-- turn's own kind.
countTurnBegun :: TurnKind.TurnKind -> [PlayerId.PlayerId] -> Map.Map TurnKind.TurnKind (Map.Map PlayerId.PlayerId Natural.Type.Natural) -> Map.Map TurnKind.TurnKind (Map.Map PlayerId.PlayerId Natural.Type.Natural)
countTurnBegun kind takers tallies =
  let count tally = Foldable.foldl' (\counted p -> Map.insertWith (+) p 1 counted) tally takers
   in Foldable.foldl' (flip (Map.alter (Just . count . Maybe.fromMaybe Map.empty))) tallies (Set.fromList [TurnKind.AnyTurn, kind])

-- | CR 103.1 / 805.4: GameState.turnsBegun as a game begins with `starter`'s
-- turn, each of its takers' first.
firstTurnBegun :: GameSettings.GameSettings -> [PlayerId.PlayerId] -> PlayerId.PlayerId -> Map.Map TurnKind.TurnKind (Map.Map PlayerId.PlayerId Natural.Type.Natural)
firstTurnBegun settings order starter = countTurnBegun TurnKind.AnyTurn (filter (sharesTurnUnder settings starter) order) Map.empty

-- | CR 500.7: "that turn", the extra turn `source`'s resolution just created
-- for `controller` -- the most recently created pending entry from that source
-- that the controller takes -- named by its ExtraTurn.createdAt. Nothing when
-- there is none, as when the controller named by the extra-turn clause was not
-- the one taking it. Onset.FromThatExtraTurn and Duration.DuringThatExtraTurn
-- both name their turn through this.
--
-- Unprinted: "that turn" said of a turn added after its taker's next one
-- (ExtraTurnPlacement.TakersNextTurn) would need GameState.awaitingExtraTurns
-- searched too.
thatExtraTurn :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Maybe Timestamp.Timestamp
thatExtraTurn source controller gs =
  let created turn = ExtraTurn.source turn == source && sharesTurn gs controller (ExtraTurn.taker turn)
   in fmap ExtraTurn.createdAt (Foldable.find created (GameState.extraTurns gs))

-- | CR 101.4: the turn order -- GameState.seating, run the other way round
-- while exactly one of GameState.turnOrderReversed (Aeon Engine) and
-- Bookkeeping.turnOrderReversedByStatic (Topsy Turvy) holds, since reversing
-- a reversed order restores it. Every player who began the game, departed
-- seats included. Not rotated: a reversed order does not begin with the
-- starting player, so who started and who sits where read seating.
turnOrder :: GameState.GameState -> [PlayerId.PlayerId]
turnOrder gs =
  let reversed = GameState.turnOrderReversed gs /= Bookkeeping.turnOrderReversedByStatic (GameState.bookkeeping gs)
   in (if reversed then reverse else id) (GameState.seating gs)

-- | Every active player in turn order from the active player, departed seats
-- included (CR 800.4j); a caller that must not name one filters them.
--
-- Seat order stands in for CR 805.6's "in whatever order they like"; see
-- Game.apnapOrder.
activePlayers :: GameState.GameState -> [PlayerId.PlayerId]
activePlayers gs =
  let (before, from) = break (== TurnRegisters.activePlayer (GameState.turn gs)) (turnOrder gs)
   in filter (isActive gs) (from <> before)

-- | CR 726.3 / 727.3: the one player who has the designation, if any.
holderOf :: SoleDesignation.SoleDesignation -> GameState.GameState -> Maybe PlayerId.PlayerId
holderOf = holderAmong GameState.crowns GameState.initiative

-- | CR 500.1 / 726.3 / 727.3: the one player who had it as the turn began.
holderAsTurnBegan :: SoleDesignation.SoleDesignation -> GameState.GameState -> Maybe PlayerId.PlayerId
holderAsTurnBegan designation gs = TurnRegisters.asTurnBegan (GameState.turn gs) >>= holderAmong TurnOpening.crowns TurnOpening.initiative designation

-- The holder a record seats, by its crowns and its initiative.
holderAmong :: (a -> Map.Map Crown.Crown PlayerId.PlayerId) -> (a -> Maybe PlayerId.PlayerId) -> SoleDesignation.SoleDesignation -> a -> Maybe PlayerId.PlayerId
holderAmong crowns initiative designation record = case designation of
  SoleDesignation.Crown crown -> Map.lookup crown (crowns record)
  SoleDesignation.Initiative -> initiative record

-- | CR 102.1 / 805.4a / 802.2 / 726.3: the players holding a role --
-- every defending player, CR 811.4's barred ones included (Parun.Types.Combat's
-- barred), as Yare's controller chooses among them. Not in APNAP order.
roleHolders :: PlayerRole.PlayerRole -> GameState.GameState -> [PlayerId.PlayerId]
roleHolders role gs = case role of
  PlayerRole.Active -> activePlayers gs
  PlayerRole.Defending -> let combat = TurnRegisters.combat (GameState.turn gs) in Combat.defenders combat <> Combat.barred combat
  PlayerRole.Holding designation -> Maybe.maybeToList (holderOf designation gs)

-- | CR 500.1: where a step falls in a turn's order. A turn whose phases are
-- reversed (Topsy Turvy) trades only its beginning and ending phases: its main
-- phase before combat is still the precombat one, being the turn's first (CR
-- 505.1a), and each phase keeps its steps in order (Topsy Turvy's ruling),
-- which Phase's Ord gives.
turnRank :: Bool -> Phase.Phase -> (Int, Phase.Phase)
turnRank reversed phase =
  let group :: Int
      group = case phase of
        Phase.Ending _ -> 0
        Phase.PrecombatMain -> 1
        Phase.Combat _ -> 1
        Phase.PostcombatMain -> 1
        Phase.Beginning _ -> 2
   in (if reversed then group else 1, phase)

-- | CR 500.1: a turn's steps in the order it takes them, its phases reversed or
-- not ('turnRank').
turnPhases :: Bool -> [Phase.Phase]
turnPhases reversed = List.sortOn (turnRank reversed) allPhases

-- | The first step of a fresh turn, its phases reversed or not: the untap step,
-- or the end step of a reversed turn.
firstPhase :: Bool -> Phase.Phase
firstPhase reversed = if reversed then Phase.Ending EndingStep.EndStep else Phase.Beginning BeginningStep.Untap

-- The steps of a fresh turn AFTER its first. A new turn's schedule refills to
-- this; `firstPhase` is its current step.
laterPhases :: Bool -> Seq.Seq Phase.Phase
laterPhases = Seq.fromList . drop 1 . turnPhases

-- Which steps grant a priority round from the PHASE alone.
--
-- CR 502.4 is unqualified, so the untap step's False is the whole answer. CR
-- 514.3's is only the NORMAL case: its CR 514.3a exception is a question about
-- the board, not the phase, and Engine.grantsPriorityNow answers the cleanup
-- step entirely by itself rather than correcting this. The arm stays because a
-- predicate over Phase that reported True for cleanup would be wrong on its own
-- terms.
grantsPriority :: Phase.Phase -> Bool
grantsPriority phase = case phase of
  Phase.Beginning BeginningStep.Untap -> False
  Phase.Ending EndingStep.Cleanup -> False
  _ -> True

-- CR 307.5: the "as a sorcery" window. ONE predicate, because three rules need
-- the same conjuncts and a drifting second copy is what the CR-citation
-- discipline exists to prevent: CR 307.1 gates casting a sorcery
-- (Cast.castableSpells), CR 307.5 gates "Activate only as a sorcery"
-- (ActivationRestriction.restrictionsOk), and CR 305.1 / 116.2a / 505.6b gate
-- playing a land (Action.legalActions). Every one of them names the same
-- moment: a main phase of the player's own turn with the stack empty.
--
-- The land caller asks it as one DISJUNCT rather than as the whole window: CR
-- 702.8a's "you may play this card any time you could cast an instant" reaches a
-- land play through CR 601.1a, and lifts this window for the one card the
-- keyword is on. That widening stays out of here for the reason
-- Cast.instantSpeed gives -- it is a permission a card carries about itself, not
-- a change to the moment.
--
-- Priority is NOT among the conjuncts. Every caller is reached only from
-- Action.legalActions, which the priority loop asks solely of the player who
-- holds it. Nothing else belongs either: CR 307.5's last sentence means no
-- prohibition (Rule of Law, Silence) may be consulted here, and CR 305.2's land
-- allowance is the land caller's business rather than this window's -- a tally
-- of what has already happened this turn, not a description of the moment.
sorcerySpeedWindow :: PlayerId.PlayerId -> GameState.GameState -> Bool
sorcerySpeedWindow pid gs =
  isMainPhase (TurnRegisters.phase (GameState.turn gs))
    && isActive gs pid
    && Foldable.null (TurnRegisters.stack (GameState.turn gs))

isMainPhase :: Phase.Phase -> Bool
isMainPhase phase = case phase of
  Phase.PrecombatMain -> True
  Phase.PostcombatMain -> True
  _ -> False

-- CR 702.190a's "any time you could cast an instant during YOUR declare blockers
-- step": sorcerySpeedWindow's two seats one phase over, and one conjunct short of
-- it. The step is CR 509's, and "your" is CR 102.1's -- the turn is this player's
-- -- which is why the active player is asked here as well.
--
-- NO EMPTY-STACK conjunct, where rule 307.1's window has one: rule 702.190a's own
-- words are "any time you could cast an INSTANT", which CR 117.1a gives its
-- controller at every priority, stack or no stack. The readers are
-- Parun.Engine.Cast's cardTimingOk, which disjoins it to widen WHEN the cast may
-- begin, and windowedCandidates, which substitutes it to narrow WHICH cost may
-- begin it; priority is implicit in both for sorcerySpeedWindow's reason.
declareBlockersWindow :: PlayerId.PlayerId -> GameState.GameState -> Bool
declareBlockersWindow pid gs =
  TurnRegisters.phase (GameState.turn gs) == Phase.Combat CombatStep.DeclareBlockers
    && isActive gs pid

-- CR 500: the final step of the phase this one belongs to -- the step whose end
-- ends the phase. CR 511.3 names combat's; CR 501.1 and CR 512.1 list the
-- beginning and ending phases' steps. A main phase has no steps at all (CR
-- 505.2), so there is no step whose end ends it, which is what Nothing says.
lastStepOf :: Phase.Phase -> Maybe Phase.Phase
lastStepOf phase = case phase of
  Phase.Beginning _ -> Just (Phase.Beginning BeginningStep.DrawStep)
  Phase.PrecombatMain -> Nothing
  Phase.Combat _ -> Just (Phase.Combat CombatStep.EndOfCombat)
  Phase.PostcombatMain -> Nothing
  Phase.Ending _ -> Just (Phase.Ending EndingStep.Cleanup)

-- Split what is left of the turn into THIS phase's remaining steps and
-- everything after it. The one place that answers where a phase ends. The final
-- step goes in the PREFIX: it belongs to the phase it ends.
--
-- The bound is that final step rather than "the leading run of steps of the
-- same kind", because CR 500.8 permits a combat phase directly after a combat
-- phase (Aurelia, the Warleader) and the run would swallow both.
--
-- A final step found BEHIND the first step of a phase is that later phase's:
-- this phase is in its own last step (an added combat phase follows the end of
-- combat step, CR 500.8), so nothing of it remains. An extra cleanup step (CR
-- 514.3a) has no such step before it and stays in the ending phase.
--
-- An absent final step yields an EMPTY prefix likewise, not the whole schedule:
-- the phase is then already over as far as `remaining` shows, and "directly
-- after this phase" (CR 500.8) is the head.
thisPhase :: Phase.Phase -> Seq.Seq Phase.Phase -> (Seq.Seq Phase.Phase, Seq.Seq Phase.Phase)
thisPhase phase remaining = case lastStepOf phase >>= \step -> Seq.elemIndexL step remaining of
  Just i | not (Foldable.or (Seq.zipWith (\before -> Maybe.isJust . phaseBeginningAt (Just before)) (phase <| remaining) (Seq.take i remaining))) -> Seq.splitAt (i + 1) remaining
  _ -> (Seq.empty, remaining)

-- CR 500.11 / CR 725.2d: everything left of the turn AFTER this phase. The other
-- half of `thisPhase`'s split, and the shape both a SKIPPED phase
-- (Engine.skipWholePhase) and one an effect ENDED (Resolve's
-- Effect.EndCombatPhase arm) want. Positional for the same CR 500.8 reason:
-- dropping THIS combat phase says nothing about a second one added later in the
-- turn.
dropRestOfPhase :: Phase.Phase -> Seq.Seq Phase.Phase -> Seq.Seq Phase.Phase
dropRestOfPhase phase = snd . thisPhase phase

-- CR 500.1: the whole PHASE that is about to begin, if this step is its first.
-- Nothing for every other step, and for both main phases -- CR 505.2 makes a
-- main phase its own single schedule entry, so PhaseSelector.Step already names
-- it.
--
-- This is what pins CR 614.10 for a phase rather than a step: Engine.runStep
-- asks the phase question only where this answers Just, so a skip that arrives
-- during a phase cannot take the rest of it.
--
-- The first steps come from CR 501.1, CR 506.1 and CR 512.1. A CR 500.8
-- additional combat phase begins at the same step, since expandExtraPhase
-- builds it from CR 506.1's list.
--
-- The step before it in the turn, if any, is the other argument: a first step
-- directly after a step of the same phase no later in CR 500.1's order is a CR
-- 500.9 step added to the phase under way (Y'shtola Rhul's second end step),
-- not a new phase. A CR 500.8 phase starts over at its first step, behind that
-- phase's later steps.
--
-- Unprinted: a card naming the whole beginning phase as one that begins or
-- ends -- a skip, an extra turn's skips, a count of beginnings -- would need a
-- CR 500.10 beginning phase holding only an upkeep step (ExtraPhase.ExtraUpkeep)
-- seen to begin here and to end at phaseEndingAt. Parun.EffectLintSpec's "CR
-- 500.10 no card writes the whole beginning phase outside a window" keeps it
-- out of card data.
phaseBeginningAt :: Maybe Phase.Phase -> Phase.Phase -> Maybe PhaseSelector.PhaseSelector
phaseBeginningAt previous phase
  | Just before <- previous, Maybe.isJust (wholePhaseOf phase), wholePhaseOf before == wholePhaseOf phase, before <= phase = Nothing
  | otherwise = firstStepOf phase

-- CR 501.1 / 506.1 / 512.1: the stepped phase this step is the first of.
firstStepOf :: Phase.Phase -> Maybe PhaseSelector.PhaseSelector
firstStepOf phase = case phase of
  Phase.Beginning BeginningStep.Untap -> Just PhaseSelector.BeginningPhase
  Phase.Beginning _ -> Nothing
  Phase.PrecombatMain -> Nothing
  Phase.Combat CombatStep.BeginningOfCombat -> Just PhaseSelector.CombatPhase
  Phase.Combat _ -> Nothing
  Phase.PostcombatMain -> Nothing
  Phase.Ending EndingStep.EndStep -> Just PhaseSelector.EndingPhase
  Phase.Ending _ -> Nothing

-- CR 500.1: the STEPPED phase this schedule entry belongs to, named as a whole.
-- Nothing for both main phases, because CR 505.2 gives them no steps -- so
-- PhaseSelector.Step already names the phase and there is no coarser window.
wholePhaseOf :: Phase.Phase -> Maybe PhaseSelector.PhaseSelector
wholePhaseOf phase = case phase of
  Phase.Beginning _ -> Just PhaseSelector.BeginningPhase
  Phase.PrecombatMain -> Nothing
  Phase.Combat _ -> Just PhaseSelector.CombatPhase
  Phase.PostcombatMain -> Nothing
  Phase.Ending _ -> Just PhaseSelector.EndingPhase

-- CR 500.1: is the game's current schedule entry INSIDE the window this
-- selector names? A containment test: a selector naming a step matches only
-- that step, while one naming a stepped phase matches every step of it -- Jade
-- Statue is live in all five of CR 506.1's combat steps.
--
-- Not the question Parun.Engine.Replacement asks of a skip, which compares two
-- selectors by EQUALITY (CR 614.1b) so skipping a phase and skipping a step of
-- it stay distinct events. This compares a selector against the phase the game
-- is IN, where containment is what "during" means.
inWindow :: PhaseSelector.PhaseSelector -> Phase.Phase -> Bool
inWindow selector phase = selector == PhaseSelector.Step phase || wholePhaseOf phase == Just selector

-- CR 500.5: the whole PHASE that is ending, if the step that just ended is its
-- last. Nothing for every other step, and for both main phases -- CR 505.2
-- makes a main phase its own single schedule entry, so PhaseSelector.Step has
-- already named the window that ended.
--
-- The mirror of phaseBeginningAt, and CR 500.5a is why the engine needs both
-- grains: "until end of combat" expires at the end of the combat phase, not at
-- the start of the end of combat step.
--
-- Answers from the step alone, which is why every road out of a phase has to
-- ask: Parun.Engine.Resolve's CR 725.1 and CR 725.2 arms sweep the phase they end
-- themselves, having no last step to ask; Engine.skipStep asks this of a step a
-- CR 614.1b skip removed, since CR 725.2e ends the phase even though its last
-- step did not happen; and a phase skipped whole never ends at all (CR 500.11,
-- at Engine.skipWholePhase), so it never asks.
phaseEndingAt :: Phase.Phase -> Maybe PhaseSelector.PhaseSelector
phaseEndingAt phase = if lastStepOf phase == Just phase then wholePhaseOf phase else Nothing

-- CR 508.8 / 500.11: drop the declare blockers and combat damage steps of the
-- combat phase NOW UNDER WAY from what is left of the turn. Positional, not a
-- filter over the whole schedule: CR 500.8 lets an effect add a second combat
-- phase, and skipping this one says nothing about that one.
--
-- Where this phase ends is `thisPhase`'s question. The end of combat step it
-- splits on is never one of the two steps dropped here, so which side of the
-- split it lands on is unobservable. The one caller, Combat.skipEmptyCombat,
-- runs as the declare attackers step ends, so the phase is always a combat
-- phase and its end of combat step is always still scheduled.
dropSkippedCombatSteps :: Phase.Phase -> Seq.Seq Phase.Phase -> Seq.Seq Phase.Phase
dropSkippedCombatSteps phase remaining =
  let kept p =
        p /= Phase.Combat CombatStep.DeclareBlockers
          && p /= Phase.Combat CombatStep.CombatDamage
      (current, rest) = thisPhase phase remaining
   in Seq.filter kept current <> rest

-- CR 500.9: a step added directly after the current one -- at the head of the
-- remaining schedule, so it runs next. The rule's "most recently created step
-- occurs first" is exactly cons-at-head. CR 510.4's second combat damage step,
-- CR 514.3a's further cleanup step and Effect.AddStep all splice here.
--
-- A step that repeats itself is one more entry at the front of the turn, not a
-- special case inside Engine.advance. Non-empty `remaining` is handled rather
-- than assumed -- CR 500.8 lets an effect add a phase after this one, and the
-- added step belongs to this phase, so it goes in front of that phase's steps.
spliceStep :: Phase.Phase -> Seq.Seq Phase.Phase -> Seq.Seq Phase.Phase
spliceStep = (<|)

-- CR 725.1d: what is left of the turn once an effect ends it -- the cleanup step
-- and everything scheduled after it, with every phase and step between here and
-- that cleanup step skipped.
--
-- Positional, and NOT a truncation to a lone cleanup step: CR 500.8 lets an
-- effect add a phase after the ending phase, and those entries sit BEHIND the
-- cleanup step in `remaining`. Rule 725.1d skips what lies between this step and
-- the cleanup step and says nothing about what is scheduled after it.
--
-- A schedule holding no cleanup step gets one rather than emptying the turn: the
-- rule says the game skips straight TO the cleanup step, so there is one to skip
-- to even where Engine.skipWholePhase dropped the ending phase.
--
-- The caller handles CR 725.1d's own exception -- ending the turn DURING the
-- cleanup step, where spliceStep's new cleanup step is what the rule asks for.
--
-- A turn whose phases are reversed ends at the cleanup step it jumps to, the
-- phases after it in its schedule dropped: CR 725.1 calls the process ending
-- the turn, and CR 725.1f ends it after its cleanup steps. Proved by the
-- scenario topsy-turvy-turn-ended-by-sundial-of-the-infinite-ends-at-its-cleanup-step.
jumpToCleanup :: Bool -> Seq.Seq Phase.Phase -> Seq.Seq Phase.Phase
jumpToCleanup reversed remaining
  | reversed = Seq.singleton (Phase.Ending EndingStep.Cleanup)
  | otherwise = case Seq.elemIndexL (Phase.Ending EndingStep.Cleanup) remaining of
      Nothing -> spliceStep (Phase.Ending EndingStep.Cleanup) remaining
      Just i -> Seq.drop i remaining

-- The steps one added phase expands to. CR 501.1 fixes the beginning phase's
-- three and CR 506.1 the combat phase's five, each in order; CR 505.2 ("The main
-- phase has no steps") is why a main phase is one element.
expandExtraPhase :: ExtraPhase.ExtraPhase -> Seq.Seq Phase.Phase
expandExtraPhase extra = case extra of
  ExtraPhase.ExtraBeginning ->
    Seq.fromList
      [ Phase.Beginning BeginningStep.Untap,
        Phase.Beginning BeginningStep.Upkeep,
        Phase.Beginning BeginningStep.DrawStep
      ]
  -- CR 500.10: the phase that holds the added step, its other steps skipped.
  ExtraPhase.ExtraUpkeep -> Seq.singleton (Phase.Beginning BeginningStep.Upkeep)
  ExtraPhase.ExtraCombat ->
    Seq.fromList
      [ Phase.Combat CombatStep.BeginningOfCombat,
        Phase.Combat CombatStep.DeclareAttackers,
        Phase.Combat CombatStep.DeclareBlockers,
        Phase.Combat CombatStep.CombatDamage,
        Phase.Combat CombatStep.EndOfCombat
      ]
  ExtraPhase.ExtraMain -> Seq.singleton Phase.PostcombatMain

-- | CR 500.8: how many combat phases this schedule still holds, each counted
-- at CR 506.1's first step.
combatPhasesIn :: Seq.Seq Phase.Phase -> Natural.Type.Natural
combatPhasesIn = Natural.length . Seq.filter (== Phase.Combat CombatStep.BeginningOfCombat)

-- | CR 500.8: "that combat phase", the one an effect resolving now added after
-- `anchor`: the first combat phase after that phase, where splicePhases put it.
-- Named by how many combat phases the schedule holds BEHIND it, since a
-- schedule entry has no identity of its own. That count holds for as long as
-- the phase is ahead: every drop (dropRestOfPhase, jumpToCleanup) takes from the
-- front, and an addition behind it renumbers it (recountCombatPhase). Nothing
-- when no combat phase follows, or the anchor names no phase.
addedCombatPhase :: PhaseAnchor.PhaseAnchor -> GameState.GameState -> Maybe Natural.Type.Natural
addedCombatPhase anchor gs =
  let registers = GameState.turn gs
   in case combatPhasesIn . snd <$> afterAnchor anchor (mainPhasesBegun gs) (TurnRegisters.phase registers) (TurnRegisters.remaining registers) of
        Just phases | phases > 0 -> Just (phases - 1)
        _ -> Nothing

-- | CR 500.8: an addedCombatPhase count, kept naming the same combat phase as
-- these phases are added to `remaining`, afterAnchor's arguments as they stand
-- before the addition. A phase ahead of the added ones (Moraug, Fury of Akoum's,
-- when World at War adds after the second main phase) has that many more
-- combat phases behind it; one after them has as many as it had.
recountCombatPhase :: AddPhases.AddPhases -> Natural.Type.Natural -> Phase.Phase -> Seq.Seq Phase.Phase -> Natural.Type.Natural -> Natural.Type.Natural
recountCombatPhase added begun phase remaining named = case afterAnchor (AddPhases.after added) begun phase remaining of
  Just (_, later) | named >= combatPhasesIn later -> named + combatPhasesIn (foldMap expandExtraPhase (AddPhases.phases added))
  _ -> named

-- | CR 505.1b: how many main phases have begun this turn, the one under way
-- included.
mainPhasesBegun :: GameState.GameState -> Natural.Type.Natural
mainPhasesBegun = Natural.length . filter isMainPhase . stepsBegun

-- CR 500.8: `remaining` split directly after the phase `anchor` names, `begun`
-- main phases having begun this turn and `phase` under way. Nothing when that
-- phase is neither under way nor ahead.
--
-- Where the phase under way ends is `thisPhase`'s question -- which is what
-- makes this correct for an effect resolving inside a STEPPED phase, where the
-- head of `remaining` is still this phase's own later steps (Aurelia, the
-- Warleader).
--
-- "This main phase" names the phase under way only where it is a main phase
-- (CR 505.1; Relentless Assault's 2025-09-19 ruling), whoever's turn it is.
--
-- CR 505.1b: the second main phase is the phase under way when two main phases
-- have begun, the one under way among them, and a later main phase of the
-- schedule when fewer have. Past it there is no second main phase to add after
-- (World at War's 2010-06-15 ruling).
afterAnchor :: PhaseAnchor.PhaseAnchor -> Natural.Type.Natural -> Phase.Phase -> Seq.Seq Phase.Phase -> Maybe (Seq.Seq Phase.Phase, Seq.Seq Phase.Phase)
afterAnchor anchor begun phase remaining =
  let (current, rest) = thisPhase phase remaining
   in case anchor of
        PhaseAnchor.ThisPhase -> Just (current, rest)
        PhaseAnchor.ThisMainPhase
          | isMainPhase phase -> Just (current, rest)
          | otherwise -> Nothing
        PhaseAnchor.SecondMainPhase
          | begun == 2 && isMainPhase phase -> Just (current, rest)
          | begun < 2 -> do
              i <- Maybe.listToMaybe (drop (Natural.toIntSaturating (1 - begun)) (Seq.findIndicesL isMainPhase rest))
              let (upTo, later) = Seq.splitAt (i + 1) rest
              Just (current <> upTo, later)
          | otherwise -> Nothing

-- CR 500.8: `remaining` with these phases added directly after the specified
-- phase (afterAnchor, whose other arguments these are), Nothing when it names
-- none.
--
-- The list is inserted as one block, in written order. CR 500.8's "most
-- recently created phase occurs first" governs two SEPARATE effects splicing at
-- the same boundary, which stays true here. Phases within ONE effect's list are
-- created together, so that clause has nothing to order and they run as
-- written.
splicePhases :: AddPhases.AddPhases -> Natural.Type.Natural -> Phase.Phase -> Seq.Seq Phase.Phase -> Maybe (Seq.Seq Phase.Phase)
splicePhases added begun phase remaining =
  let extras = foldMap expandExtraPhase (AddPhases.phases added)
   in fmap (\(upTo, later) -> upTo <> extras <> later) (afterAnchor (AddPhases.after added) begun phase remaining)

-- One whole combat phase followed by one whole main phase -- what Aggravated
-- Assault and Relentless Assault add.
combatAndMainPhase :: Seq.Seq Phase.Phase
combatAndMainPhase = foldMap expandExtraPhase [ExtraPhase.ExtraCombat, ExtraPhase.ExtraMain]

-- "only if you've been attacked this step", asked of the player a printed clause
-- says "you" about -- read once here, beside the sorcery-speed and phase windows
-- the same two riders ask about, and conjoined by both
-- CastingRestriction.AttackedThisStep and ActivationRestriction.AttackedThisStep.
--
-- CR 508.6 defines the fact: a player "has attacked" another if they declared
-- one or more creatures as attackers attacking them. So NOT Combat.attacked, CR
-- 508.8's wider set -- CR 508.4 says a creature put onto the battlefield
-- attacking never "attacked" (CR 508.3b for the player side). Membership in a
-- HISTORICAL set, since CR 506.4's removal does not un-attack anybody.
--
-- "THIS STEP" is Combat.declaredAttackedThisStep and not its phase-scoped twin
-- Combat.declaredAttacked: CR 500.1's step is the span the clause names, and CR
-- 511.3 scopes the twin to the phase. Parun.CastRestrictionSpec's "CR 508.6 / 500.1 the
-- record is empty in the declare blockers step" case is the proof the two are
-- told apart.
attackedThisStep :: PlayerId.PlayerId -> GameState.GameState -> Bool
attackedThisStep pid gs =
  Set.member (AttackTarget.OfPlayer pid) (Combat.declaredAttackedThisStep (TurnRegisters.combat (GameState.turn gs)))

-- CR 506.8b: is the game past the point "only during combat after blockers are
-- declared" names? Shared by CastingRestriction.AfterBlockersDeclared and
-- ActivationRestriction.AfterBlockersDeclared, which CR 506.8g makes one rule.
-- Asked of the game and not of a player, CR 506.8 describing a point in the turn.
--
-- No conjunct about the current phase, which is CR 511.3 rather than an omission:
-- Parun.Engine.Combat.declareBlockers is the only writer and Combat.clearCombat
-- the only clearer, and every road out of a combat phase runs that clearer --
-- Engine.endPhase for a phase the game leaves with or without its last step, and
-- Parun.Engine.Resolve's CR 725.2d arm for one an effect ends part-way through.
afterBlockersDeclared :: GameState.GameState -> Bool
afterBlockersDeclared = Combat.blockersDeclared . (TurnRegisters.combat . GameState.turn)

-- CR 506.8c: is the game inside a combat phase and short of `target`? Panic's
-- "during combat before blockers are declared" (CR 506.8b) and, through CR
-- 506.8g, Save Point's "before combat damage has been dealt".
--
-- The PHASE and not the combat record, unlike afterBlockersDeclared above. CR
-- 510.1 and CR 510.2 assign and deal combat damage as turn-based actions at the
-- START of the combat damage step and CR 510.3 gives priority only afterwards, so
-- no priority window of the combat damage step precedes the damage; CR 510.4's
-- first-strike damage step needs nothing further for the same reason. CR 509.1
-- likewise opens the declare blockers step, so that step is past Panic's point
-- even before its turn-based action runs (CR 506.8b says "begins").
--
-- CR 506.8c: an extra combat phase (CR 500.8) reopens the window, and no CR 506.8d
-- first-phase-only reading applies. CR 506.8e: with the declare blockers and
-- combat damage steps skipped (CR 508.8), the end of combat step is past both
-- points, which CombatStep's CR 506.1 order gives.
duringCombatBefore :: CombatStep.CombatStep -> Phase.Phase -> Bool
duringCombatBefore target phase = case phase of
  Phase.Combat step -> step < target
  Phase.Beginning _ -> False
  Phase.PrecombatMain -> False
  Phase.PostcombatMain -> False
  Phase.Ending _ -> False

-- CR 506.8a / 506.8g: is the game short of the first time this turn that
-- `target` begins? Every step begun this turn, the current one among them,
-- precedes it in the turn's order ('turnRank').
--
-- The turn's LOG and not the phase alone, for CR 506.8d: a clause printing no
-- "during combat" names the FIRST combat phase, so a later combat's beginning
-- step is past the point although it precedes the step named. The same question
-- answers CR 506.8e: a skipped step or phase records no beginning (CR 500.11),
-- but the next one to begin does and is past the point. TurnRegisters.events is
-- cleared at the turn handoff, so it holds this turn's beginnings and no other.
beforeStep :: Phase.Phase -> GameState.GameState -> Bool
beforeStep target gs =
  let rank = turnRank (TurnRegisters.phasesReversed (GameState.turn gs))
   in Foldable.all (\step -> rank step < rank target) (TurnRegisters.phase (GameState.turn gs) : stepsBegun gs)

-- CR 506.8 / 506.8d: has the turn's first combat phase ended? Jabari's
-- Influence's "only after combat" prints no "during combat", so CR 506.8d names
-- the first combat phase. The turn's LOG, as beforeStep reads it: the phase has
-- ended once a step begun after its first step is outside combat, or begins
-- another combat phase (CR 500.8, phaseBeginningAt). A skipped combat phase is
-- passed as though it did not exist (CR 500.11), so the first one logged is the
-- first.
--
-- Implementation-defined: a turn whose combat phases were all skipped (CR
-- 500.11) logs no combat step, so this stays False all turn; CR 506.8e covers
-- only "before".
afterCombat :: GameState.GameState -> Bool
afterCombat gs =
  let isCombat phase = case phase of
        Phase.Combat _ -> True
        Phase.Beginning _ -> False
        Phase.PrecombatMain -> False
        Phase.PostcombatMain -> False
        Phase.Ending _ -> False
      steps = dropWhile (not . isCombat) (stepsBegun gs <> [TurnRegisters.phase (GameState.turn gs)])
   in Foldable.any (\(before, phase) -> not (isCombat phase) || Maybe.isJust (phaseBeginningAt (Just before) phase)) (zip steps (drop 1 steps))

-- CR 500.1: every step, and every main phase, that has begun this turn, oldest
-- first, off the turn's log. A skipped one records no beginning (CR 500.11).
--
-- A pattern bind rather than a case, so there is no fallthrough arm for a new
-- GameEvent constructor to fall into.
stepsBegun :: GameState.GameState -> [Phase.Phase]
stepsBegun gs = do
  GameEvent.StepBegan (StepBegan.MkStepBegan phase _) <- fmap LoggedEvent.event (Foldable.toList (TurnRegisters.events (GameState.turn gs)))
  pure phase

-- CR 500.1: how many times the step or phase this selector names has begun
-- this turn. A stepped phase begins as its first step does (phaseBeginningAt),
-- which is what tells a CR 500.8 combat phase directly after another from more
-- steps of one phase.
--
-- data/scenarios' raph-and-leo pair is what proves the combat phase's count.
phasesBegun :: PhaseSelector.PhaseSelector -> GameState.GameState -> Natural.Type.Natural
phasesBegun selector gs =
  let steps = stepsBegun gs
   in Natural.length (filter (\(before, phase) -> selector == PhaseSelector.Step phase || phaseBeginningAt before phase == Just selector) (zip (Nothing : fmap Just steps) steps))

-- CR 500.1: the whole phase the step now under way begins, asked of the step
-- before it -- the last one begun this turn, since Engine.advance logs none for
-- the step it has only scheduled.
phaseBeginningNow :: GameState.GameState -> Maybe PhaseSelector.PhaseSelector
phaseBeginningNow gs = phaseBeginningAt (Maybe.listToMaybe (reverse (stepsBegun gs))) (TurnRegisters.phase (GameState.turn gs))
