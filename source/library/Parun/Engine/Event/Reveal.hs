{-# LANGUAGE Safe #-}

-- Revealing (CR 701.20) and looking at cards, and what a reveal shows.
module Parun.Engine.Event.Reveal where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Conspiracy as Conspiracy
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Carry as Carry
import qualified Parun.Engine.Event.Leave as Leave
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.DrawReveal as DrawReveal
import qualified Parun.Types.DrawnUnder as DrawnUnder
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.HandSight as HandSight
import qualified Parun.Types.KeptDrawUnrevealed as KeptDrawUnrevealed
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Looked as Looked
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.RevealObligation as RevealObligation
import qualified Parun.Types.RevealTiming as RevealTiming
import qualified Parun.Types.RevealWindow as RevealWindow
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.ShownComponent as ShownComponent
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Visibility as Visibility.Type
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

-- Who revealed what, if the event is a reveal (CR 701.20a).
revealOf :: GameEvent.GameEvent -> Maybe (PlayerId.PlayerId, PC.ProjectedCharacteristics)
revealOf event = case event of
  GameEvent.Revealed (Revealed.MkRevealed pid _ _ snapshot) -> Just (pid, snapshot)
  GameEvent.KeptDrawUnrevealed {} -> Nothing
  GameEvent.Looked {} -> Nothing
  GameEvent.Voted {} -> Nothing
  GameEvent.VoteFinished {} -> Nothing
  GameEvent.ChoseSecretly {} -> Nothing
  GameEvent.Announced {} -> Nothing
  GameEvent.ChoiceRevealed {} -> Nothing
  GameEvent.Moved {} -> Nothing
  GameEvent.DamageDealt _ -> Nothing
  GameEvent.DamagePrevented {} -> Nothing
  GameEvent.Regenerated {} -> Nothing
  GameEvent.StepBegan {} -> Nothing
  GameEvent.SpellCast {} -> Nothing
  GameEvent.SpellCopied _ -> Nothing
  GameEvent.AbilityPutOntoStack _ -> Nothing
  GameEvent.BecameMonarch _ -> Nothing
  GameEvent.TookInitiative _ -> Nothing
  GameEvent.MulliganDeclared _ -> Nothing
  GameEvent.PickedToChooseStarter _ -> Nothing
  GameEvent.StartingPlayerDetermined _ -> Nothing
  GameEvent.Discarded {} -> Nothing
  GameEvent.Drew {} -> Nothing
  GameEvent.AttackerDeclared {} -> Nothing
  GameEvent.BecameBlocking {} -> Nothing
  GameEvent.BlocksDeclared {} -> Nothing
  GameEvent.AttackerBlocked {} -> Nothing
  GameEvent.AttackerUnblocked _ -> Nothing
  GameEvent.SpellCountered _ -> Nothing
  GameEvent.AbilityCountered _ -> Nothing
  GameEvent.HalfUnlocked {} -> Nothing
  GameEvent.TurnedFaceUp _ -> Nothing
  GameEvent.PermanentActed _ -> Nothing
  GameEvent.Transformed {} -> Nothing
  GameEvent.BecameDesignated {} -> Nothing
  GameEvent.Mentored {} -> Nothing
  GameEvent.Exploited {} -> Nothing
  GameEvent.BecameCrewed _ -> Nothing
  GameEvent.Convoked _ -> Nothing
  GameEvent.Saddled _ -> Nothing
  GameEvent.Enlisted {} -> Nothing
  GameEvent.Crewed _ -> Nothing
  GameEvent.PermanentSacrificed {} -> Nothing
  GameEvent.AbilityTriggered {} -> Nothing
  GameEvent.AbilityActivated _ -> Nothing
  GameEvent.LifeLost {} -> Nothing
  GameEvent.LifeGained {} -> Nothing
  GameEvent.CountersPut {} -> Nothing
  GameEvent.PlayerCountersPut {} -> Nothing
  GameEvent.PlayerCountersRemoved {} -> Nothing
  GameEvent.CountersRemoved {} -> Nothing
  GameEvent.ControlChanged {} -> Nothing
  GameEvent.VentureMarkerEntered {} -> Nothing
  GameEvent.BecameTarget {} -> Nothing
  GameEvent.BecameAttached {} -> Nothing
  GameEvent.BecameUnattached {} -> Nothing
  GameEvent.LeftTheGame _ -> Nothing
  GameEvent.ArrivedUnseen _ -> Nothing
  GameEvent.Milled {} -> Nothing
  GameEvent.PlayerActed _ -> Nothing
  GameEvent.CountedAct _ -> Nothing
  GameEvent.LandPlayed {} -> Nothing
  GameEvent.LostTheGame _ -> Nothing
  GameEvent.ManifestedDread {} -> Nothing
  GameEvent.Instructed {} -> Nothing
  GameEvent.CommittedCrime {} -> Nothing
  GameEvent.Expended {} -> Nothing
  GameEvent.DieResultSettled _ -> Nothing
  GameEvent.RolledToVisit _ -> Nothing
  GameEvent.PlanarDieRolled _ -> Nothing
  GameEvent.TurnedUpOffDeck _ -> Nothing
  GameEvent.ChaosEnsued _ -> Nothing
  GameEvent.DaytimeChanged _ -> Nothing
  GameEvent.GameBegan -> Nothing
  GameEvent.ClassLevelSet _ -> Nothing
  GameEvent.Plotted _ -> Nothing
  GameEvent.BecameAttacked _ -> Nothing
  GameEvent.AttackersDeclared _ -> Nothing
  GameEvent.BecameTapped _ -> Nothing
  GameEvent.TappedToPay _ -> Nothing
  GameEvent.BecameUntapped _ -> Nothing
  GameEvent.TappedForMana _ -> Nothing
  GameEvent.ManaAdded _ -> Nothing
  GameEvent.ManaAbilityResolved _ -> Nothing
  GameEvent.CoinFlipped {} -> Nothing
  GameEvent.StickerPut _ -> Nothing
  GameEvent.ActivatedAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityFinished _ -> Nothing
  GameEvent.CardArrived _ -> Nothing

-- CR 701.20d's new object for a library card shown to a player -- revealed (a
-- live CR 701.20a window, or a Revealed entry) or looked at (CR 701.20e's
-- Looked) -- re-minted where it lies (remint). CR 701.24a's "no player knows
-- their order" widens it to every card whose id reached a seat
-- (Object.exposed): one shown on an earlier turn, or a top card shown to its
-- owner alone. Answers the id the card now has.
-- Parun.PlayerViewSpec's CR 701.24a cases prove the widening.
forgetShown :: ObjectId.ObjectId -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
forgetShown oid gs = case Game.lookupObject oid gs of
  Just obj
    | Object.zone obj == Zone.Library && reachedSeat obj -> remint oid gs
  _ -> (oid, gs)

