{-# LANGUAGE Safe #-}

-- The sole casing on TriggerCondition (CR 603.2): does this condition match
-- this event, given the game it happened in?
module Parun.Engine.Event.Match where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Defender as Defender
import qualified Parun.Engine.DieResult as Rolled
import qualified Parun.Engine.Event.Binding as Event.Binding
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as ProjectionView
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Saga as Saga
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityAddsMana as AbilityAddsMana
import qualified Parun.Types.AbilityFacts as AbilityFacts
import qualified Parun.Types.AbilityPutOntoStack as AbilityPutOntoStack
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Types.AbilityWatch as AbilityWatch
import qualified Parun.Types.ActedCards as ActedCards
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.AttachDirection as AttachDirection
import qualified Parun.Types.AttachmentEnd as AttachmentEnd
import qualified Parun.Types.AttachmentTrigger as AttachmentTrigger
import qualified Parun.Types.AttackCompany as AttackCompany
import qualified Parun.Types.AttackCount as AttackCount
import qualified Parun.Types.AttackMeasure as AttackMeasure
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackedSubject as AttackedSubject
import qualified Parun.Types.AttackedTrigger as AttackedTrigger
import qualified Parun.Types.AttackerBlocked as AttackerBlocked
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.AttackerTarget as AttackerTarget
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.AttackerUnblocked as AttackerUnblocked
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BattlefieldCandidate as BattlefieldCandidate
import qualified Parun.Types.BecameAttached as BecameAttached
import qualified Parun.Types.BecameAttacked as BecameAttacked
import qualified Parun.Types.BecameBlocking as BecameBlocking
import qualified Parun.Types.BecameDesignated as BecameDesignated
import qualified Parun.Types.BecameTapped as BecameTapped
import qualified Parun.Types.BecameTarget as BecameTarget
import qualified Parun.Types.BecameUnattached as BecameUnattached
import qualified Parun.Types.BecameUntapped as BecameUntapped
import qualified Parun.Types.BecomesTapState as BecomesTapState
import qualified Parun.Types.BecomesTargetedTrigger as BecomesTargetedTrigger
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.BlockCount as BlockCount
import qualified Parun.Types.BlockProducer as BlockProducer
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.BlocksDeclared as BlocksDeclared
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastOrigin as CastOrigin
import qualified Parun.Types.CastUnderWay as CastUnderWay
import qualified Parun.Types.CastWindow as CastWindow
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.CausingEntry as CausingEntry
import qualified Parun.Types.ChaosCause as ChaosCause
import qualified Parun.Types.ChapterMoment as ChapterMoment
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ClassLevelChange as ClassLevelChange
import qualified Parun.Types.CoinFlipTrigger as CoinFlipTrigger
import qualified Parun.Types.CoinFlipped as CoinFlipped
import qualified Parun.Types.CommittedCrime as CommittedCrime
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ControlChanged as ControlChanged
import qualified Parun.Types.ControlDirection as ControlDirection
import qualified Parun.Types.ControlSubject as ControlSubject
import qualified Parun.Types.ControlTrigger as ControlTrigger
import qualified Parun.Types.Copies as Copies
import qualified Parun.Types.CostAnswer as CostAnswer
import qualified Parun.Types.CostAnswered as CostAnswered
import qualified Parun.Types.CostAnsweredTrigger as CostAnsweredTrigger
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.CounterChange as CounterChange
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.CountersPlaced as CountersPlaced
import qualified Parun.Types.CrewRole as CrewRole
import qualified Parun.Types.CrewerTrigger as CrewerTrigger
import qualified Parun.Types.Crewing as Crewing
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePrevented as DamagePrevented
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DeclarationTrigger as DeclarationTrigger
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.Discarded as Discarded
import qualified Parun.Types.DrawnUnder as DrawnUnder
import qualified Parun.Types.Drew as Drew
import qualified Parun.Types.Enlisted as Enlisted
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntryBearer as EntryBearer
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.Expended as Expended
import qualified Parun.Types.ExploitTrigger as ExploitTrigger
import qualified Parun.Types.Exploited as Exploited
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.FlipOutcome as FlipOutcome
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.HalfUnlocked as HalfUnlocked
import qualified Parun.Types.History as History
import qualified Parun.Types.Instructed as Instructed
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.KeptDrawUnrevealed as KeptDrawUnrevealed
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.LandPlayed as LandPlayed
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.Links as Links
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.ManaAbilityResolved as ManaAbilityResolved
import qualified Parun.Types.ManaAdded as ManaAdded
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManifestedDread as ManifestedDread
import qualified Parun.Types.Mentored as Mentored
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.PastTurn as PastTurn
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PermanentBecomesDesignated as PermanentBecomesDesignated
import qualified Parun.Types.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Types.PermanentWasSacrificed as PermanentWasSacrificed
import qualified Parun.Types.PermanentsDealDamageToPlayer as PermanentsDealDamageToPlayer
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlacesSticker as PlacesSticker
import qualified Parun.Types.PlanarDieRolled as PlanarDieRolled
import qualified Parun.Types.PlanarDieTrigger as PlanarDieTrigger
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerActsOn as PlayerActsOn
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCountersPlaced as PlayerCountersPlaced
import qualified Parun.Types.PlayerDrawsNthCard as PlayerDrawsNthCard
import qualified Parun.Types.PlayerExpends as PlayerExpends
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerIsDealtDamage as PlayerIsDealtDamage
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlaysLand as PlaysLand
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerated as Regenerated
import qualified Parun.Types.Removal as Removal
import qualified Parun.Types.RemovalIs as RemovalIs
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.RevealTiming as RevealTiming
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.RevealedThisWay as RevealedThisWay
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RowSource as RowSource
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.SpellWasCopied as SpellWasCopied
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.StepOrdinal as StepOrdinal
import qualified Parun.Types.StickerPut as StickerPut
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TappedForKeyword as TappedForKeyword
import qualified Parun.Types.TappedForMana as TappedForMana
import qualified Parun.Types.TappedForManaTrigger as TappedForManaTrigger
import qualified Parun.Types.TappedPermanent as TappedPermanent
import qualified Parun.Types.TappedToPay as TappedToPay
import qualified Parun.Types.TargetedSubject as TargetedSubject
import qualified Parun.Types.TrackerChange as TrackerChange
import qualified Parun.Types.TrackerPlace as TrackerPlace
import qualified Parun.Types.TrackerTrigger as TrackerTrigger
import qualified Parun.Types.TransformTrigger as TransformTrigger
import qualified Parun.Types.Transformed as Transformed
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeringMove as TriggeringMove
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnedFaceUp as TurnedFaceUp
import qualified Parun.Types.TurnedFaceUpTrigger as TurnedFaceUpTrigger
import qualified Parun.Types.TurnedUpOffDeck as TurnedUpOffDeck
import qualified Parun.Types.UnblockedTrigger as UnblockedTrigger
import qualified Parun.Types.VentureMarkerEntered as VentureMarkerEntered
import qualified Parun.Types.VisitRoll as VisitRoll
import qualified Parun.Types.WatchedAbility as WatchedAbility
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- CR 508.3a / 608.2i: this object's attack declarations this turn, which leave
-- out CR 508.4's creature put onto the battlefield attacking.
declarationsOf :: ObjectId.ObjectId -> GameState.GameState -> Int
declarationsOf bearer gs =
  let declaredIt event = case event of
        GameEvent.AttackerDeclared (AttackerDeclared.MkAttackerDeclared oid _ _ _ _ _) -> oid == bearer
        _ -> False
   in Foldable.length (Seq.filter (declaredIt . LoggedEvent.event) (Turn.eventsThisTurn gs))

-- CR 508.3: whether `event` fires a Parun.Types.AttackTrigger. A declared
-- attacker is read off `board`, CR 603.10's sample (admittedAt), so an
-- Equipment CR 704.5n has unattached since still equips it (data/scenarios's
-- super-soldier-serum-fires-though-the-attack-toll-knocks-it-off-its-host).
attacks :: Filter.Context -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> [LoggedEvent.LoggedEvent] -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> AttackTrigger.AttackTrigger -> GameEvent.GameEvent -> Bool
attacks context board atEvent groupEvents gs bearer you trigger event = case (trigger, event) of
  (AttackTrigger.Attacker t, GameEvent.AttackerDeclared d) ->
    let attacker = AttackerDeclared.attacker d
     in Event.Binding.admittedAt context board atEvent gs attacker (AttackerTrigger.creature t)
          && attackerTargetHolds context atEvent gs bearer you (AttackerTrigger.target t) d
          && attackCompanyHolds context board atEvent gs attacker (AttackerTrigger.company t) d
          && case AttackerTrigger.frequency t of
            TriggerFrequency.EveryTime -> True
            -- The declaration being matched is already in the log.
            TriggerFrequency.FirstTimeEachTurn -> declarationsOf attacker gs <= 1
          -- Asked of the game the event left (CR 603.2), never re-checked (CR
          -- 603.4) (data/scenarios's
          -- ruby-daring-tracker-triggers-though-the-big-attacker-dies-before-the-trigger-is-put).
          && maybe True (Condition.holds (Projection.viewWithLastKnownAnywhere atEvent) context atEvent bearer) (AttackerTrigger.while t)
  -- CR 508.3b / 508.3e: once per target, Event.Trigger.batchScoped collapsing
  -- the declaration's group. Only the target CR 508.1b announced answers.
  (AttackTrigger.Attacked t, GameEvent.BecameAttacked payload) ->
    let attackerHolds = maybe True (\relation -> PlayerRelation.holds (Game.teams gs) relation you (BecameAttacked.attacker payload)) (AttackedTrigger.attacker t)
        -- CR 508.5: a planeswalker answers through its controller, and only
        -- where the kinds admit one
        -- (docs/decisions/how-often-rigo-draws-for-a-player-and-their-planeswalker.md).
        attackedOf kinds whose attacked =
          Set.member (Game.attackTargetKind attacked) kinds
            && maybe False whose (Defender.playerOf Projection.viewWithLastKnownAnywhere attacked gs)
        attackedHolds = case (AttackedTrigger.attacked t, BecameAttacked.target payload) of
          (AttackedSubject.Related relation kinds, attacked) -> attackedOf kinds (PlayerRelation.holds (Game.teams gs) relation you) attacked
          (AttackedSubject.NamedBySource which kinds, attacked) -> attackedOf kinds (\player -> Set.member player (SourceContext.sourcePlayersOf Projection.viewWithLastKnownAnywhere which bearer gs)) attacked
          (AttackedSubject.Source, AttackTarget.OfPlaneswalker attacked) -> attacked == bearer
          (AttackedSubject.Source, AttackTarget.OfBattle attacked) -> attacked == bearer
          (AttackedSubject.PlayerWho condition, AttackTarget.OfPlayer attacked) -> attackedPlayerHolds attackerNamed atEvent bearer condition attacked
          _ -> False
        -- CR 508.3e: "an opponent attacks a player with a lower life total than
        -- them" reads the attacking player too, one of several under CR 805.10b.
        attackerNamed = context {Filter.slotPlayers = Map.insert Binding.attackingPlayer (Set.singleton (BecameAttacked.attacker payload)) (Filter.slotPlayers context)}
        -- Only the creatures attacking this target, and for CR 508.3e only the
        -- attacking player's (docs/decisions/whom-attumas-merfolk-attack.md).
        countHolds = case AttackedTrigger.attackers t of
          Nothing -> True
          Just count -> reachesFloor count (fmap (declaredPower gs) (Foldable.toList (Event.Binding.attackedBy board atEvent gs bearer you t payload)))
     in attackerHolds && attackedHolds && countHolds
  -- CR 508.3c / 508.3d: once per declaration, the declaring player read off the
  -- event rather than TurnRegisters.activePlayer (CR 805.10a). A team's
  -- combined attack (CR 805.10b) is matched off its first admitted declarer's
  -- event
  -- (data/scenarios/planechase/cr-805-10b-valor-s-reach-counts-the-team-s-two-attackers-across-both-members.json,
  -- data/scenarios/planechase/cr-805-10b-city-of-the-daleks-triggers-once-when-both-planar-team-members-attack.json).
  (AttackTrigger.Declaration t, GameEvent.AttackersDeclared attacker) ->
    let relation = DeclarationTrigger.player t
        declaring = Event.Binding.declaringPlayers gs bearer context t you attacker
        leads =
          not (Event.Binding.combinedDeclaration context t)
            || Foldable.find
              declaring
              ( do
                  GameEvent.AttackersDeclared p <- fmap LoggedEvent.event groupEvents
                  pure p
              )
              == Just attacker
     in Filter.relationHolds context relation you attacker
          && leads
          && case DeclarationTrigger.attackers t of
            Nothing -> True
            Just count -> reachesFloor count (fmap (declaredPower gs) (Foldable.toList (Event.Binding.admittedAttackers board atEvent gs bearer you (AttackCount.filter count) declaring)))
          && case DeclarationTrigger.frequency t of
            TriggerFrequency.EveryTime -> True
            -- An earlier declaration that fell short of the count spends
            -- nothing
            -- (docs/decisions/what-a-short-attack-spends-of-desert-were-worms-first-time.md).
            -- The one being matched is already in the log.
            TriggerFrequency.FirstTimeEachTurn ->
              let qualifies declared = case DeclarationTrigger.attackers t of
                    Nothing -> True
                    Just count ->
                      reachesFloor
                        count
                        (fmap stampedPower (filter (Event.Binding.admitsAttacker board atEvent gs bearer you (AttackCount.filter count) . AttackerDeclared.attacker) declared))
               in Foldable.length (filter qualifies (declarationsBy attacker gs)) <= 1
          -- Asked of the game the event left, never re-checked (CR 603.4)
          -- (data/scenarios's
          -- the-chief-warg-triggers-though-the-big-attacker-dies-before-the-trigger-is-put).
          && maybe True (Condition.holds (Projection.viewWithLastKnownAnywhere atEvent) context atEvent bearer) (DeclarationTrigger.while t)
  -- CR 702.22c: the members the count admits, off the declaration's board sample.
  (AttackTrigger.Banded count, GameEvent.BandDeclared members) ->
    reachesFloor count (fmap (declaredPower gs) (filter (Event.Binding.admitsAttacker board atEvent gs bearer you (AttackCount.filter count)) (Set.toList members)))
  -- CR 508.3f / 509.1h: the event answers, never Combat.blockers, which is the
  -- board at scan time (data/scenarios's
  -- cloak-of-confusion-fires-though-the-block-toll-knocks-it-off-its-host).
  (AttackTrigger.Unblocked t, GameEvent.AttackerUnblocked u) -> Event.Binding.admittedAt context board atEvent gs (AttackerUnblocked.attacker u) (UnblockedTrigger.creature t)
  _ -> False

-- CR 508.3c / 107.1b: whether declared creatures with these powers, measured,
-- reach the floor, negative powers included.
reachesFloor :: AttackCount.AttackCount -> [Integer] -> Bool
reachesFloor count powers = case AttackCount.measure count of
  AttackMeasure.Creatures -> Natural.length powers >= AttackCount.floor count
  AttackMeasure.TotalPower -> Foldable.sum powers >= toInteger (AttackCount.floor count)

-- The power AttackerDeclared stamped on this creature as it attacked, the
-- latest declaration's when it attacked in several combat phases.
declaredPower :: GameState.GameState -> ObjectId.ObjectId -> Integer
declaredPower gs oid =
  Maybe.fromMaybe 0 . Maybe.listToMaybe $
    do
      GameEvent.AttackerDeclared d <- reverse (fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs)))
      Monad.guard (AttackerDeclared.attacker d == oid)
      pure (stampedPower d)

-- The power stamped on a declaration's snapshot, which a creature has (CR 302.4).
stampedPower :: AttackerDeclared.AttackerDeclared -> Integer
stampedPower = Maybe.fromMaybe 0 . PC.power . ObjectSnapshot.characteristics . AttackerDeclared.snapshot

-- CR 508.3c: each declaration `attacker` made this turn, oldest first: the
-- turn's AttackerDeclared events for that player, cut at each
-- GameEvent.AttackersDeclared closing one.
declarationsBy :: PlayerId.PlayerId -> GameState.GameState -> [[AttackerDeclared.AttackerDeclared]]
declarationsBy attacker gs =
  let go pending events = case events of
        [] -> []
        GameEvent.AttackerDeclared d : rest
          | AttackerDeclared.attackingPlayer d == attacker -> go (d : pending) rest
        GameEvent.AttackersDeclared p : rest
          | p == attacker -> reverse pending : go [] rest
        _ : rest -> go pending rest
   in go [] (fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs)))

-- CR 508.3a: whether the declared attacker is attacking what the trigger asks.
attackerTargetHolds :: Filter.Context -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> AttackerTarget.AttackerTarget -> AttackerDeclared.AttackerDeclared -> Bool
attackerTargetHolds context atEvent gs bearer you target d = case target of
  AttackerTarget.AnyTarget -> True
  -- CR 508.5 / 508.5a resolve an attacked planeswalker to its controller, and
  -- Combat.declareAttackers stamped that player onto the event.
  AttackerTarget.Defending relation -> PlayerRelation.holds (Game.teams gs) relation you (AttackerDeclared.defender d)
  -- CR 508.1b's announcement, not CR 508.5's defending player: they differ for
  -- a battle (CR 310.9d). CR 608.2h's record stands in for the bearer alone.
  AttackerTarget.Permanent f ->
    let admits attacked = maybe False (\view -> Filter.matches context view f) (Projection.viewWithLastKnown bearer gs attacked)
     in case AttackerDeclared.target d of
          AttackTarget.OfPlayer _ -> False
          AttackTarget.OfPlaneswalker attacked -> admits attacked
          AttackTarget.OfBattle attacked -> admits attacked
  -- CR 508.3a: the player alone, not their planeswalker or battle.
  AttackerTarget.PlayerWho condition -> case AttackerDeclared.target d of
    AttackTarget.OfPlayer attacked -> attackedPlayerHolds context atEvent bearer condition attacked
    AttackTarget.OfPlaneswalker _ -> False
    AttackTarget.OfBattle _ -> False

-- CR 508.3a / 508.3e, asked of the game the event left (CR 603.2).
attackedPlayerHolds :: Filter.Context -> GameState.GameState -> ObjectId.ObjectId -> Condition.Type.Condition -> PlayerId.PlayerId -> Bool
attackedPlayerHolds context atEvent bearer condition attacked = Condition.holds (Projection.viewWithLastKnownAnywhere atEvent) context atEvent bearer (Condition.forCandidate attacked condition)

-- CR 506.5 / 506.6 / 702.149a: whether the rest of the declaration is what the
-- trigger asks.
attackCompanyHolds :: Filter.Context -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> AttackCompany.AttackCompany -> AttackerDeclared.AttackerDeclared -> Bool
attackCompanyHolds context board atEvent gs attacker company d = case company of
  AttackCompany.AnyCompany -> True
  -- "The ONLY creature declared": one number, never a floor.
  AttackCompany.Alone AloneAmong.EveryAttacker -> AttackerDeclared.count d == 1
  -- CR 506.6: a player, and no other creature declared attacking that player.
  AttackCompany.Alone AloneAmong.AttackersOfItsPlayer -> case AttackerDeclared.target d of
    AttackTarget.OfPlayer attacked -> Foldable.notElem (AttackTarget.OfPlayer attacked) (Map.elems (Map.delete attacker (declaredTargets gs)))
    _ -> False
  -- Each companion is read off the declaration's board sample (admittedAt, CR
  -- 603.10), so one CR 704.5g has destroyed since still has its power.
  AttackCompany.WithAnother f ->
    let admits other = other /= attacker && Event.Binding.admittedAt context board atEvent gs other f
     in Foldable.any admits (Map.keys (declaredTargets gs))

-- CR 506.5 / 506.6 / 702.149a: this combat's declaration, each declared
-- attacker with its CR 508.1b target. Not Combat.attackers, from which CR
-- 704.5g's death may already have removed a co-attacker (data/scenarios's
-- jiang-yanggu-alone-ignores-an-attacker-whose-co-attacker-died-after-the-declaration).
-- Leaves out a creature lost before CR 508.1k
-- (docs/decisions/attacks-alone-after-a-sacrificed-co-attacker.md).
declaredTargets :: GameState.GameState -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget
declaredTargets gs = Map.fromList (fmap (\d -> (AttackerDeclared.attacker d, AttackerDeclared.target d)) (Count.declaredThisCombat gs))

