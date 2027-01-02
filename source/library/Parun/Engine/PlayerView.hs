{-# LANGUAGE Safe #-}

-- A viewpoint's view of a game: built field by field from the state, never as a
-- redacted copy of it, so a field the state gains reaches no view, in process
-- or over the line, until it is added here on purpose.
module Parun.Engine.PlayerView where

import qualified Control.Applicative as Applicative
import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Semigroup as Semigroup
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Archenemy as Archenemy
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Engine.Card
import qualified Parun.Engine.CombatRestriction as CombatRestriction
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Exile as Exile
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Interchangeable as Interchangeable
import qualified Parun.Engine.Mana as Engine.Mana
import qualified Parun.Engine.NoteList as NoteList
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Prepare as Prepare
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Summoning as Summoning
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityView as AbilityView
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.ActiveAttackProhibition as ActiveAttackProhibition
import qualified Parun.Types.ActiveAttackRequirement as ActiveAttackRequirement
import qualified Parun.Types.ActiveBlockRequirement as ActiveBlockRequirement
import qualified Parun.Types.ActiveCopy as ActiveCopy
import qualified Parun.Types.ActiveObjectProhibition as ActiveObjectProhibition
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.AffectedBy as AffectedBy
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AwaitedEvent as AwaitedEvent
import qualified Parun.Types.AwaitedRoll as AwaitedRoll
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.CopyCoverage as CopyCoverage
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.EndedGame as EndedGame
import qualified Parun.Types.ExileMark as ExileMark
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.HandSight as HandSight
import qualified Parun.Types.History as History
import qualified Parun.Types.InherentTriggerSource as InherentTriggerSource
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Layer as Layer
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.Links as Links
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Looked as Looked
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaR as ManaR
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.MergeComponent as MergeComponent
import qualified Parun.Types.MonarchWatch as MonarchWatch
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectLink as ObjectLink
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.Pairing as Pairing
import qualified Parun.Types.PastTurn as PastTurn
import qualified Parun.Types.PhasedOut as PhasedOut
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.PrintedCard as PrintedCard
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacedEvent as ReplacedEvent
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.ReturnEnding as ReturnEnding
import qualified Parun.Types.ReturnWatch as ReturnWatch
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.RollWatch as RollWatch
import qualified Parun.Types.RuleChange as RuleChange
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.ShownComponent as ShownComponent
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.StepOfSeats as StepOfSeats
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TriggerAudience as TriggerAudience
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnWindow as TurnWindow
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Visibility as Visibility.Type
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR

-- | CR 400.2 / 724.4: everything `viewpoint` may see of the game.
viewFor :: Viewpoint.Viewpoint -> GameState.GameState -> PlayerView.PlayerView
viewFor viewpoint gs =
  let witnessedIn :: Seq.Seq LoggedEvent.LoggedEvent -> Seq.Seq LoggedEvent.LoggedEvent
      witnessedIn = Seq.filter (\logged -> Visibility.witnessed viewpoint logged == Visibility.Type.Visible)
      viewer = viewerOf viewpoint
   in PlayerView.MkPlayerView
        { PlayerView.viewer = viewer,
          PlayerView.game = MatchScope.gameNumber (GameState.match gs),
          PlayerView.turn = TurnRegisters.turnNumber (GameState.turn gs),
          PlayerView.begun = not (Turn.pregame gs),
          PlayerView.phase = TurnRegisters.phase (GameState.turn gs),
          PlayerView.remaining = TurnRegisters.remaining (GameState.turn gs),
          PlayerView.extra = extraStep gs,
          PlayerView.active = TurnRegisters.activePlayer (GameState.turn gs),
          PlayerView.priority = TurnRegisters.priority (GameState.turn gs),
          PlayerView.seats = Maybe.mapMaybe (seatView viewpoint gs) (Turn.turnOrder gs),
          PlayerView.battlefield = Maybe.mapMaybe (objectView viewpoint gs) (Foldable.toList (GameState.battlefield gs)),
          PlayerView.phasedOut = Maybe.mapMaybe (objectView viewpoint gs) (Map.keys (GameState.phasedOut gs)),
          PlayerView.command = Maybe.mapMaybe (objectView viewpoint gs) (Foldable.toList (GameState.command gs)),
          PlayerView.stack = Maybe.mapMaybe (objectView viewpoint gs) (TurnRegisters.stack (GameState.turn gs)),
          PlayerView.attackers = Combat.attackers (TurnRegisters.combat (GameState.turn gs)),
          PlayerView.blockers = Combat.blockers (TurnRegisters.combat (GameState.turn gs)),
          PlayerView.bands = filter ((>= 2) . Set.size) (Game.standingBands (TurnRegisters.combat (GameState.turn gs))),
          PlayerView.parkedStacks = fmap (Maybe.mapMaybe (objectView viewpoint gs) . TurnRegisters.stack) (GameState.parkedTurns gs),
          PlayerView.witnessed = Foldable.toList (witnessedIn (Turn.runningLog gs)),
          PlayerView.witnessedLastTurn = Foldable.toList (witnessedIn (Game.newestFinishedLog gs)),
          PlayerView.endedGames = fmap (\ended -> ended {EndedGame.events = witnessedIn (EndedGame.events ended)}) (Turn.lately gs),
          PlayerView.crowns = GameState.crowns gs,
          PlayerView.initiative = GameState.initiative gs,
          PlayerView.daytime = GameState.daytime gs,
          PlayerView.result = GameState.result gs,
          PlayerView.undone = viewer >>= \pid -> Map.lookup pid (Bookkeeping.undone (GameState.bookkeeping gs))
        }

viewerOf :: Viewpoint.Viewpoint -> Maybe PlayerId.PlayerId
viewerOf viewpoint = case viewpoint of
  Viewpoint.Seat pid -> Just pid
  Viewpoint.Public -> Nothing
  Viewpoint.EverySeat -> Nothing
  Viewpoint.Everything -> Nothing

-- | CR 500.8 / 500.9: whether the step under way is an extra one: begun after
-- a step no earlier in the turn's order (Turn.turnRank) began this turn, the
-- current step's own beginning aside, so a CR 514.3a cleanup step after the
-- first is one too. Of two like phases the later shows as the extra one, the
-- schedule recording no more; a skipped step logs no beginning (CR 500.11), so
-- it makes nothing extra.
extraStep :: GameState.GameState -> Bool
extraStep gs =
  let current = TurnRegisters.phase (GameState.turn gs)
      rank = Turn.turnRank (TurnRegisters.phasesReversed (GameState.turn gs))
      begun = Turn.stepsBegun gs
      earlier = foldMap (\(before, latest) -> if latest == current then before else begun) (List.unsnoc begun)
   in Foldable.any (\step -> rank step >= rank current) earlier

-- | CR 400.2: a hidden zone by its size and the members `viewpoint` may see; a
-- public one in full. Viewpoint.Everything lists the library cards some seat
-- sees and names them all (SeatView.libraryNames), a view of each being too
-- much to build at every decision. A library card whose id reached a seat is
-- re-minted when shuffled (Parun.Engine.Event.Reveal.forgetShown), so no seat
-- follows it through.
-- The notes, the commander damage and who is an archenemy go to every
-- seat (CR 905.2b, 903.10a, 904.2a).
seatView :: Viewpoint.Viewpoint -> GameState.GameState -> PlayerId.PlayerId -> Maybe SeatView.SeatView
seatView viewpoint gs seat = do
  player <- Map.lookup seat (GameState.players gs)
  let members zone = Game.zoneMembers zone seat gs
      printed = PlayerEffect.printedRows gs
      public zone = Maybe.mapMaybe (objectView viewpoint gs) (members zone)
      hidden shownTo zone = Maybe.mapMaybe (objectView viewpoint gs) (filter (\oid -> Visibility.seesGiven printed shownTo oid gs == Visibility.Type.Visible) (members zone))
      everything = viewpoint == Viewpoint.Everything
      named = Maybe.mapMaybe (\oid -> Game.lookupObject oid gs >>= nameOf gs)
  pure
    SeatView.MkSeatView
      { SeatView.player = seat,
        SeatView.status = Player.status player,
        SeatView.team = Teams.teamOf (GameSettings.teams (MatchScope.settings (GameState.match gs))) seat,
        SeatView.archenemy = Archenemy.isArchenemy seat gs,
        SeatView.life = Player.life player,
        SeatView.counters = Player.counters player,
        SeatView.handSize = Natural.length (members Zone.Hand),
        SeatView.hand = hidden viewpoint Zone.Hand,
        SeatView.knownHand = foldMap (\pid -> knownHand pid gs seat) (viewerOf viewpoint),
        SeatView.librarySize = Natural.length (members Zone.Library),
        SeatView.library = hidden (if everything then Viewpoint.EverySeat else viewpoint) Zone.Library,
        SeatView.libraryNames = if everything then named (members Zone.Library) else [],
        SeatView.sideDeckNames = if everything then Map.mapMaybe (fmap (named . Foldable.toList) . Map.lookup seat) (GameState.sideDecks gs) else Map.empty,
        SeatView.graveyard = public Zone.Graveyard,
        SeatView.exile = public Zone.Exile,
        SeatView.ante = public Zone.Ante,
        SeatView.manaPool = Map.findWithDefault (Mana.MkMana []) seat (GameState.manaPool gs),
        SeatView.emptying = Mana.MkMana (Engine.Mana.emptying seat gs),
        SeatView.ringTemptations = Player.ringTemptations player,
        SeatView.speed = Player.speed player,
        SeatView.coolness = Player.coolness player,
        SeatView.designations = Player.designations player,
        SeatView.completedDungeons = Player.completedDungeons player,
        SeatView.draftNotes = Player.draftNotes player,
        SeatView.gameNotes = NoteList.gameNotesOf (Visibility.within viewpoint (Decide.privyTo seat gs)) player,
        SeatView.commanderDamage = Commander.commanderDamageTo seat gs,
        SeatView.psychicDamage = Player.psychicDamage player
      }

-- | CR 400.2: the cards in `seat`'s hand that `pid` cannot see now but is sure
-- are there, having seen them in this game: revealed (CR 701.20a), looked at (CR
-- 701.20e), put there in the open or shown by what logs no event
-- (Snapshots.handSights), as what they are now (CR 400.7). Read oldest event
-- first, from the latest card to leave that hand unseen, which may be any card
-- known before it.
--
-- `pid` can't tell two copies of one printing apart unless shown them together,
-- so a copy leaving in the open is one fewer known, whichever it was. What
-- changes every card alike (Painter's Servant) tells them apart no better; only
-- a perpetual change to one alone does
-- (docs/decisions/whether-identical-cards-are-two-options-because-one-was-seen.md).
knownHand :: PlayerId.PlayerId -> GameState.GameState -> PlayerId.PlayerId -> [ObjectView.ObjectView]
knownHand pid gs seat =
  let held = Game.zoneMembers Zone.Hand seat gs
      hidden = Set.fromList (filter (\oid -> Visibility.sees (Viewpoint.Seat pid) oid gs /= Visibility.Type.Visible) held)
      newestFirst = foldMap (Foldable.toList . Seq.reverse) (Turn.runningLog gs : fmap PastTurn.events (Foldable.toList (Seq.reverse (History.pastTurns (GameState.history gs)))))
      witnessed logged = Visibility.witnessed (Viewpoint.Seat pid) logged == Visibility.Type.Visible
      -- An owner no record gives may be this seat.
      ofSeat oid = maybe True (== seat) (Game.liveOrLastKnown Object.owner LastKnown.owner oid gs)
      leaving logged = case LoggedEvent.event logged of
        GameEvent.Moved moved | ZoneChange.from (Moved.change moved) == Zone.Hand, Game.leftOrigin (Moved.change moved) -> filter ofSeat (Foldable.toList (Moved.departures moved))
        GameEvent.LeftTheGame left | LeftTheGame.from left == Zone.Hand -> filter ofSeat [LeftTheGame.object left]
        _ -> []
      (since, cleared) = break (\logged -> not (witnessed logged) && not (Foldable.null (leaving logged))) newestFirst
      -- Every card in the hand at some time since.
      members = Set.fromList (held <> foldMap leaving since)
      sights =
        Map.fromListWith Map.union $ do
          (oid, sight) <- Map.toList (Map.mapMaybe (Map.lookup pid) (Map.restrictKeys (Snapshots.handSights (GameState.snapshots gs)) members))
          Monad.guard (Foldable.all ((< HandSight.before sight) . LoggedEvent.group) (Maybe.listToMaybe cleared))
          pure (HandSight.before sight, Map.singleton oid (False, seenAs (HandSight.before sight) oid (HandSight.characteristics sight)))
      printingOf oid = Game.liveOrLastKnown Object.source LastKnown.source oid gs
      changesIn rows = do
        row <- rows
        began <- Foldable.toList (Expiry.followsSince (ContinuousEffect.expiry row))
        pure (began, ContinuousEffect.modification row)
      -- The perpetual changes of a card and when each began.
      changesOf oid = changesIn (Maybe.fromMaybe [] (Game.liveOrLastKnown (const (Expiry.following oid gs)) LastKnown.perpetual oid gs))
      -- A sight of a card: when, what tells it from another copy, and as what.
      seenAs group oid characteristics = (group, (printingOf oid, fmap snd (filter ((<= group) . fst) (changesOf oid))), characteristics)
      -- Every perpetual change to any card, which all players saw begin.
      begun = changesIn (StoredEffects.continuousEffects (GameState.stored gs))
      -- Whether this card may be the one of that sight: it has each change that
      -- one had, and only such others as have begun since.
      couldBe oid (group, (printing, changes), _) =
        let mine = fmap snd (changesOf oid)
            newer = fmap snd (filter ((> group) . fst) begun)
         in printingOf oid == printing && Foldable.null (changes List.\\ mine) && Foldable.all (\change -> Foldable.elem change newer) (mine List.\\ changes)
      -- The cards an event showed in the hand, and whether each had just been
      -- drawn, so is none seen before.
      showing logged = case LoggedEvent.event logged of
        _ | not (witnessed logged) -> Map.empty
        GameEvent.Revealed revealed -> shownAs logged (Revealed.card revealed) (asDrawn (Revealed.cause revealed)) (Revealed.characteristics revealed)
        GameEvent.Looked looked -> shownAs logged (Looked.card looked) False (Looked.characteristics looked)
        _ -> Map.empty
      shownAs logged oid drawn characteristics = if Set.member oid members then Map.singleton oid (drawn, seenAs (LoggedEvent.group logged) oid characteristics) else Map.empty
      asDrawn cause = case cause of
        RevealCause.ForMiracle _ -> True
        RevealCause.AsDrawnUnder _ -> True
        RevealCause.Ordinary -> False
        RevealCause.LeavingFaceDown -> False
        RevealCause.LeavingFaceDownComponent -> False
        RevealCause.FaceDownSpell -> False
      -- One fewer of the copies this card may be, `others` aside. The sights left
      -- go to the copies left in order, so they don't tell which it was: the one
      -- dropped is the latest, first among those it matches unchanged.
      without others known oid =
        let closeness (group, (_, changes), _) = (Foldable.null (fmap snd (changesOf oid) List.\\ changes), group)
            copies = List.sortOn (closeness . snd) (Map.toList (Map.filter (couldBe oid) (Map.withoutKeys known others)))
            gone
              | Map.member oid known = Just oid
              | otherwise = fmap (fst . NonEmpty.last) (NonEmpty.nonEmpty copies)
            left = filter ((/= gone) . Just) (List.sort (fmap fst copies))
         in Map.union (Map.fromList (zip left (fmap snd copies))) (maybe known (\copy -> Map.delete copy known) gone)
      leave = without Set.empty
      -- Cards shown together. One may be a known copy that is not among them.
      look known shown =
        let place acc (oid, (drawn, seen)) = Map.insert oid seen (if drawn then acc else without (Set.delete oid (Map.keysSet shown)) acc oid)
         in Foldable.foldl' place known (Map.toList shown)
      arrive logged known = case LoggedEvent.event logged of
        GameEvent.Moved moved
          | witnessed logged ->
              Map.union (Map.fromSet (\oid -> seenAs (LoggedEvent.group logged) oid (arrivedAs moved oid)) (Set.intersection members (Set.fromList (Foldable.toList (Moved.arrivals moved))))) known
        _ -> known
      -- As it arrived, so a hidden change to it since is not shown; a melded
      -- permanent's later cards (CR 713.8), which the move does not snapshot,
      -- by their copiable values.
      arrivedAs moved oid = case Moved.arrived moved of
        Just snapshot | ObjectSnapshot.object snapshot == oid -> ObjectSnapshot.characteristics snapshot
        _ -> Maybe.fromMaybe (Projection.View.copiableCharacteristics oid gs) (Game.liveOrLastKnown (const (Projection.View.copiableCharacteristics oid gs)) LastKnown.copiable oid gs)
      go known unlogged events = case events of
        [] -> Foldable.foldl' look known unlogged
        logged : newer
          | (due, later) <- Map.spanAntitone (<= LoggedEvent.group logged) unlogged,
            not (Map.null due) ->
              go (Foldable.foldl' look known due) later events
          | not (Map.null (showing logged)) ->
              let (together, others) = break (Map.null . showing) events
               in go (look known (foldMap showing together)) unlogged others
          | otherwise -> go (Foldable.foldl' leave (arrive logged known) (leaving logged)) unlogged newer
      remembered = go Map.empty sights (reverse since)
   in if pid == seat || Set.null hidden
        then []
        else Maybe.mapMaybe (\oid -> fmap (\(_, _, characteristics) -> asLastSeen seat oid characteristics) (Map.lookup oid remembered)) (filter (\oid -> Set.member oid hidden) held)

-- | An object the viewer cannot see now by the characteristics it was last
-- seen with, and nothing else of it: which printing it was is theirs to
-- remember (docs/decisions/whether-two-printings-of-a-card-are-one-option.md).
asLastSeen :: PlayerId.PlayerId -> ObjectId.ObjectId -> ProjectedCharacteristics.ProjectedCharacteristics -> ObjectView.ObjectView
asLastSeen owner oid c =
  ObjectView.MkObjectView
    { ObjectView.object = oid,
      ObjectView.owner = owner,
      ObjectView.controller = Nothing,
      ObjectView.tapped = TapState.Untapped,
      ObjectView.damage = 0,
      ObjectView.counters = Map.empty,
      ObjectView.attachedTo = Nothing,
      ObjectView.characteristics = Just c,
      ObjectView.face = Nothing,
      ObjectView.foretellCostReduction = Nothing,
      ObjectView.ownEffects = Nothing,
      ObjectView.printedPowerToughness = Nothing,
      ObjectView.merged = Seq.empty,
      ObjectView.beneathCopy = Nothing,
      ObjectView.printed = Seq.empty,
      ObjectView.ability = Nothing,
      ObjectView.targets = [],
      ObjectView.modes = Seq.empty,
      ObjectView.announcedX = Nothing,
      ObjectView.divisions = Seq.empty,
      ObjectView.summoningSick = False,
      ObjectView.ringBearerFor = Nothing,
      ObjectView.protector = Nothing,
      ObjectView.classLevel = Nothing,
      ObjectView.unlockedHalves = Set.empty,
      ObjectView.designations = Set.empty,
      ObjectView.designationValues = Map.empty,
      ObjectView.tracker = Map.empty,
      ObjectView.onAdventure = False,
      ObjectView.ventureRoom = Nothing,
      ObjectView.chosen = ObjectChoices.empty,
      ObjectView.chosenCardNames = Map.empty,
      ObjectView.links = Seq.empty,
      ObjectView.affectedBy = Seq.empty,
      ObjectView.awaiting = Nothing,
      ObjectView.exiledBeforeGame = Nothing,
      ObjectView.commanderTax = Nothing,
      ObjectView.faceDownPile = Nothing
    }

-- | CR 110.5: an object's status for anyone; its characteristics (as projected,
-- CR 613, with CR 305.7's strip written in) for a seat that may see them, which
-- for a face-down permanent or spell is every seat (CR 708.2); the card behind
-- a face-down object for a seat that may look at it (CR 406.3, 708.5); its
-- characteristics under its own static abilities alone; the cards merged under
-- a merged permanent (CR 731.2); a noncreature permanent's copiable power and
-- toughness (CR 208.3); what a copy effect changed is beneath it, for a seat
-- that sees it face up (CR 707.2).
--
-- What a stack object targets, its modes, X and division are announced to every
-- seat (CR 601.2b-d / 602.2b / 603.3c-d), a card in a hand aside (mayName), but
-- of an ability it is not shown (concealedFrom) a seat is told only the targets. What the object has chosen (CR
-- 607.2d) is for a seat that sees it, less a secret choice to all but its
-- chooser and whoever controls them (CR 724.4). The event it waits for
-- (awaitedEvent), what it was exiled with before the game (CR 607.2n), a
-- commander's tax (CR 903.8) unless it is secret, and a face-down exiled card's
-- pile (CR 406.4) are for every seat.
objectView :: Viewpoint.Viewpoint -> GameState.GameState -> ObjectId.ObjectId -> Maybe ObjectView.ObjectView
objectView viewpoint gs oid = do
  object <- Game.lookupObject oid gs
  let seen = Visibility.sees viewpoint oid gs == Visibility.Type.Visible
      concealed = concealedFrom viewpoint gs oid
      -- CR 400.2: a card in a hand that is targeted or enchanted is not singled
      -- out to a seat that does not see it.
      mayName recipient = maybe True (Visibility.within viewpoint) (Visibility.recipientAudience recipient gs)
      public = publiclyFaceDown gs oid object
      faceDown = Facing.isFaceDown (Object.facing object) || Object.exiledFaceDown object
      -- A Killer Among Us's ruling: the acquisitions whose choice was made in
      -- secret by a player this viewpoint is not privy to.
      unprivy players = maybe False (\chooser -> not (Visibility.within viewpoint (Decide.privyTo chooser gs))) (Map.lookup PlayerChoice.SecretChooser players)
      secrets = Map.keysSet (Map.filter unprivy (ObjectChoices.players (Object.chosen object)))
      -- Of a secret choice's players, its chooser is shown and the player
      -- chosen is not.
      isChosenPlayer which = case which of
        PlayerChoice.ChosenPlayer _ -> True
        PlayerChoice.OtherChosenPlayers _ -> True
        PlayerChoice.Promised _ _ -> False
        PlayerChoice.SecretChooser -> False
        PlayerChoice.Targeted _ _ -> False
      chosen :: Chosen.Chosen a -> Map.Map Acquisition.Acquisition a
      chosen field = if public || seen then Map.withoutKeys (Game.choicesIn field (Object.chosen object)) secrets else Map.empty
      shown = showsCharacteristics viewpoint gs oid object
      gathered = Projection.gather gs
      (folded, decided) = Projection.projectFromDeciding gathered oid gs
      projected = Projection.withRulesTextStrip oid gs folded
      -- CR 208.3: a noncreature permanent has no power or toughness, so the
      -- numbers it would have as a creature are its copiable values' (CR
      -- 707.2), a face-down one's being CR 708.2's.
      printedPT = do
        Monad.guard (shown && Game.zoneOf oid gs == Just Zone.Battlefield && Set.notMember CardType.Creature (ProjectedCharacteristics.cardTypes projected))
        let copiable = Projection.View.copiableCharacteristics oid gs
        (,) <$> ProjectedCharacteristics.power copiable <*> ProjectedCharacteristics.toughness copiable
      -- The parts of the object's own static abilities (CR 604.1): an effect
      -- this object's text applies to itself is what that text says.
      ownOf = filter (maybe False ((== oid) . fst) . Projection.gEffect)
      own = ownOf gathered
      -- The card a face-down object is, on the board that shows it.
      looked = Projection.shownBoard oid gs
      lookedGathered = Projection.gather looked
      lookedOwn = ownOf lookedGathered
      -- CR 731.2: the components under the topmost one.
      under = case Object.source object of
        Source.OfMerge components -> NonEmpty.tail components
        _ -> []
      -- CR 702.140e: a merged permanent's copiable values hold every
      -- component's abilities, which are its cards' printed text.
      isMerged = not (Foldable.null under)
      -- A face-up component is public (CR 400.2); a face-down one is seen by
      -- whoever could look at the permanent were it face down (CR 708.5).
      mayLookAt component =
        not (Facing.isFaceDown (ShownComponent.facing component))
          || Visibility.sees viewpoint oid gs {GameState.objects = Map.insert oid object {Object.facing = ShownComponent.facing component} (GameState.objects gs)} == Visibility.Type.Visible
      named component = if mayLookAt component then fmap Just (componentName gs component) else Just Nothing
      -- CR 707.2 / 613.2a: under a copy effect's stamp (a stored row's laid
      -- in), the object's own values -- a token's or a copy's as created, a
      -- merge's, a conjured duplicate's -- or else its card's face.
      beneathCopy = do
        layerOne <- Game.lookupLayerOne oid gs
        _ <- Binding.copyEffectOf (Object.bindings layerOne)
        let uncopied = layerOne {Object.bindings = Binding.withoutCopyEffect (Object.bindings layerOne)}
        nameOf gs uncopied
  pure
    ObjectView.MkObjectView
      { ObjectView.object = oid,
        ObjectView.owner = Object.owner object,
        ObjectView.controller = Projection.View.controllerOf oid gs,
        ObjectView.tapped = Object.tapped object,
        ObjectView.damage = Object.damage object,
        ObjectView.counters = Count.countersGiven projected (Object.counters object),
        ObjectView.attachedTo = Monad.mfilter mayName (Object.attachedTo object),
        ObjectView.characteristics =
          if shown
            then Just projected
            else Nothing,
        ObjectView.face =
          if seen && faceDown
            then Just (Projection.projectFrom lookedGathered oid looked)
            else Nothing,
        ObjectView.ownEffects =
          if seen && faceDown
            then if isMerged || not (Foldable.null lookedOwn) then Just (Projection.projectFrom lookedOwn oid looked) else Nothing
            else if shown && (isMerged || not (Foldable.null own)) then Just (Projection.projectFrom own oid gs) else Nothing,
        ObjectView.printedPowerToughness = printedPT,
        ObjectView.merged = Seq.fromList (Maybe.mapMaybe named under),
        ObjectView.beneathCopy = if seen && not faceDown then beneathCopy else Nothing,
        ObjectView.printed = case Object.source object of
          Source.OfMerge (top NonEmpty.:| _) -> foldMap (printedCards gs) ((if seen then [top] else []) <> filter mayLookAt under)
          Source.OfMeld _ | seen -> printedIn gs (Game.componentsOf (Object.source object))
          Source.OfCard card | seen && Maybe.isNothing (Object.duplicate object) -> printedAs gs card
          _ -> Seq.empty,
        ObjectView.foretellCostReduction =
          if seen
            then Object.foretellCostReduction object
            else Nothing,
        ObjectView.ability = abilityView viewpoint gs oid,
        ObjectView.targets = filter mayName (Set.toList (Projection.View.targetsOfStackObject gs oid)),
        ObjectView.modes = if concealed then Seq.empty else Projection.View.modesOfStackObject gs oid,
        ObjectView.announcedX = Monad.guard (not concealed) *> Projection.View.announcedXOfStackObject gs oid,
        ObjectView.divisions = if concealed then Seq.empty else Projection.View.divisionsOfStackObject gs oid,
        ObjectView.summoningSick =
          Game.zoneOf oid gs == Just Zone.Battlefield
            && Set.member CardType.Creature (Projection.cardTypesOf oid gs)
            && not (Summoning.settledOrHasty (Maybe.fromMaybe (Object.owner object) (Projection.View.controllerOf oid gs)) oid gs),
        ObjectView.ringBearerFor = Object.ringBearerFor object,
        ObjectView.protector = Object.protector object,
        ObjectView.classLevel = Object.classLevel object,
        ObjectView.unlockedHalves = Object.unlockedHalves object,
        ObjectView.designations = Object.designations object,
        ObjectView.designationValues = Object.designationValues object,
        ObjectView.tracker = Game.trackerUnder (Game.acquisitionOf oid gs) oid gs,
        ObjectView.onAdventure = Set.member ExileMark.OnAdventure (Projection.View.exileMarksOf object),
        ObjectView.ventureRoom = Object.ventureRoom object,
        ObjectView.chosen =
          ObjectChoices.MkObjectChoices
            { ObjectChoices.colors = chosen Chosen.Colors,
              ObjectChoices.colorless = chosen Chosen.Colorless,
              ObjectChoices.subtype = chosen Chosen.Subtype,
              ObjectChoices.cardType = chosen Chosen.CardType,
              ObjectChoices.names = chosen Chosen.Names,
              ObjectChoices.players = if public || seen then Map.mapWithKey (\acquisition -> if Set.member acquisition secrets then Map.filterWithKey (\which _ -> not (isChosenPlayer which)) else id) (ObjectChoices.players (Object.chosen object)) else Map.empty,
              ObjectChoices.number = chosen Chosen.Number,
              ObjectChoices.numberBy = ObjectChoices.numberBy (Object.chosen object),
              ObjectChoices.objects = chosen Chosen.Objects,
              ObjectChoices.keyword = chosen Chosen.Keyword,
              ObjectChoices.printed = chosen Chosen.Printed,
              ObjectChoices.card = chosen Chosen.Card
            },
        ObjectView.chosenCardNames = Map.mapMaybe (\card -> fmap (Engine.Card.lookupName . Printing.card) (Game.printingOf card gs)) (chosen Chosen.Card),
        ObjectView.links = objectLinks gs oid,
        ObjectView.affectedBy = if shown then affectedBy viewpoint gs gathered (projected, decided) oid else Seq.empty,
        ObjectView.awaiting = awaitedEvent gs oid,
        -- CR 607.2n / 406.3: every such card was exiled face up, for every seat.
        ObjectView.exiledBeforeGame = Map.lookup oid (Links.exiledBeforeGame (GameState.links gs)),
        ObjectView.commanderTax = Monad.guard (seen || not (Commander.isSecret oid gs)) *> let owner = Object.owner object in Cost.commanderTax (Cost.asSpellProjected owner oid gs) owner oid gs,
        ObjectView.faceDownPile = Exile.pileOf oid gs >>= \pile -> Map.lookup pile (Exile.pileNumbers gs)
      }

-- | CR 708.2: whether an object is face down where every seat sees the
-- characteristics that gives it.
publiclyFaceDown :: GameState.GameState -> ObjectId.ObjectId -> Object.Object -> Bool
publiclyFaceDown gs oid object = Facing.isFaceDown (Object.facing object) && Foldable.elem (Game.zoneOf oid gs) [Just Zone.Battlefield, Just Zone.Stack]

-- | Whether `viewpoint` sees an object's characteristics as projected, a
-- face-down permanent's or spell's being public (CR 708.2) and any other
-- face-down card's being none (CR 406.3a).
showsCharacteristics :: Viewpoint.Viewpoint -> GameState.GameState -> ObjectId.ObjectId -> Object.Object -> Bool
showsCharacteristics viewpoint gs oid object =
  publiclyFaceDown gs oid object
    || (Visibility.sees viewpoint oid gs == Visibility.Type.Visible && not (Facing.isFaceDown (Object.facing object) || Object.exiledFaceDown object))

-- | CR 611: the sources whose continuous effects apply to `oid`, one entry for
-- each source and duration, oldest first (CR 613.7), given the board's gathered
-- effects and the fold of `oid` over them. What an effect does is never read,
-- only its layer (CR 613.1), or the rule a stored row naming `oid` changes (CR
-- 613.11) or event of `oid` it watches for (CR 614.1). A delayed trigger
-- referring to `oid` (CR 603.7c) is listed with them.
--
-- Left out: its own static abilities, and those of what is attached to it,
-- which its text and `attachedTo` show; the gathered parts neither a static
-- ability nor a stored effect has (Projection.gEffect); and a stored rule over
-- a class of objects (RestrictedCreatures.Matching).
affectedBy :: Viewpoint.Viewpoint -> GameState.GameState -> [Projection.Gathered] -> (ProjectedCharacteristics.ProjectedCharacteristics, Map.Map (ObjectId.ObjectId, Natural.Type.Natural) Bool) -> ObjectId.ObjectId -> Seq.Seq AffectedBy.AffectedBy
affectedBy viewpoint gs gathered (projected, decided) oid =
  let statics = do
        part <- gathered
        key@(source, _) <- Maybe.maybeToList (Projection.gEffect part)
        Monad.guard (Map.findWithDefault False key decided && source /= oid && Game.hostOf source gs /= Just oid)
        pure ((source, Nothing), (Projection.gTimestamp part, (Set.singleton (Projection.gLayer part), Set.empty, Set.empty)))
      grants = Projection.View.controlGrants gs
      stored = do
        row <- StoredEffects.continuousEffects (GameState.stored gs)
        Monad.guard (Projection.affectsUnder grants (ContinuousEffect.source row) oid (ContinuousEffect.affected row) projected gs)
        let layers = foldMap (Set.singleton . Projection.layer) (Projection.grantedDefiningParts (ContinuousEffect.modification row))
        pure ((ContinuousEffect.source row, Just (ContinuousEffect.expiry row)), (ContinuousEffect.timestamp row, (layers, Set.empty, Set.empty)))
      -- CR 613.7: the latest copy effect is the one layer 1a leaves. One
      -- following an attachment is that Aura's or Equipment's static ability.
      copied = do
        row <- Maybe.maybeToList (Game.latestStoredCopy oid gs)
        case ActiveCopy.covers row of
          CopyCoverage.These _ -> [((ActiveCopy.source row, Just (ActiveCopy.expiry row)), (ActiveCopy.timestamp row, (Set.singleton Layer.Copy, Set.empty, Set.empty)))]
          CopyCoverage.SourceHost _ -> []
          CopyCoverage.Attachment _ -> []
      ruled = fmap (\(source, expiry, timestamp, change) -> ((source, Just expiry), (timestamp, (Set.empty, Set.singleton change, Set.empty)))) (ruleChanges gs oid)
      waiting = fmap (\(source, timestamp, at) -> ((source, Nothing), (timestamp, (Set.empty, Set.empty, Set.singleton at)))) (delayedOn gs oid)
      entry ((source, expiry), (_, (layers, rules, triggers))) =
        AffectedBy.MkAffectedBy
          { AffectedBy.source = knownSource viewpoint gs source,
            AffectedBy.name = sourceName viewpoint gs gathered source,
            AffectedBy.layers = layers,
            AffectedBy.rules = rules,
            AffectedBy.triggers = triggers,
            AffectedBy.expiry = expiry
          }
   in Seq.fromList (fmap entry (List.sortOn (fst . snd) (Map.toList (Map.fromListWith (<>) (fmap (fmap (Bifunctor.first Semigroup.Min)) (statics <> stored <> copied <> ruled <> waiting))))))

-- | CR 603.7c: each delayed triggered ability referring to `oid`, by its source
-- and creation, and the step it triggers at the next beginning of. One waiting
-- for anything else, or for a step of a turn or player not said plainly, names
-- no step. A reflexive one (CR 603.12) waits for nothing.
delayedOn :: GameState.GameState -> ObjectId.ObjectId -> [(ObjectId.ObjectId, Timestamp.Timestamp, Maybe StepOfSeats.StepOfSeats)]
delayedOn gs oid =
  let seatsOf controller scope = case scope of
        TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer) -> Just (Map.keysSet (GameState.players gs))
        TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You) -> Just (Set.singleton controller)
        _ -> Nothing
      stepOf row = case TriggeredAbility.condition (DelayedTrigger.ability row) of
        TriggerCondition.StepBegins (StepBegins.MkStepBegins phase Nothing scope)
          | DelayedTrigger.window row == TurnWindow.AnyTurn ->
              fmap (\seats -> StepOfSeats.MkStepOfSeats phase seats Nothing) (seatsOf (DelayedTrigger.controller row) scope)
        _ -> Nothing
   in do
        row <- Foldable.toList (StoredEffects.delayedTriggers (GameState.stored gs))
        Monad.guard (not (Trigger.firesAtOnce row) && Foldable.elem oid (Binding.referents (DelayedTrigger.bindings row)))
        pure (DelayedTrigger.source row, DelayedTrigger.createdAt row, stepOf row)

