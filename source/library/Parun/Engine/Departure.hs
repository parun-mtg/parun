{-# LANGUAGE Safe #-}

-- CR 104.2a / 104.3: what happens when a player leaves the game.
--
-- Split out of Parun.Engine.Sba because leaving is not always a state-based
-- action: CR 104.3b (life <= 0) arrives through the SBA pass, but CR 104.3a
-- (concede) is IMMEDIATE and Parun.Engine.Engine reaches it directly.
--
-- The QUERY half -- Game.stillPlaying / Game.stillPlayingInOrder -- lives in
-- Parun.Engine.Game instead. This module imports the event pipeline (Parun.Engine.Event.*),
-- both directly (CR 800.4a records events and files last known information of
-- its own) and through Parun.Engine.Monarch (CR 726.4 reassignment happens inside `depart`),
-- so the event pipeline cannot reach the question through here.
module Parun.Engine.Departure where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Lazy as Map.Lazy
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Parun.Engine.Ante as Ante
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Emperor as Emperor
import qualified Parun.Engine.Event.Carry as Carry
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Leave as Event
import qualified Parun.Engine.Event.Mint as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.GrandMelee as GrandMelee
import qualified Parun.Engine.Initiative as Initiative
import qualified Parun.Engine.LoopTally as LoopTally
import qualified Parun.Engine.Monarch as Monarch
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.Planechase as Planechase
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Departure as Departure
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameExit as GameExit
import qualified Parun.Types.GameOutcome as GameOutcome
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LoopTally as LoopTally.Type
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerControl as PlayerControl
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.ReplacementBucket as ReplacementBucket
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Status as Status
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.Zone as Zone

-- Mark a player as having left, with the reason they left, and perform
-- everything the rules attach to that moment.
depart :: Departure.Departure -> PlayerId.PlayerId -> Game.Type.Game ()
depart reason pid = departTogether True reason [pid]

-- Mark a SET of players as having left at once -- CR 104.3b's players losing in
-- one state-based action check, or CR 104.3e's effect naming several -- and
-- perform everything the rules attach to that moment.
--
-- MONADIC, and only the fourth clause needs it to be: CR 800.4a's exile is a
-- zone change like any other, so it goes through the zone-change funnel (CR
-- 400.7, CR 613.7d, CR 603.6c) rather than editing the zone maps. The other
-- three clauses stay pure functions on the state, composed here in the rule's
-- order. continuesAfterDeparture reads GameState.seating, which the flip
-- does not touch.
--
-- The status flip sits between the pure clauses and the exile. The first
-- clause files CR 608.2h's last known information from the board as the player
-- left, so it runs before; the fourth clause's exile happens after they have
-- left, so CR 800.4h hands a CR 616.1 choice inside it to the next player
-- (Replacement.chooserOf), and CR 800.4b/800.4d's gates refuse anything a
-- replacement there would give them. EVERY player in the set is flipped before
-- ANY exile runs, so that choice also skips a seat leaving in the same event.
-- Parun.DepartureSpec's "a replacement choice inside the departure's exile goes
-- to the next player" and "... skips a seat leaving in the same event" prove
-- both placements.
--
-- CR 726.4 belongs INSIDE this function, not after it: the active player becomes
-- the monarch at the same time the player leaves. Every door -- leaveGame (CR
-- 104.3a) and Parun.Engine.Sba's check (CR 704.5) -- gets it by construction
-- rather than by remembering to call it. Monarch.reassignOnDeparture needs the
-- flip done.
--
-- CR 809.5b / 809.5c: a departing emperor's team leaves in the same event
-- (Emperor.fallsWith), after the players named; CR 810.8a / 810.8b, so does a
-- Two-Headed Giant player's (teamFallsWith).
--
-- `replacing` says whether a Lost departure here is a loss a replacement may
-- meet (CR 614.1a): False only for CR 104.2b's win, which parun spells as the
-- winner's opponents leaving but which is no loss of theirs -- Lich's Mirror's
-- ruling gives it no effect against "wins the game".
departTogether :: Bool -> Departure.Departure -> [PlayerId.PlayerId] -> Game.Type.Game ()
departTogether replacing reason named = Monad.join (leaveTogether Nothing replacing reason named)

-- `departTogether` up to CR 800.4a's fourth clause, which it hands back rather
-- than performs: that clause comes "Then", so it is an event of its own, and a
-- caller already inside a `simultaneously` bracket -- Parun.Engine.Sba's pass --
-- runs it after its bracket closes, where it gets its own event group. The
-- Palace Jailer and Banisher Priest board in data/scenarios/simultaneous-moves
-- where the monarch loses to a state-based action proves it.
--
-- `asOf` is the board a replacement is gathered from, Parun.Engine.Sba's
-- pre-pass board (through `losing`) for CR 704.3's reason: a Lich's Mirror the
-- same pass destroys still replaces the loss (Event.applyReplacementsIn).
-- Nothing reads the live board.
leaveTogether :: Maybe GameState.GameState -> Bool -> Departure.Departure -> [PlayerId.PlayerId] -> Game.Type.Game (Game.Type.Game ())
leaveTogether asOf replacing reason named = losing asOf replacing reason named >>= leaveAll asOf

-- Who leaves, and why, when these players would: `leaveTogether` up to its
-- departures, with every loss offered to the replacements that watch it first.
-- Split out so Parun.Engine.Sba can offer a check's losses before the check
-- moves anything, and run what replaced them while the moves are still
-- contested (Scratch.contested).
losing :: Maybe GameState.GameState -> Bool -> Departure.Departure -> [PlayerId.PlayerId] -> Game.Type.Game [(Departure.Departure, PlayerId.PlayerId)]
losing asOf replacing reason named = do
  before <- State.get
  -- CR 104.3 / 614.1a: each loss is one event, whatever its reasons, offered to
  -- the replacements that watch it (Lich's Mirror). Asked of the players named
  -- FIRST, since an emperor's or a teammate's loss that is replaced takes
  -- nobody with it (CR 104.3i, 810.8a). In APNAP order (CR 616.1): the scenario
  -- cr-616-1-two-players-losses-are-replaced-in-turn-order proves it.
  let propose candidates =
        if replacing
          then Set.fromList <$> Monad.filterM (fmap Maybe.isNothing . Event.applyReplacementsIn Settle.none asOf Set.empty Set.empty . ProposedEvent.WouldLoseGame) (Replacement.bySeat before Just candidates)
          else pure Set.empty
  replacedNamed <- propose (if reason == Departure.Lost then named else [])
  -- CR 101.2 / 104.3i: a general an effect says can't lose the game stays in
  -- when their emperor's team loses; data/scenarios/emperor/cr-104-3i-* proves it.
  let keeps (why, pid) = why /= Departure.Lost || not (PlayerEffect.precludes GameOutcome.Lose pid before)
      falling = filter (\x -> Set.notMember x replacedNamed) named
      fallen = filter keeps (Emperor.fallsWith reason falling before)
      team = teamFallsWith reason falling before
  -- A general falling with their emperor loses (CR 104.3i) and is proposed. A
  -- teammate of a conceding player is not: CR 810.8b's team leaves the game
  -- IMMEDIATELY, as the concession itself does (CR 104.3a), and the Mirror's
  -- ruling gives it no effect against a concession.
  -- A player whose own loss was just replaced is not proposed a second time.
  replacedFallen <-
    propose
      ( filter
          (\x -> Set.notMember x replacedNamed)
          ( ( do
                (Departure.Lost, pid) <- fallen
                pure pid
            )
              <> fmap snd (filter (\(_, _) -> reason == Departure.Lost) team)
          )
      )
  -- In Two-Headed Giant a team loses only as a team (CR 810.8a), so a replaced
  -- member's loss is the whole team's. data/scenarios/game-outcome/*lich-s-mirror*,
  -- data/scenarios/team/cr-810-8a-lich-s-mirror-* and
  -- data/scenarios/emperor/cr-104-3i-lich-s-mirror-* prove it.
  let replaced = Set.union replacedNamed replacedFallen
      spared pid =
        Set.member pid replaced
          || (GameSettings.twoHeadedGiant (MatchScope.settings (GameState.match before)) && Foldable.any (Teams.sameTeam (Game.teams before) pid) replaced)
      leaving = fmap (\pid -> (reason, pid)) falling <> fallen <> team
  pure (filter (\(why, pid) -> why /= Departure.Lost || not (spared pid)) leaving)

-- `leaveTogether`'s departures, for the players `losing` named. `asOf` is what
-- the holdings filed for CR 800.4i are read off, Nothing being the live board:
-- Parun.Engine.Sba's pre-pass one, since a permanent dying in the check a player
-- loses in was still theirs just before it (CR 704.3).
leaveAll :: Maybe GameState.GameState -> [(Departure.Departure, PlayerId.PlayerId)] -> Game.Type.Game (Game.Type.Game ())
leaveAll asOf departing = do
  continues <- State.gets continuesAfterDeparture
  before <- State.get
  let pids = fmap snd departing
      lose why p = p {Player.status = Status.Departed why}
      -- CR 801.2c: the seat keeps counting toward range of influence until the
      -- next turn begins.
      leave why pid gs = gs {GameState.players = Map.adjust (lose why) pid (GameState.players gs), GameState.departedThisTurn = Set.insert pid (GameState.departedThisTurn gs)}
      -- CR 800.4a's first three clauses, in the rule's order.
      clauses pid = if continues then nonCardStackObjectsCease pid . controlEffectsEnd pid . objectsLeaveWith before pid else id
  -- ONE event: CR 800.4a's leaving is a single instant for every player in
  -- the set, and CR 726.4 crowns "at the same time as that player leaves", so the
  -- crowning shares the departure's event group and CR 610.3d returns the
  -- prisoners both free as one event. data/scenarios/simultaneous-moves'
  -- concession board proves it.
  --
  -- CR 603.10a / 603.10f: the group looks back to `before`, whichever clause
  -- changed the board, a departing owner's permanent or an ended control
  -- effect. data/scenarios's "Harmonic Prodigy stolen by a conceding player"
  -- scenario proves it.
  Event.simultaneously $ do
    State.modify' (Event.fileBoardBefore before)
    Foldable.for_ departing (\(why, pid) -> State.modify' (leave why pid . clauses pid))
    Monad.when continues (State.modify' (fileHoldings (Maybe.fromMaybe before asOf) pids))
    -- CR 807.4c / 807.4e: the turn markers, once every status has flipped.
    State.modify' (GrandMelee.departed pids)
    -- CR 603.9: a player who leaves loses, whatever the reason, unless the game
    -- was a draw for them. Inside the bracket, so CR 603.10f's look-back finds
    -- the permanents the first clause just took with them.
    Foldable.for_ departing $ \(why, pid) ->
      Monad.unless (why == Departure.Drew) (State.modify' (Event.recordEvent (GameEvent.LostTheGame pid)))
    Foldable.for_ pids $ \pid -> do
      Monarch.reassignOnDeparture pid
      -- CR 727.4, the same clause one rule over and for the same reason: the
      -- active player takes the initiative at the same time its holder leaves.
      Initiative.reassignOnDeparture pid
  -- CR 800.4a's fourth clause: "Then", so after the instant above.
  pure . Monad.when continues $ do
    remainingControlledExiled pids
    -- CR 901.10 / 901.14b: the replacement plane, once CR 800.4a is done.
    Planechase.playersLeft before pids

-- CR 800.4i: Snapshots.departedHoldings for players leaving together, read off
-- `asOf`. The records are lazy, a projection each and seldom read.
fileHoldings :: GameState.GameState -> [PlayerId.PlayerId] -> GameState.GameState -> GameState.GameState
fileHoldings asOf pids gs =
  let present oid obj = Object.zone obj /= Zone.Battlefield || Set.member oid (GameState.battlefield asOf)
      heldBy pid =
        Map.Lazy.mapMaybeWithKey (\oid _ -> Event.lastKnownRecord asOf oid)
          . Map.filterWithKey present
          . Map.union (Map.restrictKeys (GameState.objects asOf) (Set.fromList (controlledBy pid asOf)))
          $ Map.filter ((== pid) . Object.owner) (GameState.objects asOf)
      filed = Map.fromList (fmap (\pid -> (pid, heldBy pid)) pids)
      snapshots = GameState.snapshots gs
   in gs {GameState.snapshots = snapshots {Snapshots.departedHoldings = Map.union filed (Snapshots.departedHoldings snapshots)}}

-- | CR 810.8a / 810.8b: the players who leave the game alongside these
-- departures in Two-Headed Giant -- each departing player's teammates still
-- playing, losing when that player loses or concedes. None outside the variant,
-- where CR 104.3g waits for every member instead. A draw is not a loss, so it
-- takes nobody with it: CR 104.4g settles a team's draw member by member.
-- Archenemy Commander shares a life total and not this:
-- docs/decisions/whether-a-concession-in-archenemy-commander-takes-the-team.md.
--
-- CR 810.8a's "can't win" and "can't lose" need nothing here:
-- Parun.Engine.PlayerEffect.precludes asks them of the whole team, so no member a
-- can't-lose effect covers loses in the first place. A conceding player leaves
-- before they lose (CR 104.3a), so CR 810.8b still takes the team.
teamFallsWith :: Departure.Departure -> [PlayerId.PlayerId] -> GameState.GameState -> [(Departure.Departure, PlayerId.PlayerId)]
teamFallsWith reason leaving gs =
  let teams = Game.teams gs
      followed pid = Foldable.notElem pid leaving && Foldable.any (Teams.sameTeam teams pid) leaving
   in case reason of
        Departure.Drew -> []
        _
          | GameSettings.twoHeadedGiant (MatchScope.settings (GameState.match gs)) ->
              fmap (\pid -> (Departure.Lost, pid)) (filter (\pid -> Foldable.elem pid (Game.stillPlaying gs) && followed pid) (GameState.seating gs))
          | otherwise -> []

-- CR 800.4: a multiplayer game can continue after players leave, and CR 800.1
-- makes "multiplayer" mean a game that BEGINS with more than two players.
-- GameState.seating is the roster the game began with and is never shortened
-- (see Parun.Types.GameState), so counting seats answers that directly: a
-- three-player game down to two survivors still continues, and a rebuilt game
-- (CR 728.1, CR 730.2) is seated from the game it came from.
--
-- CR 800.4a's object removal is the one clause where this gate is OBSERVABLE
-- rather than merely vacuous. Inside a two-player game CR 104.2a ends the game
-- the moment a player leaves, so nothing there can see it -- but a two-player
-- SUBGAME is read after it ends: CR 730.5 has each player take the cards they
-- own into their main-game library, and Setup.funnelBack does that from the
-- finished subgame's object pool. Removing the loser's cards would destroy them.
--
-- A bare Bool, following Engine.skipsDraw: a proposition read by one `if`, with
-- no third state to model, naming the CAPABILITY rather than the cause.
continuesAfterDeparture :: GameState.GameState -> Bool
continuesAfterDeparture gs = Foldable.length (GameState.seating gs) > 2

-- CR 800.4a, first clause: every object owned by the departing player leaves the
-- game, each through Event.leaveTheGame -- the step CR 730.4a's subgame crossing
-- shares -- which files its CR 608.2h record, hands over CR 604.2's lingering
-- effects and deletes it with everything keyed on it.
--
-- Leaving the game is not a zone change, so this does not funnel through
-- Event.changeZoneAttaching: no Moved event and no CR 616 replacement --
-- Parun.Engine.Sba's CR 704.5d token cease is the same shape for the same reason.
-- Each object's departure is recorded as a GameEvent.LeftTheGame so CR 603.6c's
-- second trigger event can be matched, below.
--
-- Combat.blockers is DELIBERATELY left untouched. Above all the KEY must stay:
-- it is the record of blocked-ness (Combat.isBlocked), and CR 509.1h keeps a
-- creature blocked even once every blocker is removed from combat. Dropping the
-- key would make a blocked attacker read as UNBLOCKED and send its full damage
-- at the defending player, which CR 510.1c forbids. The departing blocker's id
-- is pruned from the set by Event.leaveTheGame's Game.ceaseCombat, as a zone
-- change prunes it, since CR 509.3e counts the creatures currently blocking. A
-- departing attacker's key is left alone, filtered by Damage.blockerAssignment's
-- CR 510.1d check.
--
-- Combat.attackers loses only the departing player's OWN entry, and that much is
-- cleanliness rather than correctness: Damage.attackerAssignment's
-- Projection.powerOf already falls through for a missing id. An entry naming a
-- deleted PLANESWALKER as its target (CR 306.6) is left alone and read the same
-- way -- Combat.stillAttacked asks the battlefield (CR 506.4).
--
-- More things it deliberately does NOT touch, each because CR 800.4a
-- does not reach them:
--
--   * the rows already in StoredEffects.continuousEffects and
--     StoredEffects.playerEffects, and every row of
--     StoredEffects.replacements that grants nobody control. CR
--     109.1's list of what an object is does not include a stored continuous
--     effect, so the first clause does not end one just because its source left
--     -- a departing player's Giant Growth on someone else's creature keeps its
--     +3/+3 until cleanup. The effects this rule DOES end are the
--     control-granting ones, CR 800.4a's SECOND clause and so controlEffectsEnd's
--     job -- which is where the control-on-entry rows of StoredEffects.replacements
--     are dropped (givesControlOnEntryTo), and only those.
--
--     StoredEffects.continuousEffects is the one of the three this function WRITES,
--     and only ever by adding: Event.leaveTheGame turns a departing permanent's
--     lingering static ability into a stored effect, which is CR 604.2's override
--     rather than anything CR 800.4a ends.
--
--   * StoredEffects.delayedTriggers. A delayed triggered ability that has not
--     triggered is not on the stack, so by CR 109.1 it is not an object either.
--     It stays, it triggers, and CR 800.4d is what stops it reaching the stack;
--     the filter is in Engine.apnapPlayers.
--
--   * a CR 726 crowning watch in GameState.movedUntil whose controller is the
--     departing player. CR 800.4a ends only effects which give that player
--     control, and an exile grants none. Whether that player's opponents
--     include the next monarch is decided at the crowning, by
--     Parun.Engine.Monarch.crown, under CR 102.3's reading recorded there. NOT
--     CR 102.2 -- this function only runs behind continuesAfterDeparture, so the
--     game began with more than two players (CR 800.1).
--
--   * any other row whose VALUE names a departing object; Event.leaveTheGame
--     says why each of those stays.
objectsLeaveWith :: GameState.GameState -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
objectsLeaveWith asOf pid gs =
  let -- CR 800.4n: objects the player owns in the ante do not leave the game,
      -- an exception to CR 800.4a.
      -- CR 901.10: nor does an ability from a phenomenon (CR 901.10b).
      -- CR 901.15b / 800.4p: nor a card of the communal planar deck, which the
      -- planar controller owns and the designation leaves a departing one first.
      communal = Planechase.communalDeck gs
      owned = filter (\oid -> Maybe.isNothing (Plane.phenomenonOwnerOf oid gs) && Set.notMember oid communal) (Map.keys (Map.filter (\obj -> Object.owner obj == pid && Object.zone obj /= Zone.Ante) (GameState.objects gs)))
      -- Each object's departure, from the zone it was in: CR 603.6c's second
      -- trigger event for a phased-in permanent, and for any other object the
      -- record Game.departedIn reads (CR 608.2h's Spellweaver Volute, whose card
      -- leaves a graveyard). Game.leftItsZone keeps the latter from being a
      -- zone-change trigger event.
      --
      -- A phased-out permanent records nothing, which is CR 702.26k saying it
      -- causes no zone-change ability to trigger -- and membership of
      -- GameState.battlefield is exactly that distinction, since
      -- Parun.Engine.Phasing takes a phased-out permanent out of that set and
      -- leaves its Object.zone alone.
      --
      -- Not a GameEvent.Moved: leaving the game reaches no zone (see
      -- Parun.Types.GameEvent.LeftTheGame).
      --
      -- ONE event group for the batch (CR 800.4a is a single instant), so a
      -- look-back condition reads them as simultaneous rather than as a
      -- sequence.
      leftFrom oid = case Map.lookup oid (GameState.objects gs) of
        Just obj
          | Set.member oid (GameState.battlefield asOf) -> Just Zone.Battlefield
          | Object.zone obj /= Zone.Battlefield -> Just (Object.zone obj)
        _ -> Nothing
      departures = Maybe.mapMaybe (\oid -> fmap (\zone -> GameEvent.LeftTheGame (LeftTheGame.MkLeftTheGame oid zone GameExit.OwnerLeft (Event.leavingSeen asOf oid))) (leftFrom oid)) owned
      -- Every one read against `asOf`, the board BEFORE any player in the set
      -- left, rather than against the running state: rule 800.4a's first clause
      -- is one event for all of them, so a permanent's record must not read a
      -- board its siblings have already been removed from. Event.changeZoneInBatch's
      -- `asOf` is the same reading for the same reason. data/scenarios's two
      -- "Funeral March triggers when its owner and its creature's owner leave at
      -- one instant" scenarios, differing in seats, prove it.
      removed = Foldable.foldl' (Event.leaveTheGame asOf) gs owned
      -- CR 108.3 / 407.3: a card whose owner changed keeps that change past the
      -- game it left, for Ante.ownershipChanges' report and Setup.funnelBack's
      -- CR 730.5 return.
      departed = Map.filter Ante.ownerChanged (Map.restrictKeys (GameState.objects gs) (Set.fromList owned))
      recorded = removed {GameState.departedCards = Map.union departed (GameState.departedCards removed)}
      -- CR 708.9's third sentence: the departing player reveals each face-down
      -- permanent, face-down component and face-down spell they own, read off `asOf` and recorded
      -- ahead of the LeftTheGame events, as the zone-change funnel reveals before
      -- the move. Parun.FaceDownSpec's "CR 708.9 the Witness draws when a
      -- face-down permanent's owner leaves the game" proves it.
      revealed = Foldable.concatMap (Event.leavingReveals asOf) owned
      -- CR 701.3d: ahead of the LeftTheGame events, as the zone-change funnel
      -- records it ahead of the move. leaveAll files the CR 603.10c board.
      unattached = Maybe.mapMaybe (Event.leavingUnattachment asOf) owned
   in Event.simultaneouslyPure
        (\g -> Foldable.foldl' (flip Event.recordEvent) g (revealed <> unattached <> departures))
        recorded

-- CR 800.4a, second clause: any effects which give that player control of
-- objects or players end.
--
-- Four carriers, because parun STORES control in four places:
--
--   * a stored layer-2 SetController continuous effect (Master Thief, Act of
--     Treason -- both in the pool). Projection.givesControlTo makes the match, so
--     the case on Modification stays where it belongs.
--   * GameState.control -- a live Decider, whether it holds for this turn (CR
--     724.1) or for one resolution (CR 724.2).
--   * GameState.pendingControl -- a Decider scheduled for a later turn or
--     combat phase (CR 724.1b). CR 800.4b says the same thing one step later,
--     at Engine.promoteControl; neither is the other's spare.
--   * a floating CR 616.1b control-on-entry replacement (Gather Specimens, the
--     pool's producer), whose whole content is that objects enter under CR
--     109.5's "you" -- the PlayerId this row baked when it was installed (see
--     Parun.Types.ActiveReplacement's `controller`). Read as a bucket
--     (Replacement.bucketOfEffect, CR 616.1's own classification) rather than as
--     a rewrite constructor, so the rules core classifies and never identifies.
--
-- That fourth carrier is a reading of CR 800.4a rather than a quotation of it,
-- and the reading is worth writing down. The row gives its controller control
-- of objects that do not exist yet, so the alternative is that CR 800.4a's
-- second clause does not name it and CR 800.4b catches the entry instead. That
-- loses twice. CR 800.4b's sentences are the entry sentences -- a token is not
-- created, an object "remains in its current zone" -- and the second of those
-- cannot be expressed here at all: Event.runEntry materializes the entering
-- permanent BEFORE the CR 616.1 loop runs, so leaving a resolving creature
-- spell on the stack would mean undoing a completed move. And a surviving row
-- stays a CR 616.1b candidate, so a second row would put a CR 616.1b choice to
-- the entering permanent's controller between a live rewrite and one that does
-- nothing -- Replacement.readsApplier answers True for this rewrite, so the
-- pair is not elided as indistinguishable. Ending the row forecloses both; CR
-- 800.4b is left untouched as the backstop for an entry that names a departed
-- player for some other reason (CR 800.4i's last known information, an
-- instruction directed at that player), which is where Event.createTokens'
-- guard still stands.
-- docs/decisions/whether-a-player-leaving-ends-a-control-on-entry-replacement.md.
--
-- Control has a FOURTH source that is deliberately absent from that list: a
-- layer-2 control-granting STATIC ability (Control Magic's
-- Modification.SetControllerToSource, CR 613.1b), which
-- Projection.controlGrants re-derives from the battlefield at every projection
-- and never stores. There is nothing here to filter, and filtering is not what
-- the rule wants either: CR 611.3a/611.3b keep a static ability's effect from
-- being locked in, and CR 109.5 makes its "you" the source's current controller.
-- So the effect stops giving the departing player control exactly when its
-- SOURCE stops being theirs, which the other clauses already do -- if they OWN
-- the source it left with the first clause, and if they merely CONTROLLED it,
-- the effect that gave them the source is a stored carrier this clause just
-- ended. One naming a designation (Fealty to the Realm) hands the object to
-- its next holder as the crown passes (CR 726.4).
--
-- Object.enteredUnder is a FIFTH place a player's name is recorded against an
-- object, and it is not a carrier at all -- it must never be swept here, however
-- much it looks like one. CR 110.2a's entry controller is the player who
-- controls the permanent BY DEFAULT (CR 110.2), which is the other side of the
-- line CR 800.4c draws, and no effect is giving it to them: the one-shot that
-- put the permanent there finished resolving. Clearing it would put the
-- permanent back under its owner and leave the fourth clause with nothing to
-- exile, which is the bug this engine had; Parun.DepartureSpec's Meandering
-- Towershell case is what catches it coming back.
--
-- Card JSON could author a stored SetControllerToSource through
-- Effect.ModifyTarget, and this function does not end one -- but such an effect
-- is inert: Projection.layerTwo reads only Modification.SetController off
-- stored effects, Projection.controlGrants reads control-granting
-- static abilities off Projection.staticAbilitiesOf and never off stored effects, and
-- Projection.applyModification's SetControllerToSource arm is the identity. A
-- card authoring one would grant control to no one, so there is nothing here for
-- CR 800.4a to end (#199).
--
-- CR 800.4a is immediate. Master Thief's ForAsLongAs condition would eventually
-- drop its effect through Expiry.sweepConditional, but a sweep runs only at the
-- next settle or the end of an instruction, and the gap between the two is
-- exactly the difference between the rule and an approximation of it.
controlEffectsEnd :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
controlEffectsEnd pid gs =
  let heldBy decider = case decider of
        Decider.MkDecider d -> d == pid
   in gs
        { GameState.stored =
            (GameState.stored gs)
              { StoredEffects.continuousEffects = filter (not . Projection.givesControlTo pid) (StoredEffects.continuousEffects (GameState.stored gs)),
                StoredEffects.replacements = filter (not . givesControlOnEntryTo pid) (StoredEffects.replacements (GameState.stored gs))
              },
          -- Per ROW, not per player: CR 800.4a ends the departing player's own
          -- controlling effects, and a row underneath held by someone still
          -- playing is untouched (CR 724.1a then makes the topmost survivor the
          -- one that works). A stack with nothing left loses its key.
          GameState.control = Map.mapMaybe (NonEmpty.nonEmpty . NonEmpty.filter (not . heldBy . PlayerControl.decider)) (GameState.control gs),
          GameState.pendingControl = Map.mapMaybe (NonEmpty.nonEmpty . NonEmpty.filter (not . heldBy . PlayerControl.decider)) (GameState.pendingControl gs)
        }

-- Is this floating row one of CR 800.4a's "effects which give that player
-- control of any objects"? Both halves are needed: the bucket, because a
-- departing player's Giant Growth or their damage shield grants nobody control
-- and CR 800.4a leaves it alone; and the baked controller, because a row
-- installed by a player still in the game is untouched however many opponents
-- leave.
--
-- Both halves are proved by test rather than asserted here. Parun.ReplacementSpec
-- reddens on the CONTROLLER half through "CR 616.1b a departed player's row is
-- not a candidate, so carol is not asked" (drop the comparison and bob's
-- surviving row goes with alice's), and on the BUCKET half through "CR 800.4a a
-- departing player's shield is not a control effect, so it stays" (drop the
-- bucket check and a Mending Hands shield dies with its caster).
--
-- ActiveReplacement.controller is CR 109.5's "you" as of installation, which is
-- also the only player any floating control-on-entry row can name
-- (Gather Specimens' EntryRewrite.UnderControlOf You). Captive Audience's
-- Opponent rides its own static ability, never a floating row; a floating row
-- naming somebody else would need the recipient re-derived here rather than
-- this field read.
givesControlOnEntryTo :: PlayerId.PlayerId -> ActiveReplacement.ActiveReplacement -> Bool
givesControlOnEntryTo pid active =
  ActiveReplacement.controller active == pid
    && Replacement.bucketOfEffect (ActiveReplacement.effect active) == ReplacementBucket.ControlOnEntry

-- CR 800.4a, third clause: objects on the stack the departing player controlled
-- that are not represented by cards cease to exist -- an activated or triggered
-- ability, or a token somehow there. A SPELL is a card and left with the first
-- clause.
--
-- Empty by construction once the first two clauses have run, and the proof is
-- worth writing down rather than trusting. It is a proof about the objects THIS
-- clause reaches -- the non-cards -- and not about the stack as a whole:
-- remainingControlledExiled searches the stack too, because source 1 below can
-- answer `pid` for a stack object that IS a card.
--
-- Projection.controllerOf has THREE sources, and the claim is that after clauses
-- 1 and 2 none of them can answer `pid` for a surviving NON-CARD object on the
-- stack:
--
--   1. CR 110.2's DEFAULT controller (Projection.defaultControllerOf):
--      Object.enteredUnder where a rule recorded one, otherwise
--      Object.owner. Only CR 407.3's ante cards change Object.owner, and none
--      names an object on the stack, so the first clause deleted every object
--      `pid` owned. Object.enteredUnder is written by four writers and no
--      others (see Parun.Types.Object): Event.changeZoneAttaching for the effect
--      that put a permanent onto the battlefield (CR 110.2a),
--      Parun.Engine.Replacement's entry loop for a CR 616.1b rewrite of that,
--      Event.changeZoneCasting for the caster of a spell (CR 405.4), and
--      Game.setOwner, which pins a permanent's default controller before an
--      ante card changes its owner (CR 110.2). Only the third writes a stack
--      object, and what it writes is a CARD being cast -- which `notACard`
--      excludes -- so no object this clause reaches can carry one. A
--      battlefield permanent can (Meandering Towershell returned under a thief
--      who then leaves; Gather Specimens' victim; an artifact Timmerian Fiends
--      gave away), and so can a spell cast off another player's card, which is
--      what clause 4 is for.
--   2. a stored layer-2 SetController, whose PlayerId is BAKED at resolution
--      (CR 608.2h). The second clause deleted every stored effect whose payload
--      is `pid`, whichever object it affects.
--   3. a layer-2 control-granting STATIC ability
--      (Modification.SetControllerToSource, CR 613.1b), which
--      Projection.controlGrants re-derives from the battlefield. This one names
--      no player: by CR 109.5 its answer is controllerOf(source), the same
--      question one object further along, or a designation's holder still in
--      the game (CR 726.5), who is never `pid`.
--
-- Source 3 is therefore not a base case, and the proof is an induction over
-- Projection.layerTwo's fold: its running table starts empty, and each step
-- writes either source 2's player, a designation's holder still in the game, or
-- the controller the table already gives a source -- itself source 1, source 2,
-- an earlier write, or Nothing for a source that has been deleted. None of these
-- can be `pid`. That covers the case clause 1 alone does not: a departing player who CONTROLS a control-granting Aura they do not
-- OWN.
--
-- Written anyway, so a FOURTH source of control could not silently skip a
-- clause of this rule -- nothing would warn.
nonCardStackObjectsCease :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
nonCardStackObjectsCease pid gs =
  let notACard oid = case Game.lookupObject oid gs of
        Nothing -> False
        Just obj -> case Object.source obj of
          Source.OfCard _ -> False
          -- CR 108.2: represented by cards, so CR 800.4a's "objects on the
          -- stack not represented by cards" does not reach it. It is never on the
          -- stack anyway (CR 701.42a).
          Source.OfMeld _ -> False
          -- CR 731.2 merges an object into a permanent on the battlefield, so a
          -- merged permanent is never on the stack either and rule 800.4a does
          -- not reach it -- whatever its components are (CR 731.2d).
          Source.OfMerge _ -> False
          Source.OfToken _ -> True
          Source.OfAbility _ -> True
          Source.OfTrigger _ -> True
          Source.OfEmblem _ -> True
          -- CR 112.1a: a copy of a spell has no card associated with it, so CR
          -- 800.4a reaches it along with the rest.
          Source.OfSpellCopy _ -> True
          -- CR 707.10a's copy of a CARD is no more represented by a card than a
          -- copy of a spell is, so CR 800.4a reaches it too once CR 723.3c's or CR
          -- 707.12's permission has put it on the stack. Before that it sits in the
          -- zone it was made in, where the zone filter this feeds never looks.
          Source.OfCardCopy _ -> True
          Source.OfInherentTrigger _ -> True
      -- CR 901.10b: an ability from a phenomenon this player owns stays, for
      -- the new planar controller.
      theirs oid = Projection.controllerOf oid gs == Just pid && notACard oid && Plane.phenomenonOwnerOf oid gs /= Just pid
   in Foldable.foldl' (flip Game.cease) gs (filter theirs (Game.allStacks gs))

-- CR 800.4a, fourth clause: objects still controlled by the departing player are
-- exiled. CR 800.4a's third example is the case it exists for -- Bribery's Serra
-- Angel, owned by the player who stayed and controlled by the one who left.
-- Bribery is not in the pool.
--
-- CR 109.4 gives a controller only to objects on the stack or the battlefield,
-- so the search covers those two and needs no others; the battlefield's half
-- includes phased-out permanents (CR 702.26n), exiled by exilePhasedOut.
--
-- Both have real work to do, and for the one reason: source 1 is the DEFAULT
-- controller, and Object.enteredUnder can carry `pid` for an object `pid`
-- neither owns nor holds by any stored effect. On the battlefield that is a
-- Meandering Towershell a thief returned under their own control (CR 110.2a) or
-- Gather Specimens' victim (CR 616.1b); on the stack it is a spell `pid` cast off
-- a card somebody else owns (CR 405.4, Dire Fleet Daredevil). In both, clause 1
-- does not delete it (the owner is someone else) and clause 2 ends no effect
-- (there is none), so it arrives here still controlled by the departing player.
--
-- Two premises of nonCardStackObjectsCease's induction live here, at the sites
-- that would break them:
--
--   * Object.owner is baked in at creation for every kind of stack object and
--     never mutated afterward (CR 113.8, CR 603.3a), so clause 1's deletion is
--     exhaustive and stays so. Object.enteredUnder is the one thing that can make
--     an object read as controlled by a non-owner without a stored effect saying
--     so, and on the stack only a CAST writes it -- which is why that clause's
--     proof is about non-cards and this search is about everything.
--   * Clause 2 recognizes a control-granting effect by its PAYLOAD, not by where
--     it was built, so the NUMBER of construction sites is irrelevant and adding
--     one cannot weaken the induction. What the induction needs is that every
--     STORED layer-2 grant carries a baked player, so matching on the payload is
--     exhaustive over them. The one shape that would not is
--     SetControllerToSource, which carries no player and which card JSON could
--     reach through Effect.ModifyTarget; no card does, and Parun.CardSpec lints
--     the pool to keep it that way (#199).
--
-- NOT empty by construction, unlike nonCardStackObjectsCease, and no longer
-- unreached: Parun.DepartureSpec drives a Meandering Towershell stolen with
-- Control Magic through its own exile-and-return and then has its thief concede,
-- which is a permanent this clause exiles. Three or more seats are needed for
-- any of it -- at two, CR 104.2a ends the game the moment a player leaves and
-- continuesAfterDeparture skips all of CR 800.4a, which that spec's paired case
-- pins.
--
-- Through Event.changeZoneInBatch, and that is the whole reason `depart` is
-- monadic: the exile is a permanent moving from the battlefield to exile, so CR
-- 400.7's new object, CR 613.7d's fresh timestamp, CR 608.2h's last known
-- information and CR 603.6c's leaves-the-battlefield triggers are all owed
-- here, and the funnel is where every one of them lives. A DEPARTING player's own such
-- trigger still never reaches the stack -- CR 603.3a makes them its controller
-- and CR 800.4d bars it -- so what the spec proves this with is a bystander's.
--
-- The victims are fixed from the board BEFORE the first move, so a permanent
-- this loop has already exiled cannot be re-derived into the list; the funnel's
-- own existence check is what drops one that a replacement effect moved
-- elsewhere in the meantime.
--
-- CR 800.4h reaches this move through Replacement.chooserOf: the funnel's CR
-- 616.1 loop asks the affected object's controller, who here is the player
-- leaving, and rule 616.1 is a RULE requiring a choice rather than an object
-- requiring one -- CR 800.4g is the other rule, and its answer is the controller
-- picking a substitute (Parun.Engine.Resolve.Common.askedChooser). It fires
-- because `depart` marks the player departed before this runs.
--
-- IN BATCH and in ONE event group, against that same board, for the reason the
-- first clause files its last known information against it: "those objects are
-- exiled" is one event, so neither a member's CR 608.2h record nor its CR 616.1
-- candidate list may read a board its siblings have already left, and a CR
-- 603.10a look-back must read the group rather than a sequence. Players leaving
-- together share that one event
-- (docs/decisions/whether-players-leaving-together-exile-what-they-control-as-one-event.md).
remainingControlledExiled :: [PlayerId.PlayerId] -> Game.Type.Game ()
remainingControlledExiled pids = do
  gs <- State.get
  exileAll gs (Foldable.concatMap (\pid -> controlledBy pid gs) pids)

-- The objects a player controls, over the two zones CR 109.4 gives a controller
-- one in, phased-out permanents included: CR 702.26n's first sentence names CR
-- 800.4a's exile and CR 800.4c's as rules reaching one, so both searches are on
-- the far side of CR 702.26b's "except". The control-grant list is hoisted once
-- for the battlefield and the phased-out rows; the stack is short enough that the
-- plain query is not worth threading it.
controlledBy :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
controlledBy pid gs =
  let grants = Projection.controlGrants gs
      onStack = filter (\oid -> Projection.controllerOf oid gs == Just pid) (Game.allStacks gs)
      phasedOut = filter (\oid -> Projection.controllerOfGiven grants oid gs == Just pid) (Map.keys (GameState.phasedOut gs))
   in Projection.controlsGiven grants pid gs <> onStack <> phasedOut

-- One writer for both exiles this rule asks for, and for the reason
-- remainingControlledExiled's own comment gives: the victims are fixed from the
-- board BEFORE the first move, and they go in ONE event group so that neither a
-- member's CR 608.2h record nor its CR 616.1 candidate list reads a board its
-- siblings have already left.
--
-- A phased-out victim goes by exilePhasedOut instead of the funnel.
exileAll :: GameState.GameState -> [ObjectId.ObjectId] -> Game.Type.Game ()
exileAll gs victims =
  let (hidden, seen) = List.partition (\x -> Map.member x (GameState.phasedOut gs)) victims
   in Event.simultaneously $ do
        Foldable.traverse_ (\oid -> Event.changeZoneInBatch Settle.none gs oid Zone.Exile) seen
        Foldable.traverse_ (exilePhasedOut gs) hidden

-- CR 702.26n: a phased-out permanent exiled by CR 800.4a or CR 800.4c. CR
-- 702.26b keeps it out of the zone-change funnel: no CR 616.1 replacement
-- applies to it and nothing sees it leave: its only record is a
-- GameEvent.ArrivedUnseen per arrival, which no trigger reads and CR 903.9a's
-- state-based action does (Commander.returnable).
-- docs/decisions/whether-a-phased-out-permanent-exiled-with-its-departed-controller-leaves-visibly.md.
-- Event.leaveTheGame files its CR 608.2h record and deletes it with its
-- phased-out row, and each card it represents (CR 713.8, CR 731.3) arrives in
-- its owner's exile as a new object (CR 400.7), its stickers on the one its
-- owner picks (CR 400.7m, CR 123.5c, CR 613.7k), and any counters its ability keeps on each
-- (Carry.keepingCounters). Alchemy's perpetual effects follow it to every card
-- (Carry.perpetuate), as on every other road.
exilePhasedOut :: GameState.GameState -> ObjectId.ObjectId -> Game.Type.Game ()
exilePhasedOut asOf oid = case Game.lookupObject oid asOf of
  Nothing -> pure ()
  Just obj -> do
    State.modify' (\g -> Event.leaveTheGame asOf g oid)
    let owner = Object.owner obj
        stickers = Object.stickers obj
        arriving keeps ts = Carry.keepingCounters asOf oid obj (Object.newIncarnation obj) {Object.zone = Zone.Exile, Object.timestamp = ts, Object.stickers = if keeps then stickers else Seq.empty}
        place mk = do
          newId <- Event.placeObject owner mk Zone.Exile LibraryPosition.defaultValue
          State.modify' (Event.recordEvent (GameEvent.ArrivedUnseen newId) . Game.restampStickers newId)
          pure newId
        components = Foldable.toList (Game.componentsOf (Object.source obj))
    arrivals <- case components of
      [] -> Seq.singleton <$> place (arriving True)
      _ -> do
        asked <- State.get
        let ask offered = Prompt.ChooseStickerKeeper (Decide.deciderFor owner asked) owner (fmap (Game.printingOfComponent . List.genericIndex components) offered)
        keeper <- if Seq.null stickers then pure Nothing else Game.among Game.choose ask (zipWith const [0 ..] components)
        Traversable.for (Seq.fromList (zip [0 ..] components)) (\(index, component) -> place (Game.representComponent component . arriving (keeper == Just index)))
    Carry.perpetuate oid arrivals

-- CR 800.4c: when an effect giving a player still in the game control of an
-- object ends, no other effect gives control of it to a player in the game, and
-- the player who controlled it BY DEFAULT has left, the object is exiled.
--
-- Stated as a predicate on the board rather than as a hook on the ending effect,
-- because that is the same question CR 800.4a's fourth clause asks and parun's
-- control is DERIVED: an object whose controller reads as a departed player is
-- one whose default controller has left and which no surviving effect gives to
-- anybody else. The rule's three conjuncts are those two facts, and "an effect
-- ended" is only the MOMENT -- which is why this reuses the clause-4 helper.
--
-- Nothing else can put an object into that state after the departure: CR 800.4b
-- refuses to change control to a departed player and refuses to put an object
-- onto the battlefield or the stack under one, and CR 800.4d refuses to create
-- an object they would own. CR 800.4a's fourth clause has already exiled every
-- object the player controlled, phased-out ones included (controlledBy). So a hit
-- here is always a loan that has just ended, on a phased-out permanent too.
--
-- Not a state-based action: it runs after every action of a resolution
-- (Resolve.Common.observeAction), "as soon as the control-changing effect ends",
-- and in Parun.Engine.Engine.performSettle for an effect that ends outside one,
-- the cleanup step reaching it through CR 514.3a's own settle. Austere Command's
-- scenario
-- cr-800-4c-austere-command-exiles-a-departed-players-loan-as-control-magic-goes
-- proves the first.
--
-- Gated by continuesAfterDeparture for that predicate's own reason, and here it
-- is not vacuous: a two-player game whose loser was decked (CR 104.3c) is still
-- READ after CR 104.2a ended it -- Parun.RingSpec settles such a board and asserts
-- on the loser's permanents, and a subgame is funnelled back out of one
-- (Setup.funnelBack). CR 800.4a's clauses did not run there, so there is no
-- ended loan for this rule to answer for either.
--
-- Reports whether it moved anything, since the exile is a zone change that can
-- fire CR 603.6c's leaves-the-battlefield abilities and the settle must loop.
exileOrphanedByEndedControl :: Game.Type.Game Bool
exileOrphanedByEndedControl = do
  gs <- State.get
  let playing = Game.stillPlaying gs
      -- GameState.seating is the roster the game began with, so the players
      -- missing from it are exactly those who have left.
      departed = filter (\pid -> Foldable.notElem pid playing) (GameState.seating gs)
      victims = Foldable.concatMap (\pid -> controlledBy pid gs) departed
  if not (continuesAfterDeparture gs) || Foldable.null victims
    then pure False
    else do
      exileAll gs victims
      pure True

-- CR 104.2a: a player still in the game wins if their opponents have all left.
--
-- `gs` is the state AFTER the departures have been applied, so the survivors are
-- `Game.stillPlaying gs`. `leaving` is who just left, and is needed only to tell
-- "nobody is playing because they all left at once" (a draw) from "nobody was
-- playing to begin with" (no result at all).
--
-- CR 104.2c: survivors all on one team are that team winning, however many
-- they are. CR 104.4d's draw is the empty case. CR 809.5a is this too: an
-- emperor wins only when every opponent has left, CR 104.3h's effect being the
-- opponents losing (Parun.Engine.Resolve.Arms.Zones's WinGame arm).
--
-- Implementation-defined: CR 100.1 seats two players or more, so a game
-- seated with one (the web client's goldfish) is outside it; its player
-- never wins by having no opponents, and their leaving is CR 104.4a's draw.
outcomeAfterLeaving :: [PlayerId.PlayerId] -> GameState.GameState -> Maybe Result.Result
outcomeAfterLeaving leaving gs = case Game.stillPlaying gs of
  [] -> if Foldable.null leaving then Nothing else Just Result.Drawn
  _ | Foldable.length (GameState.seating gs) < 2 -> Nothing
  survivors@(first : rest) -> case Teams.teamOf (Game.teams gs) first of
    Just team | Foldable.all (\pid -> Teams.teamOf (Game.teams gs) pid == Just team) rest -> Just (Result.TeamWon team)
    _ -> case survivors of
      [winner] -> Just (Result.Won winner)
      _ -> Nothing

-- CR 104.1: the one door GameState.result is set through. A game ends the
-- moment a result is reached, so a result already set is kept. A result is paid
-- out as it is set (CR 407.2, Ante.payOut), and every face-down card is
-- revealed as the game ends (CR 708.9, Event.endOfGameReveals) -- a subgame's
-- too, since its end comes through here.
settle :: Maybe Result.Result -> Game.Type.Game ()
settle outcome = do
  gs <- State.get
  case (GameState.result gs, outcome) of
    (Nothing, Just result) -> do
      State.put (Event.endOfGameReveals gs) {GameState.result = Just result}
      Ante.payOut
    _ -> pure ()

-- CR 104.3a: leave the game IMMEDIATELY, and settle CR 104.2a right now rather
-- than at the next state-based action check -- which is the whole distinction
-- between 104.3a and 104.3b. An already-decided result is kept rather than
-- overwritten: CR 104.1 says the game already ended the moment a result was set,
-- and CR 104.2a's override describes the win itself, not a license to replace a
-- result the game already has. settle keeps it, the door Parun.Engine.Sba's pass
-- shares.
leaveGame :: Departure.Departure -> PlayerId.PlayerId -> Game.Type.Game ()
leaveGame reason pid = leaveGameTogether True reason [pid]

-- The same door for a SET of players leaving at once, which is what CR 104.3e's
-- effect can name ("each player loses the game"). departTogether in the order
-- given -- CR 800.4a's clauses are observable, so who goes first matters -- and
-- then ONE CR 104.2a settle over the whole set, which is what makes CR
-- 104.4a's "if all the players remaining in a game lose simultaneously, the game
-- is a draw" reachable: settling seat by seat would instead hand the
-- second-to-last departure's survivor the win.
leaveGameTogether :: Bool -> Departure.Departure -> [PlayerId.PlayerId] -> Game.Type.Game ()
leaveGameTogether replacing reason pids = do
  departTogether replacing reason pids
  departed <- State.get
  settle (outcomeAfterLeaving pids departed)

-- CR 104.4b: a game that has entered a loop of mandatory actions is a draw. Never
-- overwrites a result the game already has -- a won game is not looping, and CR
-- 104.4a's simultaneous loss is a different draw.
--
-- CR 801.16 under limited range: a draw for the loop's players and every player
-- within any of their ranges, who leave the game while the rest play on. The
-- loop's players are those GameState.loopInvolvement stamped since the tally got
-- halfway to its limit (LoopTally.halfway), which every cycle of a loop is and a
-- lead-in shorter than half the limit is not. The survivors start owing nobody a
-- choice, so the tallies restart rather than drawing them at the next check. A
-- ranged loop naming nobody still playing falls back to the whole table.
--
-- Parun.GameSpec's "a borrowed Lich's Mirror moving nothing is a draw" proves
-- the count of state-based action passes, for a loop that never uses the stack.
checkMandatoryLoop :: Game.Type.Game ()
checkMandatoryLoop = do
  gs <- State.get
  let ranged = GameSettings.rangeOfInfluence (MatchScope.settings (GameState.match gs)) /= RangeOfInfluence.unlimited
  Monad.when (Maybe.isNothing (GameState.result gs)) . Foldable.for_ (LoopTally.overrun (GameState.bookkeeping gs)) $ \tally -> do
    let involved = Map.keys (Map.filter (>= LoopTally.Type.halfway tally) (GameState.loopInvolvement gs))
        drawn = Set.fromList (Foldable.concatMap (\pid -> Players.table (Just pid) gs) involved)
    if ranged && not (Set.null drawn)
      then do
        leaveGameTogether True Departure.Drew (filter (\x -> Set.member x drawn) (Game.apnapOrder gs))
        State.modify' (Game.overBookkeeping LoopTally.restart)
      else settle (Just Result.Drawn)

-- CR 104.4b inside a run of state-based action passes: count the pass just made,
-- and check.
checkAfterPass :: Game.Type.Game ()
checkAfterPass = do
  State.modify' (Game.overBookkeeping LoopTally.passed)
  checkMandatoryLoop

-- CR 104.4b inside a repeated process: count the run an object of this player's
-- just made, and check. Answers whether the count reached its limit, which ends
-- the process: the game is a draw, or its loop's players have left it (CR
-- 104.4f). The scenario
-- helm-of-obedience-against-wheel-of-sun-and-moon-is-a-draw proves it.
checkAfterRun :: PlayerId.PlayerId -> Game.Type.Game Bool
checkAfterRun controller = do
  State.modify' (Game.overBookkeeping LoopTally.passed . Game.involve controller)
  over <- State.gets (Maybe.isJust . LoopTally.overrun . GameState.bookkeeping)
  checkMandatoryLoop
  pure over

-- Run `body`, a run of state-based action passes each ending in checkAfterPass,
-- or of a repeated process each ending in checkAfterRun, under a count of its
-- own.
countingPasses :: Game.Type.Game a -> Game.Type.Game a
countingPasses body = do
  State.modify' (Game.overBookkeeping LoopTally.passesBegan)
  outcome <- body
  State.modify' (Game.overBookkeeping LoopTally.passesEnded)
  pure outcome