-- CR 509.3e under BlockProducer.ByEffect: one effect records a
-- GameEvent.BecameBlocking per arrival, each carrying the same sets before and
-- after, so only the least arrival answers the crossing (the Jarkeld scenarios
-- in data/scenarios/combat-cost).
answersEffectCrossing :: ObjectId.ObjectId -> Set.Set ObjectId.ObjectId -> Set.Set ObjectId.ObjectId -> Bool
answersEffectCrossing blocker before after = Set.lookupMin (Set.difference after before) == Just blocker

-- CR 509.3: whether `event` fires a Parun.Types.BlockTrigger. Every creature is
-- read off `board`, since CR 704.5m may bury an Aura before the scan
-- (data/scenarios's
-- super-soldier-serum-fires-though-the-block-toll-knocks-it-off-its-host).
--
-- A count's creatures come off the event, never off Combat.blockers, which by
-- the scan holds every later arrival too (CR 603.3, 614.16).
blocks :: Filter.Context -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> BlockTrigger.BlockTrigger -> GameEvent.GameEvent -> Bool
blocks context board atEvent gs (BlockTrigger.MkBlockTrigger role creature count frame _ _) event =
  let admits = Event.Binding.admittedAt context board atEvent gs
      -- CR 509.3b / 509.3d: the count's Filter, read in the frame of `named`,
      -- the end `creature` admitted (BlockTrigger.frame).
      admitsOther named = Event.Binding.admittedAt (Event.Binding.counterpartContext context board atEvent gs frame named) board atEvent gs
      tally others = Natural.length . Set.filter (\x -> admits x others)
   in case (role, count, event) of
        -- CR 509.3a: the grouped event, once per declaration. CR 509.4's
        -- creature put onto the battlefield blocking records only a
        -- GameEvent.BecameBlocking.
        (BlockRole.Blocker, BlockCount.Once, GameEvent.BlocksDeclared d) -> admits (BlocksDeclared.blocker d) creature
        -- CR 509.3e: the grouped event, so "one or more" fires once.
        -- Combat.exchangeBlocks records it too (the Jarkeld scenarios in
        -- data/scenarios/combat-cost).
        (BlockRole.Blocker, BlockCount.AtLeast n others, GameEvent.BlocksDeclared d) ->
          admits (BlocksDeclared.blocker d) creature && tally others (BlocksDeclared.blocked d) >= n
        -- CR 509.3b: the pairwise event. The producer guard is its last
        -- sentence (data/scenarios/combat-cost's
        -- cr-509-3b-a-creature-put-onto-the-battlefield-blocking-never-blocked).
        (BlockRole.Blocker, BlockCount.EachCreature others, GameEvent.BecameBlocking b) ->
          BecameBlocking.producer b /= BlockProducer.PutOntoBattlefield
            && admits (BecameBlocking.blocker b) creature
            && admitsOther (BecameBlocking.blocker b) (BecameBlocking.attacker b) others
        -- CR 509.3c: recorded each time an attacker goes from unblocked to
        -- blocked. Never GameEvent.BecameBlocking, one per blocker
        -- (data/scenarios/keyword-trigger's "CR 509.3c two blockers on one
        -- attacker still gain 1, not 2").
        (BlockRole.Attacker, BlockCount.Once, GameEvent.AttackerBlocked a) -> admits (AttackerBlocked.attacker a) creature
        -- CR 509.3d: once per blocker. The producer is deliberately not read: a
        -- creature put onto the battlefield blocking (CR 509.4) triggers it too
        -- (data/scenarios/combat-cost/cr-509-3d-a-creature-put-onto-the-battlefield-blocking-it-triggers-flanking.json)
        (BlockRole.Attacker, BlockCount.EachCreature others, GameEvent.BecameBlocking b) ->
          admits (BecameBlocking.attacker b) creature && admitsOther (BecameBlocking.attacker b) (BecameBlocking.blocker b) others
        -- CR 509.3e: the becoming, once per declaration. `>=`, never `==`.
        (BlockRole.Attacker, BlockCount.AtLeast n others, GameEvent.AttackerBlocked a) ->
          admits (AttackerBlocked.attacker a) creature && tally others (AttackerBlocked.blockers a) >= n
        -- CR 509.3e / 509.4: one arrival joining an attacker already blocked,
        -- crossing the floor. BecameBlocking.attackerWasBlocked is set exactly
        -- when CR 509.3c withholds GameEvent.AttackerBlocked, so this arm and
        -- the one above split every arrival between them
        -- (Parun.KeywordTriggerSpec's CreatureBecomesBlockedByAtLeast group).
        (BlockRole.Attacker, BlockCount.AtLeast n others, GameEvent.BecameBlocking (BecameBlocking.MkBecameBlocking {BecameBlocking.blocker = blocker, BecameBlocking.attacker = attacker, BecameBlocking.producer = BlockProducer.PutOntoBattlefield, BecameBlocking.attackerWasBlocked = True, BecameBlocking.blockersBefore = before})) ->
          admits attacker creature && tally others before < n && tally others (Set.insert blocker before) >= n
        -- The same crossing by one simultaneous effect (Combat.switchBlockers),
        -- answered once (the Jarkeld scenarios in data/scenarios/combat-cost).
        (BlockRole.Attacker, BlockCount.AtLeast n others, GameEvent.BecameBlocking (BecameBlocking.MkBecameBlocking {BecameBlocking.blocker = blocker, BecameBlocking.attacker = attacker, BecameBlocking.producer = BlockProducer.ByEffect after, BecameBlocking.attackerWasBlocked = True, BecameBlocking.blockersBefore = before})) ->
          admits attacker creature && answersEffectCrossing blocker before after && tally others before < n && tally others after >= n
        _ -> False

-- CR 702.122e: how many times this Vehicle has become crewed this turn; CR
-- 400.7's new object counts afresh.
crewingsOf :: ObjectId.ObjectId -> GameState.GameState -> Int
crewingsOf bearer gs =
  let crewedIt event = case event of
        GameEvent.BecameCrewed ev -> Crewing.vehicle ev == bearer
        _ -> False
   in Foldable.length (Seq.filter (crewedIt . LoggedEvent.event) (Turn.eventsThisTurn gs))

-- Which of the turn's matching casts by this caster this one is, counting from
-- one; Nothing for a cast the log does not hold. Earlier ones are read through
-- their CR 608.2i snapshots.
--
-- Positional (Game.castsBefore), not a count of the whole log, which may hold
-- later casts too (data/scenarios/event-trigger's
-- cr-601-2i-three-copies-cast-in-one-resolution-fire-clarion-spirit-once).
--
-- Unprinted: a pooled atom (Filter.Shares at AnyObject's Permanents,
-- GraveyardCards or BoundAt) in a spell filter that also carries an ordinal.
-- Each earlier cast is matched against the live pools rather than its own board
-- (CR 603.2), so Parun.FilterPositionLintSpec's castTriggerCriteria admits the
-- atom only in a cast trigger with no ordinal.
castOrdinal :: Filter.Context -> Filter.Type.Filter Keyword.Type.Keyword -> Maybe Zone.Zone -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Maybe Natural.Type.Natural
castOrdinal context predicate fromZone caster spell gs =
  let counted cast =
        SpellWasCast.player cast == caster
          && maybe True (\z -> SpellWasCast.zone cast == Just z) fromZone
          && maybe False (\view -> Filter.matches context view predicate) (Count.snapshotView (Projection.viewWithLastKnownAnywhere gs) context gs (EventShape.SpellCast CastWindow.BeforeEvaluated) (GameEvent.SpellCast cast))
   in fmap ((1 +) . Natural.length . filter counted) (Game.castsBefore spell gs)

-- CR 805.4d: the active players whose step this is, among those the scope
-- names.
stepPlayers :: GameState.GameState -> ObjectId.ObjectId -> TurnScope.TurnScope -> PlayerId.PlayerId -> [PlayerId.PlayerId]
stepPlayers gs bearer scope own =
  let named = Count.scopePlayers (Projection.viewWithLastKnownAnywhere gs) (Projection.sourceContext gs (Just own) bearer) gs
   in filter (Turn.scopeNames named gs scope own) (Turn.activePlayers gs)

-- CR 603.2b: is this the step the StepBegins names, at its ordinal, on a turn
-- its scope admits? The StepBegins condition's match, and a draw trigger's step.
stepBeginsAdmits :: (PlayerRef.PlayerRef -> Maybe [PlayerId.PlayerId]) -> GameState.GameState -> PlayerId.PlayerId -> StepBegins.StepBegins -> StepBegan.StepBegan -> Bool
stepBeginsAdmits scopeNamed gs you (StepBegins.MkStepBegins wanted ordinal scope) (StepBegan.MkStepBegan began active) =
  let admits nth = case nth of
        StepOrdinal.OfTurn n -> n == stepsOfKindBegun wanted gs
        StepOrdinal.FirstOfGame -> firstOfGame wanted active gs
   in began == wanted
        && Foldable.all admits ordinal
        && Turn.turnScopeAdmits scopeNamed gs scope active you

-- CR 500.1 / 603.2b: is the step under way the active player's first of the
-- wanted kind this game? Read off History.pastTurns, so a step CR 500.11
-- skipped does not count (the hold-the-perimeter-* scenarios).
firstOfGame :: Phase.Phase -> PlayerId.PlayerId -> GameState.GameState -> Bool
firstOfGame wanted active gs =
  let earlier = do
        past <- Foldable.toList (History.pastTurns (GameState.history gs))
        Monad.guard (Foldable.elem active (PastTurn.activePlayers past))
        GameEvent.StepBegan (StepBegan.MkStepBegan phase _) <- fmap LoggedEvent.event (Foldable.toList (PastTurn.events past))
        Monad.guard (ofKind wanted phase)
        pure ()
   in stepsOfKindBegun wanted gs == 1 && Foldable.null earlier

-- CR 500.1 / 121.1: the step under way, and how many cards the player had drawn
-- this turn before it began; Nothing before the turn's first step.
drawsBeforeStep :: PlayerId.PlayerId -> GameState.GameState -> Maybe (StepBegan.StepBegan, Natural.Type.Natural)
drawsBeforeStep drawer gs =
  let logged = fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs))
      lastBegan =
        Maybe.listToMaybe
          ( do
              (i, GameEvent.StepBegan b) <- reverse (zip [0 :: Int ..] logged)
              pure (i, b)
          )
      drawsIn events =
        Natural.length
          ( do
              GameEvent.Drew (Drew.MkDrew who _ _ _) <- events
              Monad.guard (who == drawer)
              pure ()
          )
   in fmap (\(i, b) -> (b, drawsIn (take i logged))) lastBegan

-- CR 603.2b: how many steps of the wanted kind have begun this turn, counting
-- the one being matched. Right at scan time only because
-- Parun.Engine.Engine.placePendingTriggers scans at every priority boundary.
stepsOfKindBegun :: Phase.Phase -> GameState.GameState -> Natural.Type.Natural
stepsOfKindBegun wanted = Natural.length . filter (ofKind wanted) . Turn.stepsBegun

-- CR 505.1b: is a step one of the wanted kind -- any main phase for a main
-- phase, the step itself for any other?
ofKind :: Phase.Phase -> Phase.Phase -> Bool
ofKind wanted phase = if isMainPhase wanted then isMainPhase phase else phase == wanted

-- CR 505.1: the precombat and postcombat main phases, and no step of any other.
isMainPhase :: Phase.Phase -> Bool
isMainPhase phase = case phase of
  Phase.PrecombatMain -> True
  Phase.PostcombatMain -> True
  Phase.Beginning _ -> False
  Phase.Combat _ -> False
  Phase.Ending _ -> False

-- CR 122: the holder, count before and count after of a counter event moving
-- the trigger's kind its way; Nothing for every other event. CR 122.6: a
-- placement off the battlefield does not count, asked of the event's snapshot
-- so a card's filter need not ask a zone of a permanent the counter killed (the
-- mikey-and-leo scenarios).
countersMoved :: GameState.GameState -> PlayerId.PlayerId -> CounterTrigger.CounterTrigger -> GameEvent.GameEvent -> Maybe (Either PlayerId.PlayerId ObjectId.ObjectId, Natural.Type.Natural, Natural.Type.Natural)
countersMoved gs you counterTrigger event =
  let wanted = admitsKind (CounterTrigger.kind counterTrigger)
   in case (CounterTrigger.motion counterTrigger, event) of
        (CounterMotion.Put relation, GameEvent.CountersPut (CountersPlaced.MkCountersPlaced putter oid kind before after snapshot))
          | wanted kind && ObjectSnapshot.zone snapshot == Zone.Battlefield && PlayerRelation.holds (Game.teams gs) relation you putter -> Just (Right oid, before, after)
        (CounterMotion.Put relation, GameEvent.PlayerCountersPut (PlayerCountersPlaced.MkPlayerCountersPlaced putter pid kind before after))
          | admitsPlayerKind (CounterTrigger.kind counterTrigger) kind && PlayerRelation.holds (Game.teams gs) relation you putter -> Just (Left pid, before, after)
        (CounterMotion.Removed relation, GameEvent.CountersRemoved (CounterChange.MkCounterChange oid kind before after _ remover _))
          | wanted kind && Foldable.all (\admitted -> maybe False (PlayerRelation.holds (Game.teams gs) admitted you) remover) relation -> Just (Right oid, before, after)
        (CounterMotion.TakenOff relation, GameEvent.CountersRemoved change)
          | wanted (CounterChange.kind change) && not (Set.null (Event.Binding.counterTakers gs you relation event)) -> Just (Right (CounterChange.object change), CounterChange.before change, CounterChange.after change)
        _ -> Nothing

-- CR 110.1: whether counters removed came off a permanent. A placement is
-- confined to one by countersMoved.
leftPermanent :: GameEvent.GameEvent -> Bool
leftPermanent event = case event of
  GameEvent.CountersRemoved change -> ObjectSnapshot.zone (CounterChange.snapshot change) == Zone.Battlefield
  _ -> True

-- CR 122.1: whether the trigger names a counter of this kind on an object.
admitsKind :: Either PlayerCounterKind.PlayerCounterKind (WhichCounters.WhichCounters Keyword.Type.Keyword) -> CounterKind.CounterKind Keyword.Type.Keyword -> Bool
admitsKind which kind = case which of
  Right (WhichCounters.OfKind named) -> kind == named
  Right WhichCounters.OfAnyKind -> True
  Left _ -> False

-- CR 122.1 / 107.14: whether the trigger names a counter of this kind on a
-- player.
--
-- Unprinted: a player's kind on a Self holder, a holder admitting no player,
-- or a removal, which nothing here matches; Parun.CardSpec's "no card writes a
-- player's counter kind on a trigger no player placement reaches" keeps it out
-- of card data.
admitsPlayerKind :: Either PlayerCounterKind.PlayerCounterKind (WhichCounters.WhichCounters Keyword.Type.Keyword) -> PlayerCounterKind.PlayerCounterKind -> Bool
admitsPlayerKind which kind = case which of
  Right (WhichCounters.OfKind _) -> False
  Right WhichCounters.OfAnyKind -> True
  Left named -> kind == named

-- CR 122.6: whether this event put counters of a kind the trigger names on this
-- holder.
placedOn :: Either PlayerCounterKind.PlayerCounterKind (WhichCounters.WhichCounters Keyword.Type.Keyword) -> Either PlayerId.PlayerId ObjectId.ObjectId -> GameEvent.GameEvent -> Bool
placedOn which holder event = case event of
  GameEvent.CountersPut placed -> holder == Right (CountersPlaced.object placed) && admitsKind which (CountersPlaced.kind placed) && ObjectSnapshot.zone (CountersPlaced.snapshot placed) == Zone.Battlefield
  GameEvent.PlayerCountersPut placed -> holder == Left (PlayerCountersPlaced.player placed) && admitsPlayerKind which (PlayerCountersPlaced.kind placed)
  _ -> False

-- CR 603.2: "for the first time each turn" -- the turn's first logged event
-- `admits` takes is in the matched event's group; True for none. By group,
-- never by value: two combats can deal equal damage events
-- (raphael-tag-team-tough-adds-one-combat-though-it-connects-in-both). With no
-- group in hand (Event.Delayed.matchesTrigger) it compares by value.
firstThisTurn :: (GameEvent.GameEvent -> Bool) -> [LoggedEvent.LoggedEvent] -> GameEvent.GameEvent -> GameState.GameState -> Bool
firstThisTurn admits groupEvents event gs =
  case Foldable.find (admits . LoggedEvent.event) (Turn.eventsThisTurn gs) of
    Nothing -> True
    Just first
      | Foldable.any ((== event) . LoggedEvent.event) groupEvents -> Foldable.any ((== LoggedEvent.group first) . LoggedEvent.group) groupEvents
      | otherwise -> LoggedEvent.event first == event

-- CR 602.2b / 603.2: when this logged event used an ability of `bearer` whose
-- controller `admits`, if it did: an activation as it was logged, and a
-- triggered ability with the event it triggered on, though logged only as it is
-- gathered, and after that event where that was itself an activation. A mana
-- ability is no use
-- (docs/decisions/whether-a-mana-ability-is-the-first-ability-the-cosplayzer-copies.md);
-- a triggered one is never logged (CR 605.4a).
usedMoment :: (PlayerId.PlayerId -> Bool) -> ObjectId.ObjectId -> LoggedEvent.LoggedEvent -> Maybe (EventGroup.EventGroup, Bool)
usedMoment admits bearer logged = case LoggedEvent.event logged of
  GameEvent.AbilityActivated activated
    | AbilityWasActivated.source activated == bearer, Maybe.isJust (AbilityWasActivated.ability activated), admits (AbilityWasActivated.player activated) -> Just (LoggedEvent.group logged, False)
  GameEvent.AbilityTriggered record
    | AbilityTriggered.source record == TriggerSource.OfObject bearer, admits (AbilityTriggered.controller record) -> Just (Maybe.fromMaybe (LoggedEvent.group logged) (AbilityTriggered.firedIn record), True)
  _ -> Nothing

-- CR 601.2c: whether the condition admits this targeting. The filters read
-- `atEvent`'s view, last known information once gone; `chosenOnly` drops a
-- target no player chose.
targetingAdmitted :: Filter.Context -> GameState.GameState -> GameState.GameState -> PlayerId.PlayerId -> BecomesTargetedTrigger.BecomesTargetedTrigger -> BecameTarget.BecameTarget -> Bool
targetingAdmitted context atEvent gs you c t =
  Set.member (BecameTarget.kind t) (BecomesTargetedTrigger.kinds c)
    && PlayerRelation.holds (Game.teams gs) (BecomesTargetedTrigger.relation c) you (BecameTarget.controller t)
    && Foldable.all (\family -> BecameTarget.keyword t == Just family) (BecomesTargetedTrigger.sourceKeyword c)
    && Foldable.all (\f -> maybe False (\view -> Filter.matches context view f) (Projection.viewWithLastKnownAnywhere atEvent (BecameTarget.source t))) (BecomesTargetedTrigger.sourceFilter c)
    && Foldable.all (\f -> not (Foldable.any (maybe False (\view -> Filter.matches context view f) . Projection.viewWithLastKnownAnywhere atEvent) (BecameTarget.changedBy t))) (BecomesTargetedTrigger.exceptChangedBy c)
    && (BecameTarget.chosen t || not (BecomesTargetedTrigger.chosenOnly c))

-- CR 601.2c: the first admitted event this turn that made this player or object
-- a target, whichever of "any target" and "target permanent" named it.
firstTargetingOf :: Filter.Context -> GameState.GameState -> GameState.GameState -> PlayerId.PlayerId -> BecomesTargetedTrigger.BecomesTargetedTrigger -> Recipient.Recipient -> Maybe BecameTarget.BecameTarget
firstTargetingOf context atEvent gs you c targeted =
  Foldable.find
    (\t -> Recipient.sameReferent (BecameTarget.targeted t) targeted && targetingAdmitted context atEvent gs you c t)
    ( do
        GameEvent.BecameTarget t <- Foldable.toList (fmap LoggedEvent.event (Turn.eventsThisTurn gs))
        pure t
    )