-- | CR 613.11, 614.1: each stored row naming `oid`, by its source, expiry and
-- timestamp, and the rule it changes for it. One whose other object is gone
-- (CR 400.7) asks nothing any more.
ruleChanges :: GameState.GameState -> ObjectId.ObjectId -> [(ObjectId.ObjectId, Expiry.Expiry, Timestamp.Timestamp, RuleChange.RuleChange)]
ruleChanges gs oid =
  let rows = GameState.stored gs
      isHere other = Maybe.isJust (Game.lookupObject other gs)
      names side = side == RestrictedCreatures.Named oid
      -- A side's one object, where it is named rather than classed.
      single side = case side of
        RestrictedCreatures.Named other -> Just other
        RestrictedCreatures.Matching _ -> Nothing
      attackable target = case target of
        AttackTarget.OfPlayer _ -> True
        AttackTarget.OfPlaneswalker other -> isHere other
        AttackTarget.OfBattle other -> isHere other
      -- The players an aimed row bars, one each; a row barring some permanents
      -- only names no player whole.
      aims row = case ActiveAttackProhibition.aimedAt row of
        Nothing -> [Nothing]
        Just aim
          | Maybe.isJust (AimedAt.permanents aim) -> [Just aim]
          | otherwise -> fmap (\pid -> Just aim {AimedAt.defenders = AimedPlayers.BoundPlayer pid}) (filter (CombatRestriction.storedAimsAt gs row (AimedAt.defenders aim)) (Map.keys (GameState.players gs)))
      prohibited = do
        row <- StoredEffects.objectProhibitions rows
        Monad.guard (names (ActiveObjectProhibition.affected row))
        pure (ActiveObjectProhibition.source row, ActiveObjectProhibition.expiry row, ActiveObjectProhibition.timestamp row, RuleChange.Prohibited (ActiveObjectProhibition.what row))
      barred = do
        row <- StoredEffects.attackProhibitions rows
        Monad.guard (names (ActiveAttackProhibition.affected row))
        aim <- aims row
        pure (ActiveAttackProhibition.source row, ActiveAttackProhibition.expiry row, ActiveAttackProhibition.timestamp row, RuleChange.CannotAttack aim)
      sent = do
        row <- StoredEffects.attackRequirements rows
        Monad.guard (names (ActiveAttackRequirement.attacker row) && Foldable.all attackable (ActiveAttackRequirement.defender row))
        pure (ActiveAttackRequirement.source row, ActiveAttackRequirement.expiry row, ActiveAttackRequirement.timestamp row, RuleChange.MustAttack (ActiveAttackRequirement.defender row))
      blocks = do
        row <- StoredEffects.blockRequirements rows
        let blocker = ActiveBlockRequirement.blocker row
            attacker = ActiveBlockRequirement.attacker row
            blocked = attacker >>= single
            asked = Monad.guard (names blocker && Foldable.all isHere blocked) *> [RuleChange.MustBlock blocked]
            owed = Monad.guard (Foldable.any names attacker && Foldable.all isHere (single blocker)) *> [RuleChange.MustBeBlocked (single blocker)]
        change <- asked <> owed
        pure (ActiveBlockRequirement.source row, ActiveBlockRequirement.expiry row, ActiveBlockRequirement.timestamp row, change)
      replaced = do
        row <- StoredEffects.replacements rows
        change <- watchedOf gs oid row
        pure (ActiveReplacement.source row, ActiveReplacement.expiry row, ActiveReplacement.timestamp row, RuleChange.Replaced change)
   in prohibited <> barred <> sent <> blocks <> replaced

