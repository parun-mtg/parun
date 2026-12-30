{-# LANGUAGE Safe #-}

-- CR 613 / CR 608.2h: the one place a Parun.Types.Count is interpreted. A pure
-- fold that never learns which effect or card produced the count.
--
-- The view builder and the per-member quantity reader are parameters because
-- Parun.Engine.Projection and Parun.Engine.Quantity sit above this module. The
-- caller supplies characteristics as of the layers it has already applied,
-- which lets a count read the projection without recursion.
module Parun.Engine.Count where

import qualified Control.Applicative as Applicative
import Control.Monad ((>=>))
import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Functor.Identity as Identity
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Monoid as Monoid
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Void as Void
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.AbilityZone as AbilityZone
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Deploy as Deploy
import qualified Parun.Engine.Devotion as Devotion
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.RuleAbilities as RuleAbilities.Engine
import qualified Parun.Engine.Subtype as Subtype
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Natural as Natural.Extra
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilityTrait as AbilityTrait
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.BecameBlocking as BecameBlocking
import qualified Parun.Types.BlockProducer as BlockProducer
import qualified Parun.Types.BlockRoads as BlockRoads
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlocksDeclared as BlocksDeclared
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardArrivedIn as CardArrivedIn
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastWindow as CastWindow
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControlMargin as ControlMargin
import qualified Parun.Types.Convoking as Convoking
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CounterChange as CounterChange
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.CounteredKind as CounteredKind
import qualified Parun.Types.Countering as Countering
import qualified Parun.Types.CounteringTrigger as CounteringTrigger
import qualified Parun.Types.CountersPlaced as CountersPlaced
import qualified Parun.Types.Crewing as Crewing
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Discarded as Discarded
import qualified Parun.Types.DistinctOf as DistinctOf
import qualified Parun.Types.Enlisted as Enlisted
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.Exploited as Exploited
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.FilterPerspective as FilterPerspective
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HoldsBound as HoldsBound
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.LibraryDeparture as LibraryDeparture
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Looked as Looked
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Milled as Milled
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.MovedBetween as MovedBetween
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PairedAction as PairedAction
import qualified Parun.Types.PastActivation as PastActivation
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermanentWasSacrificed as PermanentWasSacrificed
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Removal as Removal
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Sight as Sight
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.SourceDealtDamage as SourceDealtDamage
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.Subtype as Subtype.Type
import qualified Parun.Types.TappedForMana as TappedForMana
import qualified Parun.Types.TappedToPay as TappedToPay
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnOpening as TurnOpening
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnedFaceUp as TurnedFaceUp
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- The characteristics of a candidate, as of the layers the CALLER has already
-- applied. Nothing when the candidate has no view -- an unknown id, or an
-- object the caller's bound projection cannot describe.
type ViewOf = ObjectId.ObjectId -> Maybe Filter.View

-- Reads a per-member quantity off one candidate. Injected because
-- Parun.Engine.Quantity imports this module. Only Aggregation.Greatest and
-- Aggregation.Total read it.
--
-- Both the object and its view, because an InHistory candidate has only a CR
-- 608.2i snapshot's view. For an InZone candidate the two agree.
type QuantityOf quantity = Maybe ObjectId.ObjectId -> Filter.View -> quantity -> Maybe Integer

-- CR 800.4i: does a per-member quantity tally what players DID, so that a
-- player who has left the game still answers it? Injected beside QuantityOf,
-- for its reason; Parun.Engine.Quantity.talliesWhatHappened is the classifier.
type TalliesWhatHappened quantity = quantity -> Bool

-- CR 810.10a: the kinds of player counter a per-member quantity reads off the
-- fold's candidate and nothing else, each beside the quantity reading that kind
-- alone, so that a sum over players can count a team's shared counters once.
-- Injected beside QuantityOf, for its reason; Parun.Engine.Quantity.candidateCounters is the classifier.
type CandidateCounters quantity = quantity -> [(PlayerCounterKind.PlayerCounterKind, quantity)]

-- Nothing when the count cannot be determined -- an unresolvable PlayerRef, a
-- filter reading an illegal target (namesNoHolder), a maximum over a set that is empty or holds a member with no value
-- (Aggregation.Greatest), or a sum over a set holding one (Aggregation.Total).
-- It propagates, which is what every caller but one wants: CR 208.2a's substituted 0 is a different rule, scoped to a
-- characteristic-defining ability and applied by
-- Parun.Engine.Quantity.determine.
evaluate :: ViewOf -> QuantityOf quantity -> TalliesWhatHappened quantity -> CandidateCounters quantity -> Filter.Context -> GameState.GameState -> Count.Type.Count quantity -> Maybe Integer
evaluate viewOf quantityOf talliesWhatHappened candidateCounters context gs count =
  let predicate = Count.Type.filter count
      aggregation = Count.Type.aggregation count
   in Monad.guard (not (namesNoHolder context predicate)) *> case Count.Type.scope count of
        Scope.InZone (InZone.MkInZone zone ref) -> do
          pids <- playersFor viewOf context gs (zoneHolder context ref)
          let onceAttached = if zone == Zone.Battlefield then lastAttached viewOf context gs predicate else Map.empty
              here = filter (\(oid, _) -> Map.notMember oid onceAttached) (residents viewOf zone pids gs)
              inRange view = Foldable.any (\pid -> Foldable.elem pid pids) (Filter.controller view)
              candidates = here <> fmap (fmap Just) (Map.toList (Map.filter inRange onceAttached))
              kept = Maybe.mapMaybe (\(oid, view) -> fmap ((,) (Just oid)) (keep predicate context view)) candidates
              -- CR 800.4i: beside them, what a departed player the reference or
              -- the filter names had. Objectless, AsTurnBegan's posture: one they
              -- only borrowed may be live again under its id, and counts once.
              recalled = Map.unions (fmap (Maybe.fromMaybe Map.empty . departedHoldings viewOf context gs zone) (Set.toList (Set.union (Set.fromList pids) (Filter.namedHolders context predicate))))
              fromDeparted = fmap ((,) Nothing) (Maybe.mapMaybe (keep predicate context . Just) (Map.elems (Map.withoutKeys recalled (Set.fromList (Maybe.mapMaybe fst kept)))))
          pure (aggregate quantityOf (Filter.evaluatedView context) aggregation (kept <> fromDeparted))
        -- CR 608.2i: the event log. Views of the object that moved come from
        -- each event's stored snapshot, never from a live object: an animated
        -- land died as a creature. Only the CardArrived shape reads the
        -- arriving object, through the reader handed to snapshotView.
        --
        -- CastWindow.ThisGame reaches back past the log to the finished turns'
        -- casts (Game.castsThisGame), and CardArrivedIn's `turn` names the log
        -- it reads (Game.turnLog).
        Scope.InHistory shape ->
          let logged = case shape of
                -- Nothing for an evaluation aimed at no object, or at one whose cast
                -- is not in this turn's log: CR 707.10's copy was never cast.
                EventShape.SpellCast CastWindow.BeforeEvaluated -> foldMap (fmap GameEvent.SpellCast) (Filter.evaluated context >>= \spell -> Game.castsBefore spell gs)
                EventShape.SpellCast CastWindow.OtherThanEvaluated -> List.filter (not . isEvaluatedCast) thisTurn
                EventShape.SpellCast CastWindow.ThisGame -> fmap GameEvent.SpellCast (Foldable.toList (Game.castsThisGame gs))
                EventShape.AttackerDeclared AttackWindow.ThisCombat -> fmap GameEvent.AttackerDeclared (declaredThisCombat gs)
                EventShape.CardArrivedIn arrival -> fmap LoggedEvent.event (Foldable.toList (Game.turnLog (CardArrivedIn.turn arrival) (Filter.windowPlayer (CardArrivedIn.turn arrival) context) gs))
                _ -> thisTurn
              thisTurn = fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs))
              -- CR 400.7d: the spell that became the evaluated permanent is its
              -- own cast too, asked through Scratch.enteringSpells while it is
              -- still entering, its move unlogged. The hotheaded-giant-* and
              -- dream-thief-* scenarios prove both.
              isEvaluatedCast event = Maybe.fromMaybe False $ do
                evaluatedId <- Filter.evaluated context
                spell <- fmap SpellWasCast.spell (Game.castOf event)
                let entering = Map.lookup evaluatedId (Scratch.enteringSpells (GameState.scratch gs))
                pure (spell == evaluatedId || entering == Just spell || Foldable.elem evaluatedId (becamePermanents spell thisTurn))
              views = historyViews viewOf context gs shape logged
              matched = Maybe.mapMaybe (keep predicate context . Just) views
              kept = fmap ((,) Nothing) (if oncePerObject shape then ListUtils.nubOrdOn Filter.identity matched else matched)
           in pure (aggregate quantityOf (Filter.evaluatedView context) aggregation kept)
        -- CR 102.1: the players themselves, from playersFor, so CR 800.4a's
        -- departed seat is not one. Except where the count tallies what players
        -- did, or those who have lost (PlayerRef.LostTheGame): CR 800.4i finds
        -- a departed player's actions, so that fold reads historyPlayersFor.
        -- The departure/cr-800-4i scenarios prove it.
        --
        -- Each candidate is seen through playerView rather than the injected
        -- ViewOf, which answers about objects (CR 109.1). Members are
        -- objectless, so an Aggregation.Greatest of a per-object quantity (CR
        -- 208.1, CR 202.3) has no answer here; a per-player one reaches the
        -- candidate through that view, as Parun.Types.PlayerRef.Candidate.
        Scope.OverPlayers ref -> do
          let tallied = case aggregation of
                Aggregation.Greatest quantity -> talliesWhatHappened quantity
                Aggregation.Total quantity -> talliesWhatHappened quantity
                Aggregation.Members -> Filter.talliesWhatHappened predicate
                Aggregation.Distinct _ -> False
                Aggregation.MostSharing _ -> False
                Aggregation.DistinctNames -> False
          pids <- (if tallied || ref == PlayerRef.LostTheGame then historyPlayersFor else playersFor) viewOf context gs ref
          -- The predicate is baked per candidate (bakePerspective), where the
          -- board is.
          --
          -- playerView rather than Filter.playerView, which leaves
          -- Filter.dealtDamageThisTurn empty: Blitzball's source-filtered
          -- Filter.DealtDamageThisTurn is the proof, and
          -- data/scenarios/damage's Needle Drop covers the target road.
          let matching = Maybe.mapMaybe (\pid -> fmap ((,) pid) (keep (bakePerspective viewOf context gs pid predicate) context (Just (playerView gs pid)))) pids
              -- CR 810.10a: every teammate holds the team's count
              -- (Game.counterSharers), so a sum takes one member per sharing
              -- team, kind by kind, since teammates share only some. After the
              -- predicate, since a filter may keep one teammate only. A maximum
              -- is the same either way.
              -- data/scenarios/team/cr-810-10a-mycosynth-fiend-counts-the-opposing-team-s-poison-once.json
              -- proves it.
              shared = case aggregation of
                Aggregation.Total quantity -> candidateCounters quantity
                Aggregation.Greatest _ -> []
                Aggregation.Members -> []
                Aggregation.Distinct _ -> []
                Aggregation.MostSharing _ -> []
                Aggregation.DistinctNames -> []
              onePerSharers kind = Foldable.foldl' (\chosen member -> if Foldable.any (\earlier -> Foldable.elem (fst member) (Game.counterSharers kind (fst earlier) gs)) chosen then chosen else chosen <> [member]) [] matching
              folded how members = aggregate quantityOf (Filter.evaluatedView context) how (fmap ((,) Nothing . snd) members)
          pure
            ( case shared of
                [] -> folded aggregation matching
                _ -> Foldable.sum (fmap (\(kind, quantity) -> folded (Aggregation.Total quantity) (onePerSharers kind)) shared)
            )
        -- CR 400.7j: the objects one of the surrounding announcement's slots
        -- names, wherever they wound up, so it follows a CR 614 redirect:
        -- Psychic Miasma's "if a land card is discarded this way" under Rest in
        -- Peace.
        --
        -- A card discarded unrevealed into a hidden zone is still discarded and
        -- only its characteristics are undefined (CR 701.9c), so a count asking
        -- nothing of them (countsWithoutCharacteristics) keeps it
        -- (data/scenarios'
        -- windfall-counts-the-cards-library-of-leng-put-on-top).
        --
        -- BoundReading.BeforeMove swaps each arrival for the id it departed as,
        -- which orLastKnown reads by CR 608.2h: Flood of Tears' "nontoken
        -- permanents you control" returned to a hand, whatever zone a CR 614
        -- redirect used instead (its 2019-07-12 ruling). A member no move
        -- arrived as is already its own departure. Parun.PlanechaseSpec's "CR
        -- 311.7 Grand Ossuary's chaos ..." proves the last-known read.
        Scope.OverBound reading slot ->
          let ids = boundRead gs reading (Set.toList (Map.findWithDefault Set.empty slot (Filter.slotObjects context)))
              kept = Maybe.mapMaybe (\oid -> if boundMember gs aggregation predicate oid then fmap ((,) (Just oid)) (keep predicate context (orLastKnown viewOf gs oid)) else Nothing) ids
           in pure (aggregate quantityOf (Filter.evaluatedView context) aggregation kept)
        -- CR 500.12: the record of the board and hands before this turn's untap
        -- step, narrowed by zone and holder as the zone arm narrows residents,
        -- a permanent's holder being who controlled it then
        -- (power-surge-counts-a-land-whose-owner-is-out-of-range). Its members
        -- are objectless, as InHistory's are: some have since left, and so have
        -- the owners of some.
        Scope.AsTurnBegan (InZone.MkInZone zone ref) -> do
          pids <- playersFor viewOf context gs (zoneHolder context ref)
          let holder record = if heldByController zone then LastKnown.controller record else LastKnown.owner record
              began record = LastKnown.zone record == zone && Foldable.elem (holder record) pids
              views = Map.elems (Map.mapWithKey (\oid record -> lastKnownView viewOf oid gs record) (Map.filter began (maybe Map.empty TurnOpening.objects (TurnRegisters.asTurnBegan (GameState.turn gs)))))
              kept = fmap ((,) Nothing) (Maybe.mapMaybe (keep predicate context . Just) views)
          pure (aggregate quantityOf (Filter.evaluatedView context) aggregation kept)
        -- CR 400.1: every zone, each player's copy of the per-player ones, each
        -- read as the zone arm reads it; the Filter says whose. Tangleweave
        -- Armor's "your commanders" wherever each is (CR 903.3e):
        -- data/scenarios/commander's cr-903-3e-tangleweave-armor-* prove it.
        Scope.Anywhere -> do
          pids <- playersFor viewOf context gs (PlayerRef.Relative PlayerRelation.AnyPlayer)
          let kept = Maybe.mapMaybe (\(oid, view) -> fmap ((,) (Just oid)) (keep predicate context view)) (Foldable.concatMap (\zone -> residents viewOf zone pids gs) [minBound .. maxBound])
          pure (aggregate quantityOf (Filter.evaluatedView context) aggregation kept)
        -- CR 401.2 / 404.1: each named library or graveyard, narrowed by
        -- POSITION before the Filter is asked -- the zone arm above answers "any
        -- matching card" instead. Order-insensitive like every Aggregation, so no
        -- APNAP walk. An empty library has no top card, so Vampire Nocturnus'
        -- "is black" counts nothing; nor does one whose new top card CR 401.5
        -- holds back (Game.atPosition).
        Scope.InPosition position (InZone.MkInZone zone ref) -> do
          pids <- playersFor viewOf context gs ref
          let ids = foldMap (\pid -> Game.atPosition position (Filter.source context) zone pid gs) pids
              kept = Maybe.mapMaybe (\oid -> fmap ((,) (Just oid)) (keep predicate context (viewOf oid))) ids
          pure (aggregate quantityOf (Filter.evaluatedView context) aggregation kept)

-- CR 400.1: the objects a count over one player's copy of a zone folds over,
-- each with its view, which narrowing by controller has already built. CR
-- 108.2b: a token awaiting CR 704.5d in a hand, library, graveyard or exile is
-- no card there (go-ninja-go-exiles-a-token-cosmogoyf-does-not-count).
--
-- CR 801.2: a permanent or a spell is in range when its controller is, so the
-- battlefield and the stack are narrowed by the projected controller rather
-- than by owner
-- (beast-of-burden-counts-a-creature-whose-owner-is-out-of-range).
residents :: ViewOf -> Zone.Zone -> [PlayerId.PlayerId] -> GameState.GameState -> [(ObjectId.ObjectId, Maybe Filter.View)]
residents viewOf zone pids gs =
  let viewed :: [ObjectId.ObjectId] -> [(ObjectId.ObjectId, Maybe Filter.View)]
      viewed = fmap (\oid -> (oid, viewOf oid))
      held (_, view) = Foldable.any (\pid -> Foldable.elem pid pids) (view >>= Filter.controller)
      cardZones = [Zone.Library, Zone.Graveyard, Zone.Hand, Zone.Exile]
   in if heldByController zone
        then filter held (viewed (Game.ownedMembers zone Nothing gs))
        else viewed (Foldable.concatMap (\pid -> if Foldable.elem zone cardZones then Game.cardsIn zone pid gs else Game.zoneMembers zone pid gs) pids)

-- CR 800.4i: what a player who has left the game had in this zone just before
-- leaving, each as its record shows it; Nothing for a player still in the game,
-- or where the context reads the board as it is (Filter.recallsDeparted).
-- docs/decisions/what-a-count-reads-of-a-player-who-has-left-the-game.md.
--
-- Unprinted: one specific player's devotion, party, or card at a library or
-- graveyard position (Scope.InPosition), each still read live.
departedHoldings :: ViewOf -> Filter.Context -> GameState.GameState -> Zone.Zone -> PlayerId.PlayerId -> Maybe (Map.Map ObjectId.ObjectId Filter.View)
departedHoldings viewOf context gs zone pid = do
  Monad.guard (Filter.recallsDeparted context)
  held <- Map.lookup pid (Snapshots.departedHoldings (GameState.snapshots gs))
  -- CR 108.2b, as `residents` has it.
  let inZone record = LastKnown.zone record == zone && (Foldable.notElem zone [Zone.Library, Zone.Graveyard, Zone.Hand, Zone.Exile] || Game.sourceIsCard (LastKnown.source record))
  pure (Map.mapWithKey (\oid record -> (lastKnownView viewOf oid gs record) {Filter.zone = Just zone}) (Map.filter inZone held))

-- CR 608.2h / 113.7a: what was attached to each departed host the filter
-- anchors its candidates to, seated on that host again: CR 704.5m has buried an
-- Aura and CR 704.5n unattached an Equipment by the time a trigger resolves.
-- Each attacher is read as it stood when the host left (snapshotOverLive): a
-- bestowed Aura has since become a creature (CR 702.103f). A host still on the
-- battlefield is read live, by the residents. The valduk-killed-in-response-*
-- scenarios prove it.
lastAttached :: ViewOf -> Filter.Context -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> Map.Map ObjectId.ObjectId Filter.View
lastAttached viewOf context gs predicate =
  let seated host snapshot = (snapshotOverLive viewOf gs snapshot) {Filter.attachedTo = Just (Recipient.ToObject host), Filter.zone = Just (ObjectSnapshot.zone snapshot)}
      attachers host = foldMap LastKnown.attached (Game.lastKnownOf host gs)
   in Map.unions (fmap (\host -> fmap (seated host) (attachers host)) (Set.toList (Filter.requiredHosts context predicate)))

-- CR 108.4 / 110.2: the zones whose objects have controllers, so whose copy of
-- the zone holds one is a question of control rather than of ownership.
heldByController :: Zone.Zone -> Bool
heldByController zone = Foldable.elem zone [Zone.Battlefield, Zone.Stack]

-- CR 608.2h: the ids a slot's members are read as: each as bound, or each
-- arrival swapped for the id it departed as. The swap ignores where a
-- replacement sent the arrival:
-- docs/decisions/whether-a-commander-redirected-from-the-hand-was-put-there.md.
--
-- CR 713.8e / 731.3: the cards of one melded or merged permanent departed as
-- one id, so BeforeMove reads that permanent once where AsBound reads each card
-- (the scenario declaration-in-stone-investigates-once-for-a-melded-creature).
boundRead :: GameState.GameState -> BoundReading.BoundReading -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
boundRead gs reading bound = case reading of
  BoundReading.AsBound -> bound
  BoundReading.BeforeMove -> ListUtils.nubOrd (fmap (\oid -> Maybe.fromMaybe oid (departedAs gs oid)) bound)

