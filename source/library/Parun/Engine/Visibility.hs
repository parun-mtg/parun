{-# LANGUAGE Safe #-}

-- | What one viewpoint may see of one object (CR 400.2). The one place that asks.
module Parun.Engine.Visibility where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map as Map
import qualified Data.Set as Set
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Conspiracy as Conspiracy
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Exile as Exile
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection.View as View
import qualified Parun.Engine.Shown as Shown
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.Audience as Audience
import qualified Parun.Types.BecameAttached as BecameAttached
import qualified Parun.Types.BecameTarget as BecameTarget
import qualified Parun.Types.BecameUnattached as BecameUnattached
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.ChoseSecretly as ChoseSecretly
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Looked as Looked
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RevealWindow as RevealWindow
import qualified Parun.Types.ShownCards as ShownCards
import qualified Parun.Types.Shows as Shows
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TriggerAudience as TriggerAudience
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Visibility as Visibility
import qualified Parun.Types.Voted as Voted
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- | Whether a viewpoint sees an object's face now. CR 724.4: for an object in
-- the game, a player also sees what each player they control sees; a card
-- outside the game (CR 400.11) is seen by its owner alone, never through
-- control.
sees :: Viewpoint.Viewpoint -> ObjectId.ObjectId -> GameState.GameState -> Visibility.Visibility
sees viewpoint oid gs = seesGiven (PlayerEffect.printedRows gs) viewpoint oid gs

-- `sees` over printedRows already taken of this same `gs`, for a caller asking
-- about several viewpoints or objects on one state.
seesGiven :: [PlayerEffect.PrintedRow] -> Viewpoint.Viewpoint -> ObjectId.ObjectId -> GameState.GameState -> Visibility.Visibility
seesGiven printed viewpoint oid gs = case viewpoint of
  Viewpoint.Seat pid ->
    revealedNow oid gs <> case Game.zoneOf oid gs of
      Nothing -> base printed (Just pid) oid gs
      Just _ -> foldMap (\seat -> base printed (Just seat) oid gs) (pid : controlledBy pid gs)
  Viewpoint.Public -> revealedNow oid gs <> base printed Nothing oid gs
  Viewpoint.EverySeat -> foldMap (\seat -> seesGiven printed (Viewpoint.Seat seat) oid gs) (Map.keys (GameState.players gs))
  Viewpoint.Everything -> Visibility.Visible

-- | Whether a viewpoint is told what only these players were.
within :: Viewpoint.Viewpoint -> Set.Set PlayerId.PlayerId -> Bool
within viewpoint audience = case viewpoint of
  Viewpoint.Seat pid -> Set.member pid audience
  Viewpoint.Public -> False
  Viewpoint.EverySeat -> not (Set.null audience)
  Viewpoint.Everything -> True

-- | Whether a viewpoint is shown a triggered ability with this audience.
shownTo :: Viewpoint.Viewpoint -> Maybe TriggerAudience.TriggerAudience -> Visibility.Visibility
shownTo viewpoint = visibleIf . maybe True (within viewpoint . TriggerAudience.seats)

-- | CR 701.20a.
revealedNow :: ObjectId.ObjectId -> GameState.GameState -> Visibility.Visibility
revealedNow oid gs =
  let live window = case window of
        RevealWindow.WhileOnStack sid -> Game.zoneOf sid gs == Just Zone.Stack -- CR 701.20a
        RevealWindow.UntilPriority -> True -- CR 701.20a, until Engine.performSettle closes it
        RevealWindow.UntilFirstTurn -> Turn.pregame gs -- CR 103.6b
        RevealWindow.DuringUpkeep turn -> TurnRegisters.turnNumber (GameState.turn gs) == turn && TurnRegisters.phase (GameState.turn gs) == Phase.Beginning BeginningStep.Upkeep -- CR 702.57b, until Engine.startStep closes it
   in visibleIf (Foldable.any (Foldable.any live . Object.revealed) (Game.lookupObject oid gs))

-- | Whether a viewpoint saw what a logged event showed: everyone sees a reveal
-- (CR 701.20a), only its audience a look (CR 701.20e, 724.4) or a ballot (CR
-- 701.38a) or a secret choice (A Killer Among Us's ruling), and everyone a
-- secret vote's ballots or a secret choice once revealed. An event in
-- the open (CR 400.2) is seen by everyone: a draw as the act alone (CR 121.1),
-- a move only when everyone saw the card leave (CR 603.10a) or arrive, and a
-- departure from the game only when everyone saw it leave. A triggered ability
-- is seen by its audience (triggerAudience), and an entry that has one of its
-- own by no one else (eventAudience).
witnessed :: Viewpoint.Viewpoint -> LoggedEvent.LoggedEvent -> Visibility.Visibility
witnessed viewpoint logged =
  visibleIf (viewpoint == Viewpoint.Everything) <> case LoggedEvent.event logged of
    _ | not (maybe True (within viewpoint) (LoggedEvent.audience logged)) -> Visibility.Obscured
    GameEvent.Revealed _ -> Visibility.Visible
    GameEvent.KeptDrawUnrevealed {} -> Visibility.Visible
    GameEvent.Looked looked -> visibleIf (within viewpoint (Looked.audience looked))
    GameEvent.Voted voted -> visibleIf (within viewpoint (Voted.audience voted) || (viewpoint == Viewpoint.Public && not (Voted.secret voted)))
    GameEvent.VoteFinished _ -> Visibility.Visible
    GameEvent.ChoseSecretly chose -> visibleIf (within viewpoint (ChoseSecretly.audience chose))
    GameEvent.ChoiceRevealed _ -> Visibility.Visible
    GameEvent.Announced _ -> Visibility.Visible -- CR 608.2d
    GameEvent.Moved moved -> visibleIf (Moved.seenLeaving moved || Moved.seenArriving moved)
    GameEvent.CardArrived change -> visibleIf (not (Game.isHiddenZone (ZoneChange.to change)))
    GameEvent.DamageDealt {} -> Visibility.Visible
    GameEvent.DamagePrevented {} -> Visibility.Visible
    GameEvent.Regenerated {} -> Visibility.Visible
    GameEvent.StepBegan {} -> Visibility.Visible
    GameEvent.SpellCast {} -> Visibility.Visible -- CR 601.2a, 708.4: as it is on the stack
    GameEvent.SpellCopied {} -> Visibility.Visible
    GameEvent.AbilityPutOntoStack {} -> Visibility.Visible
    GameEvent.BecameMonarch {} -> Visibility.Visible
    GameEvent.TookInitiative {} -> Visibility.Visible
    GameEvent.MulliganDeclared {} -> Visibility.Visible
    GameEvent.PickedToChooseStarter {} -> Visibility.Visible
    GameEvent.StartingPlayerDetermined {} -> Visibility.Visible
    GameEvent.Discarded {} -> Visibility.Visible
    GameEvent.Milled {} -> Visibility.Visible
    GameEvent.Drew {} -> Visibility.Visible
    GameEvent.AttackerDeclared {} -> Visibility.Visible
    GameEvent.BecameAttacked {} -> Visibility.Visible
    GameEvent.AttackersDeclared {} -> Visibility.Visible
    GameEvent.BandDeclared {} -> Visibility.Visible
    GameEvent.BecameBlocking {} -> Visibility.Visible
    GameEvent.AttackerBlocked {} -> Visibility.Visible
    GameEvent.AttackerUnblocked {} -> Visibility.Visible
    GameEvent.BlocksDeclared {} -> Visibility.Visible
    GameEvent.SpellCountered {} -> Visibility.Visible
    GameEvent.AbilityCountered {} -> Visibility.Visible
    GameEvent.LifeLost {} -> Visibility.Visible
    GameEvent.LifeGained {} -> Visibility.Visible
    GameEvent.AbilityActivated {} -> Visibility.Visible
    GameEvent.CountersPut {} -> Visibility.Visible
    GameEvent.PlayerCountersPut {} -> Visibility.Visible
    GameEvent.PlayerCountersRemoved {} -> Visibility.Visible
    GameEvent.CountersRemoved {} -> Visibility.Visible
    GameEvent.HalfUnlocked {} -> Visibility.Visible
    GameEvent.TurnedFaceUp {} -> Visibility.Visible
    GameEvent.Transformed {} -> Visibility.Visible
    GameEvent.BecameDesignated {} -> Visibility.Visible
    GameEvent.Mentored {} -> Visibility.Visible
    GameEvent.Exploited {} -> Visibility.Visible
    GameEvent.Convoked {} -> Visibility.Visible
    GameEvent.BecameCrewed {} -> Visibility.Visible
    GameEvent.TappedForKeyword {} -> Visibility.Visible
    GameEvent.Enlisted {} -> Visibility.Visible
    GameEvent.PermanentSacrificed {} -> Visibility.Visible
    GameEvent.AbilityTriggered triggered -> shownTo viewpoint (AbilityTriggered.audience triggered) -- CR 603.3: it goes on the stack
    GameEvent.ControlChanged {} -> Visibility.Visible
    GameEvent.VentureMarkerEntered {} -> Visibility.Visible
    GameEvent.BecameTarget {} -> Visibility.Visible
    GameEvent.BecameAttached {} -> Visibility.Visible
    GameEvent.BecameUnattached {} -> Visibility.Visible
    GameEvent.LeftTheGame left -> visibleIf (LeftTheGame.revealed left) -- CR 400.2, as a move out of its zone
    GameEvent.ArrivedUnseen {} -> Visibility.Visible
    GameEvent.LostTheGame {} -> Visibility.Visible
    GameEvent.LandPlayed {} -> Visibility.Visible
    GameEvent.ManifestedDread {} -> Visibility.Visible
    GameEvent.Instructed {} -> Visibility.Visible
    GameEvent.CommittedCrime {} -> Visibility.Visible
    GameEvent.Expended {} -> Visibility.Visible
    GameEvent.CostAnswered {} -> Visibility.Visible
    GameEvent.DieResultSettled {} -> Visibility.Visible
    GameEvent.RolledToVisit {} -> Visibility.Visible
    GameEvent.PlanarDieRolled {} -> Visibility.Visible
    GameEvent.TurnedUpOffDeck {} -> Visibility.Visible
    GameEvent.ChaosEnsued _ -> Visibility.Visible
    GameEvent.DaytimeChanged _ -> Visibility.Visible
    GameEvent.GameBegan -> Visibility.Visible
    GameEvent.ClassLevelSet {} -> Visibility.Visible
    GameEvent.TrackerChanged {} -> Visibility.Visible
    GameEvent.Plotted {} -> Visibility.Visible
    GameEvent.BecameTapped {} -> Visibility.Visible
    GameEvent.TappedToPay {} -> Visibility.Visible
    GameEvent.BecameUntapped {} -> Visibility.Visible
    GameEvent.TappedForMana {} -> Visibility.Visible
    GameEvent.ManaAdded {} -> Visibility.Visible
    GameEvent.ManaAbilityResolved {} -> Visibility.Visible
    GameEvent.CoinFlipped {} -> Visibility.Visible
    GameEvent.ActivatedAbilityResolved {} -> Visibility.Visible -- CR 602.2a: one from a hidden zone reveals its card
    GameEvent.TriggeredAbilityResolved triggered -> shownTo viewpoint (TriggeredAbilitySource.audience triggered)
    GameEvent.TriggeredAbilityFinished finished -> shownTo viewpoint (AbilityTriggered.audience finished)
    GameEvent.Resolving _ -> Visibility.Visible
    GameEvent.PermanentActed {} -> Visibility.Visible
    GameEvent.PlayerActed {} -> Visibility.Visible
    GameEvent.CountedAct {} -> Visibility.Visible
    GameEvent.StickerPut {} -> Visibility.Visible

-- | Who is shown an ability of `source` that triggered on this board under
-- `controller`, Nothing for every seat: where a hidden zone held its source, out
-- of public sight, its controller and whoever saw the source. No CR rule hides
-- it; Arena does
-- (docs/decisions/whether-a-trigger-from-a-hidden-zone-is-put-on-the-stack-in-the-open.md).
triggerAudience :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Maybe TriggerAudience.TriggerAudience
triggerAudience controller source gs = do
  zone <- Game.zoneOf source gs
  let printed = PlayerEffect.printedRows gs
      seenBy viewpoint = seesGiven printed viewpoint source gs == Visibility.Visible
  Monad.guard (Game.isHiddenZone zone && not (seenBy Viewpoint.Public))
  pure
    TriggerAudience.MkTriggerAudience
      { TriggerAudience.seats = Set.union (Decide.privyTo controller gs) (Set.fromList (filter (seenBy . Viewpoint.Seat) (Game.stillPlaying gs))),
        TriggerAudience.name = Set.lookupMin (ProjectedCharacteristics.names (View.copiableCharacteristics source gs))
      }

-- | CR 400.2: the only players told that this event happened to a card, where
-- saying so would single one out in a hand: becoming a target, enchanted or no
-- longer enchanted.
eventAudience :: GameEvent.GameEvent -> GameState.GameState -> Maybe (Set.Set PlayerId.PlayerId)
eventAudience event gs = case event of
  GameEvent.BecameTarget became -> recipientAudience (BecameTarget.targeted became) gs
  GameEvent.BecameAttached became -> recipientAudience (BecameAttached.host became) gs
  GameEvent.BecameUnattached became -> recipientAudience (BecameUnattached.host became) gs
  _ -> Nothing

-- | CR 400.2: the only players told which object a target or a host is, Nothing
-- for no limit: of a card in a hidden zone, its owner and whoever sees it there;
-- of one that has left it, its owner
-- (docs/decisions/whether-targeting-a-card-in-a-hand-reveals-it.md).
recipientAudience :: Recipient.Recipient -> GameState.GameState -> Maybe (Set.Set PlayerId.PlayerId)
recipientAudience recipient gs = do
  oid <- Recipient.objectOf recipient
  (zone, owner) <- Game.liveOrLastKnown (\obj -> (Object.zone obj, Object.owner obj)) (\known -> (LastKnown.zone known, LastKnown.owner known)) oid gs
  Monad.guard (Game.isHiddenZone zone && sees Viewpoint.Public oid gs /= Visibility.Visible)
  let seats = Set.union (Decide.privyTo owner gs) (Set.fromList (filter (\pid -> sees (Viewpoint.Seat pid) oid gs == Visibility.Visible) (Game.stillPlaying gs)))
  -- Forced: the log would keep a thunk, and this state with it.
  seq seats (pure seats)

-- | CR 400.2.
seenByEveryone :: ObjectId.ObjectId -> GameState.GameState -> Bool
seenByEveryone oid gs =
  let printed = PlayerEffect.printedRows gs
   in Foldable.all (\seat -> seesGiven printed (Viewpoint.Seat seat) oid gs == Visibility.Visible) (Game.stillPlaying gs)

-- | CR 400.2: each card in a hand and the other players who may see its face
-- now, bar one shown only by a reveal, which is logged. Over printedRows taken
-- of this same `gs`; a hand nothing shows is asked no further.
handsShown :: [PlayerEffect.PrintedRow] -> GameState.GameState -> Map.Map ObjectId.ObjectId (Set.Set PlayerId.PlayerId)
handsShown printed gs =
  Map.fromList
    ( do
        owner <- Map.keys (GameState.players gs)
        let shown = Foldable.any ((== ShownCards.Hand) . Shows.cards . snd) (PlayerEffect.shownGrantsGiven printed owner gs)
            mayBeShown seat = seat /= owner && (shown || not (Map.null (GameState.control gs)) || reviewsHandOf seat owner gs)
            seats = filter mayBeShown (Game.stillPlaying gs)
        Monad.guard (not (Foldable.null seats))
        oid <- Game.zoneMembers Zone.Hand owner gs
        let seers = filter (\seat -> seesGiven printed (Viewpoint.Seat seat) oid gs == Visibility.Visible) seats
        Monad.guard (not (Foldable.null seers))
        pure (oid, Set.fromList seers)
    )

-- | CR 724.4: the players this player controls, directly or through another they
-- control. By Parun.Engine.Decide.privyTo's reading, so a dormant row waiting for
-- its spell (CR 724.2) or one overwritten by a later control (CR 724.1a) lends no
-- sight.
controlledBy :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
controlledBy pid gs =
  filter (\seat -> (seat /= pid) && Set.member pid (Decide.privyTo seat gs)) (Map.keys (GameState.control gs))

-- One player's own sight, before CR 724.4, or with none what every player sees.
base :: [PlayerEffect.PrintedRow] -> Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Visibility.Visibility
base printed viewer oid gs = case Game.lookupObject oid gs of
  Nothing -> Visibility.Obscured
  Just obj -> case Game.zoneOf oid gs of
    Nothing -> visibleIf (Foldable.elem (Object.owner obj) viewer) -- CR 400.11
    Just Zone.Library -> visibleIf (Shown.shownTo printed viewer oid gs) -- CR 401.2, 401.5
    Just Zone.Stack
      | Source.OfTrigger triggered <- Object.source obj,
        Just audience <- TriggeredAbilitySource.audience triggered ->
          visibleIf (Foldable.any (\pid -> Set.member pid (TriggerAudience.seats audience)) viewer)
    Just Zone.Hand ->
      if Game.keptFaceDown oid gs
        then Visibility.Obscured -- CR 121.8, 708.5
        else visibleIf (Foldable.any (\pid -> reviewsHandOf pid (Object.owner obj) gs) viewer) <> visibleIf (Shown.shownTo printed viewer oid gs) -- CR 400.2
    Just Zone.Exile -> visibleIf (maybe (not (Object.exiledFaceDown obj)) (\pid -> Exile.mayLookAtGiven printed pid oid gs) viewer) -- CR 406.3
    -- A supplementary deck's cards are face down (CR 314.6, 701.31b, 701.51b,
    -- 730.5a; the Unstable FAQ's Contraption back), owner included (CR 708.5).
    Just Zone.Command | Set.member oid (Game.supplementaryDeckIds gs) -> Visibility.Obscured
    Just zone -> case Object.facing obj of
      Facing.FaceUp -> Visibility.Visible
      Facing.FaceDown _
        | zone == Zone.Battlefield || zone == Zone.Stack -> visibleIf (Foldable.any (\pid -> View.controllerOf oid gs == Just pid) viewer) <> visibleIf (Shown.shownTo printed viewer oid gs) -- CR 708.5
        | Conspiracy.isFaceDownConspiracy oid gs -> visibleIf (Foldable.any (\pid -> View.controllerOf oid gs == Just pid) viewer) -- CR 315.7
        | Commander.isSecret oid gs -> visibleIf (Foldable.elem (Object.owner obj) viewer) -- CR 903.8: its owner alone may cast it
        | otherwise -> Visibility.Obscured -- CR 708.5

-- | CR 402.3, with a teammate's hand under CR 808.5, 809.7 and 810.5. CR 811.5
-- allows the latter in Alternating Teams only between teammates seated next to
-- each other, read as CR 811.4's limit reads it (Game.neighbours); see
-- docs/decisions/whether-alternating-teams-teammates-review-hands-across-an-emptied-seat.md.
reviewsHandOf :: PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> Bool
reviewsHandOf pid owner gs =
  let settings = MatchScope.settings (GameState.match gs)
      beside = Foldable.elem owner (Game.neighbours pid gs)
   in pid == owner || Teams.sameTeam (Game.teams gs) pid owner && (not (GameSettings.alternatingTeams settings) || beside)

-- | CR 401.6. A grant showing the card to its owner alone is a look, not a
-- reveal. Over printedRows taken of this same `gs`.
--
-- Unprinted: a grant's matching Filter (Shows.matching), which this ignores.
-- Parun.EffectLintSpec's "no card narrows a shown top card or face-down
-- creature by a Filter" keeps it out of card data.
revealedTop :: [PlayerEffect.PrintedRow] -> PlayerId.PlayerId -> GameState.GameState -> Maybe ObjectId.ObjectId
revealedTop printed pid gs =
  let reveals (_, grant) = Shows.cards grant == ShownCards.TopOfLibrary && Shows.to grant == Audience.Everyone
   in if Foldable.any reveals (PlayerEffect.shownGrantsGiven printed pid gs) then Game.shownTop pid gs else Nothing

visibleIf :: Bool -> Visibility.Visibility
visibleIf seen = if seen then Visibility.Visible else Visibility.Obscured