-- | The event of `oid` a stored replacement or prevention effect watches for
-- (CR 614.1, 615.1), where its pattern singles `oid` out as what the event
-- happens to: by the recipient it was given, by a slot its filter requires, or
-- as the source of a regeneration naming no other (CR 701.19a).
-- A damage source, a redirection's destination and an object only read are not
-- that. The pattern alone is read, never what happens instead.
watchedOf :: GameState.GameState -> ObjectId.ObjectId -> ActiveReplacement.ActiveReplacement -> [ReplacedEvent.ReplacedEvent]
watchedOf gs oid row =
  let requires :: Filter.Filter Keyword.Keyword -> Bool
      requires f = case f of
        Filter.IsBound slot -> Foldable.any (Foldable.any ((== Just oid) . Recipient.objectOf)) (Map.lookup slot (ActiveReplacement.slots row))
        Filter.And fs -> Foldable.any requires fs
        _ -> False
      when event holds = Monad.guard holds *> [event]
      damaged pattern' =
        (DamagePattern.whichRecipient pattern' >>= Recipient.objectOf) == Just oid
          || Foldable.any requires (DamagePattern.whatRecipient pattern')
   in case ActiveReplacement.effect row of
        ReplacementEffect.ZoneChangeR r -> when (ReplacedEvent.ZoneChange (ZoneChangePattern.whenDestination (ZoneChangeR.matching r))) (requires (ZoneChangePattern.whatObject (ZoneChangeR.matching r)))
        ReplacementEffect.DamageR r -> when ReplacedEvent.Damage (damaged (DamageR.matching r))
        ReplacementEffect.DestructionR r -> when ReplacedEvent.Destruction (maybe (Replacement.scopes gs (DestructionR.rewrite r) (ActiveReplacement.source row) oid) requires (DestructionR.matching r))
        ReplacementEffect.ManaR r -> when ReplacedEvent.TappedForMana (requires (ManaR.matching r))
        ReplacementEffect.EntryR _ -> []
        ReplacementEffect.CounterR _ -> []
        ReplacementEffect.TokenR _ -> []
        ReplacementEffect.TurnUpR _ -> []
        ReplacementEffect.AttachR _ -> []
        ReplacementEffect.TransformR _ -> []
        ReplacementEffect.SetInMotionR _ -> []
        ReplacementEffect.UntapR _ -> []
        ReplacementEffect.LifeLossR _ -> []
        ReplacementEffect.LifeGainR _ -> []
        ReplacementEffect.CounterLossR _ -> []
        ReplacementEffect.DrawR _ -> []
        ReplacementEffect.DrawCountR _ -> []
        ReplacementEffect.InstructionR _ -> []
        ReplacementEffect.DieRollR _ -> []
        ReplacementEffect.PerformerR _ -> []
        ReplacementEffect.BonusR _ -> []
        ReplacementEffect.GameLossR _ -> []
        ReplacementEffect.CounteringR _ -> []
        ReplacementEffect.PlaneswalkR _ -> []
        ReplacementEffect.PhaseR _ -> []

-- | The name of an effect's source: as this viewpoint sees it, or for one that
-- has left, as it last was (CR 113.7a), an ability having revealed its card (CR
-- 602.2a). Of several names (CR 612.7), one of its copiable ones.
sourceName :: Viewpoint.Viewpoint -> GameState.GameState -> [Projection.Gathered] -> ObjectId.ObjectId -> Maybe CardName.CardName
sourceName viewpoint gs gathered source =
  let oneOf now copiable =
        let names = ProjectedCharacteristics.names now
            own = Set.intersection names (ProjectedCharacteristics.names copiable)
         in Set.lookupMin (if Set.null own then names else own)
   in case Game.lookupObject source gs of
        Just object -> do
          Monad.guard (showsCharacteristics viewpoint gs source object)
          oneOf (Projection.projectFrom gathered source gs) (Projection.View.copiableCharacteristics source gs)
        Nothing -> do
          known <- Game.lastKnownOf source gs
          oneOf (LastKnown.characteristics known) (LastKnown.copiable known)

-- | An object's name by its own values, a copy's or a conjured duplicate's
-- (Game.copyStampOf), or else its card's face.
nameOf :: GameState.GameState -> Object.Object -> Maybe CardName.CardName
nameOf gs object = case Game.copyStampOf object of
  Just values -> Set.lookupMin (ProjectedCharacteristics.names values)
  Nothing -> fmap Face.name (Game.faceOfObject gs object)

-- | Every relation of `oid` to another object (Parun.Types.ObjectLink), for
-- every seat, each only while its other end is still the object it named (CR
-- 400.7). Linking a face-down card shows nothing of it: the other end words
-- it by its own view.
objectLinks :: GameState.GameState -> ObjectId.ObjectId -> Seq.Seq ObjectLink.ObjectLink
objectLinks gs oid =
  let onBattlefield x = Set.member x (GameState.battlefield gs)
      inExile = Set.member oid (GameState.exile gs)
      object = Game.lookupObject oid gs
      -- By position, so a new map is an arity error here: it gets an ObjectLink
      -- below or a line saying why no seat sees it.
      --
      -- - movedUntil: ReturnsWhenLeaves, through returnEnding.
      -- - exiledWith: ExiledWith, through Exile.exiledWith.
      -- - enteredWith, counteredWith: bookkeeping rules text reads (Lagrella,
      --   counter-linked filters).
      -- - exilePiles names no object; ObjectView.faceDownPile shows the pile.
      -- - exiledBeforeGame names no object; ObjectView.exiledBeforeGame shows it.
      -- - notes, notedCards, namedCopyChoices, cardsPlayed, damagePreventedBy:
      --   what is recorded is a value, a card's name or printing, a player or an
      --   amount, and no other object.
      Links.MkLinks _movedUntil haunting encoded hostedAt phasedOutWith _exiledWith _enteredWith _counteredWith _exilePiles _exiledBeforeGame _notes _notedCards _namedCopyChoices _cardsPlayed _damagePreventedBy = GameState.links gs
      -- Of a permanent, phased out or not, to one that is not gone.
      standing x = Game.zoneOf x gs == Just Zone.Battlefield
      -- The sides of each permanent still on the battlefield (Problematic Volcano).
      sides = fmap (\(x, side) -> ObjectLink.SideOf side x) (filter (onBattlefield . fst) (Map.toList (foldMap Object.sides object)))
   in Seq.fromList . (<> sides) . (<> fmap ObjectLink.PhasedOutWith (filter standing (Set.toList (Map.findWithDefault Set.empty oid phasedOutWith)))) . Maybe.catMaybes $
        [ fmap ObjectLink.ExiledWith (Exile.exiledWith oid gs),
          -- CR 610.3 / 610.4: the object returns the moment the permanent
          -- leaves, which its phasing out is not (CR 702.26d).
          do
            ending <- returnEnding gs oid
            case ending of
              ReturnEnding.Leaves x | Game.zoneOf x gs == Just Zone.Battlefield -> Just (ObjectLink.ReturnsWhenLeaves x)
              _ -> Nothing,
          -- CR 702.55b: the row outlives the haunted creature on purpose; the
          -- link is to the object it targeted, gone once that leaves.
          do
            x <- Map.lookup oid haunting
            Monad.guard (inExile && onBattlefield x)
            pure (ObjectLink.Haunts x),
          -- CR 702.99c: encoded while the card stays exiled and the creature on
          -- the battlefield.
          do
            x <- Map.lookup oid encoded
            Monad.guard (inExile && onBattlefield x)
            pure (ObjectLink.EncodedOn x),
          do
            x <- Map.lookup oid hostedAt
            Monad.guard (standing x)
            pure (ObjectLink.HostedAt x),
          -- CR 702.95e: unpaired once the partner leaves, before
          -- Parun.Engine.Soulbond's sweep clears both rows.
          do
            x <- fmap Pairing.partner (object >>= Object.paired)
            Monad.guard (onBattlefield x)
            pure (ObjectLink.PairedWith x),
          -- CR 723.3c: the copy stands while its permanent stays prepared.
          do
            o <- object
            x <- Prepare.preparedCopyOf o
            Monad.guard (Prepare.copyStands oid gs)
            pure (ObjectLink.PreparedCopyOf x),
          -- CR 607.1d / 201.5a: an emblem's creator, or the one a token's text
          -- names, while that is still the object it was (CR 400.7).
          do
            o <- object
            x <- Object.creator o Applicative.<|> Interchangeable.textCreator gs o
            Monad.guard (Map.member x (GameState.objects gs))
            pure (ObjectLink.CreatedBy x)
        ]

-- | CR 610.3 / 610.4: the event a moved or phased-out object waits for;
-- Nothing for one whose phase-in was held (Parun.Types.PhasedOut.Until).
returnEnding :: GameState.GameState -> ObjectId.ObjectId -> Maybe ReturnEnding.ReturnEnding
returnEnding gs oid =
  fmap ReturnWatch.ending (Map.lookup oid (Links.movedUntil (GameState.links gs))) Applicative.<|> do
    PhasedOut.Until _ ending _ <- Map.lookup oid (GameState.phasedOut gs)
    ending

-- | That event where it names no object, for every seat; objectLinks has the
-- one that does.
awaitedEvent :: GameState.GameState -> ObjectId.ObjectId -> Maybe AwaitedEvent.AwaitedEvent
awaitedEvent gs oid = do
  ending <- returnEnding gs oid
  case ending of
    ReturnEnding.Leaves _ -> Nothing
    ReturnEnding.OpponentCrowned watch -> Just (AwaitedEvent.OpponentCrowned (MonarchWatch.controller watch))
    ReturnEnding.Planeswalked _ _ -> Just AwaitedEvent.Planeswalked
    ReturnEnding.DieRolled watch -> Just (AwaitedEvent.DieRolled AwaitedRoll.MkAwaitedRoll {AwaitedRoll.controller = RollWatch.controller watch, AwaitedRoll.roll = RollWatch.roll watch})

-- | CR 731.2: a component of a merged permanent by the face it shows: its
-- own (ShownComponent.face), a conjured duplicate's name (Object.duplicate),
-- or else its card's front face.
componentName :: GameState.GameState -> ShownComponent.ShownComponent -> Maybe CardName.CardName
componentName gs component = case ShownComponent.face component of
  Just face -> Just face
  Nothing -> case ShownComponent.component component of
    MergeComponent.OfCard card | Just duplicate <- ComponentCard.duplicate card -> Set.lookupMin (ProjectedCharacteristics.names duplicate)
    other -> fmap (Face.name . NonEmpty.head . Card.faces) (Game.cardOfPrinting (Game.printingOfComponent other) gs)

-- | A melded component's cards are two (CR 713.8).
printedCards :: GameState.GameState -> ShownComponent.ShownComponent -> Seq.Seq PrintedCard.PrintedCard
printedCards gs = printedIn gs . Game.cardComponentsOf . ShownComponent.component

-- | These components' physical cards: none for a token, nor for a conjured
-- duplicate, which has the original's printing and is no card printed.
printedIn :: GameState.GameState -> Seq.Seq MergeComponent.MergeComponent -> Seq.Seq PrintedCard.PrintedCard
printedIn gs = foldMap $ \component -> case component of
  MergeComponent.OfCard card | Maybe.isNothing (ComponentCard.duplicate card) -> printedAs gs (ComponentCard.printing card)
  _ -> Seq.empty

-- | The physical card of this printing, if it is one in particular
-- (Printing.identity).
printedAs :: GameState.GameState -> PrintingId.PrintingId -> Seq.Seq PrintedCard.PrintedCard
printedAs gs card = maybe Seq.empty Seq.singleton $ do
  printing <- Game.printingOf card gs
  identity <- Printing.identity printing
  pure (PrintedCard.MkPrintedCard (Maybe.fromMaybe (Engine.Card.lookupName (Printing.card printing)) (Printing.filedAs printing)) identity)

-- | An ability's or effect's source, but for one in a hidden zone `viewpoint`
-- does not see (CR 400.2).
knownSource :: Viewpoint.Viewpoint -> GameState.GameState -> ObjectId.ObjectId -> Maybe ObjectId.ObjectId
knownSource viewpoint gs source = case Game.zoneOf source gs of
  Just zone | Game.isHiddenZone zone && Visibility.sees viewpoint source gs /= Visibility.Type.Visible -> Nothing
  _ -> Just source

-- | CR 113.7a / 602.2a: an ability on the stack by its source, where `viewpoint`
-- may know that object: one in a public zone, one it sees in a hidden zone, or
-- one that has left, which a seat can name only by what it witnessed; and
-- which ability it is. One `viewpoint` is not shown (Visibility.triggerAudience)
-- is an ability and no more.
abilityView :: Viewpoint.Viewpoint -> GameState.GameState -> ObjectId.ObjectId -> Maybe AbilityView.AbilityView
abilityView viewpoint gs oid =
  let hiddenSource object = case Object.source object of
        Source.OfTrigger triggered -> TriggeredAbilitySource.audience triggered >>= TriggerAudience.name
        _ -> Nothing
   in do
        object <- Game.lookupObject oid gs
        stacked <-
          if Object.zone object /= Zone.Stack
            then Nothing
            else case Object.source object of
              Source.OfAbility a -> Just (StackedAbility.Activated (ActivatedAbilitySource.ability a))
              Source.OfTrigger t -> Just (StackedAbility.Triggered (TriggeredAbilitySource.ability t))
              Source.OfInherentTrigger t -> Just (StackedAbility.Triggered (InherentTriggerSource.ability t))
              Source.OfCard _ -> Nothing
              Source.OfMeld _ -> Nothing
              Source.OfMerge _ -> Nothing
              Source.OfToken _ -> Nothing
              Source.OfEmblem _ -> Nothing
              Source.OfSpellCopy _ -> Nothing
              Source.OfCardCopy _ -> Nothing
        pure $
          if concealedFrom viewpoint gs oid
            then AbilityView.MkAbilityView Nothing Nothing Nothing
            else AbilityView.MkAbilityView (Game.abilitySourceOf oid gs >>= knownSource viewpoint gs) (hiddenSource object) (Just stacked)

-- | Whether an object on the stack is an ability `viewpoint` is not shown
-- (Visibility.triggerAudience).
concealedFrom :: Viewpoint.Viewpoint -> GameState.GameState -> ObjectId.ObjectId -> Bool
concealedFrom viewpoint gs oid = Game.isAbility oid gs && Visibility.sees viewpoint oid gs /= Visibility.Type.Visible