-- CR 400.7j / 701.9c: is this bound object one the fold asks the predicate of?
-- One a later part of the effect can find, or any at all where the count asks
-- nothing of characteristics: how many cards moved is known wherever they went
-- (CR 713.8e). Scope.OverBound's membership, shared with
-- Filter.HoldsBoundAtLeast's bake.
boundMember :: GameState.GameState -> Aggregation.Aggregation quantity -> Filter.Type.Filter keyword -> ObjectId.ObjectId -> Bool
boundMember gs aggregation predicate oid =
  countsWithoutCharacteristics aggregation predicate || findableAfterMove gs oid

-- CR 400.7j / CR 400.2: may a later part of the effect that moved this object
-- find it? Where it landed in a public zone, or was revealed on the way into a
-- hidden one: CR 701.9c undefines a discarded card's characteristics only when
-- it is not revealed. A milled card answers wherever it went, though nothing
-- takes it from a hidden zone (lostToHiddenZone):
-- docs/decisions/whether-a-milled-card-hidden-in-a-library-answers.md.
--
-- The reveal is read off the Moved entry that minted the incarnation the
-- binding holds (CR 701.20a). The Psychic Miasma scenarios in
-- data/scenarios/zone-change/ prove all three legs.
findableAfterMove :: GameState.GameState -> ObjectId.ObjectId -> Bool
findableAfterMove gs oid = case Game.lookupObject oid gs of
  -- The id is one that departed, the shape a slot bound before the move has:
  -- Hour of Glory's "if that creature was a God". Nothing is found here, so CR
  -- 400.7j has no say: CR 608.2h's last known information answers wherever it
  -- went, a hidden zone included (data/scenarios' Gravebane Zombie cases).
  --
  -- A discard's or mill's arrival that has moved again is still asked where it
  -- landed: no later move defines what CR 701.9c left undefined
  -- (seasoned-pyromancer-makes-nothing-for-cards-library-of-leng-hid). Asking
  -- wasDiscardedOrMilled first is a regression fence: no test binds another
  -- departure from a hidden zone.
  Nothing -> not (wasDiscardedOrMilled gs oid) || arrivedFindable gs oid
  Just _ -> arrivedFindable gs oid

-- CR 400.7j / 603.6 / 701.17c: is this a card a discard or a mill put in a
-- hidden zone, which nothing that names that card can find there, revealed on
-- its way or not? A card since looked at or revealed where it lies was found by
-- that instead (Impulse over the card Library of Leng put on top). The
-- mind-roots-* scenarios and
-- oko-shadowmoor-scion-cannot-take-a-milled-darksteel-colossus prove it.
lostToHiddenZone :: GameState.GameState -> ObjectId.ObjectId -> Bool
lostToHiddenZone gs oid =
  let looked event = case LoggedEvent.event event of
        GameEvent.Looked l -> Looked.card l == oid
        _ -> False
   in Foldable.any (Game.isHiddenZone . Object.zone) (Game.lookupObject oid gs)
        && wasDiscardedOrMilled gs oid
        && not (revealedInPlace gs oid || Foldable.any looked (Turn.eventsThisTurn gs))

-- CR 701.9a / 701.17a: did a discard or a mill put this incarnation where it
-- is? Event.discard and Event.millFrom record the ids their moves minted, which
-- are the ids their slots bind.
wasDiscardedOrMilled :: GameState.GameState -> ObjectId.ObjectId -> Bool
wasDiscardedOrMilled gs oid =
  let discarded event = case event of
        GameEvent.Discarded d -> Discarded.card d == oid
        _ -> False
   in wasMilled gs oid || Foldable.any (discarded . LoggedEvent.event) (Turn.eventsThisTurn gs)

-- CR 701.17a: did a mill this turn put this incarnation where it is, a graveyard
-- or wherever a replacement sent it?
wasMilled :: GameState.GameState -> ObjectId.ObjectId -> Bool
wasMilled gs oid =
  let milled event = case event of
        GameEvent.Milled m -> Foldable.elem oid (Milled.cards m)
        _ -> False
   in Foldable.any (milled . LoggedEvent.event) (Turn.eventsThisTurn gs)

-- CR 701.25a: did a surveil this turn put this incarnation where it is, a
-- graveyard or wherever a replacement sent it?
wasSurveilled :: GameState.GameState -> ObjectId.ObjectId -> Bool
wasSurveilled gs oid =
  let surveilled event = case event of
        GameEvent.Moved m -> Moved.removal m == Just Removal.Surveil && Foldable.elem oid (Moved.arrivals m)
        _ -> False
   in Foldable.any (surveilled . LoggedEvent.event) (Turn.eventsThisTurn gs)

-- CR 701.9c / 109.3: does this count ask nothing of its members' characteristics,
-- so that a member whose characteristics are undefined still answers it? A tally
-- of members narrowed by identity, ownership and being a token alone (CR 109.3:
-- none of them is a characteristic). Any other atom answers False, keeping CR
-- 400.7j's gate -- Psychic Miasma's "a land card" among them.
countsWithoutCharacteristics :: Aggregation.Aggregation quantity -> Filter.Type.Filter keyword -> Bool
countsWithoutCharacteristics aggregation predicate = case aggregation of
  Aggregation.Members -> identityOnly predicate
  _ -> False

-- CR 109.3: does this Filter ask nothing of a candidate's characteristics?
identityOnly :: Filter.Type.Filter keyword -> Bool
identityOnly f = case f of
  Filter.Type.And fs -> Foldable.all identityOnly fs
  Filter.Type.Or fs -> Foldable.all identityOnly fs
  Filter.Type.Not g -> identityOnly g
  Filter.Type.HeldByRecipient Holder.Owner -> True
  Filter.Type.HeldByBound Holder.Owner _ -> True
  Filter.Type.HeldByPlayer Holder.Owner _ -> True
  Filter.Type.HeldBy Holder.Owner _ -> True
  Filter.Type.IsBound _ -> True
  Filter.Type.IsObject _ -> True
  Filter.Type.IsSource -> True
  Filter.Type.IsToken -> True
  _ -> False

-- CR 701.9c: may this Filter be asked of a discarded card? One asking
-- a characteristic of a card put unrevealed into a hidden zone has no
-- answer, "nonland" no more than "land":
-- docs/decisions/whether-a-hidden-discard-is-a-nonland-card.md. The waste-not-gives-nothing-*,
-- waste-not-makes-a-zombie-* and archfiend-of-ifnir-triggers-* scenarios prove
-- it.
answersOf :: GameState.GameState -> Filter.Type.Filter keyword -> ObjectId.ObjectId -> Bool
answersOf gs predicate oid = identityOnly predicate || findableAfterMove gs oid

-- findableAfterMove's public-zone question about an id that is an ARRIVAL: the
-- zone it is in or, once it has moved on, the zone its last known information
-- says it left, which is where it had landed (CR 400.7). A milled card answers
-- in any zone: the scenario
-- old-rutstein-makes-an-insect-for-a-card-yawgmoths-testament-hid.
arrivedFindable :: GameState.GameState -> ObjectId.ObjectId -> Bool
arrivedFindable gs oid = case Game.liveOrLastKnown Object.zone LastKnown.zone oid gs of
  Nothing -> False
  Just zone -> not (Game.isHiddenZone zone) || wasMilled gs oid || revealedArriving gs oid || revealedInPlace gs oid

-- Was this incarnation revealed where it lies (CR 701.20a)? A reveal moves
-- nothing, so the slot binds the live id: Diviner's Lockbox's top card
-- (data/scenarios' diviners-lockbox cases).
revealedInPlace :: GameState.GameState -> ObjectId.ObjectId -> Bool
revealedInPlace gs oid =
  let revealed event = case LoggedEvent.event event of
        GameEvent.Revealed r -> Revealed.card r == oid
        _ -> False
   in Foldable.any revealed (Turn.eventsThisTurn gs)

-- Was the card revealed as it left the zone this incarnation arrived from (CR
-- 701.9c)? Off the Moved entry naming this id as its arrival; not any Revealed
-- entry naming the departed id: a reveal ends (CR 701.20a), so one another
-- spell made earlier in the turn says nothing of the move. The scenarios
-- cr-701-20a-a-land-duress-revealed-is-discarded-into-a-library-unrevealed and
-- cait-cage-brawler-grows-over-a-discard-duress-revealed-before-library-of-leng-hid-it
-- prove it.
revealedArriving :: GameState.GameState -> ObjectId.ObjectId -> Bool
revealedArriving gs oid =
  let revealed event = case LoggedEvent.event event of
        GameEvent.Moved m -> Moved.sightLeaving m == Sight.Revealed && Foldable.elem oid (Moved.arrivals m)
        _ -> False
   in Foldable.any revealed (Turn.eventsThisTurn gs)

-- CR 400.7: the id this incarnation had before the move that made it, off the
-- Moved entry naming it as an arrival; Nothing if no move this turn made it.
-- A resolving permanent spell's move is unlogged while it enters, so there the
-- spell it is becoming answers (CR 400.7d, Scratch.enteringSpells): Storm
-- Entity's "each other spell", which the scenario
-- storm-entity-does-not-count-its-own-cast proves.
departedAs :: GameState.GameState -> ObjectId.ObjectId -> Maybe ObjectId.ObjectId
departedAs gs oid =
  Foldable.asum
    [ fmap (ZoneChange.departed . Moved.change) (arrivingMove gs oid),
      Map.lookup oid (Scratch.enteringSpells (GameState.scratch gs))
    ]

-- The move this turn that made this incarnation (CR 400.7), off the log.
arrivingMove :: GameState.GameState -> ObjectId.ObjectId -> Maybe Moved.Moved
arrivingMove gs oid =
  let arrival event = case LoggedEvent.event event of
        GameEvent.Moved m | Foldable.elem oid (Moved.arrivals m) -> Just m
        _ -> Nothing
   in Maybe.listToMaybe (Maybe.mapMaybe arrival (Foldable.toList (Turn.eventsThisTurn gs)))

-- CR 109.1 / 120.1: the player candidate's view: Parun.Engine.Filter.playerView
-- with the fields a bare PlayerId cannot answer filled from the board. The
-- player half of what Parun.Engine.Projection.View.viewOfCharacteristics fills
-- for an object.
--
-- Here because Parun.Engine.Filter holds no game state and
-- Parun.Engine.Projection sits above this module, so this is the lowest module
-- both the fold and Parun.Engine.Target can see.
--
-- Filled rather than baked: "was dealt damage this turn" is asked of the
-- candidate itself, where bakePerspective rewrites atoms about a zone, a
-- binding or a comparison.
playerView :: GameState.GameState -> PlayerId.PlayerId -> Filter.View
playerView gs pid =
  (Filter.playerView pid)
    { Filter.dealtDamageThisTurn = damageThisTurn ((== Just pid) . Game.damagedPlayer) gs,
      Filter.dealtDamageBeforeThisTurn = damageBeforeThisTurn ((== Just pid) . Recipient.playerOf) gs,
      -- CR 119.3 / 608.2i: the same division for a life total. Damage reaches
      -- the log as its own life loss (CR 120.3a), so no damage read is needed.
      Filter.lostLifeThisTurn = Game.lifeChangedIn LifeDirection.Lost (Turn.eventsThisTurn gs) pid > 0,
      -- CR 508.3b: the same division, one record over -- a player IS one of that
      -- rule's three subjects, and Parun.Engine.Filter.playerView holds no combat
      -- record to read the answer from.
      Filter.declaredAttackedBy = declaredAttackedAs (AttackTarget.OfPlayer pid) gs,
      -- CR 506.2 / 608.2i: the declarations the player made as an attacking
      -- player, each creature's controller as it was declared (CR 805.10c).
      --
      -- Unprinted: a player who BLOCKED or enlisted this turn, so a player's
      -- block declarations and enlists are left out (Scryfall
      -- `o:/(player|opponent)s? who (blocked|attacked)/`, 2026-12-20, no
      -- "blocked" hit; `o:enlisted`, 2026-12-22, only Aradesh, the Founder's
      -- creature).
      Filter.declaredThisTurn = declaredWhere ((== pid) . AttackerDeclared.attackingPlayer) (const False) gs
    }

-- CR 109.1: does a player Filter match this player? The Scope.OverPlayers
-- fold's match, one candidate at a time, for a reference that narrows players
-- rather than counting them (ObjectRef.Players, Disorder), for
-- Filter.HeldByMatching's holder (Sheltering Prayers), and for a target slot's
-- player candidate (Parun.Engine.Target.admittedOnceGiven, Keeper of the
-- Beasts).
playerMatches :: ViewOf -> Filter.Context -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> PlayerId.PlayerId -> Bool
playerMatches viewOf context gs predicate pid =
  Filter.matches context (playerView gs pid) (bakePerspective viewOf context gs pid predicate)

-- CR 110.2 / 109.5: answer every perspective-reframing atom in a predicate
-- against one candidate player, rewriting each to a trivially true or false
-- predicate so the match stays Parun.Engine.Filter's pure fold, which holds no
-- game state. Filter.bakeBound's shape, with a board for its binding map.
--
-- The candidate is "you" for the inner count only: the outer context rides
-- through unchanged, so a nested atom reading the perspective still reads the
-- real one.
bakePerspective :: ViewOf -> Filter.Context -> GameState.GameState -> PlayerId.PlayerId -> Filter.Type.Filter Keyword.Type.Keyword -> Filter.Type.Filter Keyword.Type.Keyword
bakePerspective viewOf context gs candidate predicate =
  let recur = bakePerspective viewOf context gs candidate
   in case predicate of
        -- CR 110.2: the permanents the candidate controls, against the margin
        -- (marginHolds).
        Filter.Type.Controls margin inner -> truth (marginHolds context gs margin (controlledMatching viewOf context gs inner) candidate)
        -- CR 108.4 / 608.2h: is this candidate the player who controls the
        -- object the slot names? Read through the caller's view, so a caller
        -- that has already moved the object supplies a last-known-aware one.
        --
        -- False when the slot names no object or the view cannot describe it:
        -- an unanswerable atom admits no candidate.
        Filter.Type.IsControllerOfBound slot ->
          truth (Just candidate == (Filter.soleInSlot Filter.slotObjects slot context >>= viewOf >>= Filter.controller))
        -- CR 400.1 / 402.1 / 404.1: how big is this candidate's hand or
        -- graveyard?
        --
        -- Owner-sliced, which is right here where it is wrong for the
        -- battlefield (see #161): each player has their own hand and graveyard
        -- (CR 400.1, CR 404.1).
        --
        -- Each card is asked of as `viewOf` sees it; one it cannot describe
        -- counts for nobody, controlledMatching's posture.
        Filter.Type.CardsInZone zone margin inner -> truth (marginHolds context gs margin (cardsMatching viewOf context gs zone inner) candidate)
        -- CR 119.1: a life total, the board's for Controls' reason. Keeper of
        -- the Flame's scenarios prove it.
        Filter.Type.HasLife margin -> truth (marginHolds context gs margin (\pid -> maybe 0 Player.life (Map.lookup pid (GameState.players gs))) candidate)
        -- CR 109.5 reframed: the whole nest matched with the slot's one player
        -- as "you", the board atoms in it included (Oath of Mages' "more life
        -- than they do and is their opponent"). False where the slot names no
        -- one player, the vacuous posture above.
        Filter.Type.FromPerspective (FilterPerspective.OfBound slot) inner ->
          truth (maybe False (\you -> playerMatches viewOf context {Filter.perspective = Just you} gs inner candidate) (Filter.soleInSlot Filter.slotPlayers slot context))
        -- CR 108.3 / 108.4 / 701.9a: how many of the slot's objects does this
        -- candidate hold? A card leaves only its owner's hand, so a discard's
        -- arrivals owned by the candidate are the ones the candidate discarded.
        -- Read and gated by CR 400.7j as Scope.OverBound's members are
        -- (boundRead, boundMember). CR 109.4 leaves a card in a hand no
        -- controller, so a controller is read BeforeMove (CR 608.2h), proved by
        -- data/scenarios' faerie-slumber-party cases.
        Filter.Type.HoldsBoundAtLeast (HoldsBound.MkHoldsBound holder reading n slot inner) ->
          let held oid =
                boundMember gs Aggregation.Members inner oid
                  && maybe False (\view -> Filter.heldBy holder view == Just candidate && Filter.matches context view inner) (orLastKnown viewOf gs oid)
              bound = boundRead gs reading (Set.toList (Map.findWithDefault Set.empty slot (Filter.slotObjects context)))
           in truth (toInteger (Foldable.length (Prelude.filter held bound)) >= toInteger n)
        -- CR 303.4b / 301.5a: something the nested Filter admits is attached TO this
        -- PLAYER candidate. Baked here for CardsInZone's reason -- CR
        -- 109.3 keeps attachment off the characteristics, so this is a board
        -- question rather than one `viewOf` can answer -- and swept the same way
        -- Parun.Engine.Projection's attachedViews sweeps for an object: parun stores
        -- the attachment on the ATTACHED permanent, so there is nothing to index
        -- from this side.
        Filter.Type.HasAttached f ->
          truth (Foldable.any (\view -> Filter.matches context view f) (Maybe.mapMaybe viewOf (attachersOfPlayer gs candidate)))
        -- CR 106.12: a question about the turn's log rather than about the
        -- candidate's characteristics, so baked for CardsInZone's
        -- reason; tappedForManaThisTurn below answers it.
        Filter.Type.TappedForManaThisTurn f -> truth (tappedForManaThisTurn viewOf context gs f candidate)
        -- CR 508.6: is a creature the nest admits attacking this candidate NOW?
        -- The live record, for the unchanged context, so CR 508.4's creature put
        -- onto the battlefield attacking counts and one CR 506.4 removed does not.
        -- Pack Attack's scenarios prove both.
        Filter.Type.IsAttackedBy f ->
          truth (Foldable.any (\view -> Filter.matches context view f) (Maybe.mapMaybe viewOf (Players.attackersOf gs candidate)))
        -- Descended into through the connectives alone. Every nest describes
        -- some other object and never this player candidate, so baking one
        -- would bake a question about that object against a player who is not
        -- it.
        _ -> Identity.runIdentity (Children.filterChildren Children.leaves {Children.connective = Identity.Identity . recur} predicate)

-- CR 109.5 / 801.11: does the candidate's number, `numberOf`, clear the margin
-- -- outright, against the perspective player's (False when no perspective
-- frames the match, the vacuous posture every player-referencing atom takes),
-- or against each other player the perspective's range reaches?
marginHolds :: Filter.Context -> GameState.GameState -> ControlMargin.ControlMargin -> (PlayerId.PlayerId -> Integer) -> PlayerId.PlayerId -> Bool
marginHolds context gs margin numberOf candidate =
  let theirs = numberOf candidate
      yours = fmap numberOf (Filter.perspective context)
      others = Prelude.filter (/= candidate) (Players.table (Filter.perspective context) gs)
   in case margin of
        ControlMargin.AtLeast n -> theirs >= toInteger n
        ControlMargin.MoreThanYou n -> maybe False (\mine -> theirs >= mine + toInteger n) yours
        ControlMargin.FewerThanYou n -> maybe False (\mine -> theirs + toInteger n <= mine) yours
        ControlMargin.MoreThanEachOther n -> Foldable.all (\other -> theirs >= numberOf other + toInteger n) others

-- CR 400.1: how many cards in that player's own zone of this kind match the
-- filter, under the unchanged context (controlledMatching's posture). The
-- trivial filter asks nothing of a view, so every card counts. A departed
-- player's are the cards they had (departedHoldings).
cardsMatching :: ViewOf -> Filter.Context -> GameState.GameState -> Zone.Zone -> Filter.Type.Filter Keyword.Type.Keyword -> PlayerId.PlayerId -> Integer
cardsMatching viewOf context gs zone inner pid =
  let matching oid = case inner of
        Filter.Type.And [] -> True
        _ -> maybe False (\view -> Filter.matches context view inner) (viewOf oid)
   in case departedHoldings viewOf context gs zone pid of
        Just held -> toInteger (Map.size (Map.filter (\view -> Filter.owner view == Just pid && Filter.matches context view inner) held))
        Nothing -> toInteger (Foldable.length (Prelude.filter matching (Game.cardsIn zone pid gs)))

-- CR 106.12 / 106.12a: did this player tap for mana, earlier this turn, a
-- permanent the filter admits? Each GameEvent.TappedForMana is asked of the
-- permanent as its snapshot shows it (snapshotOverLive), so a land sacrificed
-- since still counts.
--
-- `player` is the tapper, not the permanent's controller, so a land tapped
-- under Piracy counts for Piracy's controller. Proved by the scenarios in
-- data/scenarios/desolation.
tappedForManaThisTurn :: ViewOf -> Filter.Context -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> PlayerId.PlayerId -> Bool
tappedForManaThisTurn viewOf context gs inner candidate =
  let admits tapped = TappedForMana.player tapped == candidate && Filter.matches context (snapshotOverLive viewOf gs (TappedForMana.snapshot tapped)) inner
   in Foldable.any admits (Maybe.mapMaybe (Game.tappedForManaOf . LoggedEvent.event) (Foldable.toList (Turn.eventsThisTurn gs)))

-- CR 608.2i: an object as a log entry's snapshot shows it (asSnapshotted), over
-- its view now or as it last was.
snapshotOverLive :: ViewOf -> GameState.GameState -> ObjectSnapshot.ObjectSnapshot -> Filter.View
snapshotOverLive viewOf gs snapshot =
  let -- The snapshot's own view where no object or record answers for the
      -- id: a fence, since a permanent that left files a record.
      alone = viewOfSnapshot (deployIn gs (ObjectSnapshot.zone snapshot)) (ObjectSnapshot.controller snapshot) (Just (ObjectSnapshot.owner snapshot)) False Map.empty (ObjectSnapshot.zone snapshot) (ObjectSnapshot.home snapshot) (ObjectSnapshot.lapsedGrants snapshot) (ObjectSnapshot.characteristics snapshot)
      live = Maybe.fromMaybe alone (orLastKnown viewOf gs (ObjectSnapshot.object snapshot))
   in asSnapshotted gs snapshot live

-- A baked answer as a Filter. `And []` is the trivial predicate by
-- Parun.Types.Filter's own note, so its negation is the trivially false one --
-- there is no Always atom to reach for and deliberately so.
truth :: Bool -> Filter.Type.Filter keyword
truth b = if b then Filter.Type.And [] else Filter.Type.Not (Filter.Type.And [])

-- CR 110.2: how many permanents that player controls match the filter.
--
-- Control is read off the projected view (CR 613) rather than off
-- Game.zoneMembers, which slices the shared battlefield by owner (see #161). An
-- object the caller's projection cannot describe counts for nobody.
--
-- The inner filter is matched under the caller's context, so its CR 109.5 "you"
-- is that context's perspective, not the candidate.
--
-- A departed player's are the permanents they had (departedHoldings).
controlledMatching :: ViewOf -> Filter.Context -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> PlayerId.PlayerId -> Integer
controlledMatching viewOf context gs inner pid =
  let matching oid = maybe False theirs (viewOf oid)
      theirs view = Filter.controller view == Just pid && Filter.matches context view inner
   in case departedHoldings viewOf context gs Zone.Battlefield pid of
        Just held -> toInteger (Map.size (Map.filter theirs held))
        Nothing -> toInteger (Foldable.length (Prelude.filter matching (Set.toList (GameState.battlefield gs))))

-- CR 303.4b / 301.5a: the permanents attached TO player `candidate` --
-- HasAttached's reverse of AttachedTo, and `bakePerspective`'s door onto the
-- board for it. Narrowed to the battlefield, as Parun.Engine.Projection's
-- attachedViews narrows for the object-side sweep.
attachersOfPlayer :: GameState.GameState -> PlayerId.PlayerId -> [ObjectId.ObjectId]
attachersOfPlayer gs candidate =
  filter
    (\attacher -> (Game.lookupObject attacher gs >>= Object.attachedTo >>= Recipient.playerOf) == Just candidate)
    (Set.toList (GameState.battlefield gs))

-- CR 608.2b: does this filter ask what a player holds of a slot naming nobody,
-- an illegal target's? The count is then unknown, not zero, as playersFor's
-- answer over such a slot is. A slot naming an object is no such slot: Goblin
-- Lyre's planeswalker has a controller to count for instead. Proved by the
-- scenarios superior-numbers-deals-no-damage-once-its-opponent-is-hexproof and
-- goblin-lyre-losing-the-flip-counts-a-targeted-planeswalkers-controllers-creatures.
namesNoHolder :: Filter.Context -> Filter.Type.Filter Keyword.Type.Keyword -> Bool
namesNoHolder context =
  let emptySlot name = Foldable.any Set.null (Map.lookup name (Filter.slotPlayers context)) && Map.notMember name (Filter.slotObjects context)
      asks predicate = case predicate of
        Filter.Type.HeldByBound _ name -> emptySlot name
        _ -> Monoid.getAny (Const.getConst (Children.filterChildren (Children.descending (Const.Const . Monoid.Any . asks)) predicate))
   in \predicate -> Foldable.any Set.null (Filter.slotPlayers context) && asks predicate

keep :: Filter.Type.Filter Keyword.Type.Keyword -> Filter.Context -> Maybe Filter.View -> Maybe Filter.View
keep predicate context mv = case mv of
  Nothing -> Nothing
  Just v -> if Filter.matches context v predicate then Just v else Nothing

-- CR 208.2a: Tarmogoyf counts card types, so Distinct is the size of the union,
-- not the length of the list.
--
-- An InHistory member has no object, only the view of a CR 608.2i snapshot, so
-- Greatest and Total hand the reader both.
--
-- `evaluated` is the view of the object the surrounding quantity is evaluated
-- against (Filter.evaluatedView), which CardTypesShared intersects with.
aggregate :: QuantityOf quantity -> Maybe Filter.View -> Aggregation.Aggregation quantity -> [(Maybe ObjectId.ObjectId, Filter.View)] -> Integer
aggregate quantityOf evaluated aggregation members =
  let memberValues quantity = fmap (\(identity, view) -> Maybe.fromMaybe 0 (quantityOf identity view quantity)) members
      largestGroup :: (Ord a) => (Filter.View -> Set.Set a) -> Integer
      largestGroup valuesOf =
        Foldable.foldl'
          max
          0
          ( Map.fromListWith
              (+)
              ( do
                  (_, view) <- members
                  value <- Set.toList (valuesOf view)
                  pure (value, 1 :: Integer)
              )
          )
   in case aggregation of
        Aggregation.Members -> toInteger (Foldable.length members)
        Aggregation.Distinct DistinctOf.CardTypes -> toInteger (Set.size (Set.unions (fmap (Filter.cardTypes . snd) members)))
        -- CR 205.2a: none where nothing is evaluated. The scenarios named for
        -- Cemetery Prowler prove it.
        Aggregation.Distinct DistinctOf.CardTypesShared -> toInteger (Set.size (Set.intersection (foldMap Filter.cardTypes evaluated) (Set.unions (fmap (Filter.cardTypes . snd) members))))
        -- CR 110.4: a kindred member's Kindred adds nothing.
        Aggregation.Distinct DistinctOf.PermanentTypes -> toInteger (Set.size (Set.filter Card.isPermanentType (Set.unions (fmap (Filter.cardTypes . snd) members))))
        -- CR 105.2c: a colorless member adds nothing.
        Aggregation.Distinct DistinctOf.Colors -> toInteger (Set.size (Set.unions (fmap (Filter.colors . snd) members)))
        -- CR 105.5: two members of one color pair count once.
        Aggregation.Distinct DistinctOf.ColorSets -> toInteger (Set.size (Set.fromList (fmap (Filter.colors . snd) members)))
        -- CR 305.6: a land's other subtypes (Gate, Desert, Urza's) add nothing, and a
        -- land with two basic land types (Tundra) adds both.
        Aggregation.Distinct DistinctOf.BasicLandTypes -> toInteger (Set.size (Set.filter Subtype.isBasicLandType (Set.unions (fmap (Filter.subtypes . snd) members))))
        -- CR 205.3i: a creature type on an animated land adds nothing.
        Aggregation.Distinct DistinctOf.NonbasicLandTypes -> toInteger (Set.size (Set.filter (\subtype -> Subtype.isLandType subtype && not (Subtype.isBasicLandType subtype)) (Set.unions (fmap (Filter.subtypes . snd) members))))
        -- CR 205.3m: a member's land or other subtypes add nothing.
        Aggregation.Distinct DistinctOf.CreatureTypes -> toInteger (Set.size (Set.filter Subtype.isCreatureType (Set.unions (fmap (Filter.subtypes . snd) members))))
        -- CR 202.3a: a member with no mana cost still has mana value 0.
        Aggregation.Distinct DistinctOf.ManaValues -> toInteger (Set.size (Set.fromList (Maybe.mapMaybe (Filter.manaValue . snd) members)))
        -- CR 202.1b: a member with no mana cost adds nothing; {0} is a cost.
        Aggregation.Distinct DistinctOf.ManaCosts -> toInteger (Set.size (Set.fromList (Maybe.mapMaybe (fmap Filter.manaCostKey . Filter.manaCost . snd) members)))
        Aggregation.Distinct DistinctOf.Powers -> toInteger (Set.size (Set.fromList (Maybe.mapMaybe (Filter.power . snd) members)))
        -- CR 205.3j: a member's creature or other subtypes add nothing.
        Aggregation.Distinct DistinctOf.PlaneswalkerTypes -> toInteger (Set.size (Set.filter Subtype.isPlaneswalkerType (Set.unions (fmap (Filter.subtypes . snd) members))))
        -- CR 122.1: a kind no member holds a counter of adds nothing.
        Aggregation.Distinct DistinctOf.CounterKinds -> toInteger (Set.size (Set.unions (fmap (Map.keysSet . Map.filter (> 0) . Filter.counters . snd) members)))
        -- CR 201.2b counts names, not members: a Room with both doors unlocked adds
        -- two (CR 709.5), a nameless one none.
        Aggregation.Distinct DistinctOf.Names -> toInteger (Set.size (Set.unions (fmap (Filter.names . snd) members)))
        -- The size of the largest group of members holding one value in common,
        -- not "pairwise sharing", which is not transitive (a Human Cleric, a
        -- Human Rogue and an Elf Rogue are no three sharing a type). A member
        -- joins a group per value (CR 205.2b, CR 105.2b, CR 702.73a); one with
        -- no value joins none, nor does a subtype outside the trait's family
        -- (CR 205.3i / 205.3m). 0 over an empty set.
        Aggregation.MostSharing trait -> largestGroup (Filter.traitValues trait)
        -- CR 201.2b: the largest group in which every member has a name and no two
        -- share one. Single-named members contribute one per distinct name; a
        -- member with several names is tried in and out of the group, since taking
        -- it spends all of them. Parun.ConditionSpec's The Necrobloom case proves the
        -- single-named count; the several-names branch is a regression fence, since
        -- no card in data/cards counts names over objects that can have two.
        Aggregation.DistinctNames ->
          let named = filter (not . Set.null) (fmap (Filter.names . snd) members)
              (single, multiple) = List.partition ((== 1) . Set.size) named
              best used rest = case rest of
                [] -> Set.size (Set.difference (Set.unions single) used)
                these : others ->
                  let without = best used others
                   in if Set.null (Set.intersection these used)
                        then max without (1 + best (Set.union these used) others)
                        else without
           in toInteger (best Set.empty multiple)
        -- CR 107.2: a member whose quantity cannot be determined counts 0, and
        -- so does the maximum over an EMPTY matched set (Arni Brokenbrow's and
        -- In Search of Greatness' rulings of 2021-02-05). A real negative
        -- maximum stays negative.
        -- data/scenarios/activate/arni-brokenbrow-boasts-alone-to-base-power-one.json
        -- is the proof of the empty set. data/scenarios/count's Rootha,
        -- Mastering the Moment proves the objectless member really is read off
        -- its snapshot.
        Aggregation.Greatest quantity -> case memberValues quantity of
          [] -> 0
          value : rest -> Foldable.foldl' max value rest
        -- CR 107.2: a member whose quantity cannot be determined adds 0; the empty sum
        -- is 0 too.
        Aggregation.Total quantity -> Foldable.sum (memberValues quantity)

-- CR 400.1: whose copy of the zone and, for Parun.Engine.ManaCount, whose mana
-- pool (CR 106.4). Nothing when the reference cannot be resolved: a relation
-- with no perspective, or a slot that names no player.
--
-- What is this position's own is how it reads a slot (slotPlayers below, and
-- Filter.soleInSlot) and a controller or owner, off the caller's view since CR
-- 613.1b makes control a layer-2 question.
--
-- data/scenarios/count's "CR 800.4a a player who has conceded is not one of
-- alice's opponents" proves the departed seat stays out. Through Scope.InZone a
-- departed seat named outright reads departedHoldings.
playersFor :: ViewOf -> Filter.Context -> GameState.GameState -> PlayerRef.PlayerRef -> Maybe [PlayerId.PlayerId]
playersFor viewOf context gs =
  Players.named
    Players.MkReads
      { Players.perspective = Filter.perspective context,
        Players.bound = Maybe.isJust (Filter.source context),
        Players.slotPlayers = slotPlayers context gs,
        Players.slotObject = \x -> Filter.soleInSlot Filter.slotObjects x context,
        Players.slotObjects = \slot -> fmap Set.toList (Map.lookup slot (Filter.slotObjects context)),
        Players.controllerOf = viewOf >=> Filter.controller,
        Players.ownerOf = viewOf >=> Filter.owner,
        Players.viewOf = viewOf,
        Players.acquisitionOf = \x -> readerAcquisition context x gs,
        Players.roster = Players.table (Filter.perspective context) gs,
        Players.reaches = const True,
        Players.sourceObject = Filter.source context
      }
    gs

-- | CR 607.5: the acquisition whose choices a reader framed by `context` reads
-- off `oid` -- the one its reader came with (Filter.sourceAcquisition) where
-- `oid` is its source, else the one `oid` has now. Menacing Ogre's trigger,
-- resolving after a copy effect changed the Ogre's, still reads the numbers
-- chosen for it:
-- data/scenarios/menacing-ogre-copied-before-its-trigger-resolves-still-gets-its-counters.json.
readerAcquisition :: Filter.Context -> ObjectId.ObjectId -> GameState.GameState -> Acquisition.Acquisition
readerAcquisition context oid gs = case Filter.sourceAcquisition context of
  Just acquisition | Filter.source context == Just oid -> acquisition
  _ -> Game.acquisitionOf oid gs

-- CR 901.12c: whose zone a Count's "your" names -- every member of the
-- planar team for a planar ability in a Two-Headed Giant game
-- (Filter.youIsTeam), so Academy at Tolaria West's "if you have no cards in
-- hand" asks the team's hands.
zoneHolder :: Filter.Context -> PlayerRef.PlayerRef -> PlayerRef.PlayerRef
zoneHolder context ref = case ref of
  PlayerRef.Relative relation | Filter.youIsTeam context -> PlayerRef.Relative (PlayerRelation.asPlanarTeam relation)
  _ -> ref

-- | CR 801.11: the player whose range of influence bounds what an ability read
-- in `context` sees: its controller, which is Filter.ranger where the
-- perspective is somebody else (a cast ban's caster,
-- PlayerEffect.castBanContext). Nothing, for no bound, for a planar source (CR
-- 801.18) and for a context naming no player.
reachOf :: Filter.Context -> GameState.GameState -> Maybe PlayerId.PlayerId
reachOf context gs = do
  you <- Filter.ranger context Applicative.<|> Filter.perspective context
  maybe (Just you) (\source -> Plane.rangePerspective source you gs) (Filter.source context)

-- CR 800.4i: playersFor for a tally of what happened to players, judged over
-- every seat that began the game: a player who lost life and then left still
-- lost it (Skewer the Critics' ruling, 2024-01-12).
--
-- CR 801.11 still hides a seat outside the reader's range, and a seat emptied
-- this turn is judged by where it stood (Game.wasInRangeOf); CR 801.18 lifts
-- the cut for a planar source.
-- docs/decisions/which-range-a-tally-of-what-happened-reads-through.md.
historyPlayersFor :: ViewOf -> Filter.Context -> GameState.GameState -> PlayerRef.PlayerRef -> Maybe [PlayerId.PlayerId]
historyPlayersFor viewOf context gs =
  let reach = reachOf context gs
   in Players.named
        Players.MkReads
          { Players.perspective = Filter.perspective context,
            Players.bound = Maybe.isJust (Filter.source context),
            Players.slotPlayers = slotPlayers context gs,
            Players.slotObject = \x -> Filter.soleInSlot Filter.slotObjects x context,
            Players.slotObjects = \slot -> fmap Set.toList (Map.lookup slot (Filter.slotObjects context)),
            Players.controllerOf = viewOf >=> Filter.controller,
            Players.ownerOf = viewOf >=> Filter.owner,
            Players.viewOf = viewOf,
            Players.acquisitionOf = \x -> readerAcquisition context x gs,
            Players.roster = filter (\pid -> Foldable.all (\you -> Game.wasInRangeOf you pid gs) reach) (GameState.seating gs),
            Players.reaches = const True,
            Players.sourceObject = Filter.source context
          }
        gs

-- CR 102.1: the players a TurnScope.PlayersTurn reference names, which is
-- playersFor over withSourceSlot -- a step trigger is matched before its
-- bindings exist, and Soul Bleed's "enchanted creature's controller" reads the
-- host of the Aura through that slot. Turn.turnScopeAdmits takes this as its
-- reader.
scopePlayers :: ViewOf -> Filter.Context -> GameState.GameState -> PlayerRef.PlayerRef -> Maybe [PlayerId.PlayerId]
scopePlayers viewOf context = playersFor viewOf (withSourceSlot context)

-- CR 113.7: `context` with the source slot naming its source where nothing
-- bound it already, for a reader no announcement stands behind, a static
-- ability's above all. The scenarios
-- disturbing-conversion-shrinks-the-enchanted-creature-by-its-controller-s-graveyard
-- and predators-gambit-* prove two statics.
withSourceSlot :: Filter.Context -> Filter.Context
withSourceSlot context = case Filter.source context of
  Nothing -> context
  Just source -> context {Filter.slotObjects = Map.insertWith (\_ bound -> bound) Binding.triggerSource (Set.singleton source) (Filter.slotObjects context)}

-- CR 601.2c: the players one slot names at this position, or Nothing where no
-- slot of that name is bound, which every arm above reads as "unanswerable"
-- rather than as an empty fold.
--
-- The context's slots come first, being the only read that answers for an
-- ability: CR 113.7 makes Filter.source its source permanent, while its targets
-- and bindings are stamped on the ability object on the stack (see #1783).
-- Ebony Owl Netsuke's intervening "if" proves it (Parun.CountSpec). The
-- source's own bindings are the fallback, for a static ability's projection and
-- for a spell, whose source is its stack object.
--
-- A floating replacement's condition never takes the fallback for a slot its
-- row captured: framedBySlots keys Parun.Types.ActiveReplacement.slots here.
slotPlayers :: Filter.Context -> GameState.GameState -> SlotName.SlotName -> Maybe [PlayerId.PlayerId]
slotPlayers context gs name = case Map.lookup name (Filter.slotPlayers context) of
  Just pids -> Just (Set.toList pids)
  Nothing -> do
    src <- Filter.source context
    obj <- Game.lookupObject src gs
    recipients <- Map.lookup name (Binding.targetsOf (Object.bindings obj))
    Just (Maybe.mapMaybe Recipient.playerOf (Set.toList recipients))

-- | CR 601.2i: every spell any player cast this turn, as it became cast (CR
-- 608.2i), in the order cast, so one since countered or still on the stack
-- counts alike.
--
-- Its colors are those the announcement fixed (CR 601.2b, 719.3b), per Mana
-- Maze's ruling (2004-10-04): a cost that sacrificed Painter's Servant leaves
-- it its chosen color
-- (data/scenarios/mana-maze-reads-a-spells-colors-as-announced.json), and a
-- prototyped spell has its prototype's
-- (data/scenarios/mana-maze-reads-a-prototyped-spells-colours-from-its-prototype-cost.json).
--
-- CR 801.11: only casts by a player within the ability's reach (historyViews).
-- data/scenarios/cr-801-11-mana-maze-sees-only-spells-cast-within-range-of-influence*
-- prove it for a cast ban, and
-- range-of-influence/cr-801-11-a-stolen-twinning-glass-* for an ability whose
-- source changed controllers (CR 113.8).
castViewsThisTurn :: ViewOf -> Filter.Context -> GameState.GameState -> Seq.Seq Filter.View
castViewsThisTurn viewOf context gs =
  let castView event = case event of
        GameEvent.SpellCast cast -> (\view -> view {Filter.colors = SpellWasCast.announcedColors cast}) <$> historyViews viewOf context gs (EventShape.SpellCast CastWindow.ThisTurn) [event]
        _ -> []
   in Seq.fromList (Foldable.concatMap (castView . LoggedEvent.event) (Turn.eventsThisTurn gs))

-- | CR 608.2i: the views of these past events the shape admits, less those CR
-- 801.11 hides from an ability read in `context` (reachOf), a player who left
-- this turn judged by their seat (Game.wasInRangeOf).
--
-- An event is seen where the object it happened to is in range, by its
-- controller as it happened, or its owner where it had none (CR 108.4a,
-- 801.2d). Damage counted by its recipient is seen by the recipient's seat,
-- whoever dealt it:
-- docs/decisions/which-range-a-tally-of-what-happened-reads-through.md.
--
-- The scenarios range-of-influence/cr-801-11-* prove it.
historyViews :: ViewOf -> Filter.Context -> GameState.GameState -> EventShape.EventShape Keyword.Type.Keyword -> [GameEvent.GameEvent] -> [Filter.View]
historyViews viewOf context gs shape =
  let reach = reachOf context gs
      holders event view = case (shape, event) of
        (EventShape.SourceDealtDamage dealt, GameEvent.DamageDealt damage)
          | not (Set.null (SourceDealtDamage.recipients dealt)) -> [Game.damagedPlayer event, DamageEvent.recipientController damage]
        _ -> [Filter.controller view Applicative.<|> Filter.owner view, Filter.protector view]
      seen event = do
        view <- snapshotView viewOf context gs shape event
        Monad.guard (Foldable.all (\you -> Game.anyInRangeBy Game.wasInRangeOf (holders event view) you gs) reach)
        Just view
   in Maybe.mapMaybe seen

-- CR 608.2i: the view of a past event, built from the snapshot the event
-- recorded rather than from any object that may no longer exist.
--
-- A move reads what the snapshot does not record off CR 608.2h's record filed
-- under the id it left behind (lastKnownView), the view a trigger takes of the
-- same departure. A cast has no such record: CR 601.2a makes the caster its
-- controller, and what is not a characteristic is vacuously empty over it.
--
-- `viewOf` reads the card that arrived, a new object (CR 400.7), and the
-- permanents attached to a departed one. Injected because
-- Parun.Engine.Projection imports this module. `context` is the count's own,
-- which a damage recipient is judged in (CR 109.5's "you").
snapshotView :: ViewOf -> Filter.Context -> GameState.GameState -> EventShape.EventShape Keyword.Type.Keyword -> GameEvent.GameEvent -> Maybe Filter.View
snapshotView viewOf context gs shape event = case event of
  GameEvent.Moved (Moved.MkMoved zc snapshot _ _ _ _ seenArriving causer removal arrivedAs _ putter _ _) -> case shape of
    EventShape.MovedBetween (MovedBetween.MkMovedBetween from to) ->
      if ZoneChange.from zc == from && ZoneChange.to zc == to then Just (departedView viewOf gs zc snapshot) else Nothing
    -- CR 603.6c: to another zone, so Event.recordMintedArrival's same-zone
    -- arrival of a token or conjured card is not a departure, nor CR 400.8's
    -- re-exiled card (Game.leftOrigin).
    EventShape.MovedFrom from ->
      if ZoneChange.from zc == from && Game.leftOrigin zc then Just (departedView viewOf gs zc snapshot) else Nothing
    -- CR 713.8e's second half, whose unit is the card: this event announces the
    -- move's leading arrival (Parun.Engine.Event.Core.changeZoneWithCause), and
    -- each arrival after it is counted by the CardArrived arm below.
    --
    -- CR 608.2i: the arrival as it entered, off Moved.arrived (the scenario
    -- iron-man-master-of-machines-draws-nothing-for-a-land-made-an-artifact-after-it-entered).
    -- Where the event recorded none, the arrival as it is or last was, under
    -- the controller it entered under. Either way over that view, which keeps a
    -- token that ceased (CR 111.7) a token.
    --
    -- Face down as it entered, too: one since turned face up still entered face
    -- down, and one since turned face down did not (Oblivious Bookworm). And
    -- put there by the player the event names (Holder.Putter).
    EventShape.CardArrivedIn arrival ->
      if arrivalMatches arrival zc
        then
          let current = Maybe.fromMaybe (departedView viewOf gs zc snapshot) (orLastKnown viewOf gs (ZoneChange.object zc))
              entered = maybe (asArrived gs (ZoneChange.object zc) current) (\arrived -> asSnapshotted gs arrived current) arrivedAs
           in Just entered {Filter.faceDown = ZoneChange.to zc == Zone.Battlefield && not seenArriving, Filter.putter = putter}
        else Nothing
    EventShape.SpellCast _ -> Nothing
    EventShape.AttackerDeclared _ -> Nothing
    EventShape.CountersMoved -> Nothing
    EventShape.Sacrificed -> Nothing
    EventShape.TappedToPay -> Nothing
    EventShape.TurnedFaceUp -> Nothing
    EventShape.SourceDealtDamage {} -> Nothing
    EventShape.PermanentDealtDamage -> Nothing
    EventShape.Countered {} -> Nothing
    -- CR 701.8a / 609.1: a destruction a spell or ability made, judged by its
    -- controller as the effect was applied; a CR 704.5g/h destruction has no
    -- cause and counts under no relation. The permanent as it last existed, so
    -- "under your control" is its controller as it was destroyed.
    EventShape.Destroyed relation ->
      if removal == Just Removal.Destruction && Foldable.any (PlayerRelation.holdsFor (Game.teams gs) relation (Filter.perspective context) . Just . Cause.controller) causer
        then Just (departedView viewOf gs zc snapshot)
        else Nothing
  -- CR 120.1 / 608.2i: the source as it dealt the damage, off the event's
  -- deal-time riders, so a creature that has since died or changed hands still
  -- counts under the player who controlled it then (Excess's ruling,
  -- 2022-04-29). damageRecipient drops an event of 0 (CR 120.8).
  GameEvent.DamageDealt dealt -> case shape of
    EventShape.SourceDealtDamage (SourceDealtDamage.MkSourceDealtDamage kind recipients) ->
      let admitted to = Set.null recipients || Foldable.any (damagedIs to) recipients
          -- CR 120.1: Parun.Engine.Event.Match's damagedIs, read off the log. A
          -- relation is read off the damaged player alone, never the roster, so
          -- a player who has since left was still dealt the damage; a permanent
          -- is seen as it was dealt it (dealtToView), with the damage dealt to
          -- it at Binding.eventAmount and IsTarget framed as there.
          damagedIs to recipient = case recipient of
            DamageRecipient.Player ref -> case (ref, Recipient.playerOf to, Filter.perspective context) of
              (_, Nothing, _) -> False
              (PlayerRef.Relative relation, Just damaged, Just you) -> PlayerRelation.holds (Game.teams gs) relation you damaged
              (_, Just damaged, _) -> maybe False (Foldable.elem damaged) (playersFor viewOf context gs ref)
            DamageRecipient.Permanent cardType qualifier ->
              let dealtContext = Filter.dealtTargetsContext (DamageEvent.dealtByTargets dealt) context {Filter.boundAmounts = Map.insert Binding.eventAmount (toInteger (DamageEvent.amount dealt)) (Filter.boundAmounts context)}
                  admits view = Set.member cardType (Filter.cardTypes view) && Filter.matches dealtContext view qualifier
               in Foldable.any (admits . withDealtToughness dealt . dealtToView dealt) (Game.damagedObject event >>= orLastKnown viewOf gs)
       in if Foldable.all (== DamageEvent.kind dealt) kind && Foldable.any admitted (Game.damageRecipient event)
            then Just (Filter.dealtByView dealt)
            else Nothing
    -- CR 120.3 / 608.2i: the permanent as it is or last was, seen as it was
    -- dealt the damage (dealtToView). damagedObject drops an event of 0 (CR 120.8).
    EventShape.PermanentDealtDamage -> fmap (dealtToView dealt) (Game.damagedObject event >>= orLastKnown viewOf gs)
    EventShape.MovedBetween {} -> Nothing
    EventShape.MovedFrom {} -> Nothing
    EventShape.CardArrivedIn {} -> Nothing
    EventShape.SpellCast _ -> Nothing
    EventShape.AttackerDeclared _ -> Nothing
    EventShape.CountersMoved -> Nothing
    EventShape.Sacrificed -> Nothing
    EventShape.TappedToPay -> Nothing
    EventShape.TurnedFaceUp -> Nothing
    EventShape.Countered {} -> Nothing
    EventShape.Destroyed _ -> Nothing
  -- CR 615.13's record names two ids, a recipient and an amount, and snapshots no
  -- characteristics, so there is nothing for a Filter to look at.
  GameEvent.DamagePrevented {} -> Nothing
  GameEvent.Regenerated {} -> Nothing
  GameEvent.StepBegan {} -> Nothing
  -- CR 601.2i's cast, read from the snapshot the event took as the spell became
  -- cast rather than off the stack: by the time a look-back count folds the log
  -- that spell has usually resolved or been countered, so the live object is
  -- gone. TriggerCondition.SpellCast is the other reader and does read it live,
  -- which it can -- CR 601.2i's trigger is checked while the spell is still
  -- there. The CHARACTERISTICS, that is: Game.ownerWithLastKnown reads the live object
  -- for the one field a snapshot cannot carry, wherever there still is one.
  GameEvent.SpellCast (SpellWasCast.MkSpellWasCast caster spell snapshot _ from pile _ paid lapsed _ _ _ spent faceDown) ->
    let -- CR 113.6 / 604.2: on the stack. A regression fence: nothing in
        -- data/cards/ asks a cast whether it had an activated ability.
        --
        -- What else the snapshot records no answer to is the event's to supply:
        -- where it was cast from (CR 601.2a), the costs announced for it (CR
        -- 601.2b), the mana spent on it (CR 601.2h) and whether it was cast face
        -- down (CR 708.4). The scenarios
        -- data/scenarios/spider-man-2099-deals-damage-after-a-land-played-from-the-graveyard.json,
        -- vine-gecko-discounts-only-the-first-kicked-spell-each-turn.json,
        -- rain-of-riches-gives-only-the-first-treasure-paid-spell-each-turn-cascade.json
        -- and kadena-discounts-only-the-first-face-down-creature-spell-each-turn.json
        -- prove each.
        castView = (Filter.spending spent (viewOfSnapshot False (Just caster) (Game.ownerWithLastKnown spell gs) False Map.empty Zone.Stack Zone.Battlefield lapsed snapshot)) {Filter.castFrom = Just (Game.castOrigin from), Filter.castFromPileOf = pile, Filter.paidCosts = paid, Filter.faceDown = faceDown, Filter.isCard = maybe False Game.sourceIsCard (Game.sourceOfWithLastKnown spell gs), Filter.doubleFaced = maybe False Card.isDoubleFaced (Game.cardOfWithLastKnown spell gs), Filter.identity = Just spell}
     in case shape of
          -- CR 601.2a: the caster the event recorded is the view's controller.
          -- The view is of the stack object the cast made, so
          -- Filter.BecameSource can tell the spell that resolved into its
          -- source (Alania, Divergent Storm's "other than Alania"). CR 111.1 /
          -- 111.7: nothing on the stack to be cast was ever a token.
          --
          -- Unprinted: a count of past casts by the counters each had as a
          -- spell, which only Skullbriar, the Walking Grave and Me, the
          -- Immortal bring to the stack (CR 122.2). The view records none.
          --
          -- CR 108.3's owner comes from Game.ownerWithLastKnown and is not
          -- `caster` again: Dire Fleet Daredevil casts a card its owner never
          -- touched (Parun.CountSpec).
          EventShape.SpellCast _ -> Just castView
          EventShape.MovedBetween {} -> Nothing
          EventShape.MovedFrom {} -> Nothing
          -- CR 601.2a moves a card to the STACK, so a cast IS a card arriving there --
          -- but the Moved event the same cast emits is what says so, and answering here
          -- too would count one cast twice.
          EventShape.CardArrivedIn {} -> Nothing
          EventShape.AttackerDeclared _ -> Nothing
          EventShape.CountersMoved -> Nothing
          EventShape.Sacrificed -> Nothing
          EventShape.TappedToPay -> Nothing
          EventShape.TurnedFaceUp -> Nothing
          EventShape.SourceDealtDamage {} -> Nothing
          EventShape.PermanentDealtDamage -> Nothing
          EventShape.Countered {} -> Nothing
          EventShape.Destroyed _ -> Nothing
  GameEvent.BecameMonarch _ -> Nothing
  GameEvent.TookInitiative _ -> Nothing
  GameEvent.MulliganDeclared _ -> Nothing
  GameEvent.PickedToChooseStarter _ -> Nothing
  GameEvent.StartingPlayerDetermined _ -> Nothing
  -- CR 702.29c's cycling records no characteristics snapshot -- the Moved event
  -- the same discard emits is what carries one -- so there is nothing here for
  -- an EventShape to match against.
  GameEvent.Discarded {} -> Nothing
  GameEvent.Drew {} -> Nothing
  GameEvent.KeptDrawUnrevealed {} -> Nothing
  -- A reveal DOES carry a characteristics snapshot, as the two arms above do,
  -- and is still Nothing here: no EventShape names revealing. This becomes a
  -- real view the day one does (#162).
  GameEvent.Revealed {} -> Nothing
  -- A look (CR 701.20e) likewise: no EventShape names looking.
  GameEvent.Looked {} -> Nothing
  GameEvent.Voted {} -> Nothing
  GameEvent.VoteFinished {} -> Nothing
  GameEvent.ChoseSecretly {} -> Nothing
  GameEvent.Announced {} -> Nothing
  GameEvent.ChoiceRevealed {} -> Nothing
  -- CR 508.1a / 608.2i: the attacker as it was declared, off the event's
  -- snapshot (the scenario
  -- avengers-assemble-draws-at-the-end-step-after-a-hero-attacked-and-stopped-being-one),
  -- controlled by the player who declared it, and attacking the player CR
  -- 508.1b announced, none for a planeswalker or a battle (Ramses, Assassin
  -- Lord's ruling of 2022-09-09; the ramses-assassin-lord-* scenarios).
  --
  -- Unprinted: a look-back asking its member IsAttacking,
  -- IsAttackingPlaneswalker or IsAttackingBattle, which would read the live
  -- combat; Parun.FilterPositionLintSpec's "CR 508.1b no card asks an attack
  -- look-back what its member is attacking but a player" keeps it out of card
  -- data.
  GameEvent.AttackerDeclared declared -> case shape of
    EventShape.AttackerDeclared _ ->
      fmap
        ( \view ->
            (asSnapshotted gs (AttackerDeclared.snapshot declared) view)
              { Filter.controller = Just (AttackerDeclared.attackingPlayer declared),
                Filter.attackingPlayer = case AttackerDeclared.target declared of
                  AttackTarget.OfPlayer pid -> Just pid
                  AttackTarget.OfPlaneswalker _ -> Nothing
                  AttackTarget.OfBattle _ -> Nothing
              }
        )
        (orLastKnown viewOf gs (AttackerDeclared.attacker declared))
    EventShape.MovedBetween {} -> Nothing
    EventShape.MovedFrom {} -> Nothing
    EventShape.CardArrivedIn {} -> Nothing
    EventShape.SpellCast _ -> Nothing
    EventShape.CountersMoved -> Nothing
    EventShape.Sacrificed -> Nothing
    EventShape.TappedToPay -> Nothing
    EventShape.TurnedFaceUp -> Nothing
    EventShape.SourceDealtDamage {} -> Nothing
    EventShape.PermanentDealtDamage -> Nothing
    EventShape.Countered {} -> Nothing
    EventShape.Destroyed _ -> Nothing
  GameEvent.BecameBlocking {} -> Nothing
  GameEvent.BlocksDeclared {} -> Nothing
  GameEvent.AttackerBlocked {} -> Nothing
  GameEvent.AttackerUnblocked _ -> Nothing
  -- CR 701.6a / 608.2h: the countered spell as it last existed, off the
  -- record its zone change files under its id, under EventShape.Countered
  -- alone; the Moved event beside this one answers the zone shapes.
  -- data/scenarios/summoning-trap proves it.
  GameEvent.SpellCountered _ -> counteredView viewOf context gs shape event
  -- Unprinted: a look-back over countered abilities (Scryfall `o:"was
  -- countered"`, 2026-12-08, Summoning Trap alone); Parun.EffectLintSpec's
  -- "no card writes a look-back over countered abilities" keeps it out of
  -- card data.
  GameEvent.AbilityCountered _ -> Nothing
  GameEvent.HalfUnlocked {} -> Nothing
  -- CR 708.7 / 608.2i: the permanent as it is or last was, controlled by the
  -- player who turned it, whom Parun.Types.TurnedFaceUp records: CR 608.2c's
  -- controller of Break Open turns an opponent's permanent, and "you turned"
  -- asks for the turner. The event snapshots no characteristics.
  GameEvent.TurnedFaceUp turned -> case shape of
    EventShape.TurnedFaceUp ->
      fmap
        (\view -> view {Filter.controller = Just (TurnedFaceUp.player turned)})
        (orLastKnown viewOf gs (TurnedFaceUp.object turned))
    EventShape.MovedBetween {} -> Nothing
    EventShape.MovedFrom {} -> Nothing
    EventShape.CardArrivedIn {} -> Nothing
    EventShape.SpellCast _ -> Nothing
    EventShape.AttackerDeclared _ -> Nothing
    EventShape.CountersMoved -> Nothing
    EventShape.Sacrificed -> Nothing
    EventShape.TappedToPay -> Nothing
    EventShape.SourceDealtDamage {} -> Nothing
    EventShape.PermanentDealtDamage -> Nothing
    EventShape.Countered {} -> Nothing
    EventShape.Destroyed _ -> Nothing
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
  -- CR 701.21a / 608.2h: the permanent as it last existed on the battlefield,
  -- the view TriggerCondition.PermanentSacrificed takes of the same event
  -- (Parun.Engine.Event.Match). Its controller there is the player who
  -- sacrificed it, CR 701.21a letting no one else.
  GameEvent.PermanentSacrificed sacrificed -> case shape of
    EventShape.Sacrificed -> orLastKnown viewOf gs (PermanentWasSacrificed.permanent sacrificed)
    EventShape.MovedBetween {} -> Nothing
    EventShape.MovedFrom {} -> Nothing
    EventShape.CardArrivedIn {} -> Nothing
    EventShape.SpellCast _ -> Nothing
    EventShape.AttackerDeclared _ -> Nothing
    EventShape.CountersMoved -> Nothing
    EventShape.TappedToPay -> Nothing
    EventShape.TurnedFaceUp -> Nothing
    EventShape.SourceDealtDamage {} -> Nothing
    EventShape.PermanentDealtDamage -> Nothing
    EventShape.Countered {} -> Nothing
    EventShape.Destroyed _ -> Nothing
  GameEvent.AbilityTriggered {} -> Nothing
  GameEvent.AbilityActivated _ -> Nothing
  GameEvent.LifeLost {} -> Nothing
  GameEvent.LifeGained {} -> Nothing
  -- CR 122.6 / 608.2i: the object as the counters landed, off the event's
  -- snapshot (the scenario
  -- lasting-tarfire-counts-a-creature-its-counter-killed). This one placement
  -- stands in for the object's whole turn of moves, so
  -- Filter.CountersMovedThisTurn answers for this putter and kind alone (the
  -- scenario
  -- iridescent-hornbeetle-counts-each-counter-you-put-on-your-creatures).
  --
  -- Only a placement on the battlefield, an entering object's included, is
  -- "counters put on an object" (the scenario
  -- lasting-tarfire-stays-silent-after-time-counters-put-on-a-suspended-creature-card).
  -- Asked of the snapshot, since a last-known view holds no zone.
  GameEvent.CountersPut placed -> case shape of
    EventShape.CountersMoved
      | ObjectSnapshot.zone (CountersPlaced.snapshot placed) == Zone.Battlefield ->
          fmap
            (\view -> (asSnapshotted gs (CountersPlaced.snapshot placed) view) {Filter.countersMovedThisTurn = Map.singleton (Right (CountersPlaced.putter placed), CountersPlaced.kind placed) (Natural.Extra.minusSaturating (CountersPlaced.after placed) (CountersPlaced.before placed))})
            (orLastKnown viewOf gs (CountersPlaced.object placed))
      | otherwise -> Nothing
    EventShape.MovedBetween {} -> Nothing
    EventShape.MovedFrom {} -> Nothing
    EventShape.CardArrivedIn {} -> Nothing
    EventShape.SpellCast _ -> Nothing
    EventShape.AttackerDeclared _ -> Nothing
    EventShape.Sacrificed -> Nothing
    EventShape.TappedToPay -> Nothing
    EventShape.TurnedFaceUp -> Nothing
    EventShape.SourceDealtDamage {} -> Nothing
    EventShape.PermanentDealtDamage -> Nothing
    EventShape.Countered {} -> Nothing
    EventShape.Destroyed _ -> Nothing
  -- CR 122.1's counters on a player name no object.
  GameEvent.PlayerCountersPut {} -> Nothing
  GameEvent.PlayerCountersRemoved {} -> Nothing
  -- CR 122 / 608.2i: the placement's arm above run backwards -- the object as
  -- the counters left, under the controller it had then (the scenario
  -- churning-reservoir-stays-inactive-after-an-opponent-s-oil-counter-is-removed-even-once-stolen).
  -- Only from a permanent, as Churning Reservoir's "removed from a permanent"
  -- says (CR 110.1); no scenario observes that half, no printed card putting
  -- an oil counter on a card off the battlefield (Scryfall `o:"oil counter"
  -- o:exile`, 2026-11-19).
  GameEvent.CountersRemoved change -> case shape of
    EventShape.CountersMoved
      | ObjectSnapshot.zone (CounterChange.snapshot change) == Zone.Battlefield ->
          fmap
            (\view -> (asSnapshotted gs (CounterChange.snapshot change) view) {Filter.countersMovedThisTurn = Map.singleton (Left (CounterChange.remover change), CounterChange.kind change) (Natural.Extra.minusSaturating (CounterChange.before change) (CounterChange.after change))})
            (orLastKnown viewOf gs (CounterChange.object change))
      | otherwise -> Nothing
    EventShape.MovedBetween {} -> Nothing
    EventShape.MovedFrom {} -> Nothing
    EventShape.CardArrivedIn {} -> Nothing
    EventShape.SpellCast _ -> Nothing
    EventShape.AttackerDeclared _ -> Nothing
    EventShape.Sacrificed -> Nothing
    EventShape.TappedToPay -> Nothing
    EventShape.TurnedFaceUp -> Nothing
    EventShape.SourceDealtDamage {} -> Nothing
    EventShape.PermanentDealtDamage -> Nothing
    EventShape.Countered {} -> Nothing
    EventShape.Destroyed _ -> Nothing
  -- A control change names two players and one object by id, snapshots no
  -- characteristics, and no EventShape names it.
  GameEvent.ControlChanged {} -> Nothing
  GameEvent.VentureMarkerEntered {} -> Nothing
  -- CR 601.2c's targeting names two objects by id and snapshots no
  -- characteristics, so no EventShape names it either.
  GameEvent.BecameTarget {} -> Nothing
  GameEvent.BecameAttached {} -> Nothing
  GameEvent.BecameUnattached {} -> Nothing
  -- CR 701.17a names its cards by id and snapshots no characteristics.
  GameEvent.Milled {} -> Nothing
  -- CR 603.6c's other road off the battlefield, and CR 730.4a's out of any
  -- main-game zone: this event answers MovedFrom the zone it records and nothing
  -- else, read off the CR 608.2h record filed under its id, where it left that
  -- zone (Game.leftItsZone).
  GameEvent.LeftTheGame l@(LeftTheGame.MkLeftTheGame oid from _ _) -> case shape of
    EventShape.MovedFrom zone | zone == from, Game.leftItsZone l -> fmap (lastKnownView viewOf oid gs) (Map.lookup oid (Snapshots.lastKnown (GameState.snapshots gs)))
    _ -> Nothing
  GameEvent.PlayerActed _ -> Nothing
  GameEvent.CountedAct _ -> Nothing
  -- CR 702.26b: read by CR 903.9a alone.
  GameEvent.ArrivedUnseen _ -> Nothing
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
  -- CR 601.2h / 608.2i: the permanent as it was tapped, off the event's
  -- snapshot, so an Assassin that has since died or stopped being one still
  -- crewed the Vehicle (the adrestia-draws-* scenarios), with this one payment
  -- as its turn's.
  GameEvent.TappedToPay paid -> case shape of
    EventShape.TappedToPay ->
      fmap
        (\view -> (maybe id (asSnapshotted gs) (TappedToPay.snapshot paid) view) {Filter.tappedToPayThisTurn = Set.singleton (TappedToPay.source paid, TappedToPay.keyword paid)})
        (orLastKnown viewOf gs (TappedToPay.permanent paid))
    EventShape.MovedBetween {} -> Nothing
    EventShape.MovedFrom {} -> Nothing
    EventShape.CardArrivedIn {} -> Nothing
    EventShape.SpellCast _ -> Nothing
    EventShape.AttackerDeclared _ -> Nothing
    EventShape.CountersMoved -> Nothing
    EventShape.Sacrificed -> Nothing
    EventShape.TurnedFaceUp -> Nothing
    EventShape.SourceDealtDamage {} -> Nothing
    EventShape.PermanentDealtDamage -> Nothing
    EventShape.Countered {} -> Nothing
    EventShape.Destroyed _ -> Nothing
  GameEvent.BecameUntapped _ -> Nothing
  GameEvent.TappedForMana _ -> Nothing
  GameEvent.ManaAdded _ -> Nothing
  GameEvent.ManaAbilityResolved _ -> Nothing
  GameEvent.CoinFlipped {} -> Nothing
  GameEvent.SpellCopied _ -> Nothing
  GameEvent.AbilityPutOntoStack _ -> Nothing
  GameEvent.StickerPut _ -> Nothing
  GameEvent.ActivatedAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityFinished _ -> Nothing
  -- CR 713.8e's second half: every arrival after the leading one. Read under
  -- the card shape alone: under MovedBetween, Khabal Ghoul's "each creature
  -- that died this turn" would see a melded creature three times.
  --
  -- Matched on this event's own destination and not the move's: CR 903.9c
  -- splits a melded commander's component off to the command zone
  -- (data/scenarios/meld/'s CR 903.9c cases).
  GameEvent.CardArrived zc -> case shape of
    -- CR 713.8e: the arrived card, since the record filed under the departed id
    -- would give each component the melded permanent's characteristics.
    --
    -- The departed record is the fallback for an arrival with no object to
    -- read, a token that ceased to exist (CR 111.7). Nothing where neither
    -- answers.
    --
    -- Parun.CountSpec's Raphael group proves the reading, and
    -- data/scenarios/meld/'s CR 713.8e Case of the Gorgon's Kiss case its
    -- melded half.
    EventShape.CardArrivedIn arrival ->
      if arrivalMatches arrival zc
        then
          let viewed = case orLastKnown viewOf gs (ZoneChange.object zc) of
                Just view -> Just view
                Nothing -> fmap (lastKnownView viewOf (ZoneChange.departed zc) gs) (Map.lookup (ZoneChange.departed zc) (Snapshots.lastKnown (GameState.snapshots gs)))
           in fmap (\view -> view {Filter.putter = Game.putterOf (ZoneChange.object zc) gs}) viewed
        else Nothing
    EventShape.MovedBetween {} -> Nothing
    EventShape.MovedFrom {} -> Nothing
    EventShape.SpellCast _ -> Nothing
    EventShape.AttackerDeclared _ -> Nothing
    EventShape.CountersMoved -> Nothing
    EventShape.Sacrificed -> Nothing
    EventShape.TappedToPay -> Nothing
    EventShape.TurnedFaceUp -> Nothing
    EventShape.SourceDealtDamage {} -> Nothing
    EventShape.PermanentDealtDamage -> Nothing
    EventShape.Countered {} -> Nothing
    EventShape.Destroyed _ -> Nothing

-- CR 701.6a: snapshotView's countered-spell arm, the spell as it last existed
-- where `countering` admits the event.
counteredView :: ViewOf -> Filter.Context -> GameState.GameState -> EventShape.EventShape Keyword.Type.Keyword -> GameEvent.GameEvent -> Maybe Filter.View
counteredView viewOf context gs shape event = case shape of
  EventShape.Countered trigger -> countering (Game.teams gs) (Filter.perspective context) trigger event >>= orLastKnown viewOf gs . Countering.countered
  EventShape.MovedBetween {} -> Nothing
  EventShape.MovedFrom {} -> Nothing
  EventShape.CardArrivedIn {} -> Nothing
  EventShape.SpellCast _ -> Nothing
  EventShape.AttackerDeclared _ -> Nothing
  EventShape.CountersMoved -> Nothing
  EventShape.Sacrificed -> Nothing
  EventShape.TappedToPay -> Nothing
  EventShape.TurnedFaceUp -> Nothing
  EventShape.SourceDealtDamage {} -> Nothing
  EventShape.PermanentDealtDamage -> Nothing
  EventShape.Destroyed _ -> Nothing

-- | CR 701.6a: the countering this event records, where it is of the kind
-- `trigger` names, by a spell or ability a player it relates to `you`
-- controlled as it countered, of a spell cast by one it relates to `you` (CR
-- 603.10e). The one judge of a Parun.Types.CounteringTrigger, for
-- TriggerCondition.Countered and EventShape.Countered alike.
countering :: Teams.Teams -> Maybe PlayerId.PlayerId -> CounteringTrigger.CounteringTrigger -> GameEvent.GameEvent -> Maybe Countering.Countering
countering teams you (CounteringTrigger.MkCounteringTrigger kind counterer caster) event =
  let admitted c
        | PlayerRelation.holdsFor teams counterer you (Just (Countering.controller c)) && PlayerRelation.holdsFor teams caster you (Countering.caster c) = Just c
        | otherwise = Nothing
   in case (kind, event) of
        (CounteredKind.Spell, GameEvent.SpellCountered c) -> admitted c
        (CounteredKind.Ability, GameEvent.AbilityCountered c) -> admitted c
        _ -> Nothing

-- CR 120.3 / 608.2i: a damaged permanent as it was dealt this damage, over
-- `view`, its view as it is or last was: the damageable card types and the
-- controller the event stamped (Rith, Liberated Primeval's "an opponent
-- controlled"), and this one event as its turn's damage, so
-- Filter.DealtDamageThisTurn asks about it alone.
dealtToView :: DamageEvent.DamageEvent -> Filter.View -> Filter.View
dealtToView ev view =
  view
    { Filter.cardTypes = Set.union (DamageEvent.recipientCardTypes ev) (Set.difference (Filter.cardTypes view) damageableCardTypes),
      Filter.controller = DamageEvent.recipientController ev,
      Filter.dealtDamageThisTurn = [ev],
      Filter.dealtDamageBeforeThisTurn = []
    }

-- CR 120.4b: a damaged creature with the toughness it had as it was dealt this
-- damage, before wither's or infect's counters (CR 120.4c):
-- docs/decisions/when-a-damage-trigger-reads-the-damaged-creatures-toughness.md.
withDealtToughness :: DamageEvent.DamageEvent -> Filter.View -> Filter.View
withDealtToughness ev view = view {Filter.toughness = Foldable.asum [DamageEvent.recipientToughness ev, Filter.toughness view]}

-- CR 120.1a: the card types a permanent can be dealt damage as.
damageableCardTypes :: Set.Set CardType.CardType
damageableCardTypes = Set.fromList [CardType.Battle, CardType.Creature, CardType.Planeswalker]

-- Does a fold over this shape count each object once, however many of its
-- events matched? CR 510.2's double striker connects twice and is one creature
-- (Excess's "for each creature"), and one source dealing damage three times
-- is one of Case of the Burning Masks' sources. A creature attacking in two of a
-- turn's combats (CR 508.1a) is one creature attacked with, Windbrisk Heights's
-- ruling of 2007-10-01, and one tapped to pay twice is one permanent, which no
-- card observes. Every other shape's unit is the event.
oncePerObject :: EventShape.EventShape keyword -> Bool
oncePerObject shape = case shape of
  EventShape.SourceDealtDamage {} -> True
  EventShape.PermanentDealtDamage -> True
  EventShape.MovedBetween {} -> False
  EventShape.MovedFrom {} -> False
  EventShape.CardArrivedIn {} -> False
  EventShape.SpellCast _ -> False
  EventShape.AttackerDeclared _ -> True
  EventShape.CountersMoved -> False
  EventShape.Sacrificed -> False
  EventShape.TappedToPay -> True
  EventShape.TurnedFaceUp -> False
  EventShape.Countered {} -> False
  EventShape.Destroyed _ -> False

-- CR 110.2 / 608.2i: an arrival under the controller it entered under, so
-- "entered the battlefield under your control this turn" still counts one
-- since taken (Iron Man, Master of Machines): the `before` of its first
-- control change, else the view's own controller. A move to any zone but the
-- battlefield mints an id no change can name.
asArrived :: GameState.GameState -> ObjectId.ObjectId -> Filter.View -> Filter.View
asArrived gs oid view = view {Filter.controller = Game.firstControllerThisTurn oid (Filter.controller view) gs}

-- CR 713.8e's destination, narrowed by the origins the shape excludes; an empty
-- exclusion is "from anywhere".
--
-- Read off the arrival's own zone change rather than the move's, which CR
-- 903.9c makes different for a melded commander (Parun.MeldSpec).
arrivalMatches :: CardArrivedIn.CardArrivedIn -> ZoneChange.ZoneChange -> Bool
arrivalMatches arrival zc =
  ZoneChange.to zc == CardArrivedIn.to arrival
    && Set.notMember (ZoneChange.from zc) (CardArrivedIn.excluding arrival)

-- CR 608.2h: the moving object as the record filed under the DEPARTED id shows
-- it, with the event's own `snapshot` for its characteristics; a parameter
-- because a CardArrived event stamps none.
--
-- No record only where nothing departed (Event.recordMintedArrival's same-zone
-- arrival), and the bare snapshot answers there.
departedView :: ViewOf -> GameState.GameState -> ZoneChange.ZoneChange -> PC.ProjectedCharacteristics -> Filter.View
departedView viewOf gs zc snapshot = case Map.lookup (ZoneChange.departed zc) (Snapshots.lastKnown (GameState.snapshots gs)) of
  Just lastKnown -> lastKnownView viewOf (ZoneChange.departed zc) gs lastKnown {LastKnown.characteristics = snapshot}
  Nothing -> (viewOfSnapshot (deployIn gs (ZoneChange.from zc)) Nothing Nothing (Game.isToken (ZoneChange.object zc) gs) Map.empty (ZoneChange.from zc) Zone.Battlefield Set.empty snapshot) {Filter.isCard = Game.isCardObject (ZoneChange.object zc) gs, Filter.doubleFaced = Game.isDoubleFacedCard (ZoneChange.object zc) gs}

-- CR 113.7a / 608.2h: `live`'s view of an object that exists, else the view of
-- the record filed under its id once it has left (lastKnownView), else Nothing.
--
-- Game.liveOrLastKnown decides which rather than `live`'s Nothing, because
-- Projection.fullView answers Just a blank view for an id naming nothing, and a
-- blank view is not a token.
orLastKnown :: ViewOf -> GameState.GameState -> ViewOf
orLastKnown live gs oid = Monad.join (Game.liveOrLastKnown (const (live oid)) (Just . lastKnownView live oid gs) oid gs)

-- CR 113.7a / 608.2h: orLastKnown with a departed object's view placed in the
-- zone its record says it last existed in, so IsInZone can ask where it was:
-- Kaya, Spirits' Justice's "creatures you control and/or creature cards in
-- your graveyard", through Filter.BeforeMove.
orLastZoned :: ViewOf -> GameState.GameState -> ViewOf
orLastZoned live gs oid = fmap (lastZoned gs oid) (orLastKnown live gs oid)

-- CR 113.7a / 608.2h: a departed object's view placed in the zone its record
-- says it last existed in, which lastKnownView leaves Nothing; the view
-- unchanged while the object exists.
lastZoned :: GameState.GameState -> ObjectId.ObjectId -> Filter.View -> Filter.View
lastZoned gs oid view = case Game.lastKnownOf oid gs of
  Just lastKnown -> view {Filter.zone = Just (LastKnown.zone lastKnown)}
  Nothing -> view

-- CR 115.9b: the view of each of these targets, live or off a departed
-- object's record, less a target no longer in the zone it was in or no longer
-- in the game: that rule ignores it and refuses its last known information.
-- `peers` may answer an id naming nothing with a blank view, so the object map
-- decides. data/scenarios/ink-treader-nephilim-copies-nothing-once-both-it-and-the-spell-are-gone.json
-- proves that.
targetViewsOf :: ViewOf -> GameState.GameState -> Set.Set Recipient.Recipient -> Map.Map Recipient.Recipient Filter.View
targetViewsOf peers gs targets =
  let present r = maybe True (\oid -> Map.member oid (GameState.objects gs)) (Recipient.objectOf r)
   in Map.fromList (Maybe.mapMaybe (\r -> fmap ((,) r) (viewOfRecipient peers gs r)) (Set.toList (Set.filter present targets)))

-- The view one recipient answers, splitting CR 115.1's two kinds of target: a
-- player is playerView's candidate, and an object one `peers` answers for.
-- Nothing for CR 406.4's pile, which is neither and which CR 601.2c never
-- leaves on a stack object anyway. Nothing too for a player no longer in the
-- game (CR 115.9b, 800.4a).
viewOfRecipient :: ViewOf -> GameState.GameState -> Recipient.Recipient -> Maybe Filter.View
viewOfRecipient peers gs r = case Recipient.playerOf r of
  Just pid
    | Foldable.elem pid (Game.stillPlaying gs) -> Just (playerView gs pid)
    | otherwise -> Nothing
  Nothing -> Recipient.objectOf r >>= peers

-- CR 608.2h: an object that has ceased, as its record shows it: the one view of
-- a LastKnown, shared by triggers and look-back counts, so the two agree (CR
-- 608.2i;
-- data/scenarios/count/cr-608-2i-an-attacking-giant-that-died-is-counted-as-attacking).
--
-- The record's characteristics through viewOfSnapshot, and over them what the
-- record keeps beside them, being no characteristic (CR 109.3). PROTECTOR is
-- unproved: no card asks. attackingBattle and `blockStatus` answer Nothing.
--
-- `oid` is the id it had, so the turn's log still answers what it did while it
-- existed and IsSource still knows it. `peers` reads the record's attachments,
-- at the caller's depth.
--
-- The activated abilities are the snapshot's less those whose CR 604.2 grant
-- did not function in the zone it left, given its CR 113.6p home
-- (LastKnown.home), or whose clause had lapsed (LastKnown.lapsedGrants).
-- Parun.VanguardSpec's departed Synthetic Steward Avatar proves the home; the
-- zone half is otherwise a regression fence, since no card asks it of an object
-- that left anywhere but the battlefield.
--
-- Every other object field is the snapshot's blank, a zone among them.
lastKnownView :: ViewOf -> ObjectId.ObjectId -> GameState.GameState -> LastKnown.LastKnown -> Filter.View
lastKnownView peers oid gs lastKnown =
  let deploy = deployIn gs (LastKnown.zone lastKnown)
   in ( viewOfSnapshot
          deploy
          (Just (LastKnown.controller lastKnown))
          (Just (LastKnown.owner lastKnown))
          (Game.sourceIsToken (LastKnown.source lastKnown))
          (LastKnown.counters lastKnown)
          (LastKnown.zone lastKnown)
          (LastKnown.home lastKnown)
          (LastKnown.lapsedGrants lastKnown)
          (LastKnown.characteristics lastKnown)
      )
        { Filter.identity = Just oid,
          -- CR 115.1 / 608.2h: a spell's targets as it left the stack. The
          -- scenarios ink-treader-nephilim-still-copies-a-spell-countered-in-response
          -- and orvar-the-all-form-copies-the-last-target-of-a-redirected-spell-then-countered
          -- prove both; the count is a fence, no card asking it of a departed spell.
          Filter.targets = Set.unions (Map.elems (LastKnown.targets lastKnown)),
          Filter.targetViews = targetViewsOf peers gs (Set.unions (Map.elems (LastKnown.targets lastKnown))),
          Filter.targetCount = Foldable.sum (fmap Natural.Extra.length (Map.elems (LastKnown.targets lastKnown))),
          Filter.isCard = Game.sourceIsCard (LastKnown.source lastKnown),
          Filter.doubleFaced = maybe False Card.isDoubleFaced (Game.cardOfSource gs (Just (LastKnown.source lastKnown))),
          Filter.tapped = LastKnown.tapped lastKnown,
          Filter.faceDown = LastKnown.faceDown lastKnown,
          -- CR 608.2h: the designations it had as it left, and their values.
          -- Agency Coroner's and Hydra Broodmaster's scenarios prove them.
          -- ringBearerFor keeps the snapshot's Nothing: CR 701.54e's Ring-bearer
          -- is on the battlefield.
          Filter.designations = LastKnown.designations lastKnown,
          Filter.designationValues = LastKnown.designationValues lastKnown,
          -- CR 701.15b / 608.2h: goaded as it left, by either carrier. Baeloth
          -- Barrityl, Entertainer's scenarios prove it.
          Filter.goaded = not (Set.null (PC.goadedBy (LastKnown.characteristics lastKnown))) || not (Set.null (LastKnown.goadedBy lastKnown)),
          -- CR 903.3 / 608.2h: a commander as it left. My Champion Stands
          -- Supreme's scenarios prove it.
          Filter.commander = LastKnown.commander lastKnown,
          Filter.attacking = LastKnown.attacking lastKnown,
          -- CR 506.5 / 506.6 / 608.2h: alone as it left.
          Filter.attackingAlone = LastKnown.attackingAlone lastKnown,
          -- CR 508.1b: what it was attacking as it left (Mangara, the Diplomat's
          -- ruling), and that planeswalker's controller as it left, which
          -- docs/decisions/the-seat-of-a-departed-attackers-planeswalker.md
          -- settles: Combat.removedDefending, since CR 506.4 ends the attack on
          -- any change from that seat. It lasts the combat, as this read's one
          -- asker does.
          Filter.attackingPlayer = case LastKnown.attackTarget lastKnown of
            Just (AttackTarget.OfPlayer pid) -> Just pid
            _ -> Nothing,
          Filter.attackingPlaneswalker = case LastKnown.attackTarget lastKnown of
            Just (AttackTarget.OfPlaneswalker pw) -> fmap ((,) pw) (Map.lookup oid (Combat.removedDefending (TurnRegisters.combat (GameState.turn gs))))
            _ -> Nothing,
          Filter.blocking = Maybe.isJust (LastKnown.blocking lastKnown),
          Filter.blockingAlone = LastKnown.blockingAlone lastKnown,
          -- CR 603.10a: the attackers it was blocking as it left, which CR
          -- 506.4 has since cleared from the live record. Baneclaw Marauder's
          -- scenarios prove it. `blockers` keeps the snapshot's empty set: no
          -- card asks a departed attacker which creatures blocked it.
          Filter.blocked = Maybe.fromMaybe Set.empty (LastKnown.blocking lastKnown),
          -- CR 608.2h: its band as it left, which CR 702.22f has since narrowed.
          Filter.bandmates = LastKnown.bandmates lastKnown,
          Filter.blockedViews = Maybe.mapMaybe peers (Set.toList (Maybe.fromMaybe Set.empty (LastKnown.blocking lastKnown))),
          -- CR 310.9e / 608.2h: who protected it as it left.
          Filter.protector = LastKnown.protector lastKnown,
          Filter.exiledBy = Nothing,
          Filter.putter = Nothing,
          Filter.paidCosts = LastKnown.paidCosts lastKnown,
          Filter.castUsing = LastKnown.castUsing lastKnown,
          -- CR 601.2a / 608.2h: `castFromPileOf` and `castBy` keep the snapshot's
          -- Nothing, no card asking them of a departed object.
          Filter.castFrom = LastKnown.castFrom lastKnown,
          Filter.enteredUsing = LastKnown.enteredUsing lastKnown,
          -- CR 601.2h / 608.2h: what was spent to cast it, as it left -- a
          -- countered spell's still counts (Muse Seeker's ruling).
          Filter.manaSpentTagColors = Filter.spentTagColors (LastKnown.manaSpent lastKnown),
          Filter.manaSpent = LastKnown.manaSpent lastKnown,
          Filter.manaSpentOnX = Maybe.fromMaybe (Mana.MkMana []) (LastKnown.manaSpentOnX lastKnown),
          -- CR 608.2h: the stickers it had as it left, read off their sheets as
          -- the live view reads them. _____ Balls of Fire destroyed in response
          -- (Parun.StickerSpec) is the proof.
          Filter.stickers = Game.stickerContents (LastKnown.stickers lastKnown) gs,
          -- CR 719.3d: the copiable record or the object's own, viewOfCharacteristics'
          -- disjunction. A regression fence: no card asks it of a departed object.
          Filter.prototyped = PC.prototyped (LastKnown.characteristics lastKnown) || LastKnown.prototyped lastKnown,
          Filter.declaredThisTurn = declaredThisTurn oid gs,
          Filter.blocksThisTurn = blocksThisTurn peers oid gs,
          Filter.attackedInOwnLastTurns = Game.attackedInOwnLastTurns oid gs,
          Filter.couldAttackThisTurn = couldAttackThisTurn oid gs,
          Filter.declaredAttackerThisCombat = declaredAttackerThisCombat oid gs,
          Filter.declaredAttackedBy = declaredAttackedBy oid gs,
          Filter.declaredBlockerThisCombat = declaredBlockerThisCombat oid gs,
          -- CR 506.7: what was required of it as attackers were declared, which
          -- leaving the battlefield since cannot undo.
          Filter.hadToAttackThisCombat = hadToAttackThisCombat oid gs,
          Filter.leftLibraryThisTurn = leftLibraryThisTurn oid gs,
          Filter.dealtDamageThisTurn = dealtDamageThisTurn oid gs,
          Filter.dealtDamageBeforeThisTurn = dealtDamageBeforeThisTurn oid gs,
          -- CR 119.3: only a player loses life.
          Filter.lostLifeThisTurn = False,
          Filter.activatedThisTurn = activatedThisTurn oid gs,
          Filter.actedThisTurn = actedThisTurn oid gs,
          Filter.arrivalThisTurn = Game.arrivalThisTurn oid gs,
          Filter.arrivalSinceOwnLastTurn = Game.arrivalSinceOwnLastTurn oid gs,
          Filter.arrivalThisCombat = Game.arrivalThisCombat oid gs,
          Filter.enteredUnderThisTurn = Game.enteredUnderThisTurn oid (Just (LastKnown.controller lastKnown)) gs,
          Filter.discardedThisTurn = Game.discardedThisTurn Nothing oid gs,
          -- Zoned as Projection.View.viewOfCharacteristics' is. A regression
          -- fence: no card asks it of an arrival that has left again.
          Filter.beforeMoveView = departedAs gs oid >>= orLastZoned peers gs,
          Filter.actedOnThisTurn = actedOnThisTurn oid gs,
          -- CR 601.2i: a countered spell keeps its place in the turn's casts.
          Filter.castOrdinal = Game.castOrdinalOf oid gs,
          Filter.convokedThisTurn = convokedThisTurn oid gs,
          Filter.tappedToPayThisTurn = tappedToPayThisTurn oid gs,
          Filter.countersMovedThisTurn = countersMovedThisTurn oid gs,
          Filter.dealtDamageTo = dealtDamageTo oid gs,
          Filter.dealtDamageEarlier = dealtDamageEarlier oid gs,
          -- CR 603.10a: what was attached to it as it left, which the next CR
          -- 704.5m/n pass clears from the live board before triggers are placed,
          -- each as it stood then (snapshotOverLive), so a bestowed Aura still
          -- is one (CR 702.103f; the cr-603-10a-hateful-eidolon-* scenarios),
          -- and each seated on this host, so CR 700.9's Host controller compares
          -- against it. Costume Closet's scenario proves both.
          Filter.attachedViews =
            fmap
              (\snapshot -> (snapshotOverLive peers gs snapshot) {Filter.attachedToView = Just (lastKnownView peers oid gs lastKnown)})
              (Map.elems (LastKnown.attached lastKnown)),
          -- CR 303.4b: the host as it left, the live builder's Object.attachedTo.
          Filter.attachedTo = LastKnown.host lastKnown
        }

-- CR 608.2i: did this object attack, enlist, block or become blocked this turn?
-- From the turn's event log, which CR 511.3 does not clear. Only a declaration
-- counts (CR 508.3a, CR 509.3a), not a creature put onto the battlefield
-- attacking or blocking; becoming blocked is any road onto the status
-- (Game.wasBlockedThisTurn). An attack answers its CR 508.1b announcement's
-- kind, its CR 506.2 defending player and its attacking player (CR 805.10a) as
-- declared (War Historian's ruling of 2023-04-14). Each role rides beside its
-- narrowest window (`windowedEventsThisTurn`).
declaredThisTurn :: ObjectId.ObjectId -> GameState.GameState -> Set.Set (AttackWindow.AttackWindow, DeclaredRole.DeclaredRole PlayerId.PlayerId Void.Void)
declaredThisTurn oid = declaredWhere ((== oid) . AttackerDeclared.attacker) (== oid)

-- `declaredThisTurn`'s roles for the declarations the two predicates admit:
-- an attack by its record, a block by its blocker, an enlist by its enlister
-- (CR 702.154c), a becoming blocked by its attacker (CR 509.1h).
declaredWhere :: (AttackerDeclared.AttackerDeclared -> Bool) -> (ObjectId.ObjectId -> Bool) -> GameState.GameState -> Set.Set (AttackWindow.AttackWindow, DeclaredRole.DeclaredRole PlayerId.PlayerId Void.Void)
declaredWhere attack creature gs =
  let rolesOf event = case event of
        GameEvent.AttackerDeclared declared
          | attack declared -> DeclaredRole.Attacked <$> [Nothing, Just (Game.attackTargetKind (AttackerDeclared.target declared))] <*> [Nothing, Just (AttackerDeclared.defender declared)] <*> [Nothing, Just (AttackerDeclared.attackingPlayer declared)]
        GameEvent.BlocksDeclared (BlocksDeclared.MkBlocksDeclared blocker _) | creature blocker -> [DeclaredRole.Blocked Nothing]
        GameEvent.Enlisted enlist | creature (Enlisted.enlister enlist) -> [DeclaredRole.Enlisted]
        _ | maybe False creature (Game.blockedAttacker event) -> [DeclaredRole.BlockedBy Nothing]
        _ -> []
   in Set.fromList (foldMap (\(window, event) -> fmap ((,) window) (rolesOf event)) (windowedEventsThisTurn gs))

-- CR 506.1 / 511.3: the turn's events, each beside the narrowest window it
-- falls in: ThisCombat for the suffix Turn.eventsThisCombat names.
windowedEventsThisTurn :: GameState.GameState -> [(AttackWindow.AttackWindow, GameEvent.GameEvent)]
windowedEventsThisTurn gs =
  let events = fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs))
      (beforeCombat, thisCombat) = List.splitAt (Foldable.length events - Seq.length (Turn.eventsThisCombat gs)) events
   in fmap ((,) AttackWindow.ThisTurn) beforeCombat <> fmap ((,) AttackWindow.ThisCombat) thisCombat

-- CR 509.3b / 509.3d / 608.2i: each block this object was part of this turn,
-- by its role in it, with the partner as it stood at the block
-- (snapshotOverLive), so a partner that has since died or stopped matching
-- answers as it was (Time to Reflect's rulings of 2017-04-18). On CR 509.4's
-- road the blocker, which never "blocked", has no entry; the attacker's says so,
-- since it was blocked by that creature (CR 509.3d) without that creature
-- having blocked it.
blocksThisTurn :: ViewOf -> ObjectId.ObjectId -> GameState.GameState -> [(AttackWindow.AttackWindow, BlockRoads.BlockRoads, BlockRole.BlockRole, Filter.View)]
blocksThisTurn viewOf oid gs = fmap (\(window, roads, role, snapshot) -> (window, roads, role, snapshotOverLive viewOf gs snapshot)) (blockPartnersThisTurn oid gs)

-- `blocksThisTurn`'s blocks, each partner as the snapshot the block recorded,
-- before it is laid over the live view, beside the block's narrowest window
-- (`windowedEventsThisTurn`).
blockPartnersThisTurn :: ObjectId.ObjectId -> GameState.GameState -> [(AttackWindow.AttackWindow, BlockRoads.BlockRoads, BlockRole.BlockRole, ObjectSnapshot.ObjectSnapshot)]
blockPartnersThisTurn oid gs =
  let partnered (window, event) = case event of
        GameEvent.BecameBlocking b ->
          let roads = if BecameBlocking.producer b == BlockProducer.PutOntoBattlefield then BlockRoads.AnyRoad else BlockRoads.ExceptEntering
           in (Monad.guard ((BecameBlocking.blocker b == oid) && (roads == BlockRoads.ExceptEntering)) *> [(window, roads, BlockRole.Blocker, BecameBlocking.attackerSnapshot b)])
                <> (Monad.guard (BecameBlocking.attacker b == oid) *> [(window, roads, BlockRole.Attacker, BecameBlocking.blockerSnapshot b)])
        _ -> []
   in foldMap partnered (windowedEventsThisTurn gs)

-- CR 509.1h / 509.3d: who controlled an attacker the last time this turn it
-- became blocked by a given creature, by any road, off the block's snapshot.
-- Glyph of Reincarnation's scenario proves it. Taking the last block rather
-- than the first is unobserved: CR 508.1a gives every attacker to the active
-- player, so only CR 805's shared team turns could tell them apart.
controllerWhenLastBlockedBy :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
controllerWhenLastBlockedBy attacker blocker gs =
  Maybe.listToMaybe . List.reverse $ do
    GameEvent.BecameBlocking b <- fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs))
    Monad.guard (BecameBlocking.attacker b == attacker && BecameBlocking.blocker b == blocker)
    Maybe.maybeToList (ObjectSnapshot.controller (BecameBlocking.attackerSnapshot b))

-- CR 508.1a / 511.3: each of Combat.declaredAttackers' creatures at its last
-- AttackerDeclared this turn, which is this combat's, in log order: one also
-- declared in an earlier combat phase (CR 500.8) was declared then first. A
-- creature that left combat or the battlefield since keeps its entry, old id
-- included: data/scenarios's
-- rigo-streetwise-mentor-draws-when-the-small-attacker-dies-after-the-attack
-- proves it.
declaredThisCombat :: GameState.GameState -> [AttackerDeclared.AttackerDeclared]
declaredThisCombat gs =
  let declared =
        do
          GameEvent.AttackerDeclared d <- fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs))
          Monad.guard (Set.member (AttackerDeclared.attacker d) (Combat.declaredAttackers (TurnRegisters.combat (GameState.turn gs))))
          pure d
   in List.reverse (ListUtils.nubOrdOn AttackerDeclared.attacker (List.reverse declared))

-- CR 508.1a-d: could this object have been declared as an attacker in one of
-- this turn's declare attackers steps? The record those steps wrote as each
-- declaration began.
couldAttackThisTurn :: ObjectId.ObjectId -> GameState.GameState -> Bool
couldAttackThisTurn oid gs = Set.member oid (Turn.tallyThisTurn TurnRegisters.couldAttackThisTurn gs)

-- CR 508.1a / 509.1a: from the COMBAT record, which CR 511.3 does clear -- and
-- not from the log above, which cannot answer it: CR 508.1k and CR 509.1g put
-- the AttackerDeclared and BecameBlocking events after the payment these are
-- read during, so a fold over them would be False for exactly the creatures
-- being declared.
declaredAttackerThisCombat :: ObjectId.ObjectId -> GameState.GameState -> Bool
declaredAttackerThisCombat oid gs = Set.member oid (Combat.declaredAttackers (TurnRegisters.combat (GameState.turn gs)))

-- CR 508.3b / 805.10c: the same record's other half, indexed by TARGET rather
-- than by attacker, and answered as the attacking players who declared it. A
-- permanent is named as AttackTarget.OfPlaneswalker or AttackTarget.OfBattle;
-- playerView answers CR 508.3b's third subject off the same record.
declaredAttackedBy :: ObjectId.ObjectId -> GameState.GameState -> Set.Set PlayerId.PlayerId
declaredAttackedBy oid gs =
  declaredAttackedAs (AttackTarget.OfPlaneswalker oid) gs <> declaredAttackedAs (AttackTarget.OfBattle oid) gs

-- CR 805.10c: the attacking players whose declaration named this target.
declaredAttackedAs :: AttackTarget.AttackTarget -> GameState.GameState -> Set.Set PlayerId.PlayerId
declaredAttackedAs target gs =
  Map.keysSet (Map.filter (Set.member target) (Combat.declaredAttackedBy (TurnRegisters.combat (GameState.turn gs))))

-- CR 509.1a: declaredAttackerThisCombat's record, for the blockers.
declaredBlockerThisCombat :: ObjectId.ObjectId -> GameState.GameState -> Bool
declaredBlockerThisCombat oid gs = Set.member oid (Combat.declaredBlockers (TurnRegisters.combat (GameState.turn gs)))

-- CR 506.7: the same record's requirement half.
hadToAttackThisCombat :: ObjectId.ObjectId -> GameState.GameState -> Bool
hadToAttackThisCombat oid gs = Set.member oid (Combat.hadToAttack (TurnRegisters.combat (GameState.turn gs)))

-- CR 121.1, 701.17a, 701.25a, 608.2i: how this object left a library this turn.
-- Only a mill appends GameEvent.Milled and only a surveil stamps
-- Removal.Surveil, so an explore's bin stays out; only Event.drawCard stamps the
-- tally, so a tutor stays out. The tally is per player and in draw order, so its
-- last entry is that player's latest.
leftLibraryThisTurn :: ObjectId.ObjectId -> GameState.GameState -> Set.Set LibraryDeparture.LibraryDeparture
leftLibraryThisTurn oid gs =
  let milled = wasMilled gs oid
      surveilled = wasSurveilled gs oid
      drawn = Foldable.any (Foldable.elem oid) (Turn.drawsThisTurn gs)
      drawnLast = Foldable.any (\draws -> Seq.lookup (Seq.length draws - 1) draws == Just oid) (Turn.drawsThisTurn gs)
   in Set.fromList
        ( ( do
              Monad.guard milled
              [LibraryDeparture.Milled]
          )
            <> ( do
                   Monad.guard drawn
                   [LibraryDeparture.Drawn]
               )
            <> (Monad.guard drawnLast *> [LibraryDeparture.LastDrawn])
            <> (Monad.guard surveilled *> [LibraryDeparture.Surveilled])
        )

-- CR 120.1 / 608.2i: was this object dealt damage this turn? Never
-- Object.damage -- CR 120.6 removes the marks on a regeneration, CR 701.69a heals
-- them away and CR 120.3d/120.3e mark none at all for wither or infect, and any
-- such creature was still dealt damage this turn.
dealtDamageThisTurn :: ObjectId.ObjectId -> GameState.GameState -> [DamageEvent.DamageEvent]
dealtDamageThisTurn oid = damageThisTurn ((== Just oid) . Game.damagedObject)

-- The turn's damage events whose log entry the predicate admits, for an
-- object's or a player's Filter.dealtDamageThisTurn.
damageThisTurn :: (GameEvent.GameEvent -> Bool) -> GameState.GameState -> [DamageEvent.DamageEvent]
damageThisTurn admits gs =
  do
    logged <- Foldable.toList (Game.turnLog WhichTurn.ThisTurn Nothing gs)
    Monad.guard (admits (LoggedEvent.event logged))
    GameEvent.DamageDealt ev <- [LoggedEvent.event logged]
    pure ev

-- CR 120.1 / 400.7: the damage events that dealt this object damage on an
-- earlier turn. An id names one object for its whole life.
dealtDamageBeforeThisTurn :: ObjectId.ObjectId -> GameState.GameState -> [DamageEvent.DamageEvent]
dealtDamageBeforeThisTurn oid = damageBeforeThisTurn ((== Just oid) . Recipient.objectOf)

-- The earlier turns' damage events whose recipient the predicate admits,
-- damageThisTurn's counterpart.
damageBeforeThisTurn :: (Recipient.Recipient -> Bool) -> GameState.GameState -> [DamageEvent.DamageEvent]
damageBeforeThisTurn admits = filter (admits . DamageEvent.target) . Foldable.toList . Game.damageBeforeThisTurn

-- CR 700.10: was this object the source of an ability activated this turn?
-- Every logged activation counts, resolved or not, whoever activated it and
-- whether or not the object still has the ability.
activatedThisTurn :: ObjectId.ObjectId -> GameState.GameState -> Bool
activatedThisTurn oid gs = Foldable.any ((== oid) . ObjectSnapshot.object . PastActivation.source) (Turn.activationsThisTurn gs)

-- CR 603.2 / 608.2i: what this object did this turn, off the log's
-- entries naming its id (Game.permanentActOf).
actedThisTurn :: ObjectId.ObjectId -> GameState.GameState -> Set.Set PermanentAction.PermanentAction
actedThisTurn oid gs =
  let actOf event = case Game.permanentActOf event of
        Just (action, actor) | actor == oid -> Just action
        _ -> Nothing
   in Set.fromList (Maybe.mapMaybe (actOf . LoggedEvent.event) (Foldable.toList (Turn.eventsThisTurn gs)))

-- CR 702.122c / 702.110b / 608.2i: what this object crewed or exploited this
-- turn -- the half of the relation one object can answer; Parun.Engine.Filter's
-- ActedOnThisTurn compares a candidate's against the source, or the source's
-- against the candidate.
-- GameEvent.Crewed is written as the cost is paid, so a crew ability that never
-- resolves still leaves the relation behind. An exploited creature is named as
-- the permanent it was (CR 400.7).
actedOnThisTurn :: ObjectId.ObjectId -> GameState.GameState -> Set.Set (PairedAction.PairedAction, ObjectId.ObjectId)
actedOnThisTurn oid gs =
  let doneByIt event = case event of
        GameEvent.Crewed crewed
          | Set.member oid (Crewing.crewedBy crewed) -> Just (PairedAction.Crew, Crewing.vehicle crewed)
        GameEvent.Exploited exploit
          | Exploited.exploiter exploit == oid -> Just (PairedAction.Exploit, Exploited.exploited exploit)
        _ -> Nothing
   in Set.fromList (Maybe.mapMaybe (doneByIt . LoggedEvent.event) (Foldable.toList (Turn.eventsThisTurn gs)))

-- CR 602.2b / 601.2h: actedOnThisTurn over every tap cost, for the sources
-- whose abilities this object was tapped to pay for, each beside the keyword
-- whose cost it was (CR 702.171c's saddling).
tappedToPayThisTurn :: ObjectId.ObjectId -> GameState.GameState -> Set.Set (ObjectId.ObjectId, Maybe KeywordFamily.KeywordFamily)
tappedToPayThisTurn oid gs =
  let paidByIt event = case event of
        GameEvent.TappedToPay paid
          | TappedToPay.permanent paid == oid -> Just (TappedToPay.source paid, TappedToPay.keyword paid)
        _ -> Nothing
   in Set.fromList (Maybe.mapMaybe (paidByIt . LoggedEvent.event) (Foldable.toList (Turn.eventsThisTurn gs)))

-- CR 122.6 / 122.6a: how many counters of each kind moved on this object
-- this turn, a put beside its putter on the Right and a removal beside its
-- remover, if any, on the Left.
-- Event.putCounters records a placement that landed nothing as no event, so a
-- counter a replacement removed entirely was never put; Event.removeCounters
-- likewise records no removal of nothing.
countersMovedThisTurn :: ObjectId.ObjectId -> GameState.GameState -> Map.Map (Either (Maybe PlayerId.PlayerId) PlayerId.PlayerId, CounterKind.CounterKind Keyword.Type.Keyword) Natural.Natural
countersMovedThisTurn oid gs =
  let movedOnIt event = case event of
        GameEvent.CountersPut placed
          | CountersPlaced.object placed == oid -> Just ((Right (CountersPlaced.putter placed), CountersPlaced.kind placed), Natural.Extra.minusSaturating (CountersPlaced.after placed) (CountersPlaced.before placed))
        GameEvent.CountersRemoved change
          | CounterChange.object change == oid -> Just ((Left (CounterChange.remover change), CounterChange.kind change), Natural.Extra.minusSaturating (CounterChange.before change) (CounterChange.after change))
        _ -> Nothing
   in Map.fromListWith (+) (Maybe.mapMaybe (movedOnIt . LoggedEvent.event) (Foldable.toList (Turn.eventsThisTurn gs)))

-- CR 120.1 / 608.2i: whom this object dealt damage to this turn, through
-- Game.damageRecipient so CR 120.8's zero is no damage here either. The
-- recipient is the one finally dealt to (CR 614.9). Each rides beside the
-- event's kind, for a card that asks about combat damage alone, and whether it
-- came during the combat phase in progress (Turn.eventsThisCombat).
dealtDamageTo :: ObjectId.ObjectId -> GameState.GameState -> Set.Set (Recipient.Recipient, DamageKind.DamageKind, Set.Set CardType.CardType, Bool)
dealtDamageTo oid gs =
  let byIt (window, event) = case event of
        GameEvent.DamageDealt ev | DamageEvent.source ev == oid -> fmap (\recipient -> (recipient, DamageEvent.kind ev, DamageEvent.recipientCardTypes ev, window == AttackWindow.ThisCombat)) (Game.damageRecipient event)
        _ -> Nothing
   in Set.fromList (Maybe.mapMaybe byIt (windowedEventsThisTurn gs))

-- CR 120.1 / 400.7: the same answer for every earlier turn of the game. An id
-- names one object for its whole life, so the earlier turns' damage by this id
-- is damage by this object.
dealtDamageEarlier :: ObjectId.ObjectId -> GameState.GameState -> Set.Set (Recipient.Recipient, DamageKind.DamageKind, Set.Set CardType.CardType)
dealtDamageEarlier oid gs =
  Set.fromList
    (fmap (\ev -> (DamageEvent.target ev, DamageEvent.kind ev, DamageEvent.recipientCardTypes ev)) (filter (\ev -> DamageEvent.source ev == oid) (Foldable.toList (Game.damageBeforeThisTurn gs))))

-- CR 702.51c: which spells did this object convoke, and which permanents did
-- those spells become? GameEvent.Convoked names the spell, which CR 400.7 ends
-- as it resolves, so a permanent's own entry trigger (Venerated Loxodon) needs
-- the became hop (CR 400.7d), read off the stack-to-battlefield GameEvent.Moved
-- whose `departed` is the spell.
--
-- Both ends are kept, so an effect that reads the relation while the spell is
-- still on the stack answers too.
convokedThisTurn :: ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId
convokedThisTurn oid gs =
  let events = fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs))
      convokedByIt event = case event of
        GameEvent.Convoked convoked
          | Set.member oid (Convoking.convokedBy convoked) -> Just (Convoking.spell convoked)
        _ -> Nothing
      spells = Maybe.mapMaybe convokedByIt events
   in Set.fromList (Foldable.concatMap (\spell -> spell : becamePermanents spell events) spells)

-- CR 702.51c / 400.7d: the creatures that convoked this object, or the spell
-- that became it, off the record the cast's payment wrote -- so a convoker that
-- has since left is still one (Quantity.Convokers).
convokersOf :: ObjectId.ObjectId -> [GameEvent.GameEvent] -> Set.Set ObjectId.ObjectId
convokersOf oid events =
  Set.unions
    ( do
        GameEvent.Convoked convoked <- events
        let spell = Convoking.spell convoked
        Monad.guard (spell == oid || Foldable.elem oid (becamePermanents spell events))
        pure (Convoking.convokedBy convoked)
    )

-- CR 400.7d's "the spell that became that permanent", asked the other way
-- round: the permanents one object became by resolving off the stack, read
-- off the move log. A list rather than a Maybe for CR 713.8's several arrivals,
-- which no permanent spell reaches today.
becamePermanents :: ObjectId.ObjectId -> [GameEvent.GameEvent] -> [ObjectId.ObjectId]
becamePermanents spell events = do
  GameEvent.Moved m <- events
  let zc = Moved.change m
  Monad.guard (ZoneChange.departed zc == spell)
  Monad.guard (ZoneChange.to zc == Zone.Battlefield)
  -- "as it resolved": a countered card put onto the battlefield instead
  -- (Desertion) is not the permanent the spell became.
  Monad.guard (Moved.duringResolution m)
  Foldable.toList (Moved.arrivals m)

-- CR 602.1: every activated ability a set of characteristics gives. A lending
-- card's keywords (PC.lentKeywords) come after its own, and no CR 612 text
-- change reaches them (Projection's mintedTriggeredAbilitiesOf says why), nor
-- the hand and graveyard mints. CR 804.2's where `deploys`: Deploy.grants, and
-- only for a permanent (CR 109.2).
abilitiesOf :: Bool -> PC.ProjectedCharacteristics -> [ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)]
abilitiesOf deploys pc =
  Keyword.activatedAbilitiesOf
    deploys
    (Map.keysSet (PC.keywords pc))
    (PC.activatedAbilities pc <> Keyword.battlefieldAbilitiesOf (PC.keywords pc) <> Keyword.lentBattlefieldAbilitiesOf (PC.lentKeywords pc))

-- CR 602.2 / 608.2i: an object one of the turn's past activations recorded
-- (Parun.Types.PastActivation), seen as it was when the activation began rather
-- than as it is now. The zone as recorded, so CR 109.2's "a creature you
-- control" passes over an earlier activation that targeted a creature SPELL.
-- CR 113.6p's home beside it is what Synthetic First Rehearsal's "whose source
-- has an activated ability" reads (data/scenarios/vanguard's past-activation
-- scenario); the lapsed sample (CR 611.3a) is a regression fence.
pastView :: ObjectSnapshot.ObjectSnapshot -> Filter.View
pastView snapshot =
  (viewOfSnapshot False (ObjectSnapshot.controller snapshot) (Just (ObjectSnapshot.owner snapshot)) False Map.empty (ObjectSnapshot.zone snapshot) (ObjectSnapshot.home snapshot) (ObjectSnapshot.lapsedGrants snapshot) (ObjectSnapshot.characteristics snapshot))
    { Filter.identity = Just (ObjectSnapshot.object snapshot),
      Filter.zone = Just (ObjectSnapshot.zone snapshot)
    }

-- What only the ability of a past activation can answer
-- (Parun.Types.ActivationCriteria): its rule-702 keyword, its name, CR 605.1a's
-- kind and CR 606.2's loyalty. CR 305.6's intrinsic mana route records no
-- ability, and is no loyalty ability.
--
-- The loyalty conjunct is a regression fence for The Chain Veil's "loyalty
-- ability of a planeswalker": no card in data/cards/ gives a planeswalker a
-- non-loyalty activated ability, as Kaito, Bane of Nightmares' ninjutsu would.
-- The planeswalker half is the source filter's (data/scenarios/the-chain-veil).
activationMeets :: ActivationCriteria.ActivationCriteria Keyword.Type.Keyword -> PastActivation.PastActivation -> Bool
activationMeets criteria past =
  Filter.abilityMeets criteria (Game.abilityFacts (PastActivation.kind past) (PastActivation.ability past))

-- CR 716.2a / 721.2a / 723.2a: the layouts whose inset frame these copiable
-- values carry (CR 716.2b / 721.2b / 723.2b), Filter.View's `insetFrames`.
-- PC.alternativeSpell holds an Adventure or an Omen half, told apart by its spell
-- type (CR 205.3k), which the glossary's "Adventurer Card" and "Omen Card" make
-- the defining trait.
insetFramesOf :: PC.ProjectedCharacteristics -> Set.Set Layout.Layout
insetFramesOf pc =
  Set.fromList
    ( ( do
          half <- Maybe.maybeToList (PC.alternativeSpell pc)
          (spellType, layout) <- [(Subtype.Type.Adventure, Layout.Adventure), (Subtype.Type.Omen, Layout.Omen)]
          Monad.guard (Foldable.elem spellType (TypeLine.subtypes (Face.typeLine half)))
          pure layout
      )
        <> (Monad.guard (Maybe.isJust (PC.prepare pc)) *> [Layout.Preparation])
    )

-- The Filter.View a recorded snapshot yields. The controller, the owner, the
-- tokenhood flag and the counters are the caller's to supply, since no
-- ProjectedCharacteristics carries them (CR 109.3) and the events differ on
-- where each is recoverable from.
--
-- `deploy` says whether CR 804.2 reaches the snapshot: the game uses the option
-- and the snapshot is of a permanent (CR 109.2).
--
-- `zone` with `home`, and `lapsed`, are the zone half (CR 604.2) and the clause
-- half (CR 611.3a) of an "as long as" grant, as they stood when the snapshot
-- was taken: the zone the object was in, the one its unstated abilities
-- functioned in (AbilityZone.grantFunctionsIn, CR 113.6 / 113.6p), and the
-- clauses that did not hold there (Projection.View.lapsedGrantsOf), since the
-- snapshot carries each granted ability with its clause unasked.
viewOfSnapshot :: Bool -> Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> Bool -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Natural -> Zone.Zone -> Zone.Zone -> Set.Set Condition.Condition -> PC.ProjectedCharacteristics -> Filter.View
viewOfSnapshot deploy mController mOwner isToken counters zone home lapsed snapshot =
  Filter.MkView
    { -- CR 201.1 off the snapshot, which carries the set: this reads what the
      -- object's names were AT THE EVENT, which is the whole point of a snapshot.
      Filter.names = PC.names snapshot,
      Filter.countsAsNamedFor = PC.countsAsNamedFor snapshot,
      Filter.cardTypes = PC.cardTypes snapshot,
      -- CR 205.4a off the snapshot, beside the card types it qualifies: a
      -- supertype IS a characteristic (CR 109.3), so a past event has a real
      -- answer to give and Relic Runner's "historic" reads the Legendary
      -- disjunct off it (Parun.CountSpec).
      Filter.supertypes = PC.supertypes snapshot,
      Filter.colors = PC.colors snapshot,
      -- Not the snapshot's: Ghostly Flame changes no characteristic, so a
      -- departed source's damage colours are read against the effects in play
      -- when it deals damage (Projection.departedDamageColors).
      Filter.damageColors = Nothing,
      Filter.subtypes = PC.subtypes snapshot,
      Filter.keywords = Keyword.heldBy snapshot,
      Filter.enchant = PC.enchant snapshot,
      Filter.power = PC.power snapshot,
      Filter.toughness = PC.toughness snapshot,
      Filter.basePower = PC.basePower snapshot,
      Filter.baseToughness = PC.baseToughness snapshot,
      Filter.printedPower = PC.printedPower snapshot,
      Filter.printedToughness = PC.printedToughness snapshot,
      Filter.intensity = PC.intensity snapshot,
      -- CR 202.3 off the snapshot: the object's mana value at the event. No
      -- projection writes Nothing, since CR 202.3a gives even an object with no
      -- card behind it a 0, so a Nothing here is a hand-built
      -- ProjectedCharacteristics.
      Filter.manaValue = PC.manaValue snapshot,
      -- CR 202.1 off the snapshot beside the value it totals, so CR 700.5's
      -- devotion reads what the object's cost was AT THE EVENT.
      Filter.manaCost = PC.manaCost snapshot,
      Filter.controller = mController,
      -- CR 108.3: an owner is read off an OBJECT and a ProjectedCharacteristics
      -- carries none, so it is the arm's to supply off CR 608.2h's record, as
      -- `counters` below is. Dimir Strandcatcher's "put into YOUR graveyard" is
      -- what reads it, CR 400.3 keying that zone by owner (Parun.CountSpec).
      --
      -- The SpellCast arm supplies it too, off Game.ownerWithLastKnown rather than off a
      -- record alone, since a spell still on the stack has none.
      Filter.owner = mOwner,
      -- CR 400.1: a snapshot records characteristics and no zone, and
      -- the object it was taken of has since moved or ceased to exist, so IsInZone
      -- is vacuously False against one.
      Filter.zone = Nothing,
      -- CR 601.2a: a snapshot records characteristics and no zone at all, so it
      -- cannot say where a cast came from either -- `zone` above's reason. The
      -- SpellCast arm supplies it off the event, as it does the owner.
      Filter.castFrom = Nothing,
      Filter.castFromPileOf = Nothing,
      Filter.castBy = Nothing,
      Filter.landPlayedBy = Nothing,
      Filter.protector = Nothing,
      Filter.exiledBy = Nothing,
      Filter.putter = Nothing,
      -- CR 115.1: a snapshot is of an object that has left the stack or never
      -- was on it, and records no announcement -- `zone` above's reason.
      Filter.targets = Set.empty,
      Filter.targetViews = Map.empty,
      Filter.targetCount = 0,
      Filter.identity = Nothing,
      Filter.playerIdentity = Nothing,
      Filter.attacking = False,
      Filter.attackingAlone = Set.empty,
      -- CR 508.1b: nothing a snapshot holds says what was attacked, for the
      -- reason `attacking` above is False.
      Filter.attackingPlayer = Nothing,
      -- CR 508.1b: nothing a snapshot holds says what was attacked, for the reason
      -- the field above is Nothing.
      Filter.attackingPlaneswalker = Nothing,
      -- CR 310.9d: nor who protected a battle, for the reason the field above is
      -- Nothing.
      Filter.attackingBattle = Nothing,
      -- CR 508.3b: whether the candidate was declared attacked is no more a
      -- characteristic than `attacking` above is, so a snapshot has nothing to
      -- answer it with either.
      Filter.declaredAttackedBy = Set.empty,
      Filter.blocking = False,
      Filter.blockingAlone = False,
      Filter.blockStatus = Nothing,
      Filter.blockers = Set.empty,
      Filter.blocked = Set.empty,
      Filter.bandmates = Set.empty,
      Filter.blockedViews = [],
      Filter.declaredThisTurn = Set.empty,
      Filter.blocksThisTurn = [],
      Filter.attackedInOwnLastTurns = Set.empty,
      Filter.couldAttackThisTurn = False,
      -- CR 508.1a / 509.1a: a snapshot holds characteristics alone, and combat
      -- status is no characteristic (CR 109.3), so it has nothing
      -- to answer with -- `attacking` and `blocking` above take the same
      -- posture.
      Filter.declaredAttackerThisCombat = False,
      Filter.declaredBlockerThisCombat = False,
      Filter.hadToAttackThisCombat = False,
      -- CR 701.15b: the projected carrier the snapshot holds; lastKnownView
      -- adds the one-shot Object.goadedBy, which no characteristic carries. A
      -- regression fence: no card asks IsGoaded of a snapshot outside
      -- lastKnownView.
      Filter.goaded = not (Set.null (PC.goadedBy snapshot)),
      -- CR 701.17a mills a CARD, and this view describes a snapshot rather than
      -- an object -- there is no id here for the turn's mills to have named.
      Filter.leftLibraryThisTurn = Set.empty,
      -- CR 120.1 damages an OBJECT, and this view describes a snapshot rather
      -- than one -- there is no id here for the turn's damage to have named.
      Filter.dealtDamageThisTurn = [],
      Filter.dealtDamageBeforeThisTurn = [],
      -- CR 119.3: only a player loses life.
      Filter.lostLifeThisTurn = False,
      -- CR 700.10 names an OBJECT as a source, and this view describes a
      -- snapshot rather than one -- `dealtDamageThisTurn` above's reason.
      Filter.activatedThisTurn = False,
      -- CR 603.2: an OBJECT acts -- `dealtDamageThisTurn` above's reason.
      Filter.actedThisTurn = Set.empty,
      -- CR 400.7 enters an OBJECT, and this view describes a snapshot rather
      -- than one -- `leftLibraryThisTurn` above's reason again.
      Filter.arrivalThisTurn = Nothing,
      Filter.arrivalSinceOwnLastTurn = Map.empty,
      Filter.arrivalThisCombat = Nothing,
      Filter.enteredUnderThisTurn = Nothing,
      Filter.discardedThisTurn = False,
      -- CR 702.122c relates two OBJECTS, and this view describes a snapshot
      -- rather than one -- `leftLibraryThisTurn` above's reason again.
      Filter.actedOnThisTurn = Set.empty,
      Filter.convokedThisTurn = Set.empty,
      Filter.tappedToPayThisTurn = Set.empty,
      Filter.countersMovedThisTurn = Map.empty,
      Filter.dealtDamageTo = Set.empty,
      Filter.dealtDamageEarlier = Set.empty,
      -- CR 302.6 asks about an OBJECT under a player's control; this view
      -- describes a snapshot rather than one -- `leftLibraryThisTurn` above's reason.
      Filter.controlledSinceTurnBegan = False,
      -- CR 303.4 / 110.1: a snapshot is not an object on the battlefield and
      -- carries no attachment, so there is no host here for AttachedTo's nest.
      Filter.attachedToView = Nothing,
      -- Filled over this by lastKnownView, a snapshot having no id to look up.
      Filter.beforeMoveView = Nothing,
      -- CR 303.4b's mirror: nothing is attached to a snapshot either, there being
      -- no object here for a permanent's Object.attachedTo to have named.
      Filter.attachedViews = [],
      Filter.attachedTo = Nothing,
      -- CR 701.3a, both directions: a snapshot is neither an attach's destination
      -- nor a search's candidate, so nothing framed it as either.
      Filter.canHostSubject = False,
      Filter.canAttachToSubject = False,
      Filter.canEnterBattlefield = False,
      -- CR 111.6: "A token isn't a card", which is a fact about the OBJECT and
      -- not a characteristic, so the arm supplies it above.
      Filter.token = isToken,
      -- CR 108.2: a fact about the OBJECT, which a snapshot does not hold; the
      -- callers that know the object fill it over this.
      Filter.isCard = False,
      -- CR 903.3's designation is recoverable only from an OBJECT, which a
      -- ProjectedCharacteristics is not -- `owner` above's situation one rule
      -- over; lastKnownView fills it from the record for a departed object.
      Filter.commander = False,
      -- CR 113.3b: a snapshot holds characteristics rather than an
      -- object on the stack, so there is no ability here to be either kind.
      Filter.activatedAbility = Nothing,
      Filter.activationCost = Nothing,
      -- CR 113.1c, the line above widened: still no ability on the stack here to
      -- be one of either kind.
      Filter.ability = False,
      -- CR 114.5, the two lines above's reason one rule over: a snapshot holds
      -- CHARACTERISTICS, and being an emblem is none of the ones CR 109.3
      -- lists, so nothing a snapshot holds can say it was taken of one. NOT that
      -- an emblem has no characteristics -- CR 114.3 leaves it the abilities its
      -- creating effect defined, which CR 109.3 counts as characteristics.
      Filter.emblem = False,
      -- CR 113.7, for the line above's reason: no ability, so no source.
      Filter.abilitySource = Nothing,
      -- CR 110.5a says status is not a characteristic, and a snapshot holds only
      -- characteristics -- so it holds nothing to answer these with;
      -- lastKnownView fills both from the record for a departed object, and
      -- snapshotView the second from a cast's event.
      Filter.tapped = False,
      Filter.faceDown = False,
      -- A snapshot holds characteristics rather than the card that carried
      -- them, so there is no printed face here for CR 708.12 to read -- `faceDown`
      -- above's reason, one rule over.
      Filter.representedCard = Nothing,
      -- CR 406.3's exiled-face-down rider is written onto an OBJECT on its way
      -- into exile, and a snapshot holds no object -- `faceDown` above's reason,
      -- one rule over.
      Filter.exiledFaceDown = False,
      Filter.exileMarks = Set.empty,
      -- CR 701.27h asks about a permanent ON THE BATTLEFIELD, and a snapshot is
      -- a record of a past event rather than an object standing on one -- there
      -- is no id here to ask which face is up. No card in the pool counts
      -- transformed permanents through Scope.InHistory, so nothing observes the
      -- difference between this and an answer the rule could give.
      Filter.transformed = False,
      -- CR 712.1 asks of the card behind an object, and a snapshot records
      -- characteristics only: each caller holding the object overlays it, as
      -- `isCard` above.
      Filter.doubleFaced = False,
      -- CR 122.1: a ProjectedCharacteristics records no counters -- CR 613.4c
      -- has already folded them into the power and toughness above, which is
      -- lossy in both directions -- so this comes from the arm, off CR 608.2h's
      -- record for a move and empty for a cast. Synthetic Charnel Tally's
      -- "greatest number of counters among creatures that died this turn"
      -- (Parun.CountSpec) is what reads it.
      Filter.counters = counters,
      -- CR 123.1: not copiable, so a snapshot holds none; lastKnownView
      -- supplies a departed object's from CR 608.2h's record.
      Filter.stickers = Seq.empty,
      -- CR 701.54b: a designation, which a ProjectedCharacteristics does not
      -- carry (CR 109.3), so a snapshot records none. No CR 608.2h record holds
      -- one either: "is your Ring-bearer" is a question about a permanent on
      -- the battlefield now (CR 701.54e).
      Filter.ringBearerFor = Nothing,
      Filter.paired = Nothing,
      -- CR 701.60b et al.: designations, which a ProjectedCharacteristics does not
      -- carry -- `ringBearerFor` above's sentence -- so a snapshot records none;
      -- lastKnownView fills both from CR 608.2h's record.
      Filter.designations = Set.empty,
      Filter.designationValues = Map.empty,
      Filter.storedResults = Map.empty,
      -- Object.die, which a ProjectedCharacteristics does not carry.
      Filter.dieResult = Nothing,
      -- CR 717.2b: a designation too, which a ProjectedCharacteristics does not
      -- carry and never could, so a past event records none -- `designations`
      -- above, same sentence.
      Filter.classLevel = Nothing,
      -- CR 709.5c: a designation, so a past event records none -- `designations`
      -- above, same sentence.
      Filter.unlockedHalves = Set.empty,
      Filter.lockedHalves = Set.empty,
      -- CR 601.2b: a cost paid is no characteristic, so the snapshot records
      -- none; the SpellCast arm supplies it off the event, as `castFrom`.
      Filter.paidCosts = Map.empty,
      -- CR 702.104b's record is a field of an OBJECT, which a
      -- ProjectedCharacteristics does not carry -- `designations` above, same
      -- sentence -- so a past event reports none.
      Filter.tributePaid = False,
      Filter.castUsing = Nothing,
      Filter.enteredUsing = Nothing,
      -- CR 719.3c / 719.3d off the snapshot, which carries a copy's answer. The
      -- object's own flag is a field of an OBJECT, which lastKnownView adds. A
      -- regression fence: no card asks it of a snapshot.
      Filter.prototyped = PC.prototyped snapshot,
      -- CR 723.3c's record is a field of an OBJECT -- `tributePaid` above.
      Filter.preparedSpell = False,
      -- CR 601.2b's chosen modes are an OBJECT's bindings -- `tributePaid` above.
      Filter.modesChosen = Nothing,
      -- CR 601.2i's place in the turn's casts is read by id, lastKnownView's.
      Filter.castOrdinal = Nothing,
      -- CR 716.2b / 721.2b / 723.2b: copiable values, which the snapshot carries.
      Filter.insetFrames = insetFramesOf snapshot,
      -- CR 400.7d's mana record is a field of an OBJECT, which a
      -- ProjectedCharacteristics does not carry; the SpellCast arm supplies it
      -- off the event, as `castFrom`.
      Filter.manaSpentTagColors = Map.empty,
      -- The same field one question over -- `manaSpentTagColors` above, same sentence.
      Filter.manaSpent = Mana.MkMana [],
      -- `tributePaid` above.
      Filter.manaSpentOnX = Mana.MkMana [],
      -- CR 602.1 / 605.1a off the snapshot, which is what it reads for `keywords`
      -- and `power` too -- so this answers what the object HAD at the event,
      -- through abilitiesOf, the roster every view builder reads, less what CR
      -- 604.2 withheld (snapshotRoster).
      Filter.activatedAbilityCosts = ManaAbility.abilityCosts (Foldable.length (Subtype.intrinsicManaOf snapshot)) (snapshotRoster deploy zone home lapsed snapshot),
      -- CR 113.1a off the snapshot, `activatedAbilityCosts` above beside it.
      Filter.hasAbility = characteristicsHaveAbility (ManaAbility.abilityCosts (Foldable.length (Subtype.intrinsicManaOf snapshot)) (snapshotRoster deploy zone home lapsed snapshot)) snapshot,
      -- CR 702.184c off the snapshot, which carries the field: the marker
      -- outlives the object exactly as a keyword or a P/T does.
      Filter.controllerGrants = PC.controllerGrants snapshot,
      -- CR 613.11 off the snapshot, `controllerGrants` above's reason.
      Filter.tapCounts = PC.tapCounts snapshot,
      -- CR 700.5a off the snapshot's copiable list, as the live builder reads it.
      Filter.devotionBonus = Devotion.bonusOf (PC.playerAbilities snapshot),
      Filter.loyaltyIsToughness = PC.loyaltyIsToughness snapshot,
      -- CR 306.5a off the snapshot, in the zone it was taken in.
      Filter.printedLoyalty = Filter.loyaltyOffBattlefield (Just zone) (PC.loyalty snapshot)
    }

-- CR 604.2: a snapshot's activated abilities less those whose "as long as"
-- grant did not function in the zone it was taken in, given the `home` CR
-- 113.6p recorded beside it, or whose clause had lapsed there.
-- data/scenarios/vanguard's past-activation scenario, a Synthetic Steward
-- Avatar activated twice under Synthetic First Rehearsal, proves the home.
snapshotRoster :: Bool -> Zone.Zone -> Zone.Zone -> Set.Set Condition.Condition -> PC.ProjectedCharacteristics -> [ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)]
snapshotRoster deploy zone home lapsed snapshot =
  let functions = AbilityZone.grantFunctionsIn home (PC.delayedAbilities snapshot) zone
   in filter (\ability -> functions ability && grantHeld lapsed ability) (abilitiesOf (Deploy.grants deploy snapshot) snapshot)

-- CR 611.3a: is this ability granted, given the "as long as" clauses a sample
-- recorded as lapsed? An ability with no clause always is.
grantHeld :: Set.Set Condition.Condition -> ActivatedAbility.ActivatedAbility card ability -> Bool
grantHeld lapsed = maybe True (\x -> Set.notMember x lapsed) . ActivatedAbility.condition

-- CR 113.1a / 113.3: does a projection have any ability at all, given the kinds
-- of activated ability its builder measured (CR 305.6's intrinsic one among
-- them)? The layer-6 lists count as they stand; the lists no layer writes, and
-- CR 306.5b's and CR 310.4b's intrinsic abilities, count unless CR 613.1f's
-- wipe applied (PC.lostAbilities). Spell abilities count on an instant or a
-- sorcery only (CR 113.3a). For Just a name, characteristicsHaveNamedAbility;
-- for a mana ability, those lists alone, no keyword minting a triggered one.
characteristicsHaveAbility :: [(AbilityKind.AbilityKind, Cost.Cost Keyword.Type.Keyword)] -> PC.ProjectedCharacteristics -> Maybe AbilityTrait.AbilityTrait -> Bool
characteristicsHaveAbility activated pc trait = case trait of
  Nothing -> characteristicsHaveAnyAbility activated pc
  Just (AbilityTrait.IsNamed name) -> characteristicsHaveNamedAbility name pc
  Just AbilityTrait.IsManaAbility -> ManaAbility.anyManaAbility activated (PC.triggeredAbilities pc)

characteristicsHaveAnyAbility :: [(AbilityKind.AbilityKind, Cost.Cost Keyword.Type.Keyword)] -> PC.ProjectedCharacteristics -> Bool
characteristicsHaveAnyAbility activated pc =
  not (Foldable.null activated)
    || not (Map.null (PC.keywords pc))
    || not (Foldable.null (PC.lentKeywords pc))
    || Maybe.isJust (PC.characteristicPT pc)
    || Maybe.isJust (PC.characteristicColors pc)
    || not (Foldable.null (PC.triggeredAbilities pc))
    || not (Foldable.null (PC.replacementEffects pc))
    || not (Foldable.null (PC.grantedPlayerAbilities pc))
    || not (Foldable.null (PC.grantedStaticAbilities pc))
    || PC.grantedRuleAbilities pc /= mempty
    || not (Foldable.null (PC.storedStaticAbilities pc))
    || PC.storedRuleAbilities pc /= mempty
    || not (Foldable.null (PC.grantedCostReductions pc))
    || not (Foldable.null (PC.grantedAlternativeCosts pc))
    || not (Foldable.null (PC.grantedSpendManaAsThough pc))
    || not (Foldable.null (PC.enchant pc))
    || not (Foldable.null (PC.castingPermissions pc))
    || PC.counterability pc /= Counterability.Counterable
    || PC.copyability pc /= Copyability.Copyable
    || ( not (Set.member AbilityKind.NonManaAbility (PC.lostAbilities pc))
           && ( not (Foldable.null (PC.staticAbilities pc))
                  || not (Foldable.null (PC.playerAbilities pc))
                  || PC.ruleAbilities pc /= mempty
                  || not (Foldable.null (PC.specialActions pc))
                  || PC.castingCosts pc /= CastingCosts.none
                  || not (Foldable.null (PC.castingRestrictions pc))
                  || Foldable.any (\x -> Set.member x (PC.cardTypes pc)) [CardType.Planeswalker, CardType.Battle]
                  || (Foldable.any (\x -> Set.member x (PC.cardTypes pc)) [CardType.Instant, CardType.Sorcery] && not (Foldable.null (Modal.modes (PC.spell pc))))
              )
       )

-- | CR 613.1f: the characteristics keeping only the named abilities `admits`
-- answers True for, on every carrier a projection removes a name from: what
-- Modification.LoseNamedAbility applies. A printed static, player or rule
-- ability is dropped where it is gathered instead (Projection.abilitiesRemovedBy).
keepNamedAbilities :: (Maybe AbilityName.AbilityName -> Bool) -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
keepNamedAbilities admits pc =
  pc
    { PC.activatedAbilities = filter (admits . ActivatedAbility.name) (PC.activatedAbilities pc),
      PC.triggeredAbilities = filter (admits . TriggeredAbility.name) (PC.triggeredAbilities pc),
      PC.replacementEffects = filter (admits . PrintedReplacement.name) (PC.replacementEffects pc),
      PC.grantedStaticAbilities = filter (admits . StaticAbility.name . snd) (PC.grantedStaticAbilities pc),
      PC.grantedPlayerAbilities = filter (admits . PlayerStaticAbility.name . snd) (PC.grantedPlayerAbilities pc),
      PC.grantedRuleAbilities = RuleAbilities.Engine.keepNamed admits (PC.grantedRuleAbilities pc),
      PC.storedStaticAbilities = filter (admits . StaticAbility.name) (PC.storedStaticAbilities pc),
      PC.storedRuleAbilities = RuleAbilities.Engine.keepNamed admits (PC.storedRuleAbilities pc)
    }

-- | CR 113.1a: does one of the object's abilities carry this name as written
-- (Binding.asWritten), on a carrier keepNamedAbilities reaches? As written, so
-- the ability a second Musician quotes is the one the first granted.
--
-- Unprinted: a read of a name a printed static, player or rule ability carries,
-- whose layer-6 removal the gather decides and this record does not show;
-- Parun.AbilitySlotLintSpec's abilityNameOffends keeps it out of card data.
characteristicsHaveNamedAbility :: AbilityName.AbilityName -> PC.ProjectedCharacteristics -> Bool
characteristicsHaveNamedAbility name pc = keepNamedAbilities ((/= Just name) . Binding.asWritten) pc /= pc

-- | The live view of an object with a sample's characteristics written over it,
-- for an event whose object is still there but whose characteristics the rule
-- pins to the moment of the event: CR 701.27f's "has the specified
-- characteristic immediately after it does so".
--
-- Not viewOfSnapshot alone: a controller, a host and a zone are not
-- characteristics (CR 109.3, CR 400.1), so a snapshot has nothing to say about
-- them and a Filter naming one would go silently False. Those come from `live`,
-- onto which the Transforms arm of Parun.Engine.Event.Match writes the sampled
-- controller before calling this, and the sampled attachments over the result
-- afterwards.
--
-- Trap: the list of fields below is a second hand-kept copy of which ones the
-- snapshot answers. A field added to viewOfSnapshot's PC-derived set and not
-- here is silently read live, and neither -Werror nor any test says so.
--
-- `zone` with `home`, and `lapsed`, are viewOfSnapshot's, as they stood when
-- the snapshot was taken.
overlaySnapshot :: Bool -> Zone.Zone -> Zone.Zone -> Set.Set Condition.Condition -> PC.ProjectedCharacteristics -> Filter.View -> Filter.View
overlaySnapshot deploy zone home lapsed snapshot live =
  let sampled = viewOfSnapshot deploy (Filter.controller live) (Filter.owner live) (Filter.token live) (Filter.counters live) zone home lapsed snapshot
   in live
        { Filter.names = Filter.names sampled,
          Filter.countsAsNamedFor = Filter.countsAsNamedFor sampled,
          Filter.cardTypes = Filter.cardTypes sampled,
          Filter.supertypes = Filter.supertypes sampled,
          Filter.colors = Filter.colors sampled,
          Filter.subtypes = Filter.subtypes sampled,
          Filter.keywords = Filter.keywords sampled,
          Filter.power = Filter.power sampled,
          Filter.toughness = Filter.toughness sampled,
          Filter.basePower = Filter.basePower sampled,
          Filter.baseToughness = Filter.baseToughness sampled,
          Filter.printedPower = Filter.printedPower sampled,
          Filter.printedToughness = Filter.printedToughness sampled,
          Filter.intensity = Filter.intensity sampled,
          Filter.manaValue = Filter.manaValue sampled,
          Filter.manaCost = Filter.manaCost sampled,
          Filter.activatedAbilityCosts = Filter.activatedAbilityCosts sampled,
          Filter.hasAbility = Filter.hasAbility sampled,
          Filter.controllerGrants = Filter.controllerGrants sampled,
          Filter.tapCounts = Filter.tapCounts sampled,
          Filter.devotionBonus = Filter.devotionBonus sampled,
          Filter.loyaltyIsToughness = Filter.loyaltyIsToughness sampled,
          Filter.printedLoyalty = Filter.printedLoyalty sampled
        }

-- CR 608.2i: an object an event snapshotted, as the snapshot shows it -- its
-- characteristics and controller then -- over `live`, its view now or as it
-- last was, for what no snapshot holds. A look-back count over this turn's
-- entries or attacks reads it.
asSnapshotted :: GameState.GameState -> ObjectSnapshot.ObjectSnapshot -> Filter.View -> Filter.View
asSnapshotted gs snapshot live =
  overlaySnapshot
    (deployIn gs (ObjectSnapshot.zone snapshot))
    (ObjectSnapshot.zone snapshot)
    (ObjectSnapshot.home snapshot)
    (ObjectSnapshot.lapsedGrants snapshot)
    (ObjectSnapshot.characteristics snapshot)
    live {Filter.controller = ObjectSnapshot.controller snapshot}

-- Does CR 804.2 reach an object snapshotted as it left, or while it was in,
-- this zone? Only a permanent's (CR 109.2), and only in a game using the option.
deployIn :: GameState.GameState -> Zone.Zone -> Bool
deployIn gs zone = zone == Zone.Battlefield && GameSettings.deployCreatures (MatchScope.settings (GameState.match gs))