-- CR 701.24a: whether a seat holds this library card's id: exposed, or in a live
-- CR 701.20a window.
reachedSeat :: Object.Object -> Bool
reachedSeat obj = Object.exposed obj || not (Set.null (Object.revealed obj))

-- A library card swapped into the same place in its pile under a fresh id,
-- through Object.newIncarnation. Not a zone change, so nothing is logged, but
-- the old id's CR 608.2h record is filed, naming the new one: a trigger scanned
-- later reads the card a logged move put into the library (CR 603.10), as
-- Parun.LeavesTriggerSpec's "a Wan Shi Tong token shuffled away" cases prove. A
-- perpetual effect follows it (perpetuated), as it follows a card across a zone
-- change. Answers the id the card now has. The scenario
-- cr-701-20e-the-kavu-mine-security-conjured-keeps-its-perpetual-0-through-a-shuffle
-- is the proof.
remint :: ObjectId.ObjectId -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
remint oid gs = case Game.lookupObject oid gs of
  Just obj ->
    let (newId, gs1) = Game.freshObjectId gs
        (ts, gs2) = Game.freshTimestamp gs1
        fresh = (Object.newIncarnation obj) {Object.zone = Zone.Library, Object.timestamp = ts}
        renamed member = if member == oid then newId else member
        known = (Leave.lastKnownFrom gs oid obj) {LastKnown.remintedAs = Just newId}
        snapshots = GameState.snapshots gs2
     in ( newId,
          Carry.perpetuated
            oid
            (Set.singleton newId)
            gs2
              { GameState.objects = Map.insert newId fresh (Map.delete oid (GameState.objects gs2)),
                GameState.library = fmap (fmap renamed) (GameState.library gs2),
                GameState.revealedTops = fmap renamed (GameState.revealedTops gs2),
                GameState.snapshots = snapshots {Snapshots.lastKnown = Map.insert oid known (Snapshots.lastKnown snapshots)}
              }
        )
  Nothing -> (oid, gs)

