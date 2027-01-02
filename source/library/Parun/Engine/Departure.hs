{-# LANGUAGE Safe #-}

-- CR 104.2a / 104.3: what happens when a player leaves the game.
--
-- Apart from Parun.Engine.Sba because CR 104.3a's concession is immediate, not
-- a state-based action. The query half is Game.stillPlaying.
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
import qualified Parun.Types.PlayerRelation as PlayerRelation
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

depart :: Departure.Departure -> PlayerId.PlayerId -> Game.Type.Game ()
depart reason pid = departTogether True reason [pid]

-- The status flip sits between the pure clauses and the exile. The first clause
-- files CR 608.2h's last known information from the board as the player left,
-- so it runs before; the fourth clause's exile happens after, so CR 800.4h
-- hands a CR 616.1 choice inside it to the next player (Replacement.chooserOf),
-- and CR 800.4b/800.4d's gates refuse anything a replacement there would give a
-- departed one. Every player in the set is flipped before any exile runs, so
-- that choice also skips a seat leaving in the same event
-- (Parun.DepartureSpec's "a replacement choice inside the departure's exile goes
-- to the next player" and "... skips a seat leaving in the same event").
--
-- Monarch.reassignOnDeparture (CR 726.4) needs the flip done.
--
-- `replacing` says whether a Lost departure here is a loss a replacement may
-- meet (CR 614.1a): False only for CR 104.2b's win, which parun spells as the
-- winner's opponents leaving but which is no loss of theirs (Lich's Mirror's
-- ruling).
departTogether :: Bool -> Departure.Departure -> [PlayerId.PlayerId] -> Game.Type.Game ()
departTogether replacing reason named = Monad.join (leaveTogether Nothing replacing reason named)

-- `departTogether` up to CR 800.4a's fourth clause, which it hands back rather
-- than performs: that clause comes "Then", so a caller already inside a
-- `simultaneously` bracket runs it after its bracket closes, where it gets its
-- own event group
-- (data/scenarios/simultaneous-moves/monarch-losing-frees-jailer-prisoner-before-priest-prisoner.json).
--
-- `asOf` is the board a replacement is gathered from, Parun.Engine.Sba's
-- pre-pass board for CR 704.3's reason: a Lich's Mirror the same pass destroys
-- still replaces the loss.
leaveTogether :: Maybe GameState.GameState -> Bool -> Departure.Departure -> [PlayerId.PlayerId] -> Game.Type.Game (Game.Type.Game ())
leaveTogether asOf replacing reason named = losing asOf replacing reason named >>= leaveAll asOf

-- `leaveTogether` up to its departures. Split out so Parun.Engine.Sba can offer
-- a check's losses before the check moves anything, and run what replaced them
-- while the moves are still contested (Scratch.contested).
losing :: Maybe GameState.GameState -> Bool -> Departure.Departure -> [PlayerId.PlayerId] -> Game.Type.Game [(Departure.Departure, PlayerId.PlayerId)]
losing asOf replacing reason named = do
  before <- State.get
  -- CR 104.3 / 614.1a: each loss is one event, whatever its reasons. Asked of
  -- the players named FIRST, since an emperor's or a teammate's loss that is
  -- replaced takes nobody with it (CR 104.3i, 810.8a). In APNAP order (CR
  -- 616.1; cr-616-1-two-players-losses-are-replaced-in-turn-order).
  let propose candidates =
        if replacing
          then Set.fromList <$> Monad.filterM (fmap Maybe.isNothing . Event.applyReplacementsIn Settle.none asOf Set.empty Set.empty . ProposedEvent.WouldLoseGame) (Replacement.bySeat before Just candidates)
          else pure Set.empty
  replacedNamed <- propose (if reason == Departure.Lost then named else [])
  -- CR 101.2 / 104.3i
  -- (data/scenarios/emperor/cr-104-3i-a-general-who-can-t-lose-stays-when-the-emperor-falls.json).
  let keeps (why, pid) = why /= Departure.Lost || not (PlayerEffect.precludes GameOutcome.Lose pid before)
      falling = filter (\x -> Set.notMember x replacedNamed) named
      fallen = filter keeps (Emperor.fallsWith reason falling before)
      team = teamFallsWith reason falling before
  -- A general falling with their emperor loses (CR 104.3i) and is proposed. A
  -- teammate of a conceding player is not: CR 810.8b's team leaves the game
  -- IMMEDIATELY, and the Mirror's ruling gives it no effect against a concession.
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
  -- member's loss is the whole team's
  -- (data/scenarios/team/cr-810-8a-lich-s-mirror-keeps-its-controller-s-team-in.json).
  let replaced = Set.union replacedNamed replacedFallen
      spared pid =
        Set.member pid replaced
          || (GameSettings.twoHeadedGiant (MatchScope.settings (GameState.match before)) && Foldable.any (Teams.sameTeam (Game.teams before) pid) replaced)
      leaving = fmap (\pid -> (reason, pid)) falling <> fallen <> team
  pure (filter (\(why, pid) -> why /= Departure.Lost || not (spared pid)) leaving)

-- `asOf` is what the holdings filed for CR 800.4i are read off, Nothing being
-- the live board: Parun.Engine.Sba's pre-pass one, since a permanent dying in
-- the check a player loses in was still theirs just before it (CR 704.3).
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
  -- One event: CR 800.4a's leaving is a single instant for every player in the
  -- set, and CR 726.4's crowning shares it, so CR 610.3d returns the prisoners
  -- both free together
  -- (data/scenarios/simultaneous-moves/monarch-concession-frees-jailer-and-priest-prisoners-together.json).
  --
  -- CR 603.10a / 603.10f: the group looks back to `before`, whichever clause
  -- changed the board
  -- (harmonic-prodigy-stolen-by-a-conceding-player-does-not-double-withengar-unbounds-loss-trigger).
  Event.simultaneously $ do
    State.modify' (Event.fileBoardBefore before)
    Foldable.for_ departing (\(why, pid) -> State.modify' (leave why pid . clauses pid))
    Monad.when continues (State.modify' (fileHoldings (Maybe.fromMaybe before asOf) pids))
    -- CR 807.4c / 807.4e: the turn markers, once every status has flipped.
    State.modify' (GrandMelee.departed pids)
    -- CR 603.9: a player who leaves loses, unless the game was a draw for them.
    -- Inside the bracket, so CR 603.10f's look-back finds the permanents the
    -- first clause just took with them.
    Foldable.for_ departing $ \(why, pid) ->
      Monad.unless (why == Departure.Drew) (State.modify' (Event.recordEvent (GameEvent.LostTheGame pid)))
    Foldable.for_ pids $ \pid -> do
      Monarch.reassignOnDeparture pid
      -- CR 727.4.
      Initiative.reassignOnDeparture pid
  -- CR 800.4a's fourth clause: "Then", so after the instant above.
  pure . Monad.when continues $ do
    remainingControlledExiled pids
    strandedComponentsExiled before pids
    -- CR 901.10 / 901.14b: the replacement plane, once CR 800.4a is done.
    Planechase.playersLeft before pids

-- CR 800.4i: Snapshots.departedHoldings for players leaving together. The
-- records are lazy, a projection each and seldom read.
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

-- | CR 810.8a / 810.8b. None outside Two-Headed Giant, where CR 104.3g waits for
-- every member. A draw is not a loss (CR 104.4g). Archenemy Commander shares a
-- life total and not this:
-- docs/decisions/whether-a-concession-in-archenemy-commander-takes-the-team.md.
--
-- CR 810.8a's "can't win" and "can't lose" need nothing here:
-- Parun.Engine.PlayerEffect.precludes asks them of the whole team. A conceding
-- player leaves before they lose (CR 104.3a), so CR 810.8b still takes the
-- team.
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

-- CR 800.4 / 800.1: "multiplayer" means a game that begins with more than two
-- players. GameState.seating is never shortened, so a three-player game down to
-- two survivors still continues.
--
-- Observable in a two-player subgame: Setup.funnelBack returns the cards (CR
-- 730.5) from the finished subgame's object pool, which CR 800.4a's object
-- removal would have emptied of the loser's cards.
continuesAfterDeparture :: GameState.GameState -> Bool
continuesAfterDeparture gs = Foldable.length (GameState.seating gs) > 2

-- CR 800.4a, first clause, each object through Event.leaveTheGame.
--
-- Not a zone change: no Moved event and no CR 616 replacement. Each departure is
-- recorded as a GameEvent.LeftTheGame, for CR 603.6c.
--
-- Combat.blockers is DELIBERATELY left untouched: its KEY is the record of
-- blocked-ness (Combat.isBlocked), which CR 509.1h keeps when every blocker is
-- gone; dropping it would send the attacker's damage at the player.
-- Event.leaveTheGame's Game.ceaseCombat prunes the departing blocker's id from
-- the set. A departing attacker's key is left alone too, filtered by
-- Damage.blockerAssignment; Combat.attackers loses only the departing player's
-- OWN entry.
--
-- Nor does it touch, CR 800.4a not reaching them:
--
--   * the stored continuous effects, player effects and replacements, none of
--     which is an object (CR 109.1); the control-granting ones are
--     controlEffectsEnd's.
--   * StoredEffects.delayedTriggers, no objects either; CR 800.4d stops one
--     reaching the stack (Engine.apnapPlayers).
--   * a CR 726 crowning watch in Links.movedUntil whose controller is
--     departing: Parun.Engine.Monarch.crown settles it.
--   * any other row whose VALUE names a departing object; Event.leaveTheGame
--     says why.
objectsLeaveWith :: GameState.GameState -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
objectsLeaveWith asOf pid gs =
  let -- CR 800.4n: objects the player owns in the ante do not leave the game,
      -- an exception to CR 800.4a.
      -- CR 901.10b: nor does an ability from a phenomenon.
      -- CR 901.15b / 800.4p: nor a card of the communal planar deck: the planar
      -- controller owns it, and that designation leaves a departing one first.
      communal = Planechase.communalDeck gs
      owned = filter (\oid -> Maybe.isNothing (Plane.phenomenonOwnerOf oid gs) && Set.notMember oid communal) (Map.keys (Map.filter (\obj -> Object.owner obj == pid && Object.zone obj /= Zone.Ante) (GameState.objects gs)))
      -- Each object's departure, from the zone it was in: CR 603.6c's second
      -- trigger event for a phased-in permanent, and for any other object the
      -- record Game.departedIn reads (CR 608.2h). Game.leftItsZone keeps the
      -- latter from being a zone-change trigger event.
      --
      -- A phased-out permanent records nothing (CR 702.26k):
      -- Parun.Engine.Phasing takes it out of GameState.battlefield and leaves
      -- its Object.zone alone.
      leftFrom oid = case Map.lookup oid (GameState.objects gs) of
        Just obj
          | Set.member oid (GameState.battlefield asOf) -> Just Zone.Battlefield
          | Object.zone obj /= Zone.Battlefield -> Just (Object.zone obj)
        _ -> Nothing
      departures = Maybe.mapMaybe (\oid -> fmap (\zone -> GameEvent.LeftTheGame (LeftTheGame.MkLeftTheGame oid zone GameExit.OwnerLeft (Event.leavingSeen asOf oid))) (leftFrom oid)) owned
      -- Every one read against `asOf`, the board BEFORE any player in the set
      -- left, not the running state: the first clause is one event for all of
      -- them, so a permanent's record must not read a board its siblings have
      -- already been removed from
      -- (funeral-march-creatures-owner-seated-first-leaves-with-its-owner).
      removed = Foldable.foldl' (Event.leaveTheGame asOf) gs owned
      -- CR 108.3 / 407.3: a card whose owner changed keeps that change past the
      -- game it left, for Ante.ownershipChanges' report and Setup.funnelBack's
      -- CR 730.5 return.
      departed = Map.filter (Ante.ownerChanged gs) (Map.restrictKeys (GameState.objects gs) (Set.fromList owned))
      -- CR 800.4a: a card of theirs combined with another player's host goes
      -- too, the permanent staying as it is.
      -- docs/decisions/where-the-cards-of-a-creature-combined-from-two-players-cards-go.md
      ownedElsewhere obj component = Game.ownerOfComponent (Object.owner obj) component == pid
      taken obj
        | Foldable.any (ownedElsewhere obj) (Game.componentsOf (Object.source obj)) = Game.withComponents (\component -> if ownedElsewhere obj component then Nothing else Just component) obj
        | otherwise = obj
      recorded = removed {GameState.departedCards = Map.union departed (GameState.departedCards removed), GameState.objects = fmap taken (GameState.objects removed)}
      -- CR 708.9's third sentence, read off `asOf` and recorded ahead of the
      -- LeftTheGame events, as the zone-change funnel reveals before the move
      -- (Parun.FaceDownSpec's "CR 708.9 the Witness draws when a face-down
      -- permanent's owner leaves the game").
      revealed = Foldable.concatMap (Event.leavingReveals asOf) owned
      -- CR 701.3d: ahead of the LeftTheGame events, as the zone-change funnel
      -- records it ahead of the move. leaveAll files the CR 603.10c board.
      unattached = Maybe.mapMaybe (Event.leavingUnattachment asOf) owned
   in Event.simultaneouslyPure
        (\g -> Foldable.foldl' (flip Event.recordEvent) g (revealed <> unattached <> departures))
        recorded

-- CR 800.4a, second clause: any effects which give that player control of
-- objects or players end. Control is STORED in four places:
--
--   * a layer-2 SetController continuous effect. Projection.givesControlTo makes
--     the match, so the case on Modification stays where it belongs.
--   * GameState.control: a live Decider (CR 724.1, 724.2).
--   * GameState.pendingControl: a Decider scheduled for a later turn or combat
--     phase (CR 724.1b). CR 800.4b says the same thing one step later, at
--     Engine.promoteControl; neither is the other's spare.
--   * a floating CR 616.1b control-on-entry replacement, whose objects enter
--     under the PlayerId the row baked when it was installed. Read as a bucket
--     (Replacement.bucketOfEffect) rather than as a rewrite constructor, so the
--     rules core classifies and never identifies.
--
-- That fourth carrier is a reading of CR 800.4a:
-- docs/decisions/whether-a-player-leaving-ends-a-control-on-entry-replacement.md.
-- CR 800.4b stays the backstop for an entry that names a departed player for
-- some other reason (Event.createTokens' guard).
--
-- Deliberately absent: a control-granting STATIC ability (CR 613.1b), which
-- Projection.controlGrants re-derives at every projection and never stores. CR
-- 109.5 makes its "you" the source's current controller, so it stops giving the
-- departing player control when its SOURCE stops being theirs, which the first
-- clause or this one already does. One naming a designation hands the object to
-- its next holder as the crown passes (CR 726.4).
--
-- Object.enteredUnder is not a carrier, and must never be swept here: CR
-- 110.2a's entry controller is the DEFAULT one (CR 110.2), which no effect is
-- giving. Clearing it would leave the fourth clause with nothing to exile
-- (data/scenarios/departure/cr-800-4a-110-2a-a-permanent-that-entered-under-the-departing-player-s-control-is-exiled-not.json).
--
-- CR 800.4a is immediate, so a conditional effect is ended here rather than left
-- to Expiry.sweepConditional's next sweep.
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
          -- Per ROW, not per player: a row underneath held by someone still
          -- playing is untouched (CR 724.1a).
          GameState.control = Map.mapMaybe (NonEmpty.nonEmpty . NonEmpty.filter (not . heldBy . PlayerControl.decider)) (GameState.control gs),
          GameState.pendingControl = Map.mapMaybe (NonEmpty.nonEmpty . NonEmpty.filter (not . heldBy . PlayerControl.decider)) (GameState.pendingControl gs)
        }

-- Is this floating row one of CR 800.4a's "effects which give that player
-- control of any objects"? The bucket half spares a departing player's damage
-- shield (data/scenarios/prevention's "CR 800.4a a departing player's shield is
-- not a control effect, so it stays"). The controller half spares a row
-- installed by a player still in the game (data/scenarios/replacement's "CR
-- 616.1b a departed player's row is not a candidate, so carol is not asked").
--
-- ActiveReplacement.controller is the only player any floating control-on-entry
-- row can name (EntryRewrite.UnderControlOf You). A row naming somebody else
-- would need the recipient re-derived here.
givesControlOnEntryTo :: PlayerId.PlayerId -> ActiveReplacement.ActiveReplacement -> Bool
givesControlOnEntryTo pid active =
  ActiveReplacement.controller active == pid
    && Replacement.bucketOfEffect (ActiveReplacement.effect active) == ReplacementBucket.ControlOnEntry

-- CR 800.4a, third clause. A spell that is a card left with the first clause, or
-- is the fourth's.
--
-- Usually empty: the first two clauses took `pid`'s own objects and stored
-- control effects, an ability's owner is its controller, and
-- Resolve.Arms.Objects.copyStackObject makes the copier both. Two of
-- Projection.controllerOf's sources can still answer `pid`. Object.enteredUnder
-- can, on a cast copy of a card: Prepare.mint gives the copy to the prepared
-- permanent's controller, a later controller may cast it (CR 723.3c), and
-- Event.changeZoneCasting stamps the caster. So can a control-granting static
-- ability (CR 613.1b) whose source `pid` still controls (CR 109.5).
nonCardStackObjectsCease :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
nonCardStackObjectsCease pid gs =
  let notACard oid = case Game.lookupObject oid gs of
        Nothing -> False
        Just obj -> case Object.source obj of
          Source.OfCard _ -> False
          -- CR 108.2: represented by cards. Never on the stack anyway (CR
          -- 701.42a).
          Source.OfMeld _ -> False
          -- CR 731.2: likewise never on the stack.
          Source.OfMerge _ -> False
          Source.OfToken _ -> True
          Source.OfAbility _ -> True
          Source.OfTrigger _ -> True
          Source.OfEmblem _ -> True
          -- CR 112.1a.
          Source.OfSpellCopy _ -> True
          -- CR 707.10a's copy of a CARD is no more represented by a card. Before
          -- CR 723.3c or CR 707.12 puts it on the stack, the zone filter this
          -- feeds never looks at it.
          Source.OfCardCopy _ -> True
          Source.OfInherentTrigger _ -> True
      -- CR 901.10b: an ability from a phenomenon this player owns stays, for
      -- the new planar controller.
      theirs oid = Projection.controllerOf oid gs == Just pid && notACard oid && Plane.phenomenonOwnerOf oid gs /= Just pid
   in Foldable.foldl' (flip Game.cease) gs (filter theirs (Game.allStacks gs))

-- CR 800.4a, fourth clause. What reaches it is an object whose
-- Object.enteredUnder is `pid`, who neither owns it nor holds it by a stored
-- effect, so the first two clauses miss it: a permanent put there under their
-- control (CR 110.2a), or a spell `pid` cast off a card somebody else owns (CR
-- 405.4).
--
-- Clause 2 is exhaustive because every stored layer-2 grant carries a baked
-- player, which it matches by payload. SetControllerToSource carries none, and
-- card JSON could reach it through Effect.ModifyTarget; no card does, and
-- Parun.EffectLintSpec's "no card authors a control modification into a
-- resolving effect" keeps it that way (#199).
--
-- The victims are fixed from the board before the first move, so a permanent
-- this loop has already exiled cannot be re-derived into the list; the funnel's
-- own existence check drops one that a replacement effect moved elsewhere
-- meanwhile.
--
-- CR 800.4h reaches this move through Replacement.chooserOf, because `depart`
-- marks the player departed before this runs.
--
-- Players leaving together share one event
-- (docs/decisions/whether-players-leaving-together-exile-what-they-control-as-one-event.md).
remainingControlledExiled :: [PlayerId.PlayerId] -> Game.Type.Game ()
remainingControlledExiled pids = do
  gs <- State.get
  exileAll gs (Foldable.concatMap (\pid -> controlledBy pid gs) pids)

-- A card combined with a departed player's host is not theirs, so it doesn't
-- leave with the permanent: it is exiled, as CR 800.4a exiles what they controlled.
-- docs/decisions/where-the-cards-of-a-creature-combined-from-two-players-cards-go.md
strandedComponentsExiled :: GameState.GameState -> [PlayerId.PlayerId] -> Game.Type.Game ()
strandedComponentsExiled before pids =
  Foldable.for_ (filter ((\pid -> Foldable.elem pid pids) . Object.owner) (Map.elems (GameState.objects before))) $ \obj ->
    Foldable.for_ (Game.componentsOf (Object.source obj)) $ \component -> do
      let owner = Game.ownerOfComponent (Object.owner obj) component
      Monad.unless (Foldable.elem owner pids) $ do
        newId <- Event.placeObject owner (\ts -> (Game.representComponent component (Object.newIncarnation obj)) {Object.zone = Zone.Exile, Object.timestamp = ts}) Zone.Exile LibraryPosition.defaultValue
        State.modify' (Event.recordEvent (GameEvent.ArrivedUnseen newId))

-- The objects a player controls, over the two zones CR 109.4 gives a controller
-- one in, phased-out permanents included (CR 702.26n). The control-grant list is
-- hoisted once for the battlefield and the phased-out rows; the stack is short.
controlledBy :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
controlledBy pid gs =
  let grants = Projection.controlGrants gs
      onStack = filter (\oid -> Projection.controllerOf oid gs == Just pid) (Game.allStacks gs)
      phasedOut = filter (\oid -> Projection.controllerOfGiven grants oid gs == Just pid) (Map.keys (GameState.phasedOut gs))
   in Projection.controlsGiven grants pid gs <> onStack <> phasedOut

-- The victims are fixed from the board BEFORE the first move, and they go in ONE
-- event group, so that neither a member's CR 608.2h record nor its CR 616.1
-- candidate list reads a board its siblings have already left.
exileAll :: GameState.GameState -> [ObjectId.ObjectId] -> Game.Type.Game ()
exileAll gs victims =
  let (hidden, seen) = List.partition (\x -> Map.member x (GameState.phasedOut gs)) victims
   in Event.simultaneously $ do
        Foldable.traverse_ (\oid -> Event.changeZoneInBatch Settle.none gs oid Zone.Exile) seen
        Foldable.traverse_ (exilePhasedOut gs) hidden

-- CR 702.26n: a phased-out permanent exiled by CR 800.4a or CR 800.4c. CR
-- 702.26b keeps it out of the zone-change funnel: no CR 616.1 replacement
-- applies and nothing sees it leave. Its only record is a
-- GameEvent.ArrivedUnseen per arrival, which no trigger reads and CR 903.9a's
-- state-based action does (Commander.returnable).
-- docs/decisions/whether-a-phased-out-permanent-exiled-with-its-departed-controller-leaves-visibly.md.
--
-- Each card it represents (CR 713.8, CR 731.3) arrives as a new object (CR
-- 400.7), its stickers on the one its owner picks (CR 400.7m, CR 123.5c, CR
-- 613.7k), with any counters its ability keeps and Alchemy's perpetual effects.
exilePhasedOut :: GameState.GameState -> ObjectId.ObjectId -> Game.Type.Game ()
exilePhasedOut asOf oid = case Game.lookupObject oid asOf of
  Nothing -> pure ()
  Just obj -> do
    State.modify' (\g -> Event.leaveTheGame asOf g oid)
    let owner = Object.owner obj
        stickers = Object.stickers obj
        arriving keeps ts = Carry.keepingCounters asOf oid obj (Object.newIncarnation obj) {Object.zone = Zone.Exile, Object.timestamp = ts, Object.stickers = if keeps then stickers else Seq.empty}
        place whose mk = do
          newId <- Event.placeObject whose mk Zone.Exile LibraryPosition.defaultValue
          State.modify' (Event.recordEvent (GameEvent.ArrivedUnseen newId) . Game.restampStickers newId)
          pure newId
        components = Foldable.toList (Game.componentsOf (Object.source obj))
    arrivals <- case components of
      [] -> Seq.singleton <$> place owner (arriving True)
      _ -> do
        asked <- State.get
        let ask offered = Prompt.ChooseStickerKeeper (Decide.deciderFor owner asked) owner (fmap (Game.printingOfComponent . List.genericIndex components) offered)
        keeper <- if Seq.null stickers then pure Nothing else Game.among Game.choose ask (zipWith const [0 ..] components)
        Traversable.for (Seq.fromList (zip [0 ..] components)) (\(index, component) -> place (Game.ownerOfComponent owner component) (Game.representComponent component . arriving (keeper == Just index)))
    Carry.perpetuate oid arrivals

-- CR 800.4c. A predicate on the board, since control is derived: an object whose
-- controller reads as a departed player is one whose loan has ended. Nothing
-- else can put an object into that state after the departure, because CR 800.4b
-- and CR 800.4d refuse it and CR 800.4a's fourth clause has already exiled
-- every object the player controlled.
--
-- Not a state-based action: it runs after every action of a resolution
-- (Resolve.Common.observeAction), and in Parun.Engine.Engine.performSettle for
-- an effect that ends outside one
-- (cr-800-4c-austere-command-exiles-a-departed-players-loan-as-control-magic-goes).
--
-- Gated by continuesAfterDeparture: a finished two-player game is still read,
-- by Setup.funnelBack, and CR 800.4a's clauses did not run there.
--
-- Reports whether it moved anything, since the exile can fire CR 603.6c's
-- leaves-the-battlefield abilities and the settle must loop.
exileOrphanedByEndedControl :: Game.Type.Game Bool
exileOrphanedByEndedControl = do
  gs <- State.get
  let playing = Game.stillPlaying gs
      departed = filter (\pid -> Foldable.notElem pid playing) (GameState.seating gs)
      victims = Foldable.concatMap (\pid -> controlledBy pid gs) departed
  if not (continuesAfterDeparture gs) || Foldable.null victims
    then pure False
    else do
      exileAll gs victims
      pure True

-- CR 104.2a. `gs` is the state after the departures have been applied. `leaving`
-- tells "nobody is playing because they all left at once" (a draw, CR 104.4d)
-- from "nobody was playing to begin with" (no result).
--
-- CR 104.2c: survivors all on one team are that team winning. CR 809.5a is this
-- too: an emperor wins only when every opponent has left.
--
-- Implementation-defined: CR 100.1 seats two players or more, so a game seated
-- with one (the web client's goldfish) is outside it; its player never wins by
-- having no opponents, and their leaving is CR 104.4a's draw.
outcomeAfterLeaving :: [PlayerId.PlayerId] -> GameState.GameState -> Maybe Result.Result
outcomeAfterLeaving leaving gs = case Game.stillPlaying gs of
  [] -> if Foldable.null leaving then Nothing else Just Result.Drawn
  _ | Foldable.length (GameState.seating gs) < 2 -> Nothing
  survivors@(first : rest) -> case Teams.teamOf (Game.teams gs) first of
    Just team | Foldable.all (\pid -> Teams.teamOf (Game.teams gs) pid == Just team) rest -> Just (Result.TeamWon team)
    _ -> case survivors of
      [winner] -> Just (Result.Won (pure winner))
      _ -> Nothing

-- CR 104.1: the one door GameState.result is set through; a result already set
-- is kept. A result is paid out as it is set (CR 407.2), and every face-down
-- card is revealed as the game ends (CR 708.9), a subgame's too.
settle :: Maybe Result.Result -> Game.Type.Game ()
settle outcome = do
  gs <- State.get
  case (GameState.result gs, outcome) of
    (Nothing, Just result) -> do
      State.put (Event.endOfGameReveals gs) {GameState.result = Just result}
      Ante.payOut
    _ -> pure ()

-- CR 104.3a: leave the game IMMEDIATELY, and settle CR 104.2a right now rather
-- than at the next state-based action check.
leaveGame :: Departure.Departure -> PlayerId.PlayerId -> Game.Type.Game ()
leaveGame reason pid = leaveGameTogether True reason [pid]

-- The same door for a SET of players leaving at once (CR 104.3e), in the order
-- given, since CR 800.4a's clauses are observable. ONE CR 104.2a settle over the
-- whole set, which is what makes CR 104.4a's draw reachable: settling seat by
-- seat would hand the second-to-last departure's survivor the win.
leaveGameTogether :: Bool -> Departure.Departure -> [PlayerId.PlayerId] -> Game.Type.Game ()
leaveGameTogether replacing reason pids = do
  departTogether replacing reason pids
  departed <- State.get
  settle (outcomeAfterLeaving pids departed)

-- CR 104.2b with CR 801.14: these players win the game, each by the effect of
-- the source beside them, spelt as everyone else leaving it at once.
--
-- One an effect says can't win wins nothing, and an opponent who can't lose
-- leaves all the same, the win ending the game (CR 104.1). Under a limited range
-- CR 104.3h makes the effect the winner's opponents in range LOSING instead,
-- unless its source is planar (CR 801.18): a can't-lose effect stops that and a
-- can't-win one does not, and only those losses meet a loss replacement (Lich's
-- Mirror's ruling). A winner who loses by it loses (CR 104.3f).
--
-- Winners on one team are that team winning (CR 104.2c); otherwise every winner
-- wins, with the whole of their team.
winTogether :: [(ObjectId.ObjectId, PlayerId.PlayerId)] -> Game.Type.Game ()
winTogether named = do
  gs <- State.get
  let limited (source, winner) = not (Plane.exemptFromRange source gs) && Maybe.isJust (RangeOfInfluence.rangeOf (GameSettings.rangeOfInfluence (MatchScope.settings (GameState.match gs))) winner)
      (ranged, outright) = List.partition limited (filter (\(_, pid) -> Foldable.elem pid (Game.stillPlaying gs)) named)
      beaten =
        Set.fromList
          ( do
              (_, winner) <- ranged
              pid <- Players.offer winner gs PlayerRelation.Opponent
              Monad.guard (not (PlayerEffect.precludes GameOutcome.Lose pid gs))
              pure pid
          )
      winners = filter (\pid -> Set.notMember pid beaten && not (PlayerEffect.precludes GameOutcome.Win pid gs)) (fmap snd outright)
      wins pid = Foldable.any (\winner -> winner == pid || Teams.sameTeam (Game.teams gs) winner pid) winners
      losers = filter (\pid -> if Foldable.null winners then Set.member pid beaten else not (wins pid)) (Game.apnapOrder gs)
      shared = fmap Result.Won (NonEmpty.nonEmpty (filter wins (GameState.seating gs)))
  Monad.unless (Foldable.null winners && Foldable.null losers) $ do
    departTogether (Foldable.null winners) Departure.Lost losers
    departed <- State.get
    settle (Foldable.asum [outcomeAfterLeaving losers departed, shared])

-- CR 104.2b: the wins stored effects wait for, taken as each action ends
-- (Resolve.Common.observeAction) and as a settle begins.
-- Answers whether anyone left the game by it.
settleWins :: Game.Type.Game Bool
settleWins = do
  gs <- State.get
  case PlayerEffect.winning gs of
    due@(_ : _) | Maybe.isNothing (GameState.result gs) -> do
      winTogether due
      State.gets ((/= Game.stillPlaying gs) . Game.stillPlaying)
    _ -> pure False

-- CR 104.4b.
--
-- CR 801.16 under limited range: the loop's players are those
-- GameState.loopInvolvement stamped since the tally got halfway to its limit
-- (LoopTally.halfway), which every cycle of a loop is and a lead-in shorter than
-- half the limit is not. The survivors' tallies restart, rather than drawing
-- them at the next check. A ranged loop naming nobody still playing falls back
-- to the whole table.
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

-- CR 104.4b inside a run of state-based action passes.
checkAfterPass :: Game.Type.Game ()
checkAfterPass = do
  State.modify' (Game.overBookkeeping LoopTally.passed)
  checkMandatoryLoop

-- CR 104.4b inside a repeated process. Answers whether the count reached its
-- limit, which ends the process: the game is a draw, or its loop's players have
-- left it (CR 104.4f; helm-of-obedience-against-wheel-of-sun-and-moon-is-a-draw).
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