-- CR 603.6a: the permanent the trigger watches entered the battlefield. Read
-- off `board`, CR 603.10's battlefield immediately after the entry, not the
-- live one, where what pumped it may be buried (data/scenarios/card-trigger's
-- cr-603-6a-a-kongming-that-entered-as-a-3-3-pays-nothing-*). Never the Moved
-- event's snapshot, the object as it was in the zone it left (CR 603.6b).
enters :: Filter.Context -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> EntersTrigger.EntersTrigger -> GameEvent.GameEvent -> Bool
enters context board atEvent gs bearer you t event =
  let watched entrant = case EntersTrigger.permanent t of
        ActingPermanent.Self -> entrant == bearer
        ActingPermanent.Matching f -> maybe False (\view -> Filter.matches context view f) (Event.Binding.postEventView board atEvent gs entrant)
      admitted moved =
        -- Record.recordMintedArrival's pseudo-move, which a resolving copy of a
        -- permanent spell does not make (CR 111.13).
        (ZoneChange.from (Moved.change moved) == Zone.Battlefield || not (EntersTrigger.created t))
          && not (Set.member (ZoneChange.from (Moved.change moved)) (EntersTrigger.excluding t))
          && (Moved.enteredTransformed moved || not (EntersTrigger.transformed t))
   in case event of
        GameEvent.Moved moved
          | Just zc <- Game.enteredBattlefieldChange event ->
              admitted moved && watched (ZoneChange.object zc) && (EntersTrigger.created t || entryTriggers gs you bearer zc)
        _ -> False

-- CR 603.6c: the permanent the trigger watches left the battlefield for a
-- destination it admits. An empty destination set admits leaving the game too
-- (CR 800.4a, 730.4a); a named one does not. The `/= Battlefield` guard is
-- against recordMintedArrival's pseudo-move. LeavesTrigger.removal reads
-- Moved.removal (CR 701.8a, 701.21a; the Karmic Justice and Urza's Miter
-- scenarios).
--
-- Matched on ZoneChange.departed, never the CR 400.7 incarnation the card
-- became: CR 603.10a looks back. An owned destination reads CR 400.3's owner.
--
-- - Matching reads its Filter off CR 608.2h's last known information: the
--   graveyard card would answer "you control" for its owner (CR 108.4a). A
--   Filter comparing against other candidates (CR 608.2d) reads `before`
--   instead, which still holds one that left in the same event, cut to the
--   range of influence (CR 801.11).
-- - Attached reads the departed host's own record: CR 704.5m and 704.5n act in
--   the same SBA batch, so the bearer no longer says what it was attached to.
-- - Haunted, Bound and Chosen compare ids (CR 702.55b, 603.7c, 607.2d, 607.5).
--
-- Every member of a Batching.OneOrMore batch answers True; `batchScoped` plus
-- eventTriggers' dedup fires it once (CR 603.2c).
leaves :: Map.Map SlotName.SlotName Binding.Type.Binding -> Filter.Context -> Maybe GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> LeavesTrigger.LeavesTrigger -> GameEvent.GameEvent -> Bool
leaves bindings context before gs bearer you t event =
  let destinations = LeavesTrigger.destinations t
      -- CR 602.2: "while you're activating" an ability under the keyword named.
      activatedBy designator activation =
        AbilityWasActivated.player activation == you
          && Foldable.any (Keyword.designates designator) (AbilityFacts.keyword (AbilityWasActivated.facts activation))
      reaches to departed (OwnedZone.MkOwnedZone zone owner) =
        to == zone
          && (PlayerRelation.perspectiveFree owner || maybe False (PlayerRelation.holds (Game.teams gs) owner you) (Game.ownerWithLastKnown departed gs))
      -- CR 603.10a: the bearer's host as the event found it, which CR 704.5n
      -- has since unattached it from. Only a creature on that board counts (CR
      -- 301.5a).
      --
      -- Unprinted: a leaves trigger asking after a host that need not be a
      -- creature, a Fortification's or a wider Aura's (CR 301.6, 303.4b);
      -- Parun.FilterPositionLintSpec's "CR 301.5a / 303.4b no card asks
      -- IsHostOfSource of a leaving permanent unless its host is a creature"
      -- keeps it out of card data.
      lookedBack = maybe context (\filed -> context {Filter.sourceAttachedTo = Monad.mfilter (\host -> Projection.isCreatureOf host filed) (Game.hostWithLastKnown bearer filed)}) before
      watched departed = case LeavesTrigger.permanent t of
        LeavingPermanent.Self -> departed == bearer
        LeavingPermanent.Matching f
          | Filter.comparesCandidates f -> case before of
              Just filed
                | Set.member departed (GameState.battlefield filed) ->
                    let grants = ProjectionView.controlGrants filed
                        reach = Plane.rangePerspective bearer you gs
                        pool = filter (\oid -> Foldable.all (\p -> ProjectionView.objectInRangeGiven grants p oid filed) reach) (Set.toList (GameState.battlefield filed))
                     in Foldable.elem departed (Filter.amongCandidates lookedBack (Projection.viewsOf filed) f pool)
              _ -> False
          | otherwise -> maybe False (\view -> Filter.matches lookedBack view f) (Projection.viewWithLastKnown departed gs departed)
        LeavingPermanent.Attached -> maybe False (Map.member bearer . LastKnown.attached) (Game.lastKnownOf departed gs)
        LeavingPermanent.Haunted -> Map.lookup bearer (Links.haunting (GameState.links gs)) == Just departed
        LeavingPermanent.Bound slot -> Map.lookup slot (Binding.objectSlots bindings) == Just departed
        LeavingPermanent.Chosen -> Foldable.any (Set.member departed) (Game.choiceWithLastKnown Chosen.Objects (Game.acquisitionOf bearer gs) bearer gs)
   in case event of
        GameEvent.Moved moved ->
          let zc = Moved.change moved
           in ZoneChange.from zc == Zone.Battlefield
                && ZoneChange.to zc /= Zone.Battlefield
                && (Set.null destinations || Foldable.any (reaches (ZoneChange.to zc) (ZoneChange.departed zc)) destinations)
                && not (Foldable.any (reaches (ZoneChange.to zc) (ZoneChange.departed zc)) (LeavesTrigger.excluded t))
                && deathTriggers before before you bearer zc
                && Foldable.all (\designator -> Foldable.any (activatedBy designator) (Moved.whileActivating moved)) (LeavesTrigger.whileActivating t)
                && removalAdmitted (LeavesTrigger.removal t) (Moved.removal moved)
                && watched (ZoneChange.departed zc)
        GameEvent.LeftTheGame l -> Set.null destinations && removalAdmitted (LeavesTrigger.removal t) Nothing && LeftTheGame.from l == Zone.Battlefield && watched (LeftTheGame.object l)
        _ -> False

-- CR 701.8a / 701.21a: Nothing is a departure no removal made.
removalAdmitted :: RemovalIs.RemovalIs -> Maybe Removal.Removal -> Bool
removalAdmitted admits removal = case admits of
  RemovalIs.AnyRemoval -> True
  RemovalIs.Destroyed -> removal == Just Removal.Destruction
  RemovalIs.NotSacrificed -> removal /= Just Removal.Sacrifice