-- | CR 401.6: a card a player effect revealed atop its library at the last
-- settle that is no longer revealed there -- a card is over it, or nothing
-- reveals it now -- is re-minted where it lies (remint), so it is a new object
-- once revealed again; then each library's revealed top is recorded
-- (Visibility.revealedTop), and each top card any seat sees, a look's audience
-- included, is exposed (CR 701.24a, forgetShown), and each card seen in
-- another player's hand noted (noteHandSights). Settled at CR 117.5 and after
-- each instruction (Parun.Engine.Resolve.Effect.applyEffectWith), so a run that
-- ends and resumes within one resolution is seen.
--
-- data/scenarios/conspicuous-snoop-a-goblin-back-on-top-after-another-card-is-a-new-object.json
-- proves a run that ends under another card,
-- data/scenarios/conspicuous-snoop-a-goblin-covered-and-uncovered-in-one-resolution-is-a-new-object.json
-- one that ends and resumes within one resolution, and
-- data/scenarios/conspicuous-snoop-a-goblin-shuffled-back-on-top-is-a-new-object.json
-- one that a shuffle ends (forgetShown).
settleShown :: GameState.GameState -> GameState.GameState
settleShown gs =
  let printed = PlayerEffect.printedRows gs
      now =
        Map.fromList
          ( do
              pid <- Map.keys (GameState.players gs)
              Just top <- [Visibility.revealedTop printed pid gs]
              pure (pid, top)
          )
      lapsed = fmap snd (filter (\(pid, oid) -> (Map.lookup pid now /= Just oid) && (Game.zoneOf oid gs == Just Zone.Library)) (Map.toList (GameState.revealedTops gs)))
      reminted = Foldable.foldl' (\g oid -> snd (remint oid g)) gs lapsed
      -- Taken anew only once a remint has changed the state.
      printedReminted = if Foldable.null lapsed then printed else PlayerEffect.printedRows reminted
      seated = Map.keys (GameState.players reminted)
      seen = do
        pid <- seated
        Just top <- [Game.shownTop pid reminted]
        Monad.guard (Foldable.any (\seat -> Visibility.seesGiven printedReminted (Viewpoint.Seat seat) top reminted == Visibility.Type.Visible) seated)
        pure top
   in noteHandSights printedReminted (Foldable.foldl' (flip Record.expose) reminted seen) {GameState.revealedTops = now}

-- CR 400.2: each card another player sees in a hand now (Visibility.handsShown),
-- as it is now, and the earlier sights (Snapshots.handSights), a card since gone
-- by its last known information, which holds no board. Over printedRows taken of
-- this same `gs`.
noteHandSights :: [PlayerEffect.PrintedRow] -> GameState.GameState -> GameState.GameState
noteHandSights printed gs =
  let snapshots = GameState.snapshots gs
      earlier = Snapshots.handSights snapshots
      shown = Visibility.handsShown printed gs
      -- Without its own sights or filed boards, which the lazy characteristics
      -- would otherwise keep, each settle's in the next's.
      board = Trigger.withoutFiledBoards gs {GameState.snapshots = snapshots {Snapshots.handSights = Map.empty}}
      sightOf oid = HandSight.MkHandSight (Bookkeeping.nextEventGroup (GameState.bookkeeping gs)) (Projection.project oid board)
      latest = Map.mapWithKey (\oid -> let sight = sightOf oid in Map.fromSet (const sight)) shown
      kept = Map.mapMaybeWithKey (\oid seen -> if Game.zoneOf oid gs == Just Zone.Hand then Just seen else fmap (goneAs seen) (Map.lookup oid (Snapshots.lastKnown snapshots))) earlier
      -- Forced, so no sight keeps this state.
      goneAs seen known = let characteristics = LastKnown.characteristics known in seq characteristics (Map.map (\sight -> sight {HandSight.characteristics = characteristics}) seen)
   in if Map.null earlier && Map.null shown
        then gs
        else gs {GameState.snapshots = snapshots {Snapshots.handSights = Map.unionWith Map.union latest kept}}

-- forgetShown over every card an instruction reordered, in the order given.
forgetAllShown :: (Foldable t) => t ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
forgetAllShown reordered gs = Foldable.foldl' (\g oid -> snd (forgetShown oid g)) gs reordered

-- | CR 708.9: the reveals a face-down permanent's or face-down spell's owner
-- owes as it leaves the game, read off `asOf`, the board it is leaving; and CR
-- 702.143f's for a face-down foretold card in exile and CR 702.106e's for a
-- face-down conspiracy, plain reveals. Nothing for anything else, including a
-- phased-out permanent (CR 702.26b, GameState.battlefield membership).
-- Parun.FaceDownSpec's "CR 708.9 a face-down spell is revealed when its owner
-- leaves the game", data/scenarios/exile's "CR 702.143f a face-down foretold card is
-- revealed when its owner leaves the game" and the cr-702-106e scenarios in
-- data/scenarios/conspiracy/ prove the halves past permanents.
--
-- A face-up merged permanent's face-down components are `componentReveals`'.
leavingReveals :: GameState.GameState -> ObjectId.ObjectId -> [GameEvent.GameEvent]
leavingReveals asOf oid =
  let whole = do
        obj <- Game.lookupObject oid asOf
        let faceDown = Facing.isFaceDown (Object.facing obj)
            causeOf
              | Set.member oid (GameState.battlefield asOf) && faceDown = Just RevealCause.LeavingFaceDown
              | Object.zone obj == Zone.Stack && faceDown = Just RevealCause.FaceDownSpell
              | Object.zone obj == Zone.Exile && Object.exiledFaceDown obj && Maybe.isJust (Object.foretold obj) = Just RevealCause.Ordinary
              | Conspiracy.isFaceDownConspiracy oid asOf = Just RevealCause.Ordinary -- CR 702.106e
              | otherwise = Nothing
        cause <- causeOf
        revealedOn cause (Object.owner obj) oid asOf
   in Maybe.maybeToList whole <> componentReveals asOf oid

-- | CR 400.2: whether every player could see an object as it left the game,
-- read off `asOf`: seen by all there, or revealed as it went (leavingReveals).
-- Parun.Types.LeftTheGame's `revealed`.
leavingSeen :: GameState.GameState -> ObjectId.ObjectId -> Bool
leavingSeen asOf oid = Visibility.seenByEveryone oid asOf || not (Foldable.null (leavingReveals asOf oid))

-- | CR 708.9: "a face-down component of a merged permanent", revealed by its
-- owner as the permanent leaves the battlefield, as its owner leaves the game,
-- or as the game ends, read off `asOf`: one reveal per face-down component of a
-- FACE-UP merged permanent on the battlefield, a face-down one being revealed
-- whole (RevealCause.LeavingFaceDown).
-- data/scenarios/mutate/cr-708-9-a-face-down-component-is-revealed-as-its-face-up-pile-is-destroyed-cr-7.json
-- and
-- data/scenarios/mutate/cr-708-9-a-face-down-component-is-revealed-as-its-owner-leaves-the-game-cr-800-4.json
-- prove it.
--
-- The snapshot is the component card itself (CR 701.20a): the object made to
-- represent that component alone, face up, as CR 731.3's split would make it
-- (Game.representComponent), and out of any stored copy effect on the pile,
-- which made the permanent a copy and never the card.
componentReveals :: GameState.GameState -> ObjectId.ObjectId -> [GameEvent.GameEvent]
componentReveals asOf oid =
  let alone obj shown =
        let card = (Game.representComponent (ShownComponent.component shown) (Object.newIncarnation obj)) {Object.face = ShownComponent.face shown}
         in Game.supersedeStoredCopies (Set.singleton oid) asOf {GameState.objects = Map.insert oid card (GameState.objects asOf)}
   in case Game.lookupObject oid asOf of
        Just obj
          | Set.member oid (GameState.battlefield asOf),
            not (Facing.isFaceDown (Object.facing obj)),
            Source.OfMerge components <- Object.source obj ->
              fmap (GameEvent.Revealed . Revealed.MkRevealed (Object.owner obj) oid RevealCause.LeavingFaceDownComponent . Projection.project oid . alone obj) (filter (Facing.isFaceDown . ShownComponent.facing) (NonEmpty.toList components))
        _ -> []

-- | CR 708.9 / 702.143f / 702.106e, each rule's last sentence: at the end of
-- each game, the reveals leavingReveals names for one departing owner are owed
-- for every owner at once, recorded as one event group. Parun.FaceDownSpec's
-- "CR 708.9 the end of the game reveals" case proves it.
endOfGameReveals :: GameState.GameState -> GameState.GameState
endOfGameReveals gs = case Foldable.concatMap (leavingReveals gs) (Map.keys (GameState.objects gs)) of
  [] -> gs
  revealed -> Record.simultaneouslyPure (\g -> Foldable.foldl' (flip Record.recordEvent) g revealed) gs

-- CR 121.8: the spell became cast (CR 601.2i) or the ability activated (CR
-- 602.2b), so the cards drawn meanwhile turn face up and a reveal they were
-- offered "as it's being drawn" is offered now, CR 121.9's look included. Only
-- to a card still in the hand it was drawn into: one paid away as a "discard a
-- card" has left it, and CR 702.94a reveals from the hand. For such a card each
-- draw-time reveal that applied to the draw records that it never showed it
-- (GameEvent.KeptDrawUnrevealed), which Sea of Sand's nonland trigger reads
-- (data/scenarios/planechase/cr-121-8-sea-of-sand-loses-life-for-a-card-drawn-face-down-and-discarded-to-the-spell.json).
turnUpKeptDraws :: Game.Type.Game ()
turnUpKeptDraws = do
  kept <- State.gets (Scratch.keptFaceDown . GameState.scratch)
  State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.keptFaceDown = Nothing, Scratch.announcedTops = Nothing}})
  Foldable.for_ (foldMap Map.toAscList kept) $ \(drawn, nth) -> do
    gs <- State.get
    case Game.lookupObject drawn gs of
      Just obj | Object.zone obj == Zone.Hand -> offerDrawReveals (Object.owner obj) drawn nth RevealTiming.OnceCast
      _ -> Foldable.for_ (Game.ownerWithLastKnown drawn gs) $ \pid ->
        Foldable.for_ (PlayerEffect.drawReveals pid nth gs) $ \(source, _) ->
          State.modify' (Record.recordEvent (GameEvent.KeptDrawUnrevealed (KeptDrawUnrevealed.MkKeptDrawUnrevealed pid source)))