-- CR 400.7: a card left the zone the trigger names, for the destination and
-- from the pile it admits, on a turn the scope admits. One exiled from exile
-- left nothing (CR 400.8, Game.leftOrigin).
--
-- Any of Moved.departures admits, not only ZoneChange.departed: a meld's entry
-- is one event naming every card that left exile (CR 701.42a, CR 713.6).
--
-- A Matching bearer that did not stand through the move (standsThrough) sees it
-- only where all players could see it (Moved.seenLeaving, CR 603.10a;
-- Parun.LeavesTriggerSpec's "CR 603.10a an exiled Kithkin Brinefarer" cases). A
-- Self bearer is the departing card (CR 113.6k).
--
-- GameEvent.LeftTheGame (CR 730.4a, 731.2b) is admitted only where the trigger
-- names no destination (Parun.OutsideTheGameSpec's Spirit Mascot case).
leavesZone :: Bool -> Maybe GameState.GameState -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> (LeavesZoneTrigger.LeavesZoneTrigger -> Bool) -> LeavesZoneTrigger.LeavesZoneTrigger -> GameEvent.GameEvent -> Bool
leavesZone delayed before board atEvent gs bearer you admitsTurn t event =
  let seen revealed = case LeavesZoneTrigger.card t of
        ActingPermanent.Self -> True
        ActingPermanent.Matching _ -> standsThrough delayed board atEvent bearer || revealed
   in case event of
        GameEvent.Moved m
          | ZoneChange.from (Moved.change m) == LeavesZoneTrigger.from t,
            Game.leftOrigin (Moved.change m),
            maybe True (== ZoneChange.to (Moved.change m)) (LeavesZoneTrigger.to t) ->
              admitsTurn t
                && seen (Moved.seenLeaving m)
                && not (Seq.null (Event.Binding.admittedDepartures gs bearer you t m))
                && entryTriggers gs you bearer (Moved.change m)
                && deathTriggers before before you bearer (Moved.change m)
        GameEvent.LeftTheGame l
          | LeftTheGame.from l == LeavesZoneTrigger.from t,
            Game.leftItsZone l,
            Maybe.isNothing (LeavesZoneTrigger.to t) ->
              admitsTurn t && Event.Binding.admitsDeparture gs bearer you t (LeftTheGame.object l)
        -- CR 731.3: this split's origin is the battlefield.
        _ -> False

-- CR 603.6: a card was put into the zone the trigger names, from a zone it
-- admits, on a turn the scope admits, and -- for CR 702.55a's haunt -- as the
-- last step of its own resolution (CR 608.2n), not when countered (CR 701.6a)
-- or fizzled (CR 608.2b). A card exiled from exile arrives (CR 400.8).
--
-- Matched on ZoneChange.object, the arriving card (CR 603.10, 113.6k), never
-- the departed object: a merged permanent is one departure and an arrival per
-- component (CR 731.3; data/scenarios/leaves-trigger's "CR 731.3 a merged token
-- put into a library" case). A melded permanent's second card arrives by a
-- CardArrived event (CR 713.8), so its death fires a per-card trigger twice
-- (the mutate scenario "CR 731.3/603.6c a merged permanent's component fires
-- its own put-into-a-graveyard trigger from either arrangement").
--
-- Which moves a Matching trigger's bearer sees (CR 603.10a): one that stood
-- through the move (standsThrough), any. One that looks back
-- (`putIntoZoneLooksBack`), a move all players could see (Moved.seenLeaving),
-- its own departure included. One that does not never sees its own departure
-- from the battlefield, though eventTriggers offers it; `Not IsSource` cannot
-- exclude it, the arrival having a fresh id (CR 400.7). A `delayed` ability
-- sees both, its bearer being only its source (CR 603.7e;
-- cr-603-7e-duskmantle-guildmages-life-loss-counts-the-guildmage-itself).
--
-- "For the first time each turn" counts arrivals the bearer was not there to
-- see
-- (crawling-sensation-makes-no-insect-when-a-land-card-hit-the-graveyard-before-it-entered)
putIntoZone :: Bool -> Filter.Context -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> Maybe GameState.GameState -> [LoggedEvent.LoggedEvent] -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> (PutIntoZoneTrigger.PutIntoZoneTrigger -> Bool) -> PutIntoZoneTrigger.PutIntoZoneTrigger -> GameEvent.GameEvent -> Bool
putIntoZone delayed context board atEvent before groupEvents gs bearer you admitsTurn t event =
  let origins = PutIntoZoneTrigger.from t
      -- docs/decisions/whether-conjuring-a-card-is-a-zone-change.md.
      cameFrom m = PutIntoZoneTrigger.orFromNothing t || not (Moved.fromNothing m)
      reaches duringResolution zc =
        ZoneChange.to zc == PutIntoZoneTrigger.to t
          && (Set.null origins || Set.member (ZoneChange.from zc) origins)
          && (duringResolution || not (PutIntoZoneTrigger.duringResolution t))
          && names (ZoneChange.object zc)
      names arrived = case PutIntoZoneTrigger.card t of
        ActingPermanent.Self -> arrived == bearer
        ActingPermanent.Matching f -> maybe False (\view -> Filter.matches context view f) (Projection.viewWithLastKnown arrived gs arrived)
      admits revealed duringResolution zc =
        reaches duringResolution zc
          && admitsTurn t
          && (watchesCreation (TriggerCondition.PutIntoZone t) || entryTriggers gs you bearer zc)
          && dyingTriggers zc
          && witnessed revealed zc
      -- Hushbringer's ruling on "from anywhere": no look-back, so the silencer
      -- is read after the death, and the dying card's own such ability fires.
      dyingTriggers zc
        | putIntoZoneLooksBack t = deathTriggers before before you bearer zc
        | otherwise = case PutIntoZoneTrigger.card t of
            ActingPermanent.Self -> True
            ActingPermanent.Matching _ -> deathTriggers (Just atEvent) before you bearer zc
      witnessed revealed zc = case PutIntoZoneTrigger.card t of
        ActingPermanent.Self -> True
        ActingPermanent.Matching _ ->
          (standsThrough delayed board atEvent bearer || revealed)
            && (delayed || putIntoZoneLooksBack t || ZoneChange.departed zc /= bearer)
      arrives logged = case logged of
        GameEvent.Moved m -> cameFrom m && reaches (Moved.duringResolution m) (Moved.change m)
        GameEvent.CardArrived zc -> reaches False zc
        _ -> False
      admitted = case event of
        GameEvent.Moved m -> cameFrom m && admits (Moved.seenLeaving m) (Moved.duringResolution m) (Moved.change m)
        GameEvent.CardArrived zc -> admits True False zc
        _ -> False
   in admitted && case PutIntoZoneTrigger.frequency t of
        TriggerFrequency.EveryTime -> True
        TriggerFrequency.FirstTimeEachTurn -> firstThisTurn arrives groupEvents event atEvent

-- CR 603.10 / 113.6: did the bearer stand through the event, on the board
-- immediately after it or in another zone
-- (data/scenarios/planechase/the-dark-barony-sees-a-discarded-nonblack-card.json,
-- data/scenarios/nihilith-loses-a-time-counter-for-each-card-an-opponent-discards-or-mills.json)?
--
-- CR 603.7e: a `delayed` ability only has the bearer for its source, so it sees
-- the event wherever that is
-- (data/scenarios/cr-603-7e-duskmantle-guildmages-life-loss-outlives-the-guildmage.json).
standsThrough :: Bool -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> ObjectId.ObjectId -> Bool
standsThrough delayed board atEvent bearer = delayed || Map.member bearer board || Foldable.any (/= Zone.Battlefield) (Game.zoneOf bearer atEvent)

-- CR 603.10a: a card leaving a graveyard, or put into a hand or library (CR
-- 400.2) (Parun.LeavesTriggerSpec's "CR 603.10a an exiled Kithkin Brinefarer
-- looks back" cases).
leavesZoneLooksBack :: LeavesZoneTrigger.LeavesZoneTrigger -> Bool
leavesZoneLooksBack t = LeavesZoneTrigger.from t == Zone.Graveyard || maybe False Game.isHiddenZone (LeavesZoneTrigger.to t)

-- CR 603.10a: a card put into a hand or library (CR 400.2), or from the
-- battlefield, which CR 603.6c makes a leaves-the-battlefield ability
-- (Parun.LeavesTriggerSpec's "CR 603.10a an exiled Seeker looks back at"
-- cases).
putIntoZoneLooksBack :: PutIntoZoneTrigger.PutIntoZoneTrigger -> Bool
putIntoZoneLooksBack t = Game.isHiddenZone (PutIntoZoneTrigger.to t) || Set.member Zone.Battlefield (PutIntoZoneTrigger.from t)

-- CR 120.3: was this damage dealt to a player `related` admits, or, with
-- `orTheirPlaneswalkers`, to a planeswalker such a player controls (CR 120.3c)?
-- The planeswalker is judged through `board`: CR 704.5i may have buried it
-- before the log is scanned.
dealtToRelated :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> (PlayerId.PlayerId -> Bool) -> Bool -> Recipient.Recipient -> Bool
dealtToRelated board atEvent gs related orTheirPlaneswalkers target
  | Just pid <- Recipient.playerOf target = related pid
  | orTheirPlaneswalkers,
    Just oid <- Recipient.objectOf target =
      let theirPlaneswalker view = Set.member CardType.Planeswalker (Filter.cardTypes view) && maybe False related (Filter.controller view)
       in maybe False theirPlaneswalker (Event.Binding.postEventView board atEvent gs oid)
  | otherwise = False

-- CR 701.7a / 603.6a: is the event this condition watches a token being
-- created, which is not a permanent entering
-- (docs/decisions/creating-a-token-is-not-its-entering.md)? The second arm is a
-- record of Record.recordMintedArrival's pseudo-move (Akim, the Soaring Wind).
--
-- Unprinted: one ability watching both a creation and an entry would need the
-- disjunct the event answers; Parun.CardSpec's "no card watches a creation and
-- an entry in one ability" keeps it out of card data.
watchesCreation :: TriggerCondition.TriggerCondition -> Bool
watchesCreation condition = case condition of
  TriggerCondition.Enters t -> EntersTrigger.created t
  TriggerCondition.PutIntoZone t -> PutIntoZoneTrigger.to t == Zone.Battlefield && PutIntoZoneTrigger.from t == Set.singleton Zone.Battlefield
  TriggerCondition.AnyOf conditions -> Foldable.any watchesCreation conditions
  _ -> False

-- CR 603.6a / 613.11: may this zone change trigger `you`'s abilities of
-- `bearer`, or is it an entry an effect silences? Every arm such a move can
-- satisfy must ask, the departure-side LeavesZone included
-- (docs/decisions/a-silenced-entry-silences-its-departure.md), but not an event
-- riding the entry
-- (docs/decisions/an-entrys-own-triggers-are-the-zone-changes.md) nor one
-- watching a creation (`watchesCreation`).
--
-- Asked of the game filed immediately after the entry, so a silencer that
-- entered beside the entrant, or is the entrant, counts. That and PutIntoZone's
-- gate are regression fences.
entryTriggers :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> ZoneChange.ZoneChange -> Bool
entryTriggers gs you bearer zc =
  ZoneChange.to zc /= Zone.Battlefield
    || not (PlayerEffect.silencesEntry you (ZoneChange.object zc) bearer (atEntry gs (ZoneChange.object zc)))

-- CR 700.4 / 603.10a / 613.11: may this zone change trigger `you`'s abilities
-- of `bearer`, or is it a death an effect in `effects` silences? Every arm a
-- death can satisfy must ask; PermanentSacrificed is its own event and does not
-- (Hushbringer's rulings). A look-back ability passes `before` as `effects`
-- too, so a silencer dying beside the permanent, or being it, counts.
-- LeavesZone's gate and PutIntoZone's look-back one are regression fences.
deathTriggers :: Maybe GameState.GameState -> Maybe GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> ZoneChange.ZoneChange -> Bool
deathTriggers effects before you bearer zc =
  ZoneChange.from zc /= Zone.Battlefield
    || ZoneChange.to zc /= Zone.Graveyard
    || case (effects, before) of
      (Just silencers, Just board) -> not (PlayerEffect.silencesDeath you (ZoneChange.departed zc) bearer silencers board)
      _ -> True

-- CR 603.2d: how many additional times this zone change makes `bearer`'s
-- ability trigger. An entry is read off the same filed game as `entryTriggers`,
-- so a Yarok entering beside the entrant, or being it, counts (its ruling).
additionalMoveTriggers :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> EventGroup.EventGroup -> Bool -> ZoneChange.ZoneChange -> Natural.Type.Natural
additionalMoveTriggers gs you bearer group looksBack zc
  | ZoneChange.to zc == Zone.Battlefield =
      let atIt = atEntry gs (ZoneChange.object zc)
       in PlayerEffect.additionalMoveTriggers TriggeringMove.Entering you [ZoneChange.object zc] (bearer, atIt) atIt atIt
  | ZoneChange.from zc == Zone.Battlefield = additionalLeavingTriggers gs you bearer group looksBack (ZoneChange.departed zc) (Game.dies zc)
  | otherwise = 0

-- CR 603.2d: PlayerEffect.entryTappings of a zone change that is an entry, read
-- off `additionalMoveTriggers`' game.
entryTappings :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> ZoneChange.ZoneChange -> [(RowSource.RowSource, Filter.Type.Filter Keyword.Type.Keyword)]
entryTappings gs you bearer zc = PlayerEffect.entryTappings you (ZoneChange.object zc) bearer (atEntry gs (ZoneChange.object zc))

-- CR 603.2d: how many additional times `departed` leaving the battlefield makes
-- `bearer`'s ability trigger, plus, when `dies` (CR 700.4), those its dying
-- adds.
--
-- Effects are read off the board before it, so a doubler leaving beside the
-- permanent, or being it, counts (Gandalf the White's and Teysa Karlov's
-- rulings), whether or not the ability looks back. The bearer is read off the
-- board the ability reads, the first holding it.
additionalLeavingTriggers :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> EventGroup.EventGroup -> Bool -> ObjectId.ObjectId -> Bool -> Natural.Type.Natural
additionalLeavingTriggers gs you bearer group looksBack departed dies
  | Just before <- Map.lookup group (Snapshots.boardBeforeEvent (GameState.snapshots gs)),
    atBearer : _ <-
      filter
        (Maybe.isJust . Game.lookupObject bearer)
        ( ( do
              Monad.guard looksBack
              [before]
          )
            <> [gameAfter group gs]
        ) =
      Foldable.sum (fmap (\move -> PlayerEffect.additionalMoveTriggers move you [departed] (bearer, atBearer) before before) (TriggeringMove.Leaving : (TriggeringMove.Dying <$ Monad.guard dies)))
  | otherwise = 0

-- CR 603.2d: how many additional times `bearer`'s triggered ability triggers on
-- the event of `group`. Read off the board the ability itself reads: the one
-- after the event, or for `looksBack` the one before it (CR 603.10a), so a
-- doubler that left in the event counts (Teysa Karlov's and Drivnod's rulings).
-- A look-back ability's event with no such board (CR 701.6a, 701.31) moved no
-- permanent, so the after board answers.
additionalTriggers :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> TriggeredAbility.TriggeredAbility card ability -> EventGroup.EventGroup -> Bool -> Natural.Type.Natural
additionalTriggers gs you bearer ability group looksBack = maybe 0 (PlayerEffect.additionalTriggers you bearer ability) (bearerBoard gs bearer group looksBack)

-- CR 613.11 / 101.2: may `ability` trigger on the event of `group`, or does an
-- effect silence it whatever its event? Read off `additionalTriggers`' board,
-- so the silencer must stand on it.
bearerTriggers :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> TriggeredAbility.TriggeredAbility card ability -> EventGroup.EventGroup -> Bool -> Bool
bearerTriggers gs you bearer ability group looksBack = maybe True (not . PlayerEffect.silencesTriggers you bearer ability) (bearerBoard gs bearer group looksBack)

-- CR 603.2d / 508.3: how many additional times `causers` attacking makes
-- `bearer`'s ability trigger, one per effect admitting any of them. The
-- attackers are read off the board after the declaration.
additionalAttackTriggers :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> EventGroup.EventGroup -> Bool -> Set.Set ObjectId.ObjectId -> Natural.Type.Natural
additionalAttackTriggers gs you bearer group looksBack causers = case bearerBoard gs bearer group looksBack of
  Just board | not (Set.null causers) -> PlayerEffect.additionalMoveTriggers TriggeringMove.Attacking you (Set.toList causers) (bearer, board) board (gameAfter group gs)
  _ -> 0

-- CR 603.2d: how many additional times `event` makes `bearer`'s ability
-- trigger, one per effect admitting it, for the events the case below names.
--
-- A crime (CR 700.13), an expend (CR 700.14) or a dilemma (CR 700.17) is the
-- cast making it
-- (docs/decisions/a-crime-or-an-expend-is-the-cast-making-it.md). A card put
-- into a hand from a library is the draw when it was drawn (CR 121.1), read off
-- the live turn's tally, which the draw writes after the move. A card revealed
-- as it is drawn is no draw
-- (docs/decisions/a-reveal-as-you-draw-is-not-the-draw.md), and a counter put
-- on a permanent as it is turned face up is no turning
-- (docs/decisions/an-entrys-own-triggers-are-the-zone-changes.md). Life gained
-- by lifelink is an event of its own, no damage (CR 120.3f; Felix Five-Boots'
-- ruling, 2024-04-12).
--
-- The bearer and the effects are read off `additionalTriggers`' board, the
-- spell or the permanent off the board after the event.
additionalPlayerTriggers :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> EventGroup.EventGroup -> Bool -> GameEvent.GameEvent -> Natural.Type.Natural
additionalPlayerTriggers gs you bearer group looksBack event =
  let yours player = player == Just you
      made = case event of
        GameEvent.LifeGained change -> Just (yours (Just (LifeChange.player change)), TriggeringMove.GainingLife, [])
        GameEvent.SpellCast cast -> Just (yours (Just (SpellWasCast.player cast)), TriggeringMove.CastingOrCopying, [SpellWasCast.spell cast])
        GameEvent.SpellCopied copied -> Just (yours (Just (SpellWasCopied.player copied)), TriggeringMove.CastingOrCopying, [SpellWasCopied.copy copied])
        GameEvent.CommittedCrime crime -> Just (yours (Just (CommittedCrime.player crime)), TriggeringMove.CastingOrCopying, [CommittedCrime.object crime])
        -- Keyed on the spell's controller: an assisting player's expend is not
        -- their cast (CR 702.132a; data/scenarios's
        -- veyran-voice-of-duality-doubles-no-expend-made-helping-another-player-s-sorcery).
        GameEvent.Expended expended -> Just (yours (ProjectionView.controllerOf (Expended.spell expended) (gameAfter group gs)), TriggeringMove.CastingOrCopying, [Expended.spell expended])
        -- Keyed on the spell's controller: the chooser can differ (CR 700.2e).
        GameEvent.Instructed dilemma | Instructed.act dilemma == InstructedAct.FaceDilemma -> Just (yours (ProjectionView.controllerOf (Instructed.object dilemma) (gameAfter group gs)), TriggeringMove.CastingOrCopying, [Instructed.object dilemma])
        GameEvent.Drew _ -> Just (True, TriggeringMove.Drawing, [])
        GameEvent.Moved moved
          | let change = Moved.change moved,
            ZoneChange.from change == Zone.Library,
            ZoneChange.to change == Zone.Hand,
            Foldable.any (Foldable.elem (ZoneChange.object change)) (Turn.drawsThisTurn gs) ->
              Just (True, TriggeringMove.Drawing, [])
        GameEvent.TurnedFaceUp turned -> Just (True, TriggeringMove.TurningFaceUp, [TurnedFaceUp.object turned])
        GameEvent.DamageDealt damage ->
          Just $ case Recipient.objectOf (DamageEvent.target damage) of
            Just damaged -> (True, TriggeringMove.BeingDealtDamage, [damaged])
            Nothing -> (DamageEvent.kind damage == DamageKind.Combat, TriggeringMove.DealingCombatDamageToPlayer, [DamageEvent.source damage])
        GameEvent.BecameTarget became -> Just (True, TriggeringMove.BecomingTarget, Maybe.maybeToList (Recipient.objectOf (BecameTarget.targeted became)))
        _ -> Nothing
   in case (made, bearerBoard gs bearer group looksBack) of
        (Just (True, move, subjects), Just board) -> PlayerEffect.additionalMoveTriggers move you subjects (bearer, board) board (gameAfter group gs)
        _ -> 0

-- The board `bearer`'s ability on the event of `group` reads, while the bearer
-- is a permanent, a spell or an object in the command zone on it (CR 901.7; the
-- Fractured Realities scenario in data/scenarios/planechase).
bearerBoard :: GameState.GameState -> ObjectId.ObjectId -> EventGroup.EventGroup -> Bool -> Maybe GameState.GameState
bearerBoard gs bearer group looksBack =
  let after = gameAfter group gs
      before = if looksBack then Maybe.maybeToList (Map.lookup group (Snapshots.boardBeforeEvent (GameState.snapshots gs))) else []
      stands board = Set.member bearer (GameState.battlefield board) || Set.member bearer (GameState.command board) || Foldable.elem bearer (Game.allStacks board)
   in Foldable.find stands (before <> [after])

-- The game filed immediately after `entrant` entered, or the live game.
atEntry :: GameState.GameState -> ObjectId.ObjectId -> GameState.GameState
atEntry gs entrant = maybe gs (\x -> gameAfter x gs) (Game.entryGroup entrant gs)

-- The game filed immediately after the events of `group`, or `live` when none
-- is filed yet.
gameAfter :: EventGroup.EventGroup -> GameState.GameState -> GameState.GameState
gameAfter group live = Map.findWithDefault live group (Snapshots.boardAfterEvent (GameState.snapshots live))

-- CR 603.2: can any trigger condition read this event? A new GameEvent
-- constructor stops the build here and nowhere else, since the arms of
-- matchesTriggerGiven fall through on events they don't read. An arm added for
-- a False event never fires until this changes.
anyTriggerReads :: GameEvent.GameEvent -> Bool
anyTriggerReads event = case event of
  GameEvent.Moved {} -> True
  GameEvent.CardArrived {} -> True
  GameEvent.DamageDealt {} -> True
  GameEvent.DamagePrevented {} -> True
  GameEvent.Regenerated {} -> True
  GameEvent.StepBegan {} -> True
  GameEvent.SpellCast {} -> True
  GameEvent.SpellCopied {} -> True
  GameEvent.AbilityPutOntoStack {} -> True
  GameEvent.BecameMonarch {} -> True
  GameEvent.TookInitiative {} -> True
  GameEvent.MulliganDeclared {} -> False
  GameEvent.PickedToChooseStarter {} -> False
  GameEvent.StartingPlayerDetermined {} -> False
  GameEvent.Discarded {} -> True
  GameEvent.Milled {} -> True
  GameEvent.Drew {} -> True
  GameEvent.AttackerDeclared {} -> True
  GameEvent.BecameAttacked {} -> True
  GameEvent.AttackersDeclared {} -> True
  GameEvent.BandDeclared {} -> True
  GameEvent.BecameBlocking {} -> True
  GameEvent.AttackerBlocked {} -> True
  GameEvent.AttackerUnblocked {} -> True
  GameEvent.BlocksDeclared {} -> True
  GameEvent.Revealed {} -> True
  GameEvent.KeptDrawUnrevealed {} -> True
  GameEvent.Looked {} -> False
  GameEvent.Voted {} -> False
  GameEvent.VoteFinished {} -> True
  GameEvent.ChoseSecretly {} -> False
  GameEvent.Announced {} -> False
  GameEvent.ChoiceRevealed {} -> False
  GameEvent.SpellCountered {} -> True
  GameEvent.AbilityCountered {} -> True
  GameEvent.LifeLost {} -> True
  GameEvent.LifeGained {} -> True
  GameEvent.AbilityActivated {} -> True
  GameEvent.CountersPut {} -> True
  GameEvent.PlayerCountersPut {} -> True
  GameEvent.PlayerCountersRemoved {} -> False
  GameEvent.CountersRemoved {} -> True
  GameEvent.HalfUnlocked {} -> True
  GameEvent.TurnedFaceUp {} -> True
  GameEvent.Transformed {} -> True
  GameEvent.BecameDesignated {} -> True
  GameEvent.Mentored {} -> True
  GameEvent.Exploited {} -> True
  GameEvent.Convoked {} -> False
  GameEvent.BecameCrewed {} -> True
  GameEvent.TappedForKeyword {} -> True
  GameEvent.Enlisted {} -> True
  GameEvent.PermanentSacrificed {} -> True
  GameEvent.AbilityTriggered {} -> True
  GameEvent.ControlChanged {} -> True
  GameEvent.VentureMarkerEntered {} -> True
  GameEvent.BecameTarget {} -> True
  GameEvent.BecameAttached {} -> True
  GameEvent.BecameUnattached {} -> True
  GameEvent.LeftTheGame {} -> True
  GameEvent.ArrivedUnseen {} -> False
  GameEvent.LostTheGame {} -> True
  GameEvent.LandPlayed {} -> True
  GameEvent.ManifestedDread {} -> True
  GameEvent.Instructed {} -> True
  GameEvent.CommittedCrime {} -> True
  GameEvent.Expended {} -> True
  GameEvent.CostAnswered {} -> True
  GameEvent.DieResultSettled {} -> True
  GameEvent.RolledToVisit {} -> True
  GameEvent.PlanarDieRolled {} -> True
  GameEvent.TurnedUpOffDeck {} -> True
  GameEvent.ChaosEnsued {} -> True
  GameEvent.DaytimeChanged {} -> True
  GameEvent.GameBegan -> True
  GameEvent.ClassLevelSet {} -> True
  GameEvent.TrackerChanged {} -> True
  GameEvent.Plotted {} -> True
  GameEvent.BecameTapped {} -> True
  GameEvent.TappedToPay {} -> True
  GameEvent.BecameUntapped {} -> True
  GameEvent.TappedForMana {} -> True
  GameEvent.ManaAdded {} -> True
  GameEvent.ManaAbilityResolved {} -> True
  GameEvent.CoinFlipped {} -> True
  GameEvent.ActivatedAbilityResolved {} -> False
  GameEvent.TriggeredAbilityResolved {} -> False
  GameEvent.TriggeredAbilityFinished {} -> True
  GameEvent.Resolving _ -> False
  GameEvent.PermanentActed {} -> True
  GameEvent.PlayerActed {} -> True
  GameEvent.CountedAct {} -> True
  GameEvent.StickerPut {} -> True

-- Whether the condition matches, given the slot environment its Bound subjects
-- read. `gameAfter group` is for a condition's "while" (CR 603.2): CR 704.3's
-- state-based actions run between the event and the gather, so the live game is
-- too late. The game before the event is a look-back's (CR 603.10a). The
-- group's logged events are the whole CR 608.2f batch.
matchesTriggerGiven :: Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe SourceChoices.SourceChoices -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> EventGroup.EventGroup -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> Bool
matchesTriggerGiven bindings frozen board group gs =
  let groupEvents = filter ((== group) . LoggedEvent.group) (Foldable.toList (Turn.runningLog gs))
   in matchesAt bindings frozen board (gameAfter group gs) (Map.lookup group (Snapshots.boardBeforeEvent (GameState.snapshots gs))) groupEvents gs

-- matchesTriggerGiven with the filed games and the group's events in hand, for
-- an arm asking it again of an inner condition.
matchesAt :: Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe SourceChoices.SourceChoices -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> Maybe GameState.GameState -> [LoggedEvent.LoggedEvent] -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> Bool
matchesAt bindings frozen board atEvent beforeEvent groupEvents gs bearer you cond event =
  anyTriggerReads event && armMatches bindings frozen board atEvent beforeEvent groupEvents gs bearer you cond event

-- The context a condition's filters are read in, framed off the game `g`.
conditionContext :: Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe SourceChoices.SourceChoices -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> Filter.Context
conditionContext bindings frozen g bearer you = Projection.framedByBindings g bindings (maybe (Projection.framedBy bearer g) (\choices -> Projection.framedWith choices bearer g) frozen (Filter.contextIn g (Just you) (Just bearer)))

-- CR 603.2: the targets of the spell cast or copied that one of these filters
-- matches, read off the game the event left.
spellTargetsMatching :: Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe SourceChoices.SourceChoices -> EventGroup.EventGroup -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameEvent.GameEvent -> [Filter.Type.Filter Keyword.Type.Keyword] -> Set.Set Recipient.Recipient
spellTargetsMatching bindings frozen group gs bearer you event described =
  let atEvent = gameAfter group gs
      matched link controller spell =
        let context = leftPile atEvent bearer link spell (conditionContext bindings frozen atEvent bearer you)
            admitted view = Foldable.any (Filter.matches context view) described
         in Map.keysSet (Map.filter admitted (Filter.targetViews (Projection.viewOfSpell controller spell atEvent)))
   in case event of
        GameEvent.SpellCast cast -> matched (SpellWasCast.exiledWith cast) (SpellWasCast.player cast) (SpellWasCast.spell cast)
        GameEvent.SpellCopied (SpellWasCopied.MkSpellWasCopied copier copy) -> matched Nothing copier copy
        _ -> Set.empty

-- Falls through on events the arm does not read. Only matchesAt calls it, past
-- anyTriggerReads.
armMatches :: Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe SourceChoices.SourceChoices -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> Maybe GameState.GameState -> [LoggedEvent.LoggedEvent] -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> Bool
armMatches bindings frozen board atEvent beforeEvent groupEvents gs bearer you cond event =
  let -- CR 603.7c: a delayed ability's filters read the objects its creating
      -- effect named. `bindings` is empty for every other trigger, so their
      -- slot atoms stay vacuous.
      --
      -- The bearer's mana value too (CR 202.3), its last known one where the
      -- event itself removed it (CR 603.10a; data/scenarios/zone-trigger's "CR
      -- 113.6m a Kami of Mourning grant returns the card when a greater
      -- creature dies").
      --
      -- A delayed ability's choices are `frozen`, the source's as it was
      -- created (DelayedTrigger.choices); every other trigger reads the
      -- source's live.
      bearerContext = contextOn gs
      -- bearerContext framed off another game, `atEvent` for an arm whose pools
      -- CR 603.2 reads as the event happened.
      contextOn g = conditionContext bindings frozen g bearer you
      -- CR 102.1: the seats a TurnScope.PlayersTurn names, read from the bearer.
      scopeNamed = namedIn bearerContext
      namedIn context = Count.scopePlayers (Projection.viewWithLastKnownAnywhere gs) context gs
      -- bearerContext with CR 120.1's source of the damage in Binding.combatDamager.
      damagerContext ev = bearerContext {Filter.slotObjects = Map.insert Binding.combatDamager (Set.singleton (DamageEvent.source ev)) (Filter.slotObjects bearerContext)}
      -- bearerContext with CR 602.2a's activator in Binding.triggerPlayer.
      activatorContext pid = bearerContext {Filter.slotPlayers = Map.insert Binding.triggerPlayer (Set.singleton pid) (Filter.slotPlayers bearerContext)}
      -- bearerContext with CR 122.6a's putter in Binding.putter.
      putterContext = maybe bearerContext (\pid -> bearerContext {Filter.slotPlayers = Map.insert Binding.putter (Set.singleton pid) (Filter.slotPlayers bearerContext)})
      admitsTurn scope = Turn.duringRunningTurn scopeNamed gs Nothing scope you
      -- Asked of the event's player in the game the event left (CR 603.2),
      -- never re-checked.
      eventPlayerHolds playerWho pid = maybe True (Condition.holds (Projection.viewWithLastKnownAnywhere atEvent) (contextOn atEvent) atEvent bearer . Condition.forCandidate pid) playerWho
      -- A damage condition's watched permanent, read through `board`: damage
      -- that kills Spirit Link's host also buries the Aura (CR 704.5m) before
      -- the log is scanned (data/scenarios/event-trigger's "The Raven's Warning
      -- sees Venser's Sliver fly as it hit"). A source not on that board is
      -- read from its last known information (CR 608.2h), in the zone it last
      -- existed in (CR 113.7a;
      -- hooded-blightfang-destroys-for-noncombat-damage-from-a-pinger-gone-in-response).
      --
      -- `seen` aims a damage source at its deal-time targets, for a spell that
      -- has left the stack
      -- (imodane-the-pyrohammer-burns-opponents-only-for-damage-to-the-spells-single-target).
      damageBy seen watched oid = case watched of
        ActingPermanent.Self -> oid == bearer
        ActingPermanent.Matching f -> maybe False (\view -> Filter.matches bearerContext (seen (Count.lastZoned gs oid view)) f) (Event.Binding.postEventView board atEvent gs oid)
      -- The damage and recipients a DealsDamage trigger admits.
      dealtTo watched ev =
        Foldable.all (== DamageEvent.kind ev) (DamageTrigger.kind watched)
          && (not (DamageTrigger.fightOrBite watched) || DamageEvent.fightOrBite ev)
          && (not (DamageTrigger.lethal watched) || DamageEvent.lethal ev)
          && (Set.null (DamageTrigger.recipients watched) || Foldable.any (damagedIs ev) (DamageTrigger.recipients watched))
      -- CR 603.2: the amount is part of the trigger event, so an AnyOf's other
      -- conditions cannot answer for it. A batch the recipients leave whole is
      -- summed per damager (CR 603.2c;
      -- data/scenarios/spinneret-and-spiderling-exiles-for-4-damage-not-3-and-grows-attacking-with-two-spiders.json).
      -- Any other amount is each recipient's own
      -- (data/scenarios/ghyrson-starn-answers-each-recipient-goblin-chainwhirler-deals-1.json),
      -- or with `perRecipient` asked once of all of them
      -- (data/scenarios/matoc-lavamancer-exiles-once-for-each-source-dealing-exactly-2.json).
      dealtAmount watched ev =
        let admits n = Filter.compares (DamageTrigger.comparison watched) (toInteger n) (toInteger (DamageTrigger.amount watched))
            together = do
              GameEvent.DamageDealt e <- fmap LoggedEvent.event groupEvents
              Monad.guard (DamageEvent.source e == DamageEvent.source ev && dealtTo watched e)
              pure (DamageEvent.amount e)
            anyAmount = DamageTrigger.comparison watched == Comparison.AtLeast && DamageTrigger.amount watched == 0
         in anyAmount
              || if DamageTrigger.perRecipient watched
                then Foldable.any admits together
                else admits (if damageBatched watched then Foldable.sum together else DamageEvent.amount ev)
      -- CR 120.1: a permanent is read off CR 603.10's sample, so one the damage
      -- killed still answers
      -- (acidic-dagger-triggers-for-a-non-wall-creature-the-damage-killed). The
      -- qualifier reads the toughness the damage met (Count.withDealtToughness;
      -- taii-wakeen-compares-wither-damage-with-the-toughness-before-its-counters),
      -- and IsTarget whether the source aimed at it, whatever caused the damage
      -- (imodane-the-pyrohammer-triggers-for-its-spell-dealing-damage-a-trigger-caused)
      damagedIs ev recipient =
        let amount = DamageEvent.amount ev; target = DamageEvent.target ev
         in case recipient of
              -- A relation is read off the damaged player alone, never through
              -- Players.table's roster. Any other reference reads the creating
              -- effect's slots (CR 603.7;
              -- cr-603-7-great-train-heist-makes-treasure-only-for-damage-to-the-target-opponent)
              -- or this event's damager (CR 108.3;
              -- the-beast-deathless-prince-untaps-and-draws-only-for-damage-to-the-damagers-owner).
              DamageRecipient.Player ref -> case (ref, Recipient.playerOf target) of
                (_, Nothing) -> False
                (PlayerRef.Relative relation, Just damaged) -> PlayerRelation.holds (Game.teams gs) relation you damaged
                (_, Just damaged) -> maybe False (Foldable.elem damaged) (namedIn (damagerContext ev) ref)
              DamageRecipient.Permanent cardType qualifier ->
                let dealt = Filter.dealtTargetsContext (DamageEvent.dealtByTargets ev) bearerContext {Filter.boundAmounts = Map.insert Binding.eventAmount (toInteger amount) (Filter.boundAmounts bearerContext)}
                 in Set.member cardType (DamageEvent.recipientCardTypes ev)
                      && maybe False (\oid -> maybe False (\view -> Filter.matches dealt (Count.withDealtToughness ev (Count.lastZoned gs oid view)) qualifier) (Event.Binding.postEventView board atEvent gs oid)) (Recipient.objectOf target)
   in case cond of
        TriggerCondition.Enters t -> enters bearerContext board atEvent gs bearer you t event
        -- CR 603.2b: this step began, on a turn the scope admits, at the
        -- ordinal the card counts, if any (CR 505.1b).
        TriggerCondition.StepBegins step -> case event of
          GameEvent.StepBegan began -> stepBeginsAdmits scopeNamed gs you step began
          _ -> False
        -- CR 603.8: a state trigger never matches an entry in the log.
        TriggerCondition.StateIs _ -> False
        -- CR 603.2 / 120.1. A player recipient's relation is not redundant with
        -- the attack: CR 614.9 can turn an attacker's combat damage onto its
        -- own controller (data/scenarios/flip's "CR 603.2 Harm's Way sends
        -- Akki's combat damage to alice, and Akki does not flip").
        --
        -- A permanent recipient's card types are the ones stamped on the event,
        -- since state-based actions may have moved it by now (CR 603.10;
        -- psychic-frog-draws-for-a-creature-planeswalker-its-combat-damage-killed).
        TriggerCondition.DealsDamage watched -> case event of
          GameEvent.DamageDealt ev ->
            damageBy (Filter.withDealtTargets (Count.viewOfRecipient (Event.Binding.postEventView board atEvent gs) gs) ev) (DamageTrigger.actor watched) (DamageEvent.source ev)
              && dealtTo watched ev
              && dealtAmount watched ev
              -- This source's first damage this turn the trigger admits is in
              -- this event's group
              -- (docs/decisions/what-a-short-attack-spends-of-desert-were-worms-first-time.md).
              -- An earlier event is judged by the actor's filter as its source
              -- was when it dealt the damage (Filter.dealtByView;
              -- stensia-grows-a-planeswalker-whose-ping-came-before-it-was-a-creature).
              && case DamageTrigger.frequency watched of
                TriggerFrequency.EveryTime -> True
                TriggerFrequency.FirstTimeEachTurn ->
                  let judged e = case DamageTrigger.actor watched of
                        ActingPermanent.Self -> True
                        ActingPermanent.Matching f -> Filter.matches bearerContext (Filter.dealtByView e) f
                      first logged = case logged of
                        GameEvent.DamageDealt e -> DamageEvent.source e == DamageEvent.source ev && dealtTo watched e && judged e
                        _ -> False
                   in firstThisTurn first groupEvents event atEvent
          _ -> False
        -- CR 120.3. Recipient.objectOf, not a ToCreature test: the recipient
        -- may be any permanent. `excess` is CR 120.10's.
        --
        -- "For the first time each turn" counts damage the ability was not
        -- there for
        -- (hercules-olympian-hero-grows-only-for-the-first-damage-each-turn).
        TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage dealt _ _ excess atLeast frequency) -> case event of
          GameEvent.DamageDealt ev ->
            let hit = Recipient.objectOf . DamageEvent.target
                counts e = Game.damageCounts (DealtDamage.kind dealt) (DealtDamage.by dealt) e && (not excess || DamageEvent.excess e > 0)
                first logged = case logged of
                  GameEvent.DamageDealt e -> hit e == hit ev && counts e
                  _ -> False
                together = do
                  GameEvent.DamageDealt e <- fmap LoggedEvent.event groupEvents
                  Monad.guard (hit e == hit ev && counts e)
                  pure (if excess then DamageEvent.excess e else DamageEvent.amount e)
             in counts ev
                  && maybe False (damageBy id (DealtDamage.recipient dealt)) (hit ev)
                  -- The permanent's whole share of the event, from however many
                  -- sources (CR 603.2c;
                  -- innocent-bystander-investigates-for-3-damage-not-2-and-sums-two-blockers).
                  && (atLeast == 0 || Foldable.sum together >= atLeast)
                  && case frequency of
                    TriggerFrequency.EveryTime -> True
                    TriggerFrequency.FirstTimeEachTurn -> firstThisTurn first groupEvents event atEvent
          _ -> False
        -- CR 120.3 / 120.3c, on the turns the scope names (CR 102.1). The
        -- players are read off `atEvent` (CR 603.10): a bearer the same damage
        -- kills (CR 704.3) still names them
        -- (data/scenarios/damage/cr-113-7a-sower-of-discord-that-dies-to-the-same-damage-still-triggers.json)
        TriggerCondition.PlayerIsDealtDamage watched -> case event of
          GameEvent.DamageDealt ev ->
            let dealt = PlayerIsDealtDamage.dealt watched
             in admitsTurn (PlayerIsDealtDamage.scope watched)
                  && Game.damageCounts (DealtDamage.kind dealt) (DealtDamage.by dealt) ev
                  && dealtToRelated board atEvent gs (\pid -> PlayerEffect.inScopeWithin (Just bearer) (Just you) pid you atEvent (DealtDamage.recipient dealt)) (PlayerIsDealtDamage.orTheirPlaneswalkers watched) (DamageEvent.target ev)
          _ -> False
        -- CR 726.2: the crown's holder is "you", the ability's controller
        -- (Event.Trigger.inherentTriggers).
        TriggerCondition.CreatureDealtCombatDamageToMonarch _ -> case event of
          GameEvent.DamageDealt _ -> Maybe.isJust (Event.Binding.combatDamagerOn board you event)
          _ -> False
        -- CR 727.2: the holder is "you".
        TriggerCondition.CreaturesDealtCombatDamageToInitiative -> case event of
          GameEvent.DamageDealt _ -> Maybe.isJust (Event.Binding.combatDamagerOn board you event)
          _ -> False
        -- CR 727.2: the third ability's controller is the taker, so "you".
        TriggerCondition.PlayerTookInitiative -> case event of
          GameEvent.TookInitiative taker -> taker == you
          _ -> False
        -- CR 603.12: a reflexive matches no log entry, its trigger event having
        -- happened during the resolution that created it; Event.delayedPending
        -- fires it with no event.
        TriggerCondition.Reflexive -> False
        -- CR 702.94a / 603.11. The Ordinary arm is a regression fence, and so
        -- is `revealedInHand`'s: neither gate can be broken on its own while
        -- the other stands.
        --
        -- The first-draw gate is Event.offerMiracleReveal's:
        -- TurnRegisters.drawsThisTurn at the scan would be one CR 117.5
        -- boundary late.
        TriggerCondition.SelfRevealedForMiracle -> case event of
          GameEvent.Revealed (Revealed.MkRevealed _ oid (RevealCause.ForMiracle _) _) -> oid == bearer
          GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.Ordinary _) -> False
          GameEvent.Revealed (Revealed.MkRevealed _ _ (RevealCause.AsDrawnUnder _) _) -> False
          GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.LeavingFaceDown _) -> False
          GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.LeavingFaceDownComponent _) -> False
          GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.FaceDownSpell _) -> False
          -- CR 702.94a: revealed, never merely looked at.
          GameEvent.Looked {} -> False
          _ -> False
        -- CR 607.2h: the bearer's own draw-time reveal, at the timing the
        -- condition states, if any (CR 121.8), read off the hand it was
        -- revealed in (CR 701.20b).
        TriggerCondition.RevealedThisWay (RevealedThisWay.MkRevealedThisWay f wanted) -> case event of
          GameEvent.Revealed (Revealed.MkRevealed _ card (RevealCause.AsDrawnUnder (DrawnUnder.MkDrawnUnder under timing)) _) ->
            under == bearer
              && maybe True (== timing) wanted
              && maybe False (\view -> Filter.matches bearerContext view f) (Projection.viewWithLastKnown card gs card)
          -- CR 121.8: a card paid away unrevealed had no characteristics as it
          -- was drawn. A condition stating no timing reads a reveal, and none
          -- happened.
          GameEvent.KeptDrawUnrevealed (KeptDrawUnrevealed.MkKeptDrawUnrevealed _ under) ->
            under == bearer
              && wanted == Just RevealTiming.OnceCast
              && Filter.matches bearerContext Filter.nobodyView f
          GameEvent.Revealed (Revealed.MkRevealed _ _ (RevealCause.ForMiracle _) _) -> False
          GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.Ordinary _) -> False
          GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.LeavingFaceDown _) -> False
          GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.LeavingFaceDownComponent _) -> False
          GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.FaceDownSpell _) -> False
          _ -> False
        -- CR 701.9a. A cycle is one Discarded event (CR 702.29d;
        -- data/scenarios/event-trigger's "CR 702.29d cycling a card fires the
        -- discard trigger exactly once").
        --
        -- Self compares the bearer with the CR 400.7 incarnation the event
        -- carries. A card with no characteristics matches no Filter asking one
        -- (CR 701.9c, Count.answersOf).
        --
        -- "For the first time each turn" counts discards the bearer was not
        -- there to see
        -- (valiant-rescuer-counts-a-cycle-made-before-it-entered-as-the-first).
        TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger subject way _ frequency) ->
          let admits discarded@(Discarded.MkDiscarded discarder card _ _ _ _) =
                Game.discardAdmits way discarded
                  && case subject of
                    DiscardSubject.Self -> card == bearer
                    DiscardSubject.Discarder (PlayerActsOn.MkPlayerActsOn relation f) ->
                      PlayerRelation.holds (Game.teams gs) relation you discarder
                        && Count.answersOf gs f card
                        && maybe False (\view -> Filter.matches bearerContext view f) (Projection.viewWithLastKnown card gs card)
           in case event of
                GameEvent.Discarded discarded ->
                  admits discarded && case frequency of
                    TriggerFrequency.EveryTime -> True
                    TriggerFrequency.FirstTimeEachTurn ->
                      firstThisTurn
                        ( \logged -> case logged of
                            GameEvent.Discarded d -> admits d
                            _ -> False
                        )
                        groupEvents
                        event
                        atEvent
                _ -> False
        -- CR 701.17a.
        TriggerCondition.Mills t -> case event of
          GameEvent.Milled milled -> not (Seq.null (Event.Binding.admittedMilled gs bearer you t milled))
          _ -> False
        -- CR 121.1: the ordinal is the one Event.drawCard stamped; none fires
        -- on every draw (CR 121.2).
        --
        -- A `within` step counts from that step's beginning instead (CR 500.1),
        -- read off `atEvent`, where the step under way is the log's last
        -- StepBegan (data/scenarios/event-trigger's
        -- cr-504-1-wiretapping-fires-on-the-draw-step-s-first-draw-after-an-upkeep-draw).
        --
        -- `exceptFirstInDrawStep` drops the drawer's own CR 504.1 draw
        -- (docs/decisions/which-draw-is-the-first-one-drawn-in-a-draw-step.md).
        TriggerCondition.PlayerDrawsNthCard (PlayerDrawsNthCard.MkPlayerDrawsNthCard drawers nth within exceptTurnBased playerWho described) -> case event of
          GameEvent.Drew (Drew.MkDrew drawer ordinal turnBased card) ->
            PlayerEffect.inScopeWithin (Just bearer) (Just you) drawer you gs drawers
              && not (exceptTurnBased && turnBased)
              && case within of
                Nothing -> maybe True (== ordinal) nth
                Just step -> case drawsBeforeStep drawer atEvent of
                  Just (began, before) ->
                    stepBeginsAdmits scopeNamed atEvent you step began
                      && maybe True (\n -> ordinal == before + n) nth
                  Nothing -> False
              && eventPlayerHolds playerWho drawer
              && Foldable.all (\f -> maybe False (\view -> Filter.matches bearerContext view f) (Projection.viewWithLastKnownAnywhere atEvent card)) described
          _ -> False
        -- CR 726.1, CR 726.4's departure reassignment included
        -- (data/scenarios/card-trigger's "CR 726.4 a departure crowns alice,
        -- and that crowning fires her edict").
        TriggerCondition.PlayerBecomesMonarch relation -> case event of
          GameEvent.BecameMonarch (Crowned.MkCrowned Crown.Monarch crowned) -> PlayerRelation.holds (Game.teams gs) relation you crowned
          _ -> False
        -- CR 508.3.
        TriggerCondition.Attacks t -> attacks bearerContext board atEvent groupEvents gs bearer you t event
        -- CR 509.3. The condition is asked of the game the event left (CR
        -- 603.2), never re-checked (CR 603.4) (data/scenarios's
        -- burning-sun-cavalry-blocks-beside-a-non-dinosaur-without-triggering
        -- and
        -- burning-sun-cavalry-pumps-though-its-dinosaur-dies-before-the-trigger-resolves).
        TriggerCondition.Blocks t ->
          blocks bearerContext board atEvent gs t event
            && maybe True (Condition.holds (Projection.viewWithLastKnownAnywhere atEvent) bearerContext atEvent bearer) (BlockTrigger.while t)
        TriggerCondition.Leaves t -> leaves bindings bearerContext beforeEvent gs bearer you t event
        TriggerCondition.LeavesZone t -> leavesZone (Maybe.isJust frozen) beforeEvent board atEvent gs bearer you (admitsTurn . LeavesZoneTrigger.scope) t event
        TriggerCondition.PutIntoZone t -> putIntoZone (Maybe.isJust frozen) bearerContext board atEvent beforeEvent groupEvents gs bearer you (admitsTurn . PutIntoZoneTrigger.scope) t event
        -- CR 603.2c. The `while` is asked of the game the damage left (CR
        -- 603.2), never re-checked (CR 603.4) (data/scenarios's
        -- tamiyo-upriser-crowned-stuns-though-the-monarchy-changes-hands-with-the-trigger-on-the-stack).
        TriggerCondition.PermanentsDealDamageToPlayer p ->
          maybe True (Condition.holds (Projection.viewWithLastKnownAnywhere atEvent) bearerContext atEvent bearer) (PermanentsDealDamageToPlayer.while p)
            && matchesAt
              bindings
              frozen
              board
              atEvent
              beforeEvent
              groupEvents
              gs
              bearer
              you
              ( TriggerCondition.DealsDamage
                  DamageTrigger.MkDamageTrigger
                    { DamageTrigger.actor = ActingPermanent.Matching (PermanentsDealDamageToPlayer.filter p),
                      DamageTrigger.kind = PermanentsDealDamageToPlayer.kind p,
                      DamageTrigger.recipients =
                        Set.fromList
                          ( DamageRecipient.Player (PlayerRef.Relative (PermanentsDealDamageToPlayer.recipient p))
                              : (Monad.guard (PermanentsDealDamageToPlayer.orBattle p) *> [DamageRecipient.Permanent CardType.Battle (Filter.Type.And [])])
                          ),
                      DamageTrigger.comparison = Comparison.AtLeast,
                      DamageTrigger.amount = 0,
                      DamageTrigger.perRecipient = False,
                      DamageTrigger.frequency = TriggerFrequency.EveryTime,
                      DamageTrigger.batching = Batching.EachOccurrence,
                      DamageTrigger.fightOrBite = False,
                      DamageTrigger.lethal = False
                    }
              )
              event
        -- CR 701.26a / 701.26b, once per permanent, judged off CR 603.10's
        -- board just after the event. CR 603.2e's exclusions are discharged
        -- where the event is minted (Parun.Engine.Event's `tap` and `untap`,
        -- Parun.Engine.Engine.untapAll).
        TriggerCondition.BecomesTapState watched ->
          let watches oid = case BecomesTapState.actor watched of
                ActingPermanent.Self -> oid == bearer
                ActingPermanent.Matching f -> case Map.lookup oid board of
                  Nothing -> False
                  Just candidate -> Filter.matches bearerContext (Projection.sampledView board atEvent oid candidate gs) f
              -- Asked of the game the transition left, never re-checked.
              -- Engine.untapAll's events are filed in the untap step, so that
              -- game stands in it though they are scanned in the upkeep (CR
              -- 502.4; data/scenarios's the-ninth-doctor pair).
              holdsThen = maybe True (Condition.holds (Projection.viewWithLastKnownAnywhere atEvent) bearerContext atEvent bearer) (BecomesTapState.while watched)
              -- The event's tapper or untapper against CR 109.5's `you`.
              -- Parun.Codec.BecomesTapState refuses one beside a paying
              -- keyword, so TappedToPay's arm never reads it.
              turnedBy pid = maybe True (\relation -> PlayerRelation.holds (Game.teams gs) relation you pid) (BecomesTapState.tapper watched)
              -- The event's cause, not the creature's status: one declared
              -- earlier and tapped later by an effect still fires it (Verity
              -- Circle's ruling). Asked again on resolution (CR 603.4), the
              -- clause holds: no declaration is under way then.
              causedBy tapCause = maybe True (== tapCause) (BecomesTapState.cause watched)
           in holdsThen && case event of
                -- CR 601.2h: a paying keyword narrows the tap to TappedToPay's
                -- for that keyword. One paying none reads only BecameTapped,
                -- which the same tap also wrote, so a TappedToPay naming no
                -- keyword matches nothing here.
                GameEvent.BecameTapped tapped -> BecomesTapState.status watched == TapState.Tapped && Maybe.isNothing (BecomesTapState.paying watched) && turnedBy (BecameTapped.tapper tapped) && causedBy (BecameTapped.cause tapped) && watches (BecameTapped.permanent tapped)
                GameEvent.TappedToPay paid -> BecomesTapState.status watched == TapState.Tapped && Maybe.isJust (TappedToPay.keyword paid) && BecomesTapState.paying watched == TappedToPay.keyword paid && watches (TappedToPay.permanent paid)
                GameEvent.BecameUntapped untapped -> BecomesTapState.status watched == TapState.Untapped && turnedBy (BecameUntapped.untapper untapped) && watches (BecameUntapped.permanent untapped)
                -- CR 106.12a: a mana activation writes BecameTapped too, so
                -- matching this one here would fire twice off one tap.
                GameEvent.TappedForMana _ -> False
                _ -> False
        -- CR 605.1b, off the bearer's own mana ability. CR 605.3b and CR 605.4a
        -- leave the ability no object, so the event records the permanent.
        TriggerCondition.SelfManaAbilityResolves -> case event of
          GameEvent.ManaAbilityResolved resolved -> ManaAbilityResolved.permanent resolved == bearer
          _ -> False
        -- CR 106.12a: the tapping player is the mana ability's controller (CR
        -- 113.8), not the permanent's (data/scenarios/mana's
        -- cr-106-12a-alice-taps-bob-s-dryad-arbor-under-piracy-* pair).
        --
        -- Read off `board` (CR 603.10), since the rest of the cost the mana
        -- pays (CR 601.2h) may move the permanent, the bearer or what changes
        -- them before the gather (data/scenarios's
        -- scald-burns-for-a-land-that-was-an-island-only-until-its-cast-sacrificed-stormtide-leviathan).
        -- A permanent its own mana ability's cost sacrificed is attached to
        -- nothing by then (CR 701.3d;
        -- wild-growth-adds-nothing-for-crystal-vein-sacrificed-for-its-own-mana).
        TriggerCondition.TappedForMana (TappedForManaTrigger.MkTappedForManaTrigger subject relation specified) -> case event of
          GameEvent.TappedForMana tapped
            | PlayerRelation.holds (Game.teams gs) relation you (TappedForMana.player tapped) && producedSpecified gs bearer specified (TappedForMana.mana tapped) ->
                case subject of
                  TappedPermanent.Attached -> maybe False (Set.member bearer . BattlefieldCandidate.attached) (Map.lookup (TappedForMana.permanent tapped) board)
                  TappedPermanent.Matching f -> maybe False (\view -> Filter.matches bearerContext view f) (Event.Binding.postEventView board atEvent gs (TappedForMana.permanent tapped))
            | otherwise -> False
          _ -> False
        -- CR 605.1b. The player is the event's own recipient, not a controller
        -- read off the board (CR 106.4).
        TriggerCondition.AbilityAddsMana (AbilityAddsMana.MkAbilityAddsMana relation f specified) -> case event of
          GameEvent.ManaAdded added
            | PlayerRelation.holds (Game.teams gs) relation you (ManaAdded.player added) && producedSpecified gs bearer specified (ManaAdded.mana added) ->
                maybe False (\view -> Filter.matches bearerContext view f) (Event.Binding.postEventView board atEvent gs (ManaAdded.source added))
            | otherwise -> False
          _ -> False
        -- CR 701.6a / 603.10e. No "can't be countered" gate is needed: such a
        -- spell records no event (CR 101.2). Nor does one CR 608.2b removes
        -- (Multani's Presence's ruling; data/scenarios/multanis-presence).
        TriggerCondition.Countered trigger -> Maybe.isJust (Count.countering (Game.teams gs) (Just you) trigger event)
        -- CR 615.13: one fire per recorded event, already grouped per
        -- prevention effect per batch (Replacement.groupPreventions). One
        -- record can hold a player and their permanents both; damage prevented
        -- to a permanent alone is silence.
        --
        -- Above 0: an application inert against this player's damage prevented
        -- none of it, whatever it stopped elsewhere (CR 615.12).
        TriggerCondition.DamageToPlayerPrevented relation -> case event of
          GameEvent.DamagePrevented prevented ->
            let admits (recipient, amount) =
                  amount > 0 && case recipient of
                    Recipient.ToPlayer pid -> PlayerRelation.holds (Game.teams gs) relation you pid
                    Recipient.ToCreature _ -> False
                    Recipient.ToPlaneswalker _ -> False
                    Recipient.ToBattle _ -> False
                    Recipient.ToObject _ -> False
                    -- Unreachable: CR 406.4's pile is only a target candidate
                    -- (CR 601.2c), never dealt damage, nor is a tracker.
                    Recipient.ToPile _ -> False
                    Recipient.ToTracker _ -> False
             in Foldable.any (Foldable.any admits . Map.toList) (DamagePrevented.amounts prevented)
          _ -> False
        -- CR 615.13: prevented by an effect the bearer's own card prints. The
        -- identity, never the recipient: another object's prevention effect
        -- covering the same recipient must answer False.
        --
        -- The Filter is over CR 120.1's sources, one gone by now included (CR
        -- 608.2h; judgment-of-alexander-fires-for-a-sacrificed-creature).
        -- Filter.IsSource is meaningless here: the context's source is the
        -- bearer.
        TriggerCondition.SelfPreventsDamage f -> case event of
          GameEvent.DamagePrevented prevented ->
            Replacement.printedBy (DamagePrevented.by prevented) == Just bearer
              && not (Map.null (Event.Binding.admittedPreventedSources bearerContext gs f prevented))
          _ -> False
        -- CR 701.19a / 603.7: a regeneration by the shield the delayed
        -- ability's own resolution (`frozen`) created, not another activation's
        -- (skeleton-scavengers-gets-one-counter-when-one-of-two-shields-is-used).
        TriggerCondition.SelfRegenerates -> case event of
          GameEvent.Regenerated regenerated -> case frozen >>= SourceChoices.resolution of
            Just resolution -> Regenerated.resolution regenerated == Just resolution
            Nothing -> False
          _ -> False
        -- CR 119.3 / 119.9. The relation is read as of the event (CR 603.2), so
        -- an opponent the loss knocked out of the game still counts
        -- (data/scenarios/speed's "CR 603.2 an opponent the loss knocked out
        -- still raises your speed"). No zero check: CR 119.9's "no life gain
        -- event" is enforced where each event is recorded.
        --
        -- An exact amount is this event's: Damage.lifeLostBy records one loss
        -- per player per damage batch (Ob Nixilis, Captive Kingpin's ruling,
        -- 2023-05-12), and a loss a replacement makes of a lifelink gain is an
        -- event of its own
        -- (docs/decisions/whether-a-lifelink-gains-replacement-loss-joins-the-damages-loss.md).
        -- A batch trigger matches when any admitted player's loss is the amount
        -- (docs/decisions/one-opponent-losing-exactly-the-amount-is-enough.md).
        --
        -- "Whenever you pay life" is CR 119.4's ByPayment.
        TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger direction relation scope _ frequency exactly whichCause playerWho) ->
          let admits (LifeChange.MkLifeChange pid amount first cause _) =
                PlayerRelation.holds (Game.teams gs) relation you pid
                  && Turn.duringRunningTurn scopeNamed gs Nothing scope you
                  && case frequency of
                    TriggerFrequency.EveryTime -> True
                    TriggerFrequency.FirstTimeEachTurn -> first
                  && Maybe.maybe True (== amount) exactly
                  && Maybe.maybe True ((== cause) . Just) whichCause
                  && eventPlayerHolds playerWho pid
           in case (direction, event) of
                (LifeDirection.Gained, GameEvent.LifeGained change) -> admits change
                (LifeDirection.Lost, GameEvent.LifeLost change) -> admits change
                _ -> False
        -- CR 603.2 / 122.6. A permanent is read off the event's own board
        -- sample (CR 603.10), so the CR 704.5f victim a -1/-1 counter made
        -- still matches (data/scenarios/trigger's Crawling Barrens and Press
        -- into Service scenarios).
        --
        -- A threshold crosses the way the counters moved. Going on it is CR
        -- 715.2b's, `n <= after` rather than equality because one placement can
        -- cross several chapters; read ahead (CR 702.155a) narrows it to
        -- equality on the turn the Saga entered. Coming off it is CR 310.12b's
        -- last counter at N = 0. The projection is lazy and asked after `after
        -- == n`, so it is forced only where the readings differ, and reads the
        -- game the placement left (CR 603.10;
        -- data/scenarios/trigger/cr-603-10-a-saga-humility-strips-still-skipped-its-read-ahead-chapters.json).
        TriggerCondition.CountersChange counterTrigger -> case countersMoved gs you counterTrigger event of
          Nothing -> False
          Just (holder, before, after) ->
            ( case (CounterTrigger.holder counterTrigger, holder) of
                (CounterHolder.Self, _) -> holder == Right bearer
                -- CR 110.1: a suspended card losing a time counter in exile is no
                -- permanent.
                (CounterHolder.Permanent f _, Right oid) -> leftPermanent event && maybe False (\view -> Filter.matches (putterContext (Event.Binding.counterPutter event)) view f) (Event.Binding.postEventView board atEvent gs oid)
                (CounterHolder.Permanent _ players, Left pid) -> maybe False (\relation -> PlayerRelation.holds (Game.teams gs) relation you pid) players
            )
              && case (CounterTrigger.motion counterTrigger, CounterTrigger.threshold counterTrigger, holder) of
                (_, Nothing, _) -> True
                (CounterMotion.Put _, Just n, Right oid) -> Saga.chapterTriggers (Saga.readAheadRestricted (Projection.project oid atEvent) gs oid) before after n
                (CounterMotion.Put _, Just n, Left _) -> before < n && n <= after
                (CounterMotion.Removed _, Just n, _) -> after <= n && n < before
                (CounterMotion.TakenOff _, Just n, _) -> after <= n && n < before
              -- An "if it's the first time ... this turn" (CR 603.4) asks about
              -- the triggering event, so it reads the same on resolution and is
              -- matched here (CR 603.2): an id names one object (CR 400.7), and
              -- a later placement, the bonus counter included, is never the
              -- first.
              && case CounterTrigger.frequency counterTrigger of
                TriggerFrequency.EveryTime -> True
                TriggerFrequency.FirstTimeEachTurn ->
                  firstThisTurn (placedOn (CounterTrigger.kind counterTrigger) holder) groupEvents event gs
              -- CR 102.1: Brotherhood Scribe's "during your turn".
              && admitsTurn (CounterTrigger.scope counterTrigger)
        -- CR 717.2a / 603.10. `before < n` stops a later bar re-firing an
        -- earlier section's trigger; `n <= after` because one
        -- Effect.SetClassLevel can cross several thresholds. Saga.crossed is
        -- not reused: it is tied to CR 715.2b and to CR 704.5s's state-based
        -- action.
        TriggerCondition.SelfBecomesClassLevel n -> case event of
          GameEvent.ClassLevelSet (ClassLevelChange.MkClassLevelChange oid before after) -> oid == bearer && before < n && n <= after
          _ -> False
        -- CR 603.2: markTracker records only a change, so `from` alone says it
        -- moved off that number and `to` alone that it moved onto that one.
        TriggerCondition.TrackerChanges watched -> case event of
          GameEvent.TrackerChanged change ->
            TrackerChange.object change == bearer
              && ( case (TrackerTrigger.place watched, TrackerChange.place change) of
                     (TrackerPlace.OfPlayer relation, TrackerPlace.OfPlayer pid) -> PlayerRelation.holds (Game.teams gs) relation you pid
                     (TrackerPlace.Numbered wanted, TrackerPlace.Numbered number) -> wanted == number
                     (TrackerPlace.Worded wanted, TrackerPlace.Worded word) -> wanted == word
                     _ -> False
                 )
              && Foldable.all (== TrackerChange.before change) (TrackerTrigger.from watched)
              && Foldable.all (== TrackerChange.after change) (TrackerTrigger.to watched)
          _ -> False
        -- CR 601.2i. The spell's controller is the event's caster (CR 601.2a).
        -- Read live off the stack: the cast is the last thing Cast.castSpell
        -- does, so nothing can have moved it before the scan.
        TriggerCondition.SpellCast (SpellCast.MkSpellCast subject scope fromZone ordinal comparison window copies while_ thisWay additionalCost) ->
          let -- What a cast and a copy are both asked: whose turn, which phase,
              -- which spell -- the bearer, or one the Filter admits as its
              -- controller sees it -- and the state the cast happens in.
              admits link controller spell =
                -- Off the running turns: the event happened in this same
                -- settle, so the step each turn stands in now is its step
                -- there.
                Turn.duringRunningTurn scopeNamed gs window scope you
                  && case subject of
                    ActingPermanent.Self -> spell == bearer
                    -- The spell and the pools it is compared with, read off the
                    -- game the cast left (CR 603.2): CR 704.3's state-based
                    -- actions can bury a creature its cast shrank before the
                    -- gather (data/scenarios's
                    -- volo-guide-to-monsters-skips-a-spell-sharing-a-type-with-a-creature-its-cast-killed).
                    ActingPermanent.Matching f -> Filter.matches (leftPile atEvent bearer link spell (contextOn atEvent)) (Projection.viewOfSpell controller spell atEvent) f
                  -- Asked of the game the cast left (CR 601.2i), never
                  -- re-checked (CR 603.4) (data/scenarios's
                  -- social-snub-copies-itself-though-its-only-creature-dies-before-the-trigger-is-put).
                  && maybe True (Condition.holds (Projection.viewWithLastKnownAnywhere atEvent) bearerContext atEvent bearer) while_
              ordinalOf caster spell = case subject of
                ActingPermanent.Self -> Just 1
                ActingPermanent.Matching f -> castOrdinal bearerContext f fromZone caster spell gs
           in case event of
                GameEvent.SpellCast (SpellWasCast.MkSpellWasCast caster spell _ _ castFrom _ _ _ _ link _ permission _ _ _ paidAdditional) -> case Game.lookupObject spell gs of
                  Nothing -> False
                  Just _ ->
                    -- OnlyCopies watches no cast, a cast copy (CR 707.12)
                    -- included.
                    copies /= Copies.OnlyCopies
                      && admits link caster spell
                      -- CR 607.2h: cast under the bearer's own permission.
                      && (not thisWay || permission == Just bearer)
                      -- CR 118.8: once for the cast, however many it paid.
                      && (not additionalCost || paidAdditional)
                      -- CR 601.2a's zone, read off the event: CR 400.7 left the
                      -- stack incarnation with no memory of it.
                      && maybe True (\z -> castFrom == Just z) fromZone
                      -- Asked last, so the log walk happens only for a cast the
                      -- rest of the condition already admits.
                      && maybe True (\n -> maybe False (\k -> Filter.compares comparison (toInteger k) (toInteger n)) (ordinalOf caster spell)) ordinal
                -- CR 707.10: the copy's controller is who "you copy" reads, not
                -- the copied spell's (data/scenarios/copy's
                -- Twincast-and-magecraft case). A copy left no zone and is no
                -- cast of the turn, so a zone or an ordinal never admits it.
                GameEvent.SpellCopied (SpellWasCopied.MkSpellWasCopied copier copy) ->
                  copies /= Copies.NoCopies
                    && not additionalCost
                    && Maybe.isNothing fromZone
                    && Maybe.isNothing ordinal
                    && Maybe.isJust (Game.lookupObject copy gs)
                    && admits Nothing copier copy
                _ -> False
        -- CR 602.2b / 601.2i: the Filter over the ability on the stack, its
        -- controller the activator (CR 602.2a), read live for SpellCast's
        -- reason, and its source through CR 113.7a's last known information
        -- (Filter.FromSource). An activation that put nothing on the stack (CR
        -- 605.3b) is read off Projection.viewOfUnstackedAbility instead (the
        -- mana road:
        -- elrond-moon-reader-draws-once-when-a-creature-s-mana-ability-is-activated;
        -- the roll window's:
        -- runic-armasaur-draws-when-an-opponent-rerolls-with-goblin-bookie; the
        -- activator as "that player":
        -- avalanche-of-sector-7-pings-an-opponent-only-for-an-artifact-they-control).
        --
        -- CR 603.10: activating does not look back, so a source the costs took
        -- away has nothing attached to it once they are paid
        -- (imprison-ignores-a-t-ability-whose-cost-sacrificed-the-enchanted-creature),
        -- while one that dies only afterwards (CR 704.3) still has:
        -- characteristics last known, attachments the event's board's
        -- (`attachedAtEvent`;
        -- illusionists-bracers-copies-the-ability-whose-cost-leaves-walking-ballista-to-die).
        TriggerCondition.AbilityActivated f -> case event of
          GameEvent.AbilityActivated activated ->
            let activator = AbilityWasActivated.player activated
                admits view = Filter.matches (activatorContext activator) (attachedAtEvent board atEvent gs view) f
             in case AbilityWasActivated.ability activated of
                  Just abilId -> Maybe.isJust (Game.lookupObject abilId gs) && admits (Projection.viewOfSpell activator abilId gs)
                  Nothing -> admits (Projection.viewOfUnstackedAbility activator (AbilityWasActivated.source activated) (AbilityWasActivated.facts activated) (AbilityWasActivated.activationCost activated) gs)
          _ -> False
        -- CR 601.2i / 602.2b / 603.3 / 707.10: one event per arrival on the
        -- stack, so CR 603.2c fires it once. An object gone by the gather (CR
        -- 603.3d) admits nothing (data/scenarios/grip-of-chaos).
        TriggerCondition.PutOntoStack f ->
          let arrived controller oid = Maybe.isJust (Game.lookupObject oid gs) && Filter.matches bearerContext (Projection.viewOfSpell controller oid gs) f
           in case event of
                GameEvent.SpellCast cast -> arrived (SpellWasCast.player cast) (SpellWasCast.spell cast)
                GameEvent.SpellCopied copied -> arrived (SpellWasCopied.player copied) (SpellWasCopied.copy copied)
                GameEvent.AbilityActivated activated -> maybe False (arrived (AbilityWasActivated.player activated)) (AbilityWasActivated.ability activated)
                GameEvent.AbilityPutOntoStack put -> arrived (AbilityPutOntoStack.controller put) (AbilityPutOntoStack.ability put)
                _ -> False
        -- CR 601.2c / 603.2c. A `sourceFilter` reads the targeting object off
        -- `atEvent`, where CR 601.2a has put the spell on the stack
        -- (data/scenarios's
        -- brine-comber-makes-a-spirit-on-entering-and-when-an-aura-spell-targets-it).
        -- The relation is read off the event's controller field, not the board:
        -- the targeting object may have changed hands or left by now (CR
        -- 405.4). The kinds are CR 112.1's, 602.2b's and 603.3d's
        -- (data/scenarios/leaves-trigger's activated-against-triggered pair).
        --
        -- CR 109.2 scopes the Filter to the battlefield: a creature spell named
        -- as a target would otherwise satisfy "creatures you control". The
        -- condition's `zones` widens that (data/scenarios's
        -- surrak-elusive-hunter-draws-when-an-opponent-targets-a-creature-spell-you-control).
        --
        -- Membership and view both off `board`, CR 603.10's sample of the
        -- announcement (Event.becameTarget takes it before any cost is paid),
        -- not the board at the gather (data/scenarios/leaves-trigger's
        -- "Professor Hojo sees a target its own cost sacrificed").
        --
        -- A player named as a target is read against CR 109.5's "you", not the
        -- bearer.
        --
        -- "For the first time each turn" narrows the event, not the ability:
        -- the matched one is the first admitted targeting of this target this
        -- turn (Emberheart Challenger's rulings, 2024-07-26). A creature that
        -- left and returned is a new object (CR 400.7).
        TriggerCondition.BecomesTargeted c -> case event of
          GameEvent.BecameTarget t ->
            targetingAdmitted bearerContext atEvent gs you c t
              && case BecomesTargetedTrigger.frequency c of
                TriggerFrequency.EveryTime -> True
                TriggerFrequency.FirstTimeEachTurn -> maybe True (== t) (firstTargetingOf bearerContext atEvent gs you c (BecameTarget.targeted t))
              && case (Recipient.playerOf (BecameTarget.targeted t), Recipient.objectOf (BecameTarget.targeted t)) of
                (Just player, _) -> case BecomesTargetedTrigger.subject c of
                  TargetedSubject.NamedBySource which -> Set.member player (SourceContext.sourcePlayersOf Projection.viewWithLastKnownAnywhere which bearer gs)
                  subject -> maybe False (\relation -> PlayerRelation.holds (Game.teams gs) relation you player) (TargetedSubject.playerOf subject)
                (Nothing, Nothing) -> False
                (Nothing, Just oid) -> case TargetedSubject.permanentOf (BecomesTargetedTrigger.subject c) of
                  Nothing -> False
                  Just ActingPermanent.Self -> oid == bearer
                  Just (ActingPermanent.Matching f) -> case Map.lookup oid board of
                    Just candidate -> Set.member Zone.Battlefield (BecomesTargetedTrigger.zones c) && Filter.matches bearerContext (Projection.sampledView board atEvent oid candidate gs) f
                    Nothing -> Foldable.any (\zone -> zone /= Zone.Battlefield && Set.member zone (BecomesTargetedTrigger.zones c)) (Game.zoneOf oid atEvent) && Filter.matches bearerContext (Projection.viewOfObject oid atEvent) f
          _ -> False
        -- CR 709.5h: the particular half named.
        TriggerCondition.SelfHalfUnlocked half -> case event of
          GameEvent.HalfUnlocked (HalfUnlocked.MkHalfUnlocked oid _ name _) -> oid == bearer && name == half
          _ -> False
        -- CR 708.7 / 603.2 (the Skirk Marauder scenario cr-603-2 in
        -- data/scenarios/face-down, and the Aven Farseer one there, cr-708-7).
        -- Event.performTurnFaceUp is the event's sole writer, so CR 708.3's
        -- face-down entry never fires this.
        --
        -- Read off `board`, immediately after the event: before it, CR 708.2
        -- shows none of the card's characteristics, and by the scan its new
        -- protection may have shed an Aura (CR 704.5m;
        -- secret-plans-draws-though-turning-akroma-face-up-sheds-control-magic).
        --
        -- The player is the one who turned it, not the permanent's controller
        -- (growing-dread-counts-you-turning-an-opponents-permanent-face-up; CR
        -- 109.5).
        TriggerCondition.TurnedFaceUp trigger -> case event of
          GameEvent.TurnedFaceUp t ->
            PlayerRelation.holds (Game.teams gs) (TurnedFaceUpTrigger.player trigger) you (TurnedFaceUp.player t)
              && case TurnedFaceUpTrigger.permanent trigger of
                ActingPermanent.Self -> TurnedFaceUp.object t == bearer
                ActingPermanent.Matching f -> maybe False (\view -> Filter.matches bearerContext view f) (Event.Binding.postEventView board atEvent gs (TurnedFaceUp.object t))
          _ -> False
        -- CR 701.27f / 603.2. `intoItself` asks for one of the bearer's own
        -- names now, CR 201.5's reading of a printed name
        -- (cr-201-5-olag-as-brutal-cathar-triggers-its-transforms-into-under-its-own-name,
        -- cr-731-2i-702-145c-a-cubwarden-over-a-nightbound-werewolf-turns-with-the-day-and).
        -- An intersection rather than equality: CR 709.4a admits several names
        -- and CR 708.2a none. Turning face up is TurnedFaceUp's (CR 701.27b).
        --
        -- The face turned into is read off the event, since a permanent that
        -- transformed twice before the CR 117.5 scan shows only its last face.
        --
        -- The controller and the attachments come off the event too, by CR
        -- 603.10: they are no characteristics (CR 109.3), so the snapshot
        -- cannot carry them, and state-based actions have run since (CR 704.5n;
        -- data/scenarios/transform/cr-603-10-704-5n-the-heirloom-turns-over-though-the-unattach-beat-the-scan.json).
        --
        -- The controller is written over the live view before the snapshot is
        -- folded in, so Count.viewOfSnapshot derives its half against the same
        -- player: a regression fence. Each attacher's own appearance is rebuilt
        -- from the board at the scan, by id (CR 608.2h).
        TriggerCondition.Transforms (TransformTrigger.MkTransformTrigger subject intoItself) -> case event of
          GameEvent.Transformed transformed ->
            (not intoItself || maybe False (\own -> not (Set.disjoint (Filter.names own) (PC.names (Transformed.characteristics transformed)))) (Projection.viewWithLastKnown bearer gs bearer)) && case subject of
              ActingPermanent.Self -> Transformed.object transformed == bearer
              ActingPermanent.Matching f ->
                let oid = Transformed.object transformed
                 in case Projection.viewWithLastKnown oid gs oid of
                      Nothing -> False
                      Just live ->
                        let sampled =
                              Count.overlaySnapshot
                                (Count.deployIn gs Zone.Battlefield)
                                Zone.Battlefield
                                Zone.Battlefield
                                (Transformed.lapsedGrants transformed)
                                (Transformed.characteristics transformed)
                                live {Filter.controller = Transformed.controller transformed}
                         in Filter.matches
                              bearerContext
                              sampled {Filter.attachedViews = Maybe.mapMaybe (Projection.viewWithLastKnownAnywhere gs) (Set.toAscList (Transformed.attachments transformed))}
                              f
          _ -> False
        -- CR 603.2: the event and nothing else, since CR 701.44b and CR 701.50f
        -- fire even where some or all of the action was impossible. The actor
        -- is read through viewWithLastKnown (CR 701.44c, 701.50b).
        --
        -- A revealed-card Filter reads the snapshot the act recorded, never the
        -- card now (Nicanzil, Current Conductor's ruling of 2023-11-10; the
        -- scenarios nicanzil-current-conductor-*).
        --
        -- A payer relation asks for any one of the players who paid
        -- (data/scenarios/hibernations-end-does-not-trigger-when-another-player-pays-its-cumulative-upkeep).
        --
        -- CR 607.2h: a linked trigger asks for an exert made through its own
        -- paragraph (the scenarios cr-607-2h-* under combat-cost).
        TriggerCondition.PermanentActs (PermanentActsTrigger.MkPermanentActsTrigger watched _) -> case event of
          GameEvent.PermanentActed acted ->
            PermanentActed.action acted == PermanentActed.action watched
              && maybe True (\relation -> Foldable.any (PlayerRelation.holds (Game.teams gs) relation you) (PermanentActed.payer acted)) (PermanentActed.payer watched)
              && maybe True (\name -> PermanentActed.linked acted == Just name) (PermanentActed.linked watched)
              && ( case PermanentActed.permanent watched of
                     ActingPermanent.Self -> PermanentActed.permanent acted == bearer
                     ActingPermanent.Matching f ->
                       let actor = PermanentActed.permanent acted
                        in maybe False (\view -> Filter.matches bearerContext view f) (Projection.viewWithLastKnown actor gs actor)
                 )
              && case PermanentActed.revealed watched of
                Nothing -> True
                Just f -> case PermanentActed.revealed acted of
                  Nothing -> False
                  Just r ->
                    -- CR 108.4a: a library card's controller is its owner.
                    let owner = Game.ownerWithLastKnown (Revealed.card r) gs
                        view = Count.viewOfSnapshot False owner owner False Map.empty Zone.Library Zone.Library Set.empty (Revealed.characteristics r)
                     in Filter.matches bearerContext view f
          _ -> False
        -- CR 708.9: the cause alone, the permanent being gone by the scan (CR
        -- 400.7). A face-up merged permanent's face-down component is no
        -- face-down permanent, so RevealCause.LeavingFaceDownComponent does not
        -- match.
        TriggerCondition.FaceDownPermanentLeavesRevealed -> case event of
          GameEvent.Revealed r -> Revealed.cause r == RevealCause.LeavingFaceDown
          -- CR 708.9: the departure reveals the card to everyone; a look is not it.
          GameEvent.Looked {} -> False
          _ -> False
        -- CR 702.134c: the event's first id is the mentor. A live read: nothing
        -- here is a zone change (CR 603.10a).
        TriggerCondition.AttachedCreatureMentors -> case event of
          GameEvent.Mentored (Mentored.MkMentored mentor _) ->
            (Recipient.objectOf =<< Object.attachedTo =<< Game.lookupObject bearer gs) == Just mentor
          _ -> False
        -- CR 702.110b. Read through viewWithLastKnown (CR 603.10a): the
        -- exploited creature is gone by now, and the exploiter may be that same
        -- creature.
        TriggerCondition.Exploits (ExploitTrigger.MkExploitTrigger exploiterSubject exploitedFilter) -> case event of
          GameEvent.Exploited (Exploited.MkExploited exploiter exploited) ->
            let admits oid f = maybe False (\view -> Filter.matches bearerContext view f) (Projection.viewWithLastKnown oid gs oid)
                exploiterAdmitted = case exploiterSubject of
                  ActingPermanent.Self -> exploiter == bearer
                  ActingPermanent.Matching f -> admits exploiter f
             in exploiterAdmitted && admits exploited exploitedFilter
          _ -> False
        -- CR 702.122e: a Vehicle becomes crewed as a crew ability of it
        -- resolves. CR 702.122b / 702.171c / 702.184a: a Crewer is read off the
        -- event, since nothing on the battlefield afterwards records what was
        -- tapped to pay.
        TriggerCondition.Crews role ->
          let acted permanent oid = case permanent of
                ActingPermanent.Self -> oid == bearer
                ActingPermanent.Matching f -> maybe False (\view -> Filter.matches bearerContext view f) (Projection.viewWithLastKnown oid gs oid)
           in case (role, event) of
                (CrewRole.Vehicle frequency, GameEvent.BecameCrewed ev) ->
                  Crewing.vehicle ev == bearer && case frequency of
                    TriggerFrequency.EveryTime -> True
                    -- The crewing being matched is already logged, so "the first
                    -- time" is "the only one so far".
                    TriggerFrequency.FirstTimeEachTurn -> crewingsOf bearer gs <= 1
                (CrewRole.Crewer (CrewerTrigger.MkCrewerTrigger keyword crewer crewed), GameEvent.TappedForKeyword ev) ->
                  keyword == TappedForKeyword.keyword ev && acted crewer (TappedForKeyword.creature ev) && acted (ActingPermanent.Matching crewed) (TappedForKeyword.permanent ev)
                (CrewRole.Enlister enlisted, GameEvent.Enlisted ev) -> Enlisted.enlister ev == bearer && acted (ActingPermanent.Matching enlisted) (Enlisted.enlisted ev)
                _ -> False
        -- CR 702.112b, the permanent read as it stands (CR 608.2h), a
        -- designation being no zone change.
        TriggerCondition.PermanentBecomesDesignated (PermanentBecomesDesignated.MkPermanentBecomesDesignated wanted f) -> case event of
          -- The designations must match, not merely both be present.
          GameEvent.BecameDesignated (BecameDesignated.MkBecameDesignated got oid)
            | got /= wanted -> False
            | otherwise -> case Projection.viewWithLastKnown oid gs oid of
                Nothing -> False
                Just view -> Filter.matches bearerContext view f
          _ -> False
        -- CR 709.5i. Not scoped to the bearer; the relation is resolved against
        -- the player who unlocked, not the Room's controller.
        TriggerCondition.RoomFullyUnlocked relation -> case event of
          GameEvent.HalfUnlocked (HalfUnlocked.MkHalfUnlocked _ actor _ fully) ->
            fully && PlayerRelation.holds (Game.teams gs) relation you actor
          _ -> False
        -- CR 603.10a's sacrifice family, off the log entry Event.sacrificeIn
        -- writes: the Moved event the same sacrifice records is
        -- indistinguishable from a destruction's or a mill's (CR 700.4).
        -- Recorded before the move, so by now the permanent has left, and a
        -- token has ceased to exist (CR 111.7).
        --
        -- A narrowed cause is CR 702.82b's "is devoured". A cast keyword is CR
        -- 601.2's "while casting a spell with [keyword]", whatever made the
        -- sacrifice.
        TriggerCondition.PermanentSacrificed (SacrificeTrigger.MkSacrificeTrigger (PlayerActsOn.MkPlayerActsOn relation f) _ cause whileCasting) -> case event of
          GameEvent.PermanentSacrificed ev
            | PlayerRelation.holds (Game.teams gs) relation you (PermanentWasSacrificed.player ev),
              Foldable.all (== PermanentWasSacrificed.cause ev) cause,
              Foldable.all (\designator -> Foldable.any (\spell -> CastUnderWay.player spell == you && Foldable.any (Keyword.designates designator) (CastUnderWay.keywords spell)) (PermanentWasSacrificed.whileCasting ev)) whileCasting ->
                let victim = PermanentWasSacrificed.permanent ev
                 in case Projection.viewWithLastKnown victim gs victim of
                      Nothing -> False
                      Just view -> Filter.matches bearerContext view f
          -- CR 700.4: a sacrifice records a Moved event too, and matching it
          -- here would answer twice.
          GameEvent.Moved {} -> False
          _ -> False
        -- CR 603.1b: two clauses matching the same event fire the ability once.
        --
        -- Damage and the loss of life it results in are one event too (CR
        -- 120.4d), logged as two, so a loss is no second occasion where its
        -- damage was one
        -- (docs/decisions/whether-damage-and-the-life-it-costs-trigger-one-ability-twice.md).
        TriggerCondition.AnyOf conditions ->
          let matched each = Foldable.any (\c -> matchesAt bindings frozen board atEvent beforeEvent groupEvents gs bearer you c each) conditions
           in matched event && not (Foldable.any matched (damageCausing groupEvents event))
        -- CR 609.1: the cause's controller is read as the event recorded it, so
        -- a later change of control cannot reach back. Under toController it is
        -- CR 603.2's "that player" too
        -- (widespread-panic-ignores-a-search-a-spell-makes-another-player-perform).
        TriggerCondition.CausedBy narrowed ->
          let actor = Map.lookup Binding.triggerPlayer (Binding.playerSlots (Event.Binding.eventBindingsOver board atEvent gs Nothing Map.empty bearer you (CausedBy.condition narrowed) event))
           in maybe False (causeAdmitted bearerContext atEvent gs bearer you narrowed) (Event.Binding.causeOf event)
                && matchesAt bindings frozen board atEvent beforeEvent groupEvents gs bearer you (CausedBy.condition narrowed) event
                && (not (CausedBy.toController narrowed) || fmap Cause.controller (Event.Binding.causeOf event) == actor)
        -- CR 715.2d, watching another ability trigger (CR 603.3b) or, at
        -- ChapterMoment.Resolves, finish its resolution (CR 608.2n), filed
        -- after it left the stack, so it sees the chapter that returned it (Tom
        -- Bombadil's ruling of 2023-06-16; data/scenarios/trigger's Tom
        -- Bombadil scenarios).
        --
        -- The source must be a Saga with one or more chapter abilities
        -- (Saga.tracksLore, CR 715.4 / 704.5s): CR 715.2d gives a permanent
        -- with none a final chapter number of 0, which a "{r0}" ability (CR
        -- 715.2b) would otherwise match.
        --
        -- The source is read off the game the event left (CR 603.10): a Saga
        -- that has since lost its abilities had them as its chapter triggered
        -- (data/scenarios/trigger/cr-603-10-historians-boon-sees-the-final-chapter-of-a-saga-humility-then-strips.json).
        -- One gone from that game answers with its last known information (CR
        -- 608.2h;
        -- data/scenarios/trigger/cr-608-2h-the-watcher-reads-the-dead-saga-s-last-known-information.json,
        -- data/scenarios/trigger/cr-707-2-a-copy-of-the-saga-answers-with-the-copy-s-chapters.json).
        --
        -- CR 508.3 for WatchedAbility.CausedByOwnAttack: the ability's source
        -- is among Binding.attackCausers
        -- (data/scenarios/firebender-ascension-counts-only-an-ability-its-own-creatures-attack-caused.json),
        -- CR 508.3d's "whenever you attack" included (Isshin, Two Heavens as
        -- One's ruling of 2022-02-18;
        -- data/scenarios/firebender-ascension-counts-a-whenever-you-attack-ability-of-an-attacker.json).
        -- Which creatures a count or CR 508.3f's event leaves out is
        -- docs/decisions/which-abilities-a-creature-attacking-causes-to-trigger.md.
        --
        -- CR 603.6a for WatchedAbility.CausedByEntry: a permanent entering,
        -- whichever side of the move the condition names, and not an event
        -- riding the entry (Strict Proctor's ruling of 2021-04-16;
        -- data/scenarios's Strict Proctor scenarios). The entrant is read off
        -- the game its entry left, not one state-based actions have changed
        -- since
        -- (data/scenarios/aboleth-spawn-copies-an-ability-of-an-enchantment-that-was-a-creature-only-as-it-entered.json).
        --
        -- CR 602.2b / 603.2 for WatchedAbility.OfBearer: the bearer's own, by
        -- id, activated or triggering, its first each turn by usedMoment.
        TriggerCondition.AbilityWatch (AbilityWatch.MkAbilityWatch watched relation) ->
          let used = usedMoment (PlayerRelation.holds (Game.teams gs) relation you) bearer
              -- A reaction's record is read off the log itself, with the
              -- group it triggered in.
              ofBearer frequency = case Maybe.mapMaybe used (filter ((== event) . LoggedEvent.event) groupEvents) of
                [] -> False
                moments -> case frequency of
                  TriggerFrequency.EveryTime -> True
                  TriggerFrequency.FirstTimeEachTurn -> Foldable.all (\earlier -> Foldable.any (<= earlier) moments) (Maybe.mapMaybe used (Foldable.toList (Turn.eventsThisTurn gs)))
              ownAttack record = case AbilityTriggered.source record of
                TriggerSource.Sourceless -> False
                TriggerSource.OfObject srcId ->
                  PlayerRelation.holds (Game.teams gs) relation you (AbilityTriggered.controller record)
                    && Set.member srcId (Map.findWithDefault Set.empty TriggeringMove.Attacking (AbilityTriggered.causers record))
              -- The watcher's relation reads the ability's controller,
              -- sourceless or not. That is an entrant's controller too when the
              -- ability is the entrant's own (CR 603.3a).
              byEntry entry record =
                let entered entrant = maybe False (\view -> Filter.matches bearerContext view (CausingEntry.entrant entry)) (Projection.viewWithLastKnown entrant (atEntry gs entrant) entrant)
                    borne entrant = case CausingEntry.bearer entry of
                      EntryBearer.AnyObject -> True
                      EntryBearer.TheEntrant -> AbilityTriggered.source record == TriggerSource.OfObject entrant
                 in PlayerRelation.holds (Game.teams gs) relation you (AbilityTriggered.controller record)
                      && Foldable.any (\entrant -> borne entrant && entered entrant) (Map.findWithDefault Set.empty TriggeringMove.Entering (AbilityTriggered.causers record))
              finalChapter record = case AbilityTriggered.source record of
                -- A sourceless inherent ability (CR 726.2, CR 702.179d) has no
                -- Saga behind it.
                TriggerSource.Sourceless -> False
                TriggerSource.OfObject srcId ->
                  PlayerRelation.holds (Game.teams gs) relation you (AbilityTriggered.controller record)
                    && ( let pc = Projection.projectWithLastKnown Map.empty srcId atEvent
                          in Saga.tracksLore pc && Saga.chapterOf (AbilityTriggered.ability record) == Just (Saga.finalChapterOf pc)
                       )
           in case (watched, event) of
                (WatchedAbility.SagaFinalChapter ChapterMoment.Triggers, GameEvent.AbilityTriggered record) -> finalChapter record
                (WatchedAbility.SagaFinalChapter ChapterMoment.Resolves, GameEvent.TriggeredAbilityFinished record) -> finalChapter record
                (WatchedAbility.CausedByOwnAttack, GameEvent.AbilityTriggered record) -> ownAttack record
                (WatchedAbility.CausedByEntry entry, GameEvent.AbilityTriggered record) -> byEntry entry record
                (WatchedAbility.OfBearer frequency, _) -> ofBearer frequency
                _ -> False
        -- CR 603.7 / 603.7c. Binding.objectSlots and not Binding.objectsOf: the
        -- printed sentence is about one creature, and a slot holding several
        -- names none.
        --
        -- `before == you` and nothing about `after`: Event.sampleControl only
        -- mints the event when the two players differ. The `== Just oid`
        -- conjunct is a regression fence.
        --
        -- A Matching subject (CR 603.10d) is read as it looked immediately
        -- before the change (data/scenarios's Zidane, Tantalus Thief
        -- scenarios). A Gains direction (CR 603.10) looks forward
        -- (Event.Trigger's looksBack answers False for it), and
        -- Parun.Codec.ControlTrigger refuses it any subject but Self
        -- (data/scenarios's Risky Move scenarios).
        TriggerCondition.ControlChanges (ControlTrigger.MkControlTrigger direction subject) ->
          let -- Khârn the Betrayer's and Duplicity's rulings: a permanent leaving
              -- the battlefield, or the game (CR 800.4a), leaves its controller's
              -- control, under whom last known information files it. Nobody
              -- gains it, so a Matching subject never matches
              -- (data/scenarios/duplicity/duplicity-destroyed-puts-its-exiled-cards-into-the-graveyard.json
              -- for Self,
              -- data/scenarios/zenos-yae-galvus-forgets-its-choice-when-a-later-resolution-chooses-nothing.json
              -- for Bound).
              leftUnder oid =
                direction == ControlDirection.Loses
                  && fmap LastKnown.controller (Game.lastKnownOf oid gs) == Just you
                  && case subject of
                    ControlSubject.Self -> oid == bearer
                    ControlSubject.Bound slot -> Map.lookup slot (Binding.objectSlots bindings) == Just oid
                    ControlSubject.Matching _ -> False
           in case event of
                GameEvent.ControlChanged (ControlChanged.MkControlChanged oid before after) -> case direction of
                  ControlDirection.Loses ->
                    before == you && case subject of
                      ControlSubject.Self -> oid == bearer
                      ControlSubject.Bound slot -> Map.lookup slot (Binding.objectSlots bindings) == Just oid
                      ControlSubject.Matching (PlayerActsOn.MkPlayerActsOn relation f) ->
                        PlayerRelation.holds (Game.teams gs) relation you after
                          && maybe False (\view -> Filter.matches bearerContext view f) (Projection.viewWithLastKnown oid (Maybe.fromMaybe gs beforeEvent) oid)
                  ControlDirection.Gains ->
                    after == you && case subject of
                      ControlSubject.Self -> oid == bearer
                      ControlSubject.Bound _ -> False
                      ControlSubject.Matching _ -> False
                GameEvent.Moved moved
                  | ZoneChange.from (Moved.change moved) == Zone.Battlefield && ZoneChange.to (Moved.change moved) /= Zone.Battlefield ->
                      leftUnder (ZoneChange.departed (Moved.change moved))
                GameEvent.LeftTheGame (LeftTheGame.MkLeftTheGame oid Zone.Battlefield _ _) -> leftUnder oid
                _ -> False
        -- CR 309.4c. Event.Trigger.inherentTriggers reaches it, with
        -- Dungeon.abilities' rooms. The mover test is a regression fence: a
        -- player's marker is only ever on a dungeon card they own (CR 309.4).
        TriggerCondition.RoomEntered room -> case event of
          GameEvent.VentureMarkerEntered (VentureMarkerEntered.MkVentureMarkerEntered mover oid entered) -> mover == you && oid == bearer && entered == room
          _ -> False
        -- CR 603.2: the event and nothing else, since several keyword actions'
        -- rules (CR 701.22d, 701.25d, 701.54d, 701.68d) fire even where some or
        -- all of the action was impossible.
        --
        -- "For the first time each turn" counts acts the bearer was not there
        -- to see (Whispering Snitch's ruling of 2018-10-05;
        -- whispering-snitch-does-not-fire-when-a-surveil-before-it-entered-was-the-first).
        TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger watched frequency cards) ->
          let among e = case e of
                GameEvent.CountedAct counted -> CountedAct.cards counted
                _ -> Seq.empty
              asked e = case cards of
                ActedCards.Any -> True
                ActedCards.Others -> Foldable.any (/= bearer) (among e)
                ActedCards.Itself -> Foldable.elem bearer (among e)
              admits e = case Game.actOf e of
                Just acted ->
                  PlayerActed.action acted == PlayerActed.action watched
                    && PlayerRelation.holds (Game.teams gs) (PlayerActed.player watched) you (PlayerActed.player acted)
                    && asked e
                Nothing -> False
           in admits event && case frequency of
                TriggerFrequency.EveryTime -> True
                TriggerFrequency.FirstTimeEachTurn -> firstThisTurn admits groupEvents event atEvent
        -- CR 603.9. A relation is read off the loser alone, never through
        -- Players.table's roster, which has dropped them (CR 800.2). Any other
        -- reference reads the bearer's choice (CR 607.2d), whom it enchants (CR
        -- 303.4b) or a slot of the creating effect (CR 603.7;
        -- miss-highwater-copies-nothing-when-another-player-loses).
        TriggerCondition.PlayerLosesGame ref -> case event of
          GameEvent.LostTheGame loser -> case ref of
            PlayerRef.Relative relation -> PlayerEffect.inScopeWithin (Just bearer) (Just you) loser you gs (PlayerScope.Related relation)
            _ -> maybe False (Foldable.elem loser) (scopeNamed ref)
          _ -> False
        -- CR 305.1: a player played a land, from the zone stated, any for
        -- Nothing.
        TriggerCondition.PlayerPlaysLand p -> case event of
          GameEvent.LandPlayed played ->
            PlayerRelation.holds (Game.teams gs) (PlaysLand.player p) you (LandPlayed.player played)
              && Foldable.all ((== LandPlayed.from played) . CastOrigin.FromZone) (PlaysLand.from p)
              -- CR 607.2h: played under the bearer's own permission.
              && (not (PlaysLand.thisWay p) || LandPlayed.permission played == Just bearer)
              -- The land as it arrived (CR 400.7i), so Filter.IsBound names the
              -- permanent Cast.playLand's follow moved the binding onto.
              && maybe False (\view -> Filter.matches (leftPile gs bearer (LandPlayed.exiledWith played) (LandPlayed.land played) bearerContext) view (PlaysLand.filter p)) (Event.Binding.postEventView board atEvent gs (LandPlayed.land played))
          _ -> False
        -- CR 701.62b: an empty library still fires it, so it watches the
        -- keyword action's own event rather than the moves inside it.
        TriggerCondition.PlayerManifestsDread relation -> case event of
          GameEvent.ManifestedDread ev -> PlayerRelation.holds (Game.teams gs) relation you (ManifestedDread.player ev)
          _ -> False
        -- CR 700.17: the player who chose the modes, read against CR 109.5's
        -- "you".
        TriggerCondition.PlayerFacesDilemma relation -> case event of
          GameEvent.Instructed ev -> Instructed.act ev == InstructedAct.FaceDilemma && Foldable.any (PlayerRelation.holds (Game.teams gs) relation you) (Instructed.player ev)
          _ -> False
        -- CR 700.13: the criminal, read against CR 109.5's "you".
        TriggerCondition.PlayerCommitsCrime relation -> case event of
          GameEvent.CommittedCrime ev -> PlayerRelation.holds (Game.teams gs) relation you (CommittedCrime.player ev)
          _ -> False
        -- CR 700.14: the payment took the player's total from under N to at
        -- least N. Both totals come off the event, stamped as the cost was
        -- paid.
        TriggerCondition.PlayerExpends (PlayerExpends.MkPlayerExpends relation n) -> case event of
          GameEvent.Expended ev ->
            Expended.before ev < n
              && Expended.after ev >= n
              && PlayerRelation.holds (Game.teams gs) relation you (Expended.player ev)
          _ -> False
        -- Both players read against CR 109.5's "you":
        -- docs/decisions/what-a-tax-is-and-who-did-not-pay-the-1.md.
        TriggerCondition.CostAnswered (CostAnsweredTrigger.MkCostAnsweredTrigger payer controller declined) -> case event of
          GameEvent.CostAnswered ev ->
            PlayerRelation.holds (Game.teams gs) payer you (CostAnswered.payer ev)
              && PlayerRelation.holds (Game.teams gs) controller you (CostAnswered.controller ev)
              && case CostAnswered.answer ev of
                CostAnswer.Paid _ -> Maybe.isNothing declined
                CostAnswer.Declined cost -> declined == Just cost
          _ -> False
        -- CR 706.2: per die, once however often it was rerolled (Resolute
        -- Veggiesaur's ruling). A roll to visit is a die roll (CR 701.52a), so
        -- any roll reads its die too; only a roll to visit reads RolledToVisit
        -- (CR 706.6).
        TriggerCondition.PlayerRollsResult watched ->
          let rolledBy = Rolled.answers (Game.teams gs) you watched
           in case (RollTrigger.roll watched, event) of
                (RollKind.AnyRoll, GameEvent.DieResultSettled settled) -> rolledBy settled
                (RollKind.AnyRoll, GameEvent.PlanarDieRolled rolled) -> Rolled.answersPlanar (Game.teams gs) you watched rolled
                (RollKind.ToVisit, GameEvent.RolledToVisit rolled) -> rolledBy (VisitRoll.rolled rolled)
                _ -> False
        -- CR 702.159a / 701.52a: the event names the Attractions visited.
        TriggerCondition.Visit -> case event of
          GameEvent.RolledToVisit rolled ->
            DieResult.roller (VisitRoll.rolled rolled) == you && Set.member bearer (VisitRoll.visited rolled)
          _ -> False
        -- CR 311.7 / 901.9b: chaos ensuing for one particular object reaches
        -- that object's chaos ability alone (The Fertile Lands of Saulvinia's
        -- ruling).
        TriggerCondition.ChaosEnsues -> case event of
          -- The planar die never reaches a permanent with a plane's abilities
          -- (Polis the Planeshifter's text).
          GameEvent.ChaosEnsued ChaosCause.PlanarDie -> Set.notMember bearer (GameState.battlefield gs)
          GameEvent.ChaosEnsued (ChaosCause.Instruction on) -> maybe True (== bearer) on
          _ -> False
        -- A new game, a restart (CR 728.1) or a subgame (CR 730.2) began.
        TriggerCondition.GameBegins -> case event of
          GameEvent.GameBegan -> True
          _ -> False
        -- CR 732.1a: never the game's first designation, nor its losing one,
        -- which Parun.Engine.Daytime.becomes records no event for.
        TriggerCondition.DaytimeChanges gained -> case event of
          GameEvent.DaytimeChanged designation -> Foldable.all (== designation) gained
          _ -> False
        -- CR 701.38a / 701.38c: any vote, whoever cast its ballots.
        TriggerCondition.PlayersFinishVoting -> case event of
          GameEvent.VoteFinished _ -> True
          _ -> False
        -- CR 901.8 / 901.9c: a reroll's event carries no face
        -- (docs/decisions/which-face-of-a-rerolled-planar-die-a-trigger-reads.md).
        TriggerCondition.PlayerRollsPlanarDie wanted -> case event of
          GameEvent.PlanarDieRolled rolled -> Foldable.all ((== PlanarDieRolled.face rolled) . Just) (PlanarDieTrigger.face wanted) && PlayerRelation.holds (Game.teams gs) (PlanarDieTrigger.player wanted) you (PlanarDieRolled.roller rolled)
          _ -> False
        -- CR 701.32b / 904.9, CR 312.5 and CR 701.31d: all the same move off a
        -- deck.
        --
        -- A Matching subject has the bearer face up as the scheme was set (CR
        -- 314.4), read off the game filed after that one event (CR 701.32c sets
        -- several one at a time;
        -- data/scenarios/archenemy/cr-701-32c-my-laughter-echoes-misses-the-scheme-set-in-motion-before-it.json).
        TriggerCondition.TurnedUpOffDeck subject -> case event of
          GameEvent.TurnedUpOffDeck e -> case subject of
            ActingPermanent.Self -> TurnedUpOffDeck.card e == bearer
            ActingPermanent.Matching f ->
              TurnedUpOffDeck.player e == you
                && Set.member bearer (GameState.command atEvent)
                && maybe False (\view -> Filter.matches bearerContext view f) (Projection.viewWithLastKnown (TurnedUpOffDeck.card e) gs (TurnedUpOffDeck.card e))
          _ -> False
        -- CR 701.31d: the bearer is the id it had face up.
        TriggerCondition.SelfPlaneswalkedAwayFrom -> case event of
          GameEvent.TurnedUpOffDeck e -> Set.member bearer (TurnedUpOffDeck.awayFrom e)
          _ -> False
        -- CR 705.2: Nothing is the flip nobody called, neither won nor lost.
        TriggerCondition.FlipsCoin (CoinFlipTrigger.MkCoinFlipTrigger relation outcome) -> case event of
          GameEvent.CoinFlipped flipped ->
            CoinFlipped.won flipped == Just (outcome == FlipOutcome.Won)
              && PlayerRelation.holds (Game.teams gs) relation you (CoinFlipped.flipper flipped)
          _ -> False
        -- CR 702.170a / 702.170c: the id is the CR 400.7 incarnation in exile.
        TriggerCondition.SelfBecomesPlotted -> case event of
          GameEvent.Plotted plotted -> plotted == bearer
          _ -> False
        -- CR 701.3a / 701.3d / 603.2. Recipient.objectOf and not equality on
        -- the whole Recipient: the tag is the attaching permanent's own
        -- (Parun.Engine.Attach.attachmentFor). A ToPlayer host declines at
        -- every end, which guarantees eventBindingSlots the host binding it
        -- needs given a match.
        --
        -- An Attaches read is off `board` (CR 603.10, 603.2e), since what
        -- follows can move control or shed an Aura before the scan
        -- (siona-makes-a-soldier-though-blue-ward-then-costs-her-controller-the-creature)
        -- No scenario tells the Neither end's context apart. An Unattaches read
        -- must be viewWithLastKnown: CR 701.3d counts the host leaving its zone
        -- as becoming unattached, and CR 603.10c looks back at it.
        TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger end direction f) ->
          let link = case (direction, event) of
                (AttachDirection.Attaches, GameEvent.BecameAttached a) -> Just (BecameAttached.attachment a, BecameAttached.host a)
                (AttachDirection.Unattaches, GameEvent.BecameUnattached a) -> Just (BecameUnattached.attachment a, BecameUnattached.host a)
                _ -> Nothing
              (framing, viewOf) = case direction of
                AttachDirection.Attaches -> (atEvent, Event.Binding.postEventView board atEvent gs)
                AttachDirection.Unattaches -> (gs, \oid -> Projection.viewWithLastKnown oid gs oid)
              admitsIn context g oid = maybe False (\view -> Filter.matches context view g) (viewOf oid)
              admits = admitsIn bearerContext f
           in case link of
                Nothing -> False
                Just (attachment, host) -> case end of
                  AttachmentEnd.Host -> Recipient.objectOf host == Just bearer && admits attachment
                  AttachmentEnd.Attachment -> attachment == bearer && maybe False admits (Recipient.objectOf host)
                  AttachmentEnd.Neither attaching ->
                    let hostContext = Projection.framedByBindings framing (Binding.setAttachingObject attachment bindings) (Projection.sourceContext framing (Just you) bearer)
                     in admitsIn bearerContext attaching attachment && maybe False (admitsIn hostContext f) (Recipient.objectOf host)
        -- CR 123.3, the object read as it is or as it last was.
        TriggerCondition.PlacesSticker (PlacesSticker.MkPlacesSticker relation kinds onto) -> case event of
          GameEvent.StickerPut put ->
            PlayerRelation.holds (Game.teams gs) relation you (StickerPut.placer put)
              && Set.member (StickerPut.kind put) kinds
              && case StickerPut.object put of
                -- An object outside the game is no permanent, so only a
                -- condition naming no object admits it.
                Nothing -> onto == Filter.Type.And []
                Just oid -> maybe False (\view -> Filter.matches bearerContext view onto) (Projection.viewWithLastKnown oid gs oid)
          _ -> False

-- CR 106.12a: did an activation that produced @produced@ produce the mana this
-- condition specified?
--
-- CR 607.2d's link is resolved by reading ObjectChoices.colors off the bearer.
-- A permanent with nothing chosen narrows to nothing: a colour the engine
-- invented would be a player's choice made for them.
--
-- Exhaustive with no wildcard, so -Werror asks a new specification for an
-- answer.
producedSpecified :: GameState.GameState -> ObjectId.ObjectId -> ManaSpecification.ManaSpecification -> Set.Set ManaType.ManaType -> Bool
producedSpecified gs bearer specified produced = case specified of
  -- CR 106.12a: Parun.Engine.Cost.applyManaTriggers records the event only
  -- where the activation produced mana.
  ManaSpecification.AnyMana -> True
  ManaSpecification.ChosenColor ->
    Foldable.any (\color -> Set.member (ManaType.Colored color) produced) (Maybe.fromMaybe Set.empty (Game.currentChoice Chosen.Colors bearer gs))
  -- (data/scenarios/ultima-origin-of-oblivion/)
  ManaSpecification.OfType manaType -> Set.member manaType produced
  -- Unprinted: a mana trigger narrowed to mana a kind of source produced would
  -- read the producer's production tags, which the event does not carry, and one
  -- narrowed to no mana would never fire. The lint "no card narrows a mana
  -- trigger or an activation to mana a kind of source produced, or to none"
  -- (Parun.FilterPositionLintSpec) keeps both out of card data.
  ManaSpecification.ProducedBy _ -> False
  ManaSpecification.NoMana -> False

-- CR 120.3a / 120.4c: the damage in the group that `event`, a loss of life, is
-- the result of; empty for every other event.
damageCausing :: [LoggedEvent.LoggedEvent] -> GameEvent.GameEvent -> [GameEvent.GameEvent]
damageCausing groupEvents event = case event of
  GameEvent.LifeLost change | LifeChange.cause change == Just LifeLossCause.ByDamage -> do
    dealt@(GameEvent.DamageDealt ev) <- fmap LoggedEvent.event groupEvents
    Monad.guard (Recipient.playerOf (DamageEvent.target ev) == Just (LifeChange.player change) && Count.costsLife ev)
    pure dealt
  _ -> []

-- CR 603.2c: whether one damager's damage in an event is one occurrence of the
-- trigger, however many recipients it reached.
damageBatched :: DamageTrigger.DamageTrigger -> Bool
damageBatched watched = Set.null (DamageTrigger.recipients watched) || DamageTrigger.frequency watched == TriggerFrequency.FirstTimeEachTurn || DamageTrigger.batching watched == Batching.OneOrMore

-- CR 609.1: whether a CausedBy condition admits `cause`: under a sourceKeyword,
-- an ability of the bearer that a keyword of the family represents (CR 702.72c;
-- data/scenarios/keyword-trigger's Mistbind Clique scenarios); under a
-- sourceKind, a spell or ability of that kind (CR 112.1 / 113.3); under a
-- sourceFilter, one whose source the Filter admits as it stood when the event
-- happened (CR 113.7; the firesong-and-sunspeaker scenarios for the last two).
causeAdmitted :: Filter.Context -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> CausedBy.CausedBy condition -> Cause.Cause -> Bool
causeAdmitted context atEvent gs bearer you narrowed cause =
  PlayerRelation.holds (Game.teams gs) (CausedBy.controller narrowed) you (Cause.controller cause)
    && Foldable.all (\family -> Cause.source cause == bearer && Cause.keyword cause == Just family) (CausedBy.sourceKeyword narrowed)
    && Foldable.all (\kind -> Cause.kind cause == Just kind) (CausedBy.sourceKind narrowed)
    && Foldable.all (\f -> maybe False (\view -> Filter.matches context view f) (Projection.viewWithLastKnownAnywhere atEvent (Cause.source cause))) (CausedBy.sourceFilter narrowed)

-- CR 607.2a: `context` with the played card still in the bearer's pile it left,
-- so an IsExiledWithSource reads the card as it was in exile (the scenarios
-- named for Voltaic Visionary).
leftPile :: GameState.GameState -> ObjectId.ObjectId -> Maybe ExileLink.ExileLink -> ObjectId.ObjectId -> Filter.Context -> Filter.Context
leftPile gs bearer link arrived context = case Game.linkSeenBy bearer gs =<< link of
  Just l -> context {Filter.sourceExiled = Map.insert arrived l (Filter.sourceExiled context)}
  Nothing -> context

-- CR 603.10: the view with its source's attachments as they stood immediately
-- after the activation, none for a source the costs had already taken away.
attachedAtEvent :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> Filter.View -> Filter.View
attachedAtEvent board atEvent gs view =
  let attach source = case Filter.identity source of
        Just oid
          | Just candidate <- Map.lookup oid board -> source {Filter.attachedViews = Filter.attachedViews (Projection.sampledView board atEvent oid candidate gs)}
          | Maybe.isNothing (Game.lookupObject oid atEvent) -> source {Filter.attachedViews = []}
        _ -> source
   in view {Filter.abilitySource = fmap attach (Filter.abilitySource view)}