-- CR 121.9: the reveals a player's @nth@ draw of a turn is offered "as it's
-- drawn" -- the drawn card's own miracle on the first (CR 702.94a) and each
-- draw-time reveal a static ability states for that draw (CR 603.11,
-- PlayerEffect.drawReveals) -- at the timing CR 121.8 gives it.
offerDrawReveals :: PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Type.Natural -> RevealTiming.RevealTiming -> Game.Type.Game ()
offerDrawReveals pid drawn nth timing = do
  Monad.when (nth == 1) (offerMiracleReveal pid drawn)
  revealUnderStatics pid drawn nth timing

-- CR 603.11's static half: Rowen's "reveal the first card you draw each turn"
-- and God-Eternal Kefnet's "you may reveal ... as you draw it", one reveal per
-- ability (Kefnet's ruling, 2019-05-03; CR 607.1), each under the object whose
-- ability it is, so only that object's linked trigger fires (CR 607.2h). A
-- "may" is asked through Prompt.OfferedExtra, after CR 121.9's look.
--
-- CR 701.20a's window is miracle's: until a player would next receive priority,
-- then until a trigger the reveal caused leaves the stack (Engine.placeBorne).
revealUnderStatics :: PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Type.Natural -> RevealTiming.RevealTiming -> Game.Type.Game ()
revealUnderStatics pid drawn nth timing = do
  gs <- State.get
  let rows = PlayerEffect.drawReveals pid nth gs
      decider = Decide.deciderFor pid gs
  Monad.when (Foldable.elem RevealObligation.Optional (fmap (DrawReveal.obligation . snd) rows)) (look pid drawn)
  Foldable.for_ rows $ \(source, drawReveal) -> do
    revealing <- case DrawReveal.obligation drawReveal of
      RevealObligation.Mandatory -> pure True
      RevealObligation.Optional -> (== OptionalDecision.Exercises) <$> Game.choose (Prompt.OfferedExtra decider pid source (PlayerEffect.Type.RevealsDraw drawReveal))
    Monad.when revealing $ do
      reveal (RevealCause.AsDrawnUnder (DrawnUnder.MkDrawnUnder source timing)) pid drawn
      stampReveal RevealWindow.UntilPriority drawn

-- CR 702.94a's static half, and CR 121.9's window: "you may reveal this card from
-- your hand as you draw it". Asked of the card that just arrived in the hand, and
-- only when it has a miracle ability to ask about -- CR 702.94a is the whole of
-- what puts a question here, so an ordinary draw of an ordinary card raises
-- nothing.
--
-- The FIRST-DRAW gate is the caller's, since it is the ordinal the draw already
-- carries. Dropping it would make parun's miracle cards WEAKER than printed, which
-- is the direction that is never admissible.
--
-- CR 121.9's "may look at that card as they draw it before choosing" is logged
-- as a look before the first offer, and only when there is an offer to make.
-- The prompt names the card to the one player CR 121.9 lets look at it, so it
-- names nothing hidden from its answerer.
--
-- The reveal goes through the ordinary funnel with CR 702.94a's cause, which is
-- what makes the linked trigger (CR 603.11) findable: `eventTriggers`' hand source
-- reads that event and nothing else knows a miracle happened.
--
-- The miracle ability is read through the projection (CR 613.1), since it
-- functions in the hand (CR 113.6b) and an effect may grant it there --
-- Molecule Man's "nonland cards in your hand have miracle {0}".
-- Parun.EventTriggerSpec's Molecule Man pair proves it.
--
-- A card drawn while a spell is being cast or an ability activated is offered
-- here only once that is done (CR 121.8, `turnUpKeptDraws`).
--
-- CR 702.94b's lasting reveal is CR 701.20a's for a reveal that causes an ability
-- to trigger: from the reveal until the next time a player would receive
-- priority (RevealWindow.UntilPriority), and then until the ability leaves the
-- stack (Engine.placeBorne's stamp). The card leaving the hand ends both with
-- the incarnation. Parun.VisibilitySpec's "CR 701.20a a miracle card is revealed
-- while an earlier-placed trigger chooses its targets" is the proof.
offerMiracleReveal :: PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
offerMiracleReveal pid drawn = do
  gs <- State.get
  case Game.faceOf drawn gs of
    Just face -> do
      let decider = Decide.deciderFor pid gs
          -- One reveal, under one miracle ability (CR 702.94b): each is offered
          -- in turn until the player takes one.
          offer costs = case costs of
            [] -> pure ()
            cost : rest -> do
              decision <- Game.choose (Prompt.OfferedMiracleReveal decider pid drawn (Face.name face) cost)
              case decision of
                OptionalDecision.Declines -> offer rest
                OptionalDecision.Exercises -> do
                  reveal (RevealCause.ForMiracle cost) pid drawn
                  stampReveal RevealWindow.UntilPriority drawn
      case Keyword.miracleCosts (Map.keysSet (Projection.keywordsOf drawn gs)) of
        [] -> pure ()
        costs -> do
          look pid drawn
          offer costs
    Nothing -> pure ()

-- The single reveal funnel (CR 701.20a): `pid` shows `oid` to all players, which
-- here means appending what was shown to the public log. No-op for an unknown id.
-- Per CR 701.20b nothing moves and nothing changes, so the event is the whole
-- effect -- the rule, not a shortcut.
--
-- The snapshot is Projection.project -- the object's CR 613 characteristics and
-- deliberately not its printed card, since a reveal has to show what a player at
-- the table would see, on every axis a continuous effect reaches off the
-- battlefield. The readers that judge a card off the battlefield take that same
-- projection -- the explore that follows this very reveal, and rule 729.1's mill
-- tally (see #1911) -- so what is shown and what is judged cannot part
-- company.
--
-- The `cause` is what a later rule asks about the reveal (see RevealCause): CR
-- 702.94a's "this way" from the draw funnel's miracle window, CR 708.9's
-- departure from changeZoneAttaching and Parun.Engine.Departure.objectsLeaveWith,
-- and Ordinary from every other caller.
--
-- CR 708.12 does NOT move this read, and that is the rule rather than an
-- oversight: it governs what a revealing ability READS, not what the log records,
-- and the read is Parun.Types.Filter's RepresentedByCard -- Hauntwoods Shrieker's
-- "if it's a creature card", proved at data/scenarios/face-down's CR 708.12
-- scenarios.
--
-- A face-down object's reveal -- CR 708.9's, Hauntwoods Shrieker's or CR
-- 701.40g's -- shows the card, so its snapshot is that projection face up
-- (Projection.projectShown) rather than CR 708.2's nameless 2/2.
-- data/scenarios/visibility's CR 708.9, 701.20a and 701.40g Witnessed cases
-- prove it.
--
-- The snapshot is read over Projection.boardAsEntering, the board an entry
-- replacement's offer is read on (CR 614.12), so a card revealed as it enters
-- beside another is shown as the card in its origin zone, not the permanent it
-- became; arsenal-thresher-entering-beside-a-metamorph-copying-bears-reveals-a-metamorph
-- proves it. Outside an entry loop that board is `gs`.
reveal :: RevealCause.RevealCause -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
reveal cause pid oid = do
  gs <- State.get
  Foldable.traverse_ (State.modify' . Record.recordEvent) (revealedOn cause pid oid (Projection.boardAsEntering gs))

-- | CR 701.20a: an effect's reveal, kept "for as long as necessary to complete
-- the parts of the effect that card is relevant to" -- read as the rest of the
-- resolution of `resolving`, the spell or ability whose effect it is.
-- Parun.LeavesTriggerSpec's Wan Shi Tong token case is the proof.
revealResolving :: ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
revealResolving resolving pid oid = do
  reveal RevealCause.Ordinary pid oid
  stampReveal (RevealWindow.WhileOnStack resolving) oid

-- | Susan Foreman's rewrite of CR 701.31b: this player looks at the top two
-- cards of their planar deck (CR 901.15c: the communal one) and puts the one
-- they choose on top and the other on the bottom, on behalf of the object
-- `source`. With fewer than two there is nothing to put anywhere.
arrangeTopTwo :: ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
arrangeTopTwo source pid = do
  gs <- State.get
  let holder = Plane.planarDeckHolder pid gs
  case Game.sideDeckOf SideDeck.Planar holder gs of
    first : second : rest -> do
      Foldable.traverse_ (look pid) [first, second]
      chosen <- Game.chooseAmong (\decider asked -> Prompt.ChooseCardFromAmong decider asked source) pid [first, second]
      let top = Maybe.fromMaybe first chosen
          bottom = if top == first then second else first
      State.modify' (Game.overSideDecks SideDeck.Planar (Map.insert holder (Seq.fromList (top : rest <> [bottom]))))
    _ -> pure ()

-- | CR 701.20e: a player looks at a card, shown to them and, per CR 724.4, to
-- the player making their decisions. Records nothing when the object is gone.
-- A look follows a reveal's rules, so it shows what `reveal` shows
-- (Projection.projectShown): a face-down permanent's card, not CR 708.2's
-- nameless 2/2. data/scenarios/visibility's CR 701.20e Smoke Teller case proves
-- it.
look :: PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
look pid oid = do
  gs <- State.get
  Foldable.for_ (Game.lookupObject oid gs) $ \_ ->
    State.modify' (Record.recordEvent (GameEvent.Looked (Looked.MkLooked pid oid (Projection.projectShown oid gs) (Decide.privyTo pid gs))))

-- | CR 701.20a: keep a revealed card revealed for a window, beside any it
-- already has. Parun.VisibilitySpec's "CR 701.20a a second behold" case proves a
-- shorter window leaves a longer one standing.
stampReveal :: RevealWindow.RevealWindow -> ObjectId.ObjectId -> Game.Type.Game ()
stampReveal window oid = State.modify' (\gs -> gs {GameState.objects = Map.adjust (\obj -> obj {Object.revealed = Set.insert window (Object.revealed obj)}) oid (GameState.objects gs)})

-- | CR 701.20a: end one window on every object that holds it.
closeReveal :: RevealWindow.RevealWindow -> GameState.GameState -> GameState.GameState
closeReveal window gs
  | Foldable.any (Set.member window . Object.revealed) (GameState.objects gs) = gs {GameState.objects = fmap (\obj -> obj {Object.revealed = Set.delete window (Object.revealed obj)}) (GameState.objects gs)}
  | otherwise = gs

-- `reveal`'s event, read off `gs` without recording it: Nothing when the object
-- does not exist there. Parun.Engine.Departure.objectsLeaveWith reads it on the
-- board before CR 800.4a's departure and records it after.
revealedOn :: RevealCause.RevealCause -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Maybe GameEvent.GameEvent
revealedOn cause pid oid gs =
  fmap (const (GameEvent.Revealed (Revealed.MkRevealed pid oid cause (Projection.projectShown oid gs)))) (Game.lookupObject oid gs)

-- | CR 701.20a: the objects a lasting window on this reveal covers. CR 708.9's
-- reveal is made "as they move it", so it covers what that move made of the
-- card too (CR 400.7), every card of a split merged permanent (CR 731.3).
-- Every other reveal ends with its incarnation. Proven by
-- data/scenarios/visibility's CR 701.20a / 708.9 Unsummon and Griptide cases.
revealedObjects :: Revealed.Revealed -> GameState.GameState -> [ObjectId.ObjectId]
revealedObjects revealed gs =
  let card = Revealed.card revealed
      asMoved = case Revealed.cause revealed of
        RevealCause.Ordinary -> False
        RevealCause.ForMiracle _ -> False
        RevealCause.AsDrawnUnder _ -> False
        RevealCause.LeavingFaceDown -> True
        RevealCause.LeavingFaceDownComponent -> True
        RevealCause.FaceDownSpell -> True
   in card : if asMoved then Game.arrivalsOf WhichTurn.ThisTurn card gs else []
