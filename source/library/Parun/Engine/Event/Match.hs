{-# LANGUAGE Safe #-}

-- The sole casing on TriggerCondition (CR 603.2): does this condition match
-- this event, given the game it happened in. Pure over the condition and the
-- event; the scan that asks it for every trigger source is
-- Parun.Engine.Event.Trigger, and the funnel that raises the events is
-- Parun.Engine.Event.Core. Split out of Parun.Engine.Event.Core for size; nothing here
-- reaches the loop.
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
import qualified Parun.Types.CounterChange as CounterChange
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.CountersPlaced as CountersPlaced
import qualified Parun.Types.CrewRole as CrewRole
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
import qualified Parun.Types.Instructed as Instructed
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.KeptDrawUnrevealed as KeptDrawUnrevealed
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordFamily as KeywordFamily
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
import qualified Parun.Types.RolledNumber as RolledNumber
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.Saddling as Saddling
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.SpellWasCopied as SpellWasCopied
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.StickerPut as StickerPut
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TappedForMana as TappedForMana
import qualified Parun.Types.TappedForManaTrigger as TappedForManaTrigger
import qualified Parun.Types.TappedPermanent as TappedPermanent
import qualified Parun.Types.TappedToPay as TappedToPay
import qualified Parun.Types.TargetedSubject as TargetedSubject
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
import qualified Parun.Types.WatchedAbility as WatchedAbility
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- CR 508.3a / 608.2i: how many times this object has been declared as an attacker
-- this turn, read out of the turn-scoped event log. Only Combat.declareAttackers
-- appends the event, which keeps CR 508.4's creature put onto the battlefield
-- attacking -- one that never attacked -- out of the count.
declarationsOf :: ObjectId.ObjectId -> GameState.GameState -> Int
declarationsOf bearer gs =
  let declaredIt event = case event of
        GameEvent.AttackerDeclared (AttackerDeclared.MkAttackerDeclared oid _ _ _ _ _) -> oid == bearer
        _ -> False
   in Foldable.length (Seq.filter (declaredIt . LoggedEvent.event) (Turn.eventsThisTurn gs))

-- CR 508.3: whether `event` fires a Parun.Types.AttackTrigger. Each arity
-- matches its own event, the declaration's three appended by
-- Combat.declareAttackers alone, which is what keeps CR 508.4's creature put onto the battlefield attacking
-- out of every one (CR 508.3a's, 508.3b's and 508.3e's last sentences).
--
-- A declared attacker is read off `board`, CR 603.10's sample (admittedAt):
-- CR 508.1k has already made it attacking, so an Equipment CR 704.5n has
-- unattached since still equips it (data/scenarios's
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
            -- "For the first time each turn": the declaration being matched is
            -- already in the log, so "the first time" is "the only one so far",
            -- counted per object, so CR 400.7's new object attacks for the
            -- first time again.
            TriggerFrequency.FirstTimeEachTurn -> declarationsOf attacker gs <= 1
          -- Asked of the game the event left (CR 603.2), never re-checked as
          -- TriggeredAbility.intervening would be (CR 603.4). data/scenarios's
          -- ruby-daring-tracker-triggers-though-the-big-attacker-dies-before-the-trigger-is-put
          -- proves it.
          && maybe True (Condition.holds (Projection.viewWithLastKnownAnywhere atEvent) context atEvent bearer) (AttackerTrigger.while t)
  -- CR 508.3b's "is attacked" is once per TARGET: Event.Trigger.batchScoped
  -- collapses the declaration's group. CR 508.3e's "[a player] attacks" is
  -- once per event, each one attacking player and target. Either way only
  -- the target CR 508.1b announced answers, so a creature sent at a
  -- planeswalker leaves a trigger naming players alone silent (CR 508.3e's last
  -- sentence).
  (AttackTrigger.Attacked t, GameEvent.BecameAttacked payload) ->
    let attackerHolds = maybe True (\relation -> PlayerRelation.holds (Game.teams gs) relation you (BecameAttacked.attacker payload)) (AttackedTrigger.attacker t)
        -- A planeswalker answers through its controller (CR 508.5's reading),
        -- and only where the kinds admit one, each apart from its controller
        -- (docs/decisions/how-often-rigo-draws-for-a-player-and-their-planeswalker.md).
        attackedOf kinds whose attacked =
          Set.member (Game.attackTargetKind attacked) kinds
            && maybe False whose (Defender.playerOf Projection.viewWithLastKnownAnywhere attacked gs)
        attackedHolds = case (AttackedTrigger.attacked t, BecameAttacked.target payload) of
          (AttackedSubject.Related relation kinds, attacked) -> attackedOf kinds (PlayerRelation.holds (Game.teams gs) relation you) attacked
          (AttackedSubject.NamedBySource which kinds, attacked) -> attackedOf kinds (\player -> Set.member player (SourceContext.sourcePlayersOf Projection.viewWithLastKnownAnywhere which bearer gs)) attacked
          (AttackedSubject.Source, AttackTarget.OfPlaneswalker attacked) -> attacked == bearer
          (AttackedSubject.Source, AttackTarget.OfBattle attacked) -> attacked == bearer
          (AttackedSubject.PlayerWho condition, AttackTarget.OfPlayer attacked) -> attackedPlayerHolds context atEvent bearer condition attacked
          _ -> False
        -- The count reads only the creatures attacking this target (and for
        -- CR 508.3e only the attacking player's), so each target asks it
        -- apart (docs/decisions/whom-attumas-merfolk-attack.md).
        countHolds = case AttackedTrigger.attackers t of
          Nothing -> True
          Just count -> reachesFloor count (fmap (declaredPower gs) (Foldable.toList (Event.Binding.attackedBy board atEvent gs bearer you t payload)))
     in attackerHolds && attackedHolds && countHolds
  -- CR 508.3c / 508.3d: once per declaration, the declaring player read off the
  -- event rather than TurnRegisters.activePlayer: under the shared team turns
  -- option each player on the active team is an attacking player (CR 805.10a).
  -- A count's creatures are admittedAttackers, the set eventBindings stamps.
  -- A team's combined attack (CR 805.10b; Event.Binding.combinedDeclaration) is
  -- one occurrence, matched off its first admitted declarer's event, which
  -- Combat.declareAttackers groups with its teammates'; its count is the
  -- team's.
  -- Parun.PlanechaseSpec's "CR 805.10b City of the Daleks triggers once for
  -- the planar team's combined attack" proves the one occurrence, and
  -- data/scenarios/planechase/cr-805-10b-valor-s-reach-counts-the-team-s-two-attackers-across-both-members.json
  -- the team's count; data/scenarios/team's cr-805-10b-lightmine-field-* and
  -- cr-805-10b-argent-dais-* prove both for a trigger naming no player.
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
            -- "For the first time each turn" narrows the EVENT, so an earlier
            -- declaration that fell short of the count spends nothing
            -- (docs/decisions/what-a-short-attack-spends-of-desert-were-worms-first-time.md).
            -- The one being matched is already in the log, so "the first" is
            -- "the only one so far"; an earlier one's creatures are each read
            -- off this event's sample (admitsAttacker), their power as stamped
            -- then.
            TriggerFrequency.FirstTimeEachTurn ->
              let qualifies declared = case DeclarationTrigger.attackers t of
                    Nothing -> True
                    Just count ->
                      reachesFloor
                        count
                        (fmap stampedPower (filter (Event.Binding.admitsAttacker board atEvent gs bearer you (AttackCount.filter count) . AttackerDeclared.attacker) declared))
               in Foldable.length (filter qualifies (declarationsBy attacker gs)) <= 1
          -- As the Attacker arm's: asked of the game the event left, never re-checked
          -- (CR 603.4). data/scenarios's
          -- the-chief-warg-triggers-though-the-big-attacker-dies-before-the-trigger-is-put
          -- proves it.
          && maybe True (Condition.holds (Projection.viewWithLastKnownAnywhere atEvent) context atEvent bearer) (DeclarationTrigger.while t)
  -- CR 508.3f / 509.1h: the event alone answers it. Combat.blockers would
  -- answer for the board at scan time, and rule 509.1h's last sentence keeps
  -- an attacker whose blockers all left combat blocked. The attacker is read
  -- off `board` too: data/scenarios's
  -- cloak-of-confusion-fires-though-the-block-toll-knocks-it-off-its-host
  -- proves it. Batching is Event.Trigger.batchScoped's, never this arm's.
  (AttackTrigger.Unblocked t, GameEvent.AttackerUnblocked u) -> Event.Binding.admittedAt context board atEvent gs (AttackerUnblocked.attacker u) (UnblockedTrigger.creature t)
  _ -> False

-- CR 508.3c / 107.1b: whether declared creatures with these powers, measured,
-- reach the floor, negative powers included.
reachesFloor :: AttackCount.AttackCount -> [Integer] -> Bool
reachesFloor count powers = case AttackCount.measure count of
  AttackMeasure.Creatures -> Natural.length powers >= AttackCount.floor count
  AttackMeasure.TotalPower -> Foldable.sum powers >= toInteger (AttackCount.floor count)

-- The power AttackerDeclared stamped on this creature as it attacked (Desert
-- Were-Worm's ruling), the latest declaration's when it attacked in several
-- combat phases.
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
  -- CR 508.1b's announcement, not CR 508.5's defending player: CR 310.9d makes
  -- them different things for a battle. The attacked permanent is a different
  -- object from the bearer, so CR 608.2h's record does not stand in for it.
  AttackerTarget.Permanent f ->
    let admits attacked = maybe False (\view -> Filter.matches context view f) (Projection.viewWithLastKnown bearer gs attacked)
     in case AttackerDeclared.target d of
          AttackTarget.OfPlayer _ -> False
          AttackTarget.OfPlaneswalker attacked -> admits attacked
          AttackTarget.OfBattle attacked -> admits attacked
  -- CR 508.3a names the PLAYER, so an attacked planeswalker or battle does not
  -- count.
  AttackerTarget.PlayerWho condition -> case AttackerDeclared.target d of
    AttackTarget.OfPlayer attacked -> attackedPlayerHolds context atEvent bearer condition attacked
    AttackTarget.OfPlaneswalker _ -> False
    AttackTarget.OfBattle _ -> False

-- CR 508.3a / 508.3e: whether the attacked player is one the condition holds
-- for. Asked of the game the event left (CR 603.2), as AttackerTrigger.while
-- is, never re-checked.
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

-- CR 506.5 / 506.6 / 702.149a: this combat's declaration, each creature declared
-- as an attacker with the target CR 508.1b announced for it. Not
-- Combat.attackers, from which CR 704.5g's death after CR 508.1k has already
-- removed a co-attacker by the time triggers are put on the stack (CR 117.5);
-- data/scenarios's
-- jiang-yanggu-alone-ignores-an-attacker-whose-co-attacker-died-after-the-declaration
-- and hopeful-initiate-trains-beside-a-co-attacker-that-died-after-the-declaration
-- prove it. Count.declaredThisCombat leaves out a creature lost before CR
-- 508.1k (docs/decisions/attacks-alone-after-a-sacrificed-co-attacker.md).
declaredTargets :: GameState.GameState -> Map.Map ObjectId.ObjectId AttackTarget.AttackTarget
declaredTargets gs = Map.fromList (fmap (\d -> (AttackerDeclared.attacker d, AttackerDeclared.target d)) (Count.declaredThisCombat gs))

-- CR 509.3e on the effect road (BlockProducer.ByEffect): whether this arrival
-- is the one that answers the attacker's crossing. One effect records a
-- GameEvent.BecameBlocking per arrival, each carrying the same sets before and
-- after, so the crossing is answered on the least arrival and refused on the
-- rest. The Jarkeld scenarios in data/scenarios/combat-cost prove it for both forms.
answersEffectCrossing :: ObjectId.ObjectId -> Set.Set ObjectId.ObjectId -> Set.Set ObjectId.ObjectId -> Bool
answersEffectCrossing blocker before after = Set.lookupMin (Set.difference after before) == Just blocker

-- CR 509.3: whether `event` fires a Parun.Types.BlockTrigger. The role says
-- which creature of the block the trigger names, and the count which of rule
-- 509.3's events answers it.
--
-- Every creature is read off `board` (admittedAt), CR 603.10's sample, which is
-- rule 509.3f's "at the point" it blocked or became blocked: CR 704.5m may bury
-- an Aura between the declaration and the scan, and the Aura's trigger still
-- fires (data/scenarios's
-- super-soldier-serum-fires-though-the-block-toll-knocks-it-off-its-host and
-- venom-fires-though-the-block-toll-knocks-it-off-the-attacking-host). A
-- creature the sample does not hold is read through CR 608.2h's record.
--
-- A count's creatures come off the EVENT and never off Combat.blockers, which
-- by the time a condition is scanned holds every arrival that came after the one
-- being answered: CR 603.3 puts these triggers on the stack the next time a
-- player would receive priority, and CR 614.16 can double one token-making
-- effect into several arrivals at once.
blocks :: Filter.Context -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> BlockTrigger.BlockTrigger -> GameEvent.GameEvent -> Bool
blocks context board atEvent gs (BlockTrigger.MkBlockTrigger role creature count frame _ _) event =
  let admits = Event.Binding.admittedAt context board atEvent gs
      -- CR 509.3b / 509.3d: the count's Filter, read in the frame of `named`,
      -- the end `creature` admitted (BlockTrigger.frame).
      admitsOther named = Event.Binding.admittedAt (Event.Binding.counterpartContext context board atEvent gs frame named) board atEvent gs
      tally others = Natural.length . Set.filter (\x -> admits x others)
   in case (role, count, event) of
        -- CR 509.3a: the GROUPED event, which is that rule's "generally ...
        -- only once each combat for that creature, even if it blocks multiple
        -- creatures"; a removed creature made to block again records it again. CR
        -- 509.4's creature put onto the battlefield blocking records only a
        -- GameEvent.BecameBlocking, which is rule 509.3a's last sentence.
        (BlockRole.Blocker, BlockCount.Once, GameEvent.BlocksDeclared d) -> admits (BlocksDeclared.blocker d) creature
        -- CR 509.3e on the blocking side, off the same grouped event, so the
        -- printed "one or more" fires once for the whole declaration. Rule
        -- 509.3e's "effects that add or remove blockers" record it too:
        -- Combat.exchangeBlocks (Sorrow's Path), and the Jarkeld scenarios in
        -- data/scenarios/combat-cost are the proof.
        (BlockRole.Blocker, BlockCount.AtLeast n others, GameEvent.BlocksDeclared d) ->
          admits (BlocksDeclared.blocker d) creature && tally others (BlocksDeclared.blocked d) >= n
        -- CR 509.3b: the PAIRWISE event, "once for each attacking creature the
        -- creature with the ability blocks". Its last sentence is the producer
        -- guard: data/scenarios/combat-cost's
        -- cr-509-3b-a-creature-put-onto-the-battlefield-blocking-never-blocked
        -- reddens when it is dropped.
        (BlockRole.Blocker, BlockCount.EachCreature others, GameEvent.BecameBlocking b) ->
          BecameBlocking.producer b /= BlockProducer.PutOntoBattlefield
            && admits (BecameBlocking.blocker b) creature
            && admitsOther (BecameBlocking.blocker b) (BecameBlocking.attacker b) others
        -- CR 509.3c: Combat records one event each time an attacker goes from
        -- unblocked to blocked, so matching it once is that rule's "generally
        -- only once each combat": an attacker unblocked and blocked again (False
        -- Orders) records it twice, as Balduvian Warlord's 2006-07-15 ruling has
        -- it. Parun.TriggerSpec's two-blocker case tells it apart from a match
        -- on GameEvent.BecameBlocking.
        (BlockRole.Attacker, BlockCount.Once, GameEvent.AttackerBlocked a) -> admits (AttackerBlocked.attacker a) creature
        -- CR 509.3d: the pair read from the ATTACKING side, once per blocker.
        -- The producer is deliberately not read: rule 509.3d's fourth sentence is
        -- a form of CR 509.3 that CR 509.4's "never blocked" does not silence (CR
        -- 509.3c's arrival clause is the other), and
        -- data/scenarios/combat-cost/cr-509-3d-a-creature-put-onto-the-battlefield-blocking-it-triggers-flanking.json
        -- is the proof.
        (BlockRole.Attacker, BlockCount.EachCreature others, GameEvent.BecameBlocking b) ->
          admits (BecameBlocking.attacker b) creature && admitsOther (BecameBlocking.attacker b) (BecameBlocking.blocker b) others
        -- CR 509.3e from the attacking side: the BECOMING, which the whole
        -- declaration fires once. `>=` and never `==` is the rule's last
        -- sentence.
        (BlockRole.Attacker, BlockCount.AtLeast n others, GameEvent.AttackerBlocked a) ->
          admits (AttackerBlocked.attacker a) creature && tally others (AttackerBlocked.blockers a) >= n
        -- Rule 509.3e's "effects that add or remove blockers" on CR 509.4's road:
        -- one arrival joining an attacker that was blocked ALREADY (Flash
        -- Foliage's Saproling joining a declared blocker, Aetherplasm), which
        -- crosses the floor rather than clearing it. Removing blockers cannot
        -- reach this: the tally only falls.
        --
        -- BecameBlocking.attackerWasBlocked is "GameEvent.AttackerBlocked was not
        -- also recorded for this arrival": CR 509.3c withholds that event exactly
        -- when the field is set, so the two arms split every arrival between them
        -- and a doubled pair landing on an unblocked attacker fires once. The
        -- producer is load-bearing beside it: Combat.declareBlockers records this
        -- constructor once per declared pair under BlockProducer.Declared, which
        -- the arm above has already answered. Parun.KeywordTriggerSpec's
        -- CreatureBecomesBlockedByAtLeast group and data/scenarios/keyword-trigger/'s
        -- Saproling cases are the proof.
        (BlockRole.Attacker, BlockCount.AtLeast n others, GameEvent.BecameBlocking (BecameBlocking.MkBecameBlocking {BecameBlocking.blocker = blocker, BecameBlocking.attacker = attacker, BecameBlocking.producer = BlockProducer.PutOntoBattlefield, BecameBlocking.attackerWasBlocked = True, BecameBlocking.blockersBefore = before})) ->
          admits attacker creature && tally others before < n && tally others (Set.insert blocker before) >= n
        -- The same crossing on the effect road (Combat.switchBlockers, General
        -- Jarkeld), one simultaneous change, answered once on
        -- answersEffectCrossing's arrival. The Jarkeld scenarios in
        -- data/scenarios/combat-cost are the proof.
        (BlockRole.Attacker, BlockCount.AtLeast n others, GameEvent.BecameBlocking (BecameBlocking.MkBecameBlocking {BecameBlocking.blocker = blocker, BecameBlocking.attacker = attacker, BecameBlocking.producer = BlockProducer.ByEffect after, BecameBlocking.attackerWasBlocked = True, BecameBlocking.blockersBefore = before})) ->
          admits attacker creature && answersEffectCrossing blocker before after && tally others before < n && tally others after >= n
        _ -> False

-- CR 702.122e: how many times the bearer has become crewed this turn --
-- declarationsOf above one rule over, over GameEvent.BecameCrewed rather than
-- the attack declaration. Counted per VEHICLE, and CR 400.7 mints a new object
-- on a zone change, so a Vehicle that left and returned becomes crewed for the
-- first time again.
crewingsOf :: ObjectId.ObjectId -> GameState.GameState -> Int
crewingsOf bearer gs =
  let crewedIt event = case event of
        GameEvent.BecameCrewed ev -> Crewing.vehicle ev == bearer
        _ -> False
   in Foldable.length (Seq.filter (crewedIt . LoggedEvent.event) (Turn.eventsThisTurn gs))

-- Clarion Spirit's "your SECOND spell each turn": which of the turn's matching
-- casts this one is, counting from one.
--
-- The window is the whole event log, which is exactly "this turn" for
-- Parun.Engine.PlayerEffect.castsThisTurn's reason -- Engine.handoffTurn clears it
-- at the handoff. So the TurnScope beside the ordinal narrows which turns the
-- ability watches and never which casts are counted; on a turn the scope refuses,
-- the condition has already answered False without reaching here.
--
-- Counted over the casts the SAME condition admits, since the printed sentence
-- puts the ordinal inside the description -- so the Filter and the zone are
-- applied to each earlier cast too. And over the caster's own alone: Mangara, the
-- Diplomat's "an opponent casts THEIR second spell" counts per opponent. Each earlier one is read through
-- Count.snapshotView, the CR 608.2i snapshot its event recorded, because CR
-- 601.2a's stack incarnation is long gone for every cast but the one being
-- matched.
--
-- POSITIONAL rather than a count of the whole log (Game.castsBefore). CR 601.2i
-- files the cast before CR 603.2 checks the condition against it, so the log
-- already holds this cast -- and it may hold LATER ones too, since one CR 117.5
-- boundary can cover several casts. The turn's second cast answers 2 whatever was
-- cast after it. Nothing for a cast the log does not hold, storm's answer: it
-- has no place among the turn's casts, so no ordinal matches it.
--
-- data/scenarios/event-trigger's
-- cr-601-2i-three-copies-cast-in-one-resolution-fire-clarion-spirit-once proves
-- the walk stops there: a count of the WHOLE log would answer 3 for each.
--
-- Unprinted: a pooled atom (Filter.Shares at AnyObject's Permanents, GraveyardCards or BoundAt)
-- in a spell filter that also carries an ordinal. Each earlier cast is matched
-- against the live pools rather than its own board (CR 603.2), so
-- Parun.FilterPositionLintSpec's castTriggerCriteria admits the atom only in a
-- cast trigger with no ordinal.
castOrdinal :: Filter.Context -> Filter.Type.Filter Keyword.Type.Keyword -> Maybe Zone.Zone -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Maybe Natural.Type.Natural
castOrdinal context predicate fromZone caster spell gs =
  let counted cast =
        SpellWasCast.player cast == caster
          && maybe True (\z -> SpellWasCast.zone cast == Just z) fromZone
          && maybe False (\view -> Filter.matches context view predicate) (Count.snapshotView (Projection.viewWithLastKnownAnywhere gs) context gs (EventShape.SpellCast CastWindow.BeforeEvaluated) (GameEvent.SpellCast cast))
   in fmap ((1 +) . Natural.length . filter counted) (Game.castsBefore spell gs)

-- CR 805.4d: the players whose step this is, among those the scope names, read
-- against `own` as turnScopeAdmits reads it (Turn.scopeNames). Every active
-- player for "each player's", each active opponent for "each opponent's", `own`
-- alone for "your", and the active players any other reference names off
-- `bearer` -- one seat outside the shared team turns option, where
-- Turn.activePlayers is the active player alone.
stepPlayers :: GameState.GameState -> ObjectId.ObjectId -> TurnScope.TurnScope -> PlayerId.PlayerId -> [PlayerId.PlayerId]
stepPlayers gs bearer scope own =
  let named = Count.scopePlayers (Projection.viewWithLastKnownAnywhere gs) (Projection.sourceContext gs (Just own) bearer) gs
   in filter (Turn.scopeNames named gs scope own) (Turn.activePlayers gs)

-- CR 603.2b: is this the step the StepBegins names, at its ordinal, on a turn
-- its scope admits? The StepBegins condition's match, and a draw trigger's step.
stepBeginsAdmits :: (PlayerRef.PlayerRef -> Maybe [PlayerId.PlayerId]) -> GameState.GameState -> PlayerId.PlayerId -> StepBegins.StepBegins -> StepBegan.StepBegan -> Bool
stepBeginsAdmits scopeNamed gs you (StepBegins.MkStepBegins wanted ordinal scope) (StepBegan.MkStepBegan began active) =
  began == wanted
    && Maybe.maybe True (== stepsOfKindBegun wanted gs) ordinal
    && Turn.turnScopeAdmits scopeNamed gs scope active you

-- CR 500.1 / 121.1: the step under way in this game, and how many cards the
-- player had drawn this turn before it began; Nothing before the turn's first
-- step. Off the turn's log, whose last StepBegan is the step under way;
-- pattern binds, as Turn.stepsBegun is, so no arm falls through.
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
              GameEvent.Drew (Drew.MkDrew who _ _) <- events
              Monad.guard (who == drawer)
              pure ()
          )
   in fmap (\(i, b) -> (b, drawsIn (take i logged))) lastBegan

-- CR 603.2b: how many steps of the wanted kind have begun this turn, counting
-- the one whose beginning is being matched -- every main phase for a main
-- phase (CR 505.1b), the step itself for any other (Paradox Haze's "first
-- upkeep each turn", CR 500.9). TurnRegisters.events is cleared at the turn
-- handoff (Parun.Engine.Engine.handoffTurn), so the log is already scoped to
-- the turn, and a step CR 500.11 skipped records no beginning and so has not
-- "occurred".
--
-- Read off the log at SCAN time rather than stamped on the event, which names
-- the right step because no two steps that grant priority can begin inside one
-- unscanned window: Parun.Engine.Engine.placePendingTriggers scans at every
-- priority boundary.
--
-- Turn.stepsBegun reads the log; `isMainPhase` is exhaustive over Phase.
stepsOfKindBegun :: Phase.Phase -> GameState.GameState -> Natural.Type.Natural
stepsOfKindBegun wanted =
  let ofKind phase = if isMainPhase wanted then isMainPhase phase else phase == wanted
   in Natural.length . filter ofKind . Turn.stepsBegun

-- CR 505.1: the precombat and postcombat main phases, and no step of any other.
isMainPhase :: Phase.Phase -> Bool
isMainPhase phase = case phase of
  Phase.PrecombatMain -> True
  Phase.PostcombatMain -> True
  Phase.Beginning _ -> False
  Phase.Combat _ -> False
  Phase.Ending _ -> False

-- CR 122: the holder, count before and count after of a counter event moving
-- the trigger's kind (any kind for WhichCounters.OfAnyKind, CR 122.1) its way,
-- CR 122.6a's putter, or the remover a removal's motion asks for, read against
-- `you`; Nothing for every other event. A player holder is admitted by
-- OfAnyKind or by its own kind on the Left (CR 107.14's energy), WhichCounters
-- naming object kinds only
-- (Parun.Types.PlayerCounterKind is disjoint from them).
--
-- CR 122.6: a placement off the battlefield is not "counters put on" anything,
-- asked of the event's snapshot so a card's filter need not ask a zone of a
-- permanent the counter killed (the mikey-and-leo scenarios prove both).
countersMoved :: GameState.GameState -> PlayerId.PlayerId -> CounterTrigger.CounterTrigger -> GameEvent.GameEvent -> Maybe (Either PlayerId.PlayerId ObjectId.ObjectId, Natural.Type.Natural, Natural.Type.Natural)
countersMoved gs you counterTrigger event =
  let wanted = admitsKind (CounterTrigger.kind counterTrigger)
   in case (CounterTrigger.motion counterTrigger, event) of
        (CounterMotion.Put relation, GameEvent.CountersPut (CountersPlaced.MkCountersPlaced putter oid kind before after snapshot))
          | wanted kind && ObjectSnapshot.zone snapshot == Zone.Battlefield && PlayerRelation.holds (Game.teams gs) relation you putter -> Just (Right oid, before, after)
        (CounterMotion.Put relation, GameEvent.PlayerCountersPut (PlayerCountersPlaced.MkPlayerCountersPlaced putter pid kind before after))
          | admitsPlayerKind (CounterTrigger.kind counterTrigger) kind && PlayerRelation.holds (Game.teams gs) relation you putter -> Just (Left pid, before, after)
        (CounterMotion.Removed relation, GameEvent.CountersRemoved (CounterChange.MkCounterChange oid kind before after _ remover))
          | wanted kind && Foldable.all (\admitted -> maybe False (PlayerRelation.holds (Game.teams gs) admitted you) remover) relation -> Just (Right oid, before, after)
        _ -> Nothing

-- CR 122.1: whether a counter of this kind on an object is one the trigger
-- names; a player's kind names none.
admitsKind :: Either PlayerCounterKind.PlayerCounterKind (WhichCounters.WhichCounters Keyword.Type.Keyword) -> CounterKind.CounterKind Keyword.Type.Keyword -> Bool
admitsKind which kind = case which of
  Right (WhichCounters.OfKind named) -> kind == named
  Right WhichCounters.OfAnyKind -> True
  Left _ -> False

-- CR 122.1: whether a counter of this kind on a player is one the trigger
-- names: any kind, or that kind (CR 107.14's energy).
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

-- CR 122.6: whether this event put counters of a kind the trigger names on
-- this permanent, on the battlefield as countersMoved asks, or on this player.
-- Stalwart Successor names any kind, U.S.S. Enterprise-D, Galaxy-Class charge
-- counters.
placedOn :: Either PlayerCounterKind.PlayerCounterKind (WhichCounters.WhichCounters Keyword.Type.Keyword) -> Either PlayerId.PlayerId ObjectId.ObjectId -> GameEvent.GameEvent -> Bool
placedOn which holder event = case event of
  GameEvent.CountersPut placed -> holder == Right (CountersPlaced.object placed) && admitsKind which (CountersPlaced.kind placed) && ObjectSnapshot.zone (CountersPlaced.snapshot placed) == Zone.Battlefield
  GameEvent.PlayerCountersPut placed -> holder == Left (PlayerCountersPlaced.player placed) && admitsPlayerKind which (PlayerCountersPlaced.kind placed)
  _ -> False

-- CR 603.2: "for the first time each turn" -- the turn's first logged event
-- `admits` takes is in the matched event's group; True for none. By group,
-- never by value: two combats can deal equal damage events, which
-- raphael-tag-team-tough-adds-one-combat-though-it-connects-in-both proves.
-- With no group in hand (Event.Delayed.matchesTrigger) the event is its own
-- batch, compared by value.
firstThisTurn :: (GameEvent.GameEvent -> Bool) -> [LoggedEvent.LoggedEvent] -> GameEvent.GameEvent -> GameState.GameState -> Bool
firstThisTurn admits groupEvents event gs =
  case Foldable.find (admits . LoggedEvent.event) (Turn.eventsThisTurn gs) of
    Nothing -> True
    Just first
      | Foldable.any ((== event) . LoggedEvent.event) groupEvents -> Foldable.any ((== LoggedEvent.group first) . LoggedEvent.group) groupEvents
      | otherwise -> LoggedEvent.event first == event

-- CR 601.2c: whether the condition's road, relation, keyword and filter admit
-- this targeting, the relation read of the targeting object's controller
-- against `you`, the keyword off the event (CR 702.165a's "a backup ability"),
-- the filter off `atEvent`'s view of the targeting object, its last known
-- information once gone (CR 115.1b's "an Aura spell"). An exempting filter
-- reads the change's source the same way (Psychic Battle's "permanents named
-- Psychic Battle"), and `chosenOnly` drops a target no player chose (its "a
-- player chooses").
targetingAdmitted :: Filter.Context -> GameState.GameState -> GameState.GameState -> PlayerId.PlayerId -> BecomesTargetedTrigger.BecomesTargetedTrigger -> BecameTarget.BecameTarget -> Bool
targetingAdmitted context atEvent gs you c t =
  Set.member (BecameTarget.kind t) (BecomesTargetedTrigger.kinds c)
    && PlayerRelation.holds (Game.teams gs) (BecomesTargetedTrigger.relation c) you (BecameTarget.controller t)
    && Foldable.all (\family -> BecameTarget.keyword t == Just family) (BecomesTargetedTrigger.sourceKeyword c)
    && Foldable.all (\f -> maybe False (\view -> Filter.matches context view f) (Projection.viewWithLastKnownAnywhere atEvent (BecameTarget.source t))) (BecomesTargetedTrigger.sourceFilter c)
    && Foldable.all (\f -> not (Foldable.any (maybe False (\view -> Filter.matches context view f) . Projection.viewWithLastKnownAnywhere atEvent) (BecameTarget.changedBy t))) (BecomesTargetedTrigger.exceptChangedBy c)
    && (BecameTarget.chosen t || not (BecomesTargetedTrigger.chosenOnly c))

-- CR 601.2c: the first event this turn that made this player or object a target
-- of a spell or ability the condition admits, whichever of "any target" and
-- "target permanent" named it; Nothing for none.
firstTargetingOf :: Filter.Context -> GameState.GameState -> GameState.GameState -> PlayerId.PlayerId -> BecomesTargetedTrigger.BecomesTargetedTrigger -> Recipient.Recipient -> Maybe BecameTarget.BecameTarget
firstTargetingOf context atEvent gs you c targeted =
  Foldable.find
    (\t -> Recipient.sameReferent (BecameTarget.targeted t) targeted && targetingAdmitted context atEvent gs you c t)
    ( do
        GameEvent.BecameTarget t <- Foldable.toList (fmap LoggedEvent.event (Turn.eventsThisTurn gs))
        pure t
    )

-- CR 603.6a: a permanent entered the battlefield, an entry that may trigger
-- `you`'s abilities (`entryTriggers`), and it is the permanent the trigger
-- watches. The subject, by ActingPermanent:
--
-- - Self compares the entrant's id with the bearer's, reading nothing about it.
-- - Matching reads the entrant off `board` (Event.Binding.postEventView), CR
--   603.10's battlefield immediately after the entry, and not the live one: CR
--   704's pass may since have buried what pumped it. Parun.CardTriggerSpec's
--   "CR 603.10 a Kongming that entered as a 3/3 pays nothing" proves it. Never
--   the snapshot the Moved event carries: that is the object as it last existed
--   in the zone it LEFT, and would answer CR 603.6b backwards. An entrant the
--   sample does not hold that is gone and filed no last known information
--   matches nothing. The bearer frames the match rather than being it -- it is
--   the Filter.Context's source (so `Not IsSource` is Soul Warden's "another"),
--   and its controller is CR 109.5's "you" in "a creature you control enters".
--
-- Batching is not read here, `leaves`' reason: `batchScoped` plus
-- eventTriggers' dedup fires a Batching.OneOrMore trigger once (CR 603.2c).
enters :: Filter.Context -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> EntersTrigger.EntersTrigger -> GameEvent.GameEvent -> Bool
enters context board atEvent gs bearer you t event =
  let watched entrant = case EntersTrigger.permanent t of
        ActingPermanent.Self -> entrant == bearer
        ActingPermanent.Matching f -> maybe False (\view -> Filter.matches context view f) (Event.Binding.postEventView board atEvent gs entrant)
      admitted moved =
        not (Set.member (ZoneChange.from (Moved.change moved)) (EntersTrigger.excluding t))
          && (Moved.enteredTransformed moved || not (EntersTrigger.transformed t))
   in case event of
        GameEvent.Moved moved
          | Just zc <- Game.enteredBattlefieldChange event ->
              admitted moved && watched (ZoneChange.object zc) && entryTriggers gs you bearer zc
        _ -> False

-- CR 603.6c: a permanent left the battlefield for a destination the trigger
-- admits, and it is the permanent the trigger watches. An empty destination set
-- admits any zone and CR 603.6c's leaving-the-game form too (CR 800.4a, 730.4a);
-- a named one admits neither, since leaving the game reaches no zone. An
-- excluded destination refuses a move into it alone, so "without dying" admits
-- leaving the game. The `/= Battlefield` guard is against recordMintedArrival's
-- pseudo-move. LeavesTrigger.removal reads the keyword action Moved.removal
-- records: Destroyed admits only a destruction (CR 701.8a), never leaving the
-- game, which the Karmic Justice scenarios prove; NotSacrificed refuses a
-- sacrifice (CR 701.21a), which the Urza's Miter scenarios prove. CR 603.4
-- checks that intervening "if" again on resolution, where the move it reads
-- cannot have changed.
--
-- Matched on ZoneChange.departed, never the CR 400.7 incarnation the card
-- became: CR 603.10a makes leaves-the-battlefield abilities look back in time,
-- so every subject is asked about the permanent as it was immediately before the
-- event.
--
-- An owned destination reads CR 400.3's owner off CR 608.2h's record (a stolen
-- Enigma Sphinx is not put into "your graveyard"), and only where the relation
-- asks about a player at all.
--
-- The subject, by LeavingPermanent:
--
-- - Self compares ids and reads no characteristic, so no last known information.
-- - Matching reads its Filter off CR 608.2h's last known information
--   (viewWithLastKnown aimed at the departed id twice over, which takes the
--   last-known branch only once that id is gone). A dead permanent has no live
--   reading, and the graveyard card would answer "you control" for its OWNER
--   (CR 108.4a). A permanent that filed no last known information matches
--   nothing. A Filter comparing against other candidates (CR 608.2d,
--   Filter.amongCandidates) reads `before` instead, the board immediately
--   before the event (CR 603.10a), whose every permanent is a candidate: one
--   that left in the same event is still on it. CR 801.11 cuts the pool to the
--   range of influence of the bearer's controller first, as a target slot's
--   is. An event no board was filed before matches nothing. Either way the
--   bearer's host (Filter.IsHostOfSource) is the one it had on `before`, and
--   only if it was a creature there.
-- - Attached reads the departed host's own record of what was attached to it
--   (LastKnown.attached), filed from the pre-move board: CR 704.5m buries an
--   Aura and CR 704.5n unattaches an Equipment in the same SBA batch, so the
--   bearer no longer says what it was attached to. CR 301.5f makes an
--   Equipment's link the same as CR 303.4m makes an Aura's.
-- - Haunted compares against the id GameState.haunting files the bearer under,
--   which rule 702.55b keeps "regardless of whether or not that object is still
--   a creature", so no characteristic is read.
-- - Bound compares against the object CR 603.7c's captured environment named,
--   read out of `bindings` through Binding.objectSlots.
-- - Chosen compares against the objects the bearer's linked ability chose (CR
--   607.2d), for the acquisition the bearer's abilities have (CR 607.5), off
--   CR 608.2h's record where the bearer left beside them (CR 603.10a).
--
-- Batching is not read here: this matcher sees one event at a time, so a
-- Batching.OneOrMore trigger answers True for every member of its CR 704.3 /
-- 608.2f batch, and `batchScoped` plus eventTriggers' dedup within each
-- Parun.Types.EventGroup is what fires it once (CR 603.2c).
leaves :: Map.Map SlotName.SlotName Binding.Type.Binding -> Filter.Context -> Maybe GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> LeavesTrigger.LeavesTrigger -> GameEvent.GameEvent -> Bool
leaves bindings context before gs bearer you t event =
  let destinations = LeavesTrigger.destinations t
      -- CR 602.2: "while you're activating" -- the trigger's controller, an
      -- ability under the keyword named.
      activatedBy designator activation =
        AbilityWasActivated.player activation == you
          && Foldable.any (Keyword.designates designator) (AbilityFacts.keyword (AbilityWasActivated.facts activation))
      reaches to departed (OwnedZone.MkOwnedZone zone owner) =
        to == zone
          && (PlayerRelation.perspectiveFree owner || maybe False (PlayerRelation.holds (Game.teams gs) owner you) (Game.ownerWithLastKnown departed gs))
      -- CR 603.10a: the bearer's host as the event found it, which CR 704.5n
      -- has since unattached it from (Unscythe, Killer of Kings' "equipped
      -- creature"). CR 301.5a names only a creature on that board: a host
      -- that left in an earlier event (a new object, CR 400.7, whose old id
      -- projects nothing) or stopped being a creature is none. Its scenarios
      -- under data/scenarios prove it.
      --
      -- An Aura that says "enchanted creature" names no other host either
      -- (Vampiric Embrace).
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
        LeavingPermanent.Haunted -> Map.lookup bearer (GameState.haunting gs) == Just departed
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

-- CR 701.8a / 701.21a: whether a departure made by `removal` (Nothing for
-- none, leaving the game included) is one the trigger admits.
removalAdmitted :: RemovalIs.RemovalIs -> Maybe Removal.Removal -> Bool
removalAdmitted admits removal = case admits of
  RemovalIs.AnyRemoval -> True
  RemovalIs.Destroyed -> removal == Just Removal.Destruction
  RemovalIs.NotSacrificed -> removal /= Just Removal.Sacrifice

-- CR 400.7: a card left the zone the trigger names, for the destination it
-- names or any, from the pile it names or any, on a turn the scope admits.
-- Whose pile is read off the pile CR 608.2h recorded
-- (Event.Binding.admitsDeparture). A card exiled from exile left nothing (CR
-- 400.8, Game.leftOrigin).
--
-- ANY of Moved.departures admits, not only ZoneChange.departed: a meld's entry
-- is one event naming every card that left exile (CR 701.42a, CR 713.6).
--
-- The subject, by ActingPermanent:
--
-- - Self compares ids: by CR 113.6k the bearer IS the departing card (Oglor,
--   Devoted Assistant's grant), which only eventTriggers' look-back offers.
-- - Matching reads its Filter off CR 608.2h's last known information: the card
--   is no longer in the zone it left by the time CR 603.10 checks. A bearer
--   that did not stand through the move (standsThrough) sees it only where all
--   players could see it (Moved.seenLeaving), CR 603.10a's look-back reaching
--   such a move only then. Parun.LeavesTriggerSpec's "CR 603.10a an exiled Kithkin
--   Brinefarer" cases are the proof.
--
-- The turn comes from the GAME STATE: no characteristic of the departing card
-- says whose turn it is, and CR 109.5 with CR 603.3a fixes "you" as the
-- ability's controller.
--
-- GameEvent.LeftTheGame is CR 730.4a's crossing out of the zone the trigger
-- names, admitted only where it names no destination: leaving the game reaches
-- no zone. Parun.OutsideTheGameSpec's Spirit Mascot case proves it. A card
-- leaving with its owner is no such crossing (Game.leftItsZone).
--
-- Batching is not read here, `leaves`' reason.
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
        -- CR 731.3's departure split, whose origin is the battlefield.
        _ -> False

-- CR 603.6: a card was put into the zone the trigger names, from a zone it
-- admits, on a turn the scope admits, and -- for CR 702.55a's haunt -- as the
-- last step of its own resolution (CR 608.2n), which a countered spell (CR
-- 701.6a) and a fizzled one (CR 608.2b) escape.
--
-- Every logged move into the zone is an arrival: reordering a library puts no
-- card into one (Wan Shi Tong, All-Knowing's ruling) and logs nothing
-- (Event.alreadyIn), while a card exiled from exile is a new object (CR 400.8).
--
-- Matched on ZoneChange.object, the ARRIVING card. TWO EVENTS, which is CR
-- 713.8's own Example: the Moved event names the first card a melded
-- permanent's departure puts into the zone and a CardArrived event names each
-- card after it, so such a death fires a per-card trigger twice. A CardArrived
-- is never CR 608.2n's move, nor a move from anywhere but the battlefield.
-- The mutate scenario "CR 731.3/603.6c a merged permanent's component fires its
-- own put-into-a-graveyard trigger from either arrangement" proves it over both
-- orders.
--
-- The subject, by ActingPermanent:
--
-- - Self compares ids: the bearer is CR 400.7's new incarnation in the zone it
--   arrived in (Narcomoeba, Serra Avatar), which CR 113.6k makes the zone its
--   ability functions from.
-- - Matching reads its Filter off the arrival, CR 603.10's after-the-event
--   reading: viewWithLastKnown aimed at the arriving card twice over, for the
--   card that has left again by the CR 117.5 boundary. Not the departed object:
--   a merged permanent is one departure and one arrival per component (CR
--   731.3), and CR 731.2d makes it a token whenever its topmost component is
--   one. Parun.LeavesTriggerSpec's "CR 731.3 a merged token put into a library"
--   case is the proof. The bearer frames the match: it is the Filter.Context's
--   source, and its controller is CR 109.5's "you".
--
-- Whether a Matching trigger sees a move its bearer did not stand through is
-- CR 603.10a's question, `putIntoZoneLooksBack`. A bearer that stood through
-- the move (standsThrough) sees it whether or not anyone could. One that looks
-- back sees a move all players could see (Moved.seenLeaving), its bearer's own
-- departure included. One that does not never sees its bearer's own departure from the
-- battlefield: by CR 603.10's first sentence the bearer is not among the
-- objects that exist immediately after the event, though eventTriggers offers
-- it its own move, and `Not IsSource` (Planar Void's "another") cannot exclude
-- it, CR 400.7 having minted the arrival a fresh id. A `delayed` ability sees
-- both, its bearer being only its source (CR 603.7e): scenario
-- cr-603-7e-duskmantle-guildmages-life-loss-counts-the-guildmage-itself proves
-- the second.
--
-- "For the first time each turn" narrows the EVENT (Parun.Types.TriggerFrequency):
-- the turn's first arrival in the zones and of the card the trigger names,
-- whether or not the bearer was there to see it. Scenario
-- crawling-sensation-makes-no-insect-when-a-land-card-hit-the-graveyard-before-it-entered
-- proves it.
--
-- Batching is not read here, `leaves`' reason.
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
          && entryTriggers gs you bearer zc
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

-- CR 603.10 / 113.6: did the bearer stand through the event -- on the board
-- immediately after it, or in another zone of `atEvent`, the game filed after
-- it? Whether its ability functions in that zone is the gather's question
-- (Event.Trigger.functionsIn), which offers no bearer from a zone it doesn't.
-- data/scenarios/planechase/the-dark-barony-sees-a-discarded-nonblack-card.json
-- proves the command zone, and
-- data/scenarios/nihilith-loses-a-time-counter-for-each-card-an-opponent-discards-or-mills.json
-- exile.
--
-- CR 603.7e: a `delayed` ability only has the bearer for its source, so it
-- sees the event wherever that is.
-- data/scenarios/cr-603-7e-duskmantle-guildmages-life-loss-outlives-the-guildmage.json
-- proves it.
standsThrough :: Bool -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> ObjectId.ObjectId -> Bool
standsThrough delayed board atEvent bearer = delayed || Map.member bearer board || Foldable.any (/= Zone.Battlefield) (Game.zoneOf bearer atEvent)

-- CR 603.10a's third and fourth families for a card leaving a zone: a card
-- leaving a graveyard, or one put into a hand or library (CR 400.2's hidden
-- zones). Parun.LeavesTriggerSpec's "CR 603.10a an exiled Kithkin Brinefarer
-- looks back" cases are the proof of the second.
leavesZoneLooksBack :: LeavesZoneTrigger.LeavesZoneTrigger -> Bool
leavesZoneLooksBack t = LeavesZoneTrigger.from t == Zone.Graveyard || maybe False Game.isHiddenZone (LeavesZoneTrigger.to t)

-- CR 603.10a's fourth family, "put into a hand or library" (CR 400.2's hidden
-- zones), and its first: CR 603.6c makes "put into [a zone] from the
-- battlefield" a leaves-the-battlefield ability (Ketramose, the New Dawn's
-- "from graveyards and/or the battlefield"). Parun.LeavesTriggerSpec's "CR
-- 603.10a an exiled Seeker looks back at" cases are the proof of the first.
putIntoZoneLooksBack :: PutIntoZoneTrigger.PutIntoZoneTrigger -> Bool
putIntoZoneLooksBack t = Game.isHiddenZone (PutIntoZoneTrigger.to t) || Set.member Zone.Battlefield (PutIntoZoneTrigger.from t)

-- CR 120.3: was this damage dealt to a player `related` admits, or, with
-- `orTheirPlaneswalkers`, to a planeswalker such a player controls (CR 120.3c)?
-- The planeswalker is judged through `board` as damageBy's Filter is: the
-- damage that empties it of loyalty buries it (CR 704.5i) before the log is
-- scanned, and it was a planeswalker that player controlled when it was dealt.
dealtToRelated :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> (PlayerId.PlayerId -> Bool) -> Bool -> Recipient.Recipient -> Bool
dealtToRelated board atEvent gs related orTheirPlaneswalkers target
  | Just pid <- Recipient.playerOf target = related pid
  | orTheirPlaneswalkers,
    Just oid <- Recipient.objectOf target =
      let theirPlaneswalker view = Set.member CardType.Planeswalker (Filter.cardTypes view) && maybe False related (Filter.controller view)
       in maybe False theirPlaneswalker (Event.Binding.postEventView board atEvent gs oid)
  | otherwise = False

-- CR 603.6a / 613.11: may this zone change trigger `you`'s abilities of
-- `bearer`, or is it a move onto the battlefield that an effect applying to
-- them (Hushwing Gryff) silences? Every arm a move onto the battlefield can
-- satisfy asks: the CR 603.6a arm, the departure-side LeavesZone, since the
-- entry and the departure are one event
-- (docs/decisions/a-silenced-entry-silences-its-departure.md), and PutIntoZone.
-- Any other move answers True, and an event riding the entry (a lore counter,
-- an attachment) is not asked
-- (docs/decisions/an-entrys-own-triggers-are-the-zone-changes.md).
-- PutIntoZone's gate is a regression fence: no card in data/cards names the
-- battlefield as its destination (grep, 2026-10-28).
--
-- Asked of the game filed immediately after the entry
-- (Snapshots.boardAfterEvent), so a silencer that entered beside the entrant,
-- or is the entrant, counts. The live game answers for an entry none is filed
-- for. That the filed board is read rather than the live one is a regression
-- fence: the suite stays green under the live read, since no scenario has a
-- silencer leave between the entry and the scan.
entryTriggers :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> ZoneChange.ZoneChange -> Bool
entryTriggers gs you bearer zc =
  ZoneChange.to zc /= Zone.Battlefield
    || not (PlayerEffect.silencesEntry you (ZoneChange.object zc) bearer (atEntry gs (ZoneChange.object zc)))

-- CR 700.4 / 603.10a / 613.11: may this zone change trigger `you`'s
-- abilities of `bearer`, or is it a permanent dying that an effect applying to them in
-- `effects` (Hushbringer) silences? The permanent is read off `before`, the
-- game filed immediately before the death (Snapshots.boardBeforeEvent), as it
-- last existed on the battlefield. Every arm a death can satisfy asks: `leaves`,
-- LeavesZone and PutIntoZone, CausedBy through them; a sacrifice is its own
-- event (PermanentSacrificed) and is not asked (Hushbringer's rulings). A
-- look-back ability passes `before` as `effects` too, so a silencer dying beside
-- the permanent, or being it, counts. Any other move, or a death with no board
-- filed before it, answers True. LeavesZone's gate and PutIntoZone's look-back
-- one are regression fences: no card in data/cards watches a graveyard arrival
-- from the battlefield through either (grep, 2026-11-14).
deathTriggers :: Maybe GameState.GameState -> Maybe GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> ZoneChange.ZoneChange -> Bool
deathTriggers effects before you bearer zc =
  ZoneChange.from zc /= Zone.Battlefield
    || ZoneChange.to zc /= Zone.Graveyard
    || case (effects, before) of
      (Just silencers, Just board) -> not (PlayerEffect.silencesDeath you (ZoneChange.departed zc) bearer silencers board)
      _ -> True

-- CR 603.2d: how many additional times an ability of `you`'s that this zone
-- change caused `bearer` to trigger triggers -- none unless it is a move onto
-- the battlefield (Yarok, the Desecrated), with the scope `entryTriggers` has,
-- or a move off it (`additionalLeavingTriggers`).
--
-- An entry is read off the same filed game as `entryTriggers`, so a Yarok
-- entering beside the entrant, or being it, counts (its ruling), and so is the
-- bearer.
additionalMoveTriggers :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> EventGroup.EventGroup -> Bool -> ZoneChange.ZoneChange -> Natural.Type.Natural
additionalMoveTriggers gs you bearer group looksBack zc
  | ZoneChange.to zc == Zone.Battlefield =
      let atIt = atEntry gs (ZoneChange.object zc)
       in PlayerEffect.additionalMoveTriggers TriggeringMove.Entering you [ZoneChange.object zc] (bearer, atIt) atIt atIt
  | ZoneChange.from zc == Zone.Battlefield = additionalLeavingTriggers gs you bearer group looksBack (ZoneChange.departed zc) (Game.dies zc)
  | otherwise = 0

-- CR 603.2d: how many additional times an ability of `you`'s that `departed`
-- leaving the battlefield (CR 603.6c: a move to another zone or leaving the
-- game with its owner) caused `bearer` to trigger triggers (Gandalf the
-- White), plus, when `dies` (CR 700.4), those its dying adds (Teysa Karlov),
-- each effect counted under its own move, with the scope `deathTriggers` has.
--
-- Read off the board before it (Snapshots.boardBeforeEvent), the departing
-- permanent as it last existed and the doubler too, so a Teysa or a Gandalf
-- leaving beside it, or being it, counts (their rulings), whether or not the
-- ability looks back. Its bearer is read off the board the ability reads
-- (`additionalTriggers`' choice), the first holding it; a departure with no
-- board filed before it counts none. Whether the bearer is a permanent (CR
-- 110.1) or an emblem (CR 114.4) is the effect's (EntriesTrigger.bearers).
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
-- the event of `group`, for a bearer that was a permanent (CR 110.1) or a spell
-- (CR 112.1, Echoes of Eternity) then: a card in a graveyard or an emblem has no
-- such abilities. Read off the board the
-- ability itself reads: CR 603.10's after the event (Snapshots.boardAfterEvent),
-- or for `looksBack` the board before it (Snapshots.boardBeforeEvent; CR
-- 603.10a, 603.10b, 603.10c, 603.10d, 603.10f; CR 603.2d's count is taken in that
-- look-back: Teysa Karlov's and Drivnod's rulings count a doubler that left in the
-- event, whether the ability's permanent stays or leaves). A look-back ability's event with
-- no such board left the battlefield as it was: CR 701.6a's countering and CR
-- 701.31's planeswalking move no permanent, so the after board answers.
additionalTriggers :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> TriggeredAbility.TriggeredAbility card ability -> EventGroup.EventGroup -> Bool -> Natural.Type.Natural
additionalTriggers gs you bearer ability group looksBack = maybe 0 (PlayerEffect.additionalTriggers you bearer ability) (bearerBoard gs bearer group looksBack)

-- CR 613.11 / 101.2: may `ability`, `you`'s triggered ability of `bearer`,
-- trigger on the event of `group`, or does an effect silence it whatever its
-- event (Nowhere to Run's "ward abilities of those creatures don't trigger")?
-- Read off `additionalTriggers`' board, so the silencer must stand on it; a
-- bearer that was no permanent or spell then answers True.
bearerTriggers :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> TriggeredAbility.TriggeredAbility card ability -> EventGroup.EventGroup -> Bool -> Bool
bearerTriggers gs you bearer ability group looksBack = maybe True (not . PlayerEffect.silencesTriggers you bearer ability) (bearerBoard gs bearer group looksBack)

-- CR 603.2d / 508.3: how many additional times an ability of `you`'s that
-- `causers` attacking caused `bearer` to trigger triggers (Windcrag Siege), one
-- per effect admitting any of them (Parun.Engine.Event.Binding.attackCausers
-- names them, so none for an ability no creature attacking caused). The
-- bearer and the effects are read off `additionalTriggers`' board, the
-- attackers off the board after the declaration.
additionalAttackTriggers :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> EventGroup.EventGroup -> Bool -> Set.Set ObjectId.ObjectId -> Natural.Type.Natural
additionalAttackTriggers gs you bearer group looksBack causers = case bearerBoard gs bearer group looksBack of
  Just board | not (Set.null causers) -> PlayerEffect.additionalMoveTriggers TriggeringMove.Attacking you (Set.toList causers) (bearer, board) board (gameAfter group gs)
  _ -> 0

-- CR 603.2d: how many additional times an ability of `you`'s that `event`
-- caused `bearer` to trigger triggers, for an event of `you` gaining life (CR
-- 119.9, Dr. Beverly Crusher) or casting or copying a spell (CR 601.2i, 707.10,
-- Veyran, Voice of Duality), or of any player drawing a card (CR 121.1, Krang,
-- the All-Powerful) or turning a permanent face up (CR 708.8, Panoptic
-- Projektor), or of a permanent dealing combat damage to a player (CR 510.2,
-- Felix Five-Boots) or being dealt damage (CR 120.3, Wayta, Trainer Prodigy), one
-- per effect admitting it; none for any other event,
-- another player's gain, cast or copy included. A crime (CR 700.13), an expend
-- (CR 700.14) or a dilemma (CR 700.17) is the cast making it
-- (docs/decisions/a-crime-or-an-expend-is-the-cast-making-it.md); a card put
-- into a hand from a library is the draw when it was drawn (CR 121.1), read off
-- the live turn's tally (Turn.drawsThisTurn), which the draw writes after the
-- move. A card revealed as it is drawn is no draw
-- (docs/decisions/a-reveal-as-you-draw-is-not-the-draw.md), and a counter put on
-- a permanent as it is turned face up is no turning
-- (docs/decisions/an-entrys-own-triggers-are-the-zone-changes.md). The bearer and
-- the effects are read off `additionalTriggers`' board, the spell or the
-- permanent off the board after the event, where the spell is on the stack, the
-- permanent face up and the damager or the damaged not yet put anywhere by a state-based action.
-- What the damage results in is no damage: a life gained by lifelink (CR 120.3f)
-- is an event of its own (Felix's ruling of 2024-04-12, Wayta's of 2023-11-10).
additionalPlayerTriggers :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> EventGroup.EventGroup -> Bool -> GameEvent.GameEvent -> Natural.Type.Natural
additionalPlayerTriggers gs you bearer group looksBack event =
  let yours player = player == Just you
      made = case event of
        GameEvent.LifeGained change -> Just (yours (Just (LifeChange.player change)), TriggeringMove.GainingLife, [])
        GameEvent.SpellCast cast -> Just (yours (Just (SpellWasCast.player cast)), TriggeringMove.CastingOrCopying, [SpellWasCast.spell cast])
        GameEvent.SpellCopied copied -> Just (yours (Just (SpellWasCopied.player copied)), TriggeringMove.CastingOrCopying, [SpellWasCopied.copy copied])
        GameEvent.CommittedCrime crime -> Just (yours (Just (CommittedCrime.player crime)), TriggeringMove.CastingOrCopying, [CommittedCrime.object crime])
        -- Keyed on the spell's controller: an assisting player's expend is not
        -- their cast (CR 702.132a). data/scenarios's
        -- veyran-voice-of-duality-doubles-no-expend-made-helping-another-player-s-sorcery
        -- proves it.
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
        _ -> Nothing
   in case (made, bearerBoard gs bearer group looksBack) of
        (Just (True, move, subjects), Just board) -> PlayerEffect.additionalMoveTriggers move you subjects (bearer, board) board (gameAfter group gs)
        _ -> 0

-- The board `bearer`'s ability on the event of `group` reads, while the bearer
-- is a permanent or a spell on it (`additionalTriggers`); which of the two an
-- effect admits is its own filter's to say.
bearerBoard :: GameState.GameState -> ObjectId.ObjectId -> EventGroup.EventGroup -> Bool -> Maybe GameState.GameState
bearerBoard gs bearer group looksBack =
  let after = gameAfter group gs
      before = if looksBack then Maybe.maybeToList (Map.lookup group (Snapshots.boardBeforeEvent (GameState.snapshots gs))) else []
      stands board = Set.member bearer (GameState.battlefield board) || Foldable.elem bearer (Game.allStacks board)
   in Foldable.find stands (before <> [after])

-- The game filed immediately after `entrant` entered the battlefield, or the
-- live game for an entry none is filed for.
atEntry :: GameState.GameState -> ObjectId.ObjectId -> GameState.GameState
atEntry gs entrant = maybe gs (\x -> gameAfter x gs) (Game.entryGroup entrant gs)

-- The game Event.Trigger.fileBoards filed immediately after the events of
-- `group` (Snapshots.boardAfterEvent), or `live` for a group none is filed for
-- yet.
gameAfter :: EventGroup.EventGroup -> GameState.GameState -> GameState.GameState
gameAfter group live = Map.findWithDefault live group (Snapshots.boardAfterEvent (GameState.snapshots live))

-- CR 603.2: can any trigger condition read this event? The one exhaustive answer
-- about events in trigger matching: a new GameEvent constructor stops the build
-- here and nowhere else, since the arms of matchesTriggerGiven fall through on
-- events they don't read. True promises that an arm reads it; False skips every
-- arm, so an arm added for a False event never fires until this changes.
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
  GameEvent.Crewed {} -> True
  GameEvent.BecameCrewed {} -> True
  GameEvent.Saddled {} -> True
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
  GameEvent.DieResultSettled {} -> True
  GameEvent.RolledToVisit {} -> True
  GameEvent.PlanarDieRolled {} -> True
  GameEvent.TurnedUpOffDeck {} -> True
  GameEvent.ChaosEnsued {} -> True
  GameEvent.DaytimeChanged {} -> True
  GameEvent.GameBegan -> True
  GameEvent.ClassLevelSet {} -> True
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
  GameEvent.PermanentActed {} -> True
  GameEvent.PlayerActed {} -> True
  GameEvent.CountedAct {} -> True
  GameEvent.StickerPut {} -> True

-- The same question against a slot environment, for the conditions whose subject
-- is an object named EARLIER rather than the bearer or a class of objects
-- (a Bound TriggerCondition.ControlChanges, and Leaves of LeavingPermanent.Bound).
-- Projection.controllerOf's `-Given` shape: the plain name above defaults the extra
-- argument, so a caller with nothing to say says nothing.
--
-- An empty map is not a special case -- it simply names no slot, so the arms
-- that read a slot find none and answer False.
--
-- `board` is CR 603.10's first sentence: the battlefield immediately after the
-- event (Event.Trigger.battlefieldAt), for an arm that must not read the live one.
-- `group` is the event's: the whole game filed after it (`gameAfter`) is
-- `atEvent`, for a trigger condition's "while" (CR 603.2), since CR 704.3's
-- state-based actions run between the event and the gather, so the live game is
-- too late; the one filed before it (Snapshots.boardBeforeEvent) is a
-- look-back's (CR 603.10a). The group's logged events are the whole CR 608.2f
-- batch, for an arm that totals over it.
matchesTriggerGiven :: Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe SourceChoices.SourceChoices -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> EventGroup.EventGroup -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> Bool
matchesTriggerGiven bindings frozen board group gs =
  let groupEvents = filter ((== group) . LoggedEvent.group) (Foldable.toList (Turn.runningLog gs))
   in matchesAt bindings frozen board (gameAfter group gs) (Map.lookup group (Snapshots.boardBeforeEvent (GameState.snapshots gs))) groupEvents gs

-- matchesTriggerGiven with the two filed games and the group's events in hand,
-- which an arm asking it again of an inner condition passes on.
matchesAt :: Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe SourceChoices.SourceChoices -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> Maybe GameState.GameState -> [LoggedEvent.LoggedEvent] -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> Bool
matchesAt bindings frozen board atEvent beforeEvent groupEvents gs bearer you cond event =
  anyTriggerReads event && armMatches bindings frozen board atEvent beforeEvent groupEvents gs bearer you cond event

-- The context a condition's filters are read in, framed off the game `g`: the
-- bearer, its choices (`frozen` for a delayed ability's) and the slots
-- `bindings` holds.
conditionContext :: Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe SourceChoices.SourceChoices -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> Filter.Context
conditionContext bindings frozen g bearer you = Projection.framedByBindings g bindings (maybe (Projection.framedBy bearer g) (\choices -> Projection.framedWith choices bearer g) frozen (Filter.contextIn g (Just you) (Just bearer)))

-- CR 603.2: the targets of the spell cast or copied that one of these filters
-- matches, read off the game the event left as the SpellCast arm below reads
-- them.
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

-- The arm for this condition, which reads the event it watches and falls through
-- on the rest. Past anyTriggerReads, so only matchesAt calls it.
armMatches :: Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe SourceChoices.SourceChoices -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> Maybe GameState.GameState -> [LoggedEvent.LoggedEvent] -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> Bool
armMatches bindings frozen board atEvent beforeEvent groupEvents gs bearer you cond event =
  let -- CR 603.7c: a delayed ability's filters read the objects its creating
      -- effect named, The Ruinous Powers' "a spell [cast] this way". `bindings`
      -- is empty for every other trigger, so their slot atoms stay vacuous.
      --
      -- The bearer's mana value too (CR 202.3, Projection.sourceContext), for a
      -- condition comparing against "this card"
      -- (Filter.Measures' OfSource operand): live for a bearer in a graveyard,
      -- and its last known information for one the event itself removed, CR
      -- 603.10a's look back. Parun.ZoneTriggerSpec's "CR 113.6m a Kami of
      -- Mourning grant returns the card when a greater creature dies" proves it.
      --
      -- A delayed ability's choices are `frozen`, the source's as it was created
      -- (DelayedTrigger.choices); every other trigger reads the source's live.
      bearerContext = contextOn gs
      -- bearerContext framed off another game, `atEvent` for an arm whose pools
      -- (Filter.Context.battlefieldViews, graveyardViews) CR 603.2 reads as the
      -- event happened.
      contextOn g = conditionContext bindings frozen g bearer you
      -- CR 102.1: the seats a TurnScope.PlayersTurn names, read from the bearer.
      scopeNamed = namedIn bearerContext
      namedIn context = Count.scopePlayers (Projection.viewWithLastKnownAnywhere gs) context gs
      -- bearerContext with CR 120.1's source of the damage in Binding.combatDamager.
      damagerContext ev = bearerContext {Filter.slotObjects = Map.insert Binding.combatDamager (Set.singleton (DamageEvent.source ev)) (Filter.slotObjects bearerContext)}
      -- bearerContext with CR 602.2a's activator in Binding.triggerPlayer: "an
      -- artifact THEY control" (Avalanche of Sector 7).
      activatorContext pid = bearerContext {Filter.slotPlayers = Map.insert Binding.triggerPlayer (Set.singleton pid) (Filter.slotPlayers bearerContext)}
      -- bearerContext with CR 122.6a's putter in Binding.putter: "a creature
      -- THEY control" (Bold Plagiarist).
      putterContext = maybe bearerContext (\pid -> bearerContext {Filter.slotPlayers = Map.insert Binding.putter (Set.singleton pid) (Filter.slotPlayers bearerContext)})
      admitsTurn scope = Turn.duringRunningTurn scopeNamed gs Nothing scope you
      -- "An opponent WHO CONTROLS ...": asked of the event's player in the game
      -- the event left (CR 603.2) and never re-checked, as attackerTargetHolds
      -- asks AttackerTarget.PlayerWho.
      eventPlayerHolds playerWho pid = maybe True (Condition.holds (Projection.viewWithLastKnownAnywhere atEvent) (contextOn atEvent) atEvent bearer . Condition.forCandidate pid) playerWho
      -- A damage condition's watched permanent, the damage's source or recipient:
      -- the bearer by id, or a permanent the Filter admits. The Filter reads it
      -- through `board`, CR 603.10's battlefield immediately after the damage:
      -- data/scenarios/event-trigger's "The Raven's Warning sees Venser's Sliver
      -- fly as it hit" proves it, and damage that kills Spirit Link's
      -- host also buries the Aura (CR 704.5m) before the log is scanned, and the
      -- link has to be read as it stood. A spell source is on no such board and is
      -- read from its last known information (CR 608.2h), Chandra's Phoenix's "red
      -- instant or sorcery spell".
      -- CR 113.7a / 608.2h: a source gone before its ability dealt the damage is
      -- judged in the zone it last existed in, so "a creature you control" still
      -- admits it. Scenario hooded-blightfang-destroys-for-noncombat-damage-from-a-pinger-gone-in-response.
      --
      -- `seen` finishes the view: a damage SOURCE aims at its deal-time targets
      -- (Filter.withDealtTargets), so Imodane, the Pyrohammer's "spell ... that
      -- targets only a single creature" reads a spell that has left the stack.
      -- Scenario imodane-the-pyrohammer-burns-opponents-only-for-damage-to-the-spells-single-target.
      damageBy seen watched oid = case watched of
        ActingPermanent.Self -> oid == bearer
        ActingPermanent.Matching f -> maybe False (\view -> Filter.matches bearerContext (seen (Count.lastZoned gs oid view)) f) (Event.Binding.postEventView board atEvent gs oid)
      -- The kind and recipients a DealsDamage trigger admits.
      dealtTo watched ev =
        Foldable.all (== DamageEvent.kind ev) (DamageTrigger.kind watched)
          && (Set.null (DamageTrigger.recipients watched) || Foldable.any (damagedIs ev) (DamageTrigger.recipients watched))
      -- CR 603.2: "deals 4 or more damage", "deals exactly 1 damage" is part of the
      -- trigger event, so an AnyOf's other conditions cannot answer for it
      -- (Sahir, Visitor in Darkness). A batch the recipients leave whole is
      -- summed per damager (CR 603.2c):
      -- data/scenarios/spinneret-and-spiderling-exiles-for-4-damage-not-3-and-grows-attacking-with-two-spiders.json
      -- proves it. Any other amount is each recipient's own, one event each since
      -- Replacement.oneEventPerRecipient has joined what landed on one:
      -- data/scenarios/ghyrson-starn-answers-each-recipient-goblin-chainwhirler-deals-1.json.
      -- Matoc, Lavamancer's is asked once of all of them (`perRecipient`). It prints
      -- an "if", but one about damage already dealt, which CR 608.2a's re-check
      -- would answer alike:
      -- data/scenarios/matoc-lavamancer-exiles-once-for-each-source-dealing-exactly-2.json.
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
      -- CR 120.1: is the damage's recipient one this DamageRecipient admits? A
      -- permanent's qualifier reads it as damageBy reads the source, off CR
      -- 603.10's sample, so a recipient the damage killed still answers. Scenario
      -- acidic-dagger-triggers-for-a-non-wall-creature-the-damage-killed.
      -- The qualifier reads the damage dealt TO IT at Binding.eventAmount, so
      -- Taii Wakeen's "equal to that creature's toughness" compares the two,
      -- the toughness being the one the damage met (Count.withDealtToughness).
      -- Scenarios taii-wakeen-draws-for-damage-equal-to-toughness-not-less-or-more
      -- and taii-wakeen-compares-wither-damage-with-the-toughness-before-its-counters.
      --
      -- IsTarget in the qualifier asks whether the SOURCE aimed at it as it dealt
      -- the damage (DamageEvent.dealtByTargets), Imodane, the Pyrohammer's "deals
      -- damage to that creature", whatever spell or ability caused it; the same
      -- scenario proves it, and
      -- imodane-the-pyrohammer-triggers-for-its-spell-dealing-damage-a-trigger-caused
      -- the trigger-caused case.
      damagedIs ev recipient =
        let amount = DamageEvent.amount ev; target = DamageEvent.target ev
         in case recipient of
              -- A relation is read off the damaged player alone, never through
              -- Players.table's roster. Any other reference reads the creating
              -- effect's slots (CR 603.7), Great Train Heist's "that player". Scenario
              -- cr-603-7-great-train-heist-makes-treasure-only-for-damage-to-the-target-opponent.
              -- The damager's slot is this event's own, CR 108.3's "its owner".
              -- Scenario the-beast-deathless-prince-untaps-and-draws-only-for-damage-to-the-damagers-owner.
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
        -- CR 603.2b: this step began, on a turn the scope admits, and -- for a card
        -- that counts its occurrences, "your second main phase" (CR 505.1b) or
        -- "first upkeep each turn" -- at its ordinal.
        TriggerCondition.StepBegins step -> case event of
          GameEvent.StepBegan began -> stepBeginsAdmits scopeNamed gs you step began
          _ -> False
        -- CR 603.8: a state trigger is not an event trigger. It never matches an entry
        -- in the log; stateTriggers below is its whole story.
        TriggerCondition.StateIs _ -> False
        -- CR 603.2 / 120.1: the watched permanent or spell dealt damage of the kind to
        -- a recipient the trigger admits, any recipient where it names none. Firing
        -- once per damage event and damager for that reading is `batchScoped`,
        -- `batchPartition` and eventTriggers' dedup, never this arm.
        --
        -- A player recipient's relation is read off the RECIPIENT against CR 109.5's
        -- `you`, the bearer's controller even when the damager is another permanent
        -- (Curiosity's ruling). It is not redundant with the attack: CR 614.9's
        -- redirection replaces the event's recipient and nothing else, so Harm's Way
        -- can turn an attacker's combat damage onto its own controller.
        -- data/scenarios/flip's "CR 603.2 Harm's Way sends Akki's combat damage to alice,
        -- and Akki does not flip" proves the relation, and data/scenarios/event-trigger's
        -- "Teysa ignores combat damage dealt to another player" a bystander's.
        --
        -- A permanent recipient's card types are the ones stamped on the event as
        -- the damage was dealt (DamageEvent.recipientCardTypes), since state-based
        -- actions may have moved it by now (CR 603.10). Scenario
        -- psychic-frog-draws-for-a-creature-planeswalker-its-combat-damage-killed.
        TriggerCondition.DealsDamage watched -> case event of
          GameEvent.DamageDealt ev ->
            damageBy (Filter.withDealtTargets (Count.viewOfRecipient (Event.Binding.postEventView board atEvent gs) gs) ev) (DamageTrigger.actor watched) (DamageEvent.source ev)
              && dealtTo watched ev
              && dealtAmount watched ev
              -- "For the first time each turn" (Stensia) narrows the EVENT
              -- (Parun.Types.TriggerFrequency;
              -- docs/decisions/what-a-short-attack-spends-of-desert-were-worms-first-time.md):
              -- this source's first damage this turn the trigger admits is in
              -- this event's group, which batchScoped makes one occurrence. An
              -- id names one object (CR 400.7); an earlier event is judged by
              -- the actor's filter as its source was when it dealt the damage
              -- (Filter.dealtByView). Scenarios
              -- stensia-grows-a-planeswalker-whose-ping-came-before-it-was-a-creature
              -- and stensia-grows-a-double-striker-once-after-it-bit-a-creature
              -- prove it.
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
        -- CR 120.3: the watched permanent was DEALT damage -- enrage's event, and
        -- Death Pits of Rath's. DealsDamage's arm with the check moved from the
        -- event's SOURCE to its RECIPIENT.
        --
        -- The KIND conjunct is DealsDamage's: Nothing for Ripjaw
        -- Raptor's unqualified phrase, which a Prodigal Sorcerer's ping fires exactly
        -- as combat damage does; Just Combat for Wall of Essence's CR 510.2 damage.
        --
        -- Recipient.objectOf, not a ToCreature test: CR 120.3's recipient may be any
        -- permanent (a planeswalker, a battle), and the ActingPermanent decides the
        -- match either way. Nothing is dealt damage while the id is a player's, which
        -- is what the Nothing arm falls through on.
        --
        -- With `excess`, only an event carrying some of CR 120.10's excess, which
        -- Damage.settleExcess stamped on the batch.
        --
        -- "For the first time each turn" (Hercules, Olympian Hero) narrows the
        -- EVENT as DealsDamage's does, over this recipient's damage whether or
        -- not the ability was there for it. Scenario
        -- hercules-olympian-hero-grows-only-for-the-first-damage-each-turn.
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
                  -- "Is dealt 3 or more damage": the permanent's whole share of the
                  -- event, from however many sources (CR 603.2c). Scenario
                  -- innocent-bystander-investigates-for-3-damage-not-2-and-sums-two-blockers.
                  && (atLeast == 0 || Foldable.sum together >= atLeast)
                  && case frequency of
                    TriggerFrequency.EveryTime -> True
                    TriggerFrequency.FirstTimeEachTurn -> firstThisTurn first groupEvents event atEvent
          _ -> False
        -- CR 120.3: a player the scope admits, read against the bearer (PlayerLosesGame's
        -- reading), was DEALT damage of the kind and from
        -- the source asked for (Game.damageCounts) -- the arm above with the recipient a player rather
        -- than the bearer. CR 120.2b's noncombat damage is every damage event that is
        -- not CR 510.2's, which DamageEvent.kind already records.
        --
        -- With orTheirPlaneswalkers, CR 120.3c's planeswalker recipient too
        -- (dealtToRelated); on the turns the scope names (CR 102.1).
        --
        -- The players are read off `atEvent` (CR 603.10): a bearer the same
        -- damage kills (CR 704.3) still names them, as
        -- data/scenarios/damage/cr-113-7a-sower-of-discord-that-dies-to-the-same-damage-still-triggers.json
        -- proves.
        TriggerCondition.PlayerIsDealtDamage watched -> case event of
          GameEvent.DamageDealt ev ->
            let dealt = PlayerIsDealtDamage.dealt watched
             in admitsTurn (PlayerIsDealtDamage.scope watched)
                  && Game.damageCounts (DealtDamage.kind dealt) (DealtDamage.by dealt) ev
                  && dealtToRelated board atEvent gs (\pid -> PlayerEffect.inScopeWithin (Just bearer) (Just you) pid you atEvent (DealtDamage.recipient dealt)) (PlayerIsDealtDamage.orTheirPlaneswalkers watched) (DamageEvent.target ev)
          _ -> False
        -- CR 726.2: a creature dealt combat damage to the crown's holder, who is "you" --
        -- the ability's controller (Event.Trigger.inherentTriggers). The damager is
        -- read off the event's sample, for combatDamagerOn's reason.
        TriggerCondition.CreatureDealtCombatDamageToMonarch _ -> case event of
          GameEvent.DamageDealt _ -> Maybe.isJust (Event.Binding.combatDamagerOn board you event)
          _ -> False
        -- CR 727.2, the same reading one rule over, the holder being "you". Firing
        -- once per damagers' controller is `batchScoped` and `batchPartition`, never
        -- this arm.
        TriggerCondition.CreaturesDealtCombatDamageToInitiative -> case event of
          GameEvent.DamageDealt _ -> Maybe.isJust (Event.Binding.combatDamagerOn board you event)
          _ -> False
        -- CR 727.2's third ability is controlled by the player who TOOK the
        -- initiative, so the taker is "you".
        TriggerCondition.PlayerTookInitiative -> case event of
          GameEvent.TookInitiative taker -> taker == you
          _ -> False
        -- CR 603.12: a reflexive matches no log entry at all. Its trigger event
        -- happened during the resolution that CREATED it, which CR 603.12's own
        -- exception makes a question about the entry's existence rather than about the
        -- log -- so Event.delayedPending fires it with no event and this answers False
        -- for every one, StateIs' posture.
        TriggerCondition.Reflexive -> False
        -- CR 702.94a: the bearer IS the card that was revealed, and the reveal was
        -- miracle's own. A Self Cycled discard's shape one rule over, cause and all
        -- -- and for the same reason: the same card shown by an ordinary reveal
        -- reaches the same log through the same funnel and must fire nothing. That is rule 702.94a's "THIS
        -- WAY", and CR 603.11 is what makes the two halves one ability.
        --
        -- The Ordinary arm is a REGRESSION FENCE rather than proven behaviour, and so
        -- is `revealedInHand`'s: the pool's ordinary hand reveals -- an activation cost
        -- paid from a hidden zone, and CR 614.1c's as-enters reveal (Rustic Clachan) --
        -- are on cards that carry no miracle, so no board tells the two readings apart
        -- and neither gate can be broken on its own while the other stands. Written
        -- because the rule says it.
        --
        -- The id in the event is the incarnation that reached the hand, which is the
        -- object the hand source offers as the bearer -- no CR 400.7 step separates
        -- them, since CR 701.20b moves nothing.
        --
        -- The FIRST-DRAW gate is NOT re-asked here. Rule 702.94a states it on the
        -- static half, so it decides whether the reveal happens at all
        -- (Event.offerMiracleReveal); a reveal that happened cannot have been the wrong
        -- draw, and re-reading TurnRegisters.drawsThisTurn at the scan would ask about the
        -- board one CR 117.5 boundary later.
        TriggerCondition.SelfRevealedForMiracle -> case event of
          GameEvent.Revealed (Revealed.MkRevealed _ oid (RevealCause.ForMiracle _) _) -> oid == bearer
          GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.Ordinary _) -> False
          GameEvent.Revealed (Revealed.MkRevealed _ _ (RevealCause.AsDrawnUnder _) _) -> False
          GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.LeavingFaceDown _) -> False
          GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.LeavingFaceDownComponent _) -> False
          GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.FaceDownSpell _) -> False
          -- CR 702.94a: a miracle card is revealed, never merely looked at.
          GameEvent.Looked {} -> False
          _ -> False
        -- CR 607.2h: the reveal was the BEARER's own draw-time reveal, so another
        -- object's (a second Rowen's) and an ordinary reveal of the same card fire
        -- nothing; at the timing the condition states, if any (CR 121.8); and the
        -- card matches the printed quality, read off the hand it was revealed in (CR
        -- 701.20b moves nothing).
        TriggerCondition.RevealedThisWay (RevealedThisWay.MkRevealedThisWay f wanted) -> case event of
          GameEvent.Revealed (Revealed.MkRevealed _ card (RevealCause.AsDrawnUnder (DrawnUnder.MkDrawnUnder under timing)) _) ->
            under == bearer
              && maybe True (== timing) wanted
              && maybe False (\view -> Filter.matches bearerContext view f) (Projection.viewWithLastKnown card gs card)
          -- CR 121.8: a card kept face down and paid away unrevealed had no
          -- characteristics as it was drawn. Only a condition stating OnceCast reads
          -- it (Sea of Sand's draw trigger); one stating no timing reads a reveal
          -- (Rowen), and none happened.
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
        -- CR 701.9a: a card was discarded, narrowed by the way (Game.discardAdmits).
        -- A cycle is one Discarded event, so CR 702.29d's "only once" holds by
        -- construction (TriggerSpec's "CR 702.29d cycling a card fires the discard
        -- trigger exactly once"); an ordinary discard of a card with cycling reaches
        -- the same funnel and fires no Cycled trigger.
        --
        -- Self compares the bearer with the CR 400.7 incarnation the event carries,
        -- which is the object the graveyard or exile scan, or
        -- `discardedCard`, offers. Discarder relates
        -- the discarding player to CR 109.5's "you" (CR 603.3a) through
        -- PlayerRelation.holds (an opponent is CR 102.3's player not on your team),
        -- leaves the bearer out (Megrim watches someone else's hand), and reads the
        -- Filter off the card with last known information once it has moved on, or
        -- matches no Filter asking a characteristic where the card has none (CR
        -- 701.9c, Count.answersOf). Batching is `batchScoped`'s, never this arm's.
        --
        -- "For the first time each turn" narrows the EVENT (Parun.Types.TriggerFrequency),
        -- as DealsDamage's does: the turn's first discard the rest of the trigger
        -- admits is in this event's group, read off the log whether or not the bearer
        -- was there to see it. Scenarios
        -- valiant-rescuer-counts-a-cycle-made-before-it-entered-as-the-first and
        -- rielle-the-everwise-draws-as-many-for-the-first-discard-each-turn-only prove it.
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
        -- CR 701.17a: a card the trigger admits was among those milled at once.
        -- Batching is `batchScoped`'s and `eventOccurrences`', never this arm's.
        TriggerCondition.Mills t -> case event of
          GameEvent.Milled milled -> not (Seq.null (Event.Binding.admittedMilled gs bearer you t milled))
          _ -> False
        -- CR 121.1: a card was DRAWN, by a player the scope admits, and it was that
        -- player's `nth` draw of the turn. The ordinal comes off the event, which
        -- Event.drawCard stamped from TurnRegisters.drawsThisTurn as the draw happened;
        -- CR 109.5 fixes "you" as the ability's controller (CR 603.3a), and an
        -- opponent is every other player for the reason a Discarder discard gives.
        --
        -- The bearer names a drawer only through the scope (Psychic Possession's
        -- "enchanted opponent", CR 303.4b, as PlayerIsDealtDamage reads Grievous
        -- Wound's); the card drawn is nothing to do with it.
        --
        -- Equality on the ordinal, which is what makes "your second card" fire once in
        -- a turn with five draws; no ordinal fires on every draw, one event per card
        -- (CR 121.2).
        --
        -- A `within` step counts from that step's beginning instead (CR 500.1), read
        -- off the game the event left (`atEvent`): the step under way then is the
        -- log's last StepBegan, and the draws before it are subtracted from the
        -- turn's ordinal. Wiretapping's draw step therefore still fires after an
        -- upkeep draw (CR 504.1), which data/scenarios/event-trigger's
        -- cr-504-1-wiretapping-fires-on-the-draw-step-s-first-draw-after-an-upkeep-draw
        -- proves.
        --
        -- `exceptFirstInDrawStep` drops the drawer's own CR 504.1 draw, read off
        -- the event as Parun.Engine.Replacement's DrawR arm reads its proposal
        -- (docs/decisions/which-draw-is-the-first-one-drawn-in-a-draw-step.md).
        TriggerCondition.PlayerDrawsNthCard (PlayerDrawsNthCard.MkPlayerDrawsNthCard drawers nth within exceptTurnBased playerWho) -> case event of
          GameEvent.Drew (Drew.MkDrew drawer ordinal turnBased) ->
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
          _ -> False
        -- CR 726.1: a player BECAME the monarch. Matched against the event the
        -- crowning records, so every route through CR 726.1's "an effect instructs a
        -- player to become the monarch" fires it alike: Effect.BecomeMonarch records
        -- this event whichever MonarchTarget named the player, which covers an entry
        -- trigger's crown, a targeted crown and CR 726.2's stolen crown.
        --
        -- CR 726.4's departure reassignment records the same event, so the crown
        -- moving because the monarch left is matched alike. TriggerSpec's "CR 726.4 a
        -- departure crowns alice, and that crowning fires her edict" proves it.
        --
        -- The event carries exactly one player, which is CR 726.3 ("Only one player can
        -- be the monarch at a time") rather than a simplification -- so the relation is
        -- the whole comparison and there is no filter to apply. The bearer is NOT part
        -- of the match: Custodi Lich watches a designation, not itself.
        TriggerCondition.PlayerBecomesMonarch relation -> case event of
          GameEvent.BecameMonarch (Crowned.MkCrowned Crown.Monarch crowned) -> PlayerRelation.holds (Game.teams gs) relation you crowned
          _ -> False
        -- CR 508.3, as a function of Parun.Types.AttackTrigger's arity and fields:
        -- attacks.
        TriggerCondition.Attacks t -> attacks bearerContext board atEvent groupEvents gs bearer you t event
        -- CR 509.3, as a function of Parun.Types.BlockTrigger's fields: blocks. Its
        -- condition is asked of the game the event left (CR 603.2), never re-checked
        -- as TriggeredAbility.intervening would be (CR 603.4). data/scenarios's
        -- burning-sun-cavalry-blocks-beside-a-non-dinosaur-without-triggering and
        -- burning-sun-cavalry-pumps-though-its-dinosaur-dies-before-the-trigger-resolves
        -- prove it.
        TriggerCondition.Blocks t ->
          blocks bearerContext board atEvent gs t event
            && maybe True (Condition.holds (Projection.viewWithLastKnownAnywhere atEvent) bearerContext atEvent bearer) (BlockTrigger.while t)
        TriggerCondition.Leaves t -> leaves bindings bearerContext beforeEvent gs bearer you t event
        TriggerCondition.LeavesZone t -> leavesZone (Maybe.isJust frozen) beforeEvent board atEvent gs bearer you (admitsTurn . LeavesZoneTrigger.scope) t event
        TriggerCondition.PutIntoZone t -> putIntoZone (Maybe.isJust frozen) bearerContext board atEvent beforeEvent groupEvents gs bearer you (admitsTurn . PutIntoZoneTrigger.scope) t event
        -- CR 603.2c's batch reading of DealsDamage's damage to a player (Pia Nalaar,
        -- Chief Mechanic's "whenever ONE OR MORE artifact creatures you control deal
        -- combat damage to a player"), delegated because which
        -- damage events this condition admits is the singular arm's answer, filter,
        -- kind and recipient alike (Norn's Decree's "deal combat damage to YOU",
        -- Zurgo and Ojutai's "to a player or battle"),
        -- and firing once for the CR 510.2 step is `batchScoped` below plus
        -- eventTriggers' dedup, never this arm. Its `while` (Tamiyo, Upriser
        -- Crowned's "while you're the monarch") is asked of the game the damage
        -- left (CR 603.2), never re-checked as TriggeredAbility.intervening would be
        -- (CR 603.4). data/scenarios's
        -- tamiyo-upriser-crowned-stuns-though-the-monarchy-changes-hands-with-the-trigger-on-the-stack
        -- and tamiyo-upriser-crowned-ignores-combat-damage-while-another-player-is-monarch
        -- prove it.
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
                      DamageTrigger.batching = Batching.EachOccurrence
                    }
              )
              event
        -- CR 701.26a's tap, once per permanent: the bearer by id (City of Brass), or
        -- a permanent the Filter admits, judged off CR 603.10's board just after the
        -- event (Thoughtleech). Betrayal's "enchanted creature" is
        -- `Matching (HasAttached IsSource)`: the tapped host is still standing, so
        -- Projection.sampledView reads the attachment link off the sample rather than
        -- through last known information, where Leaves' Attached has to look
        -- back because the SBA batch that kills the host takes the link away (CR
        -- 704.5m).
        --
        -- CR 701.26b's untap is the same arm in the other direction: the bearer
        -- itself (Oreskos Sun Guide) or any permanent the Filter admits (Mesmeric
        -- Orb), each permanent CR 502.3 untaps its own event.
        --
        -- CR 603.2e's exclusions are discharged where the event is MINTED, in
        -- Parun.Engine.Event's `tap` and `untap` and Parun.Engine.Engine.untapAll,
        -- rather than here: a
        -- permanent that entered tapped or untapped never transitioned, and rules
        -- 701.26a and 701.26b make a repeat tap or untap no event at all. So this arm
        -- asks only whose transition it was, and in what state. The batching is not
        -- asked here: firing once for a OneOrMore batch is `batchScoped` plus
        -- eventTriggers' dedup.
        TriggerCondition.BecomesTapState watched ->
          let watches oid = case BecomesTapState.actor watched of
                ActingPermanent.Self -> oid == bearer
                ActingPermanent.Matching f -> case Map.lookup oid board of
                  Nothing -> False
                  Just candidate -> Filter.matches bearerContext (Projection.sampledView board atEvent oid candidate gs) f
              -- The Ninth Doctor's "during your untap step", asked of the game the
              -- transition left and never re-checked, as SpellCast's `while` is.
              -- Engine.untapAll's events are filed in the untap step, so that game
              -- stands in it though they are scanned in the upkeep (CR 502.4).
              -- data/scenarios's the-ninth-doctor pair proves it.
              holdsThen = maybe True (Condition.holds (Projection.viewWithLastKnownAnywhere atEvent) bearerContext atEvent bearer) (BecomesTapState.while watched)
              -- Hylda of the Icy Crown's "whenever you tap": the event's tapper
              -- against CR 109.5's `you`. Parun.Codec.BecomesTapState admits a tapper
              -- only beside a tap paying no cost, so the other arms never read it.
              tappedBy pid = maybe True (\relation -> PlayerRelation.holds (Game.teams gs) relation you pid) (BecomesTapState.tapper watched)
              -- Verity Circle's "if it isn't being declared as an attacker": the
              -- event's cause, so a creature declared earlier and tapped later by an
              -- effect still fires it (its ruling). Asked again on resolution (CR
              -- 603.4), the clause holds: no declaration is under way then.
              causedBy tapCause = maybe True (== tapCause) (BecomesTapState.cause watched)
           in holdsThen && case event of
                -- CR 601.2h: a paying keyword narrows the tap to TappedToPay's for
                -- that keyword (Agent Maria Hill), and one paying none reads only
                -- BecameTapped, which the same tap also wrote -- so a TappedToPay
                -- naming no keyword matches nothing here.
                GameEvent.BecameTapped tapped -> BecomesTapState.status watched == TapState.Tapped && Maybe.isNothing (BecomesTapState.paying watched) && tappedBy (BecameTapped.tapper tapped) && causedBy (BecameTapped.cause tapped) && watches (BecameTapped.permanent tapped)
                GameEvent.TappedToPay paid -> BecomesTapState.status watched == TapState.Tapped && Maybe.isJust (TappedToPay.keyword paid) && BecomesTapState.paying watched == TappedToPay.keyword paid && watches (TappedToPay.permanent paid)
                GameEvent.BecameUntapped untapped -> BecomesTapState.status watched == TapState.Untapped && watches untapped
                -- CR 106.12a's event is a DIFFERENT one, and stated rather than folded
                -- into the arm above: a mana activation writes both, and matching this
                -- one here would fire Betrayal twice off one tap.
                GameEvent.TappedForMana _ -> False
                _ -> False
        -- CR 106.12a: a permanent was tapped for mana. An Attached subject reads it off
        -- the attachment link, the bearer's host by id (Wild Growth); a Matching one is
        -- a BYSTANDER: Autumn Willow, Harmony's "whenever you tap a land creature for
        -- mana". Every part of the printed sentence is compared, the
        -- PermanentSacrificed arm's posture -- the tapping player against CR 109.5's
        -- `you`, the permanent against the Filter, and the mana produced against that
        -- rule's "of a specified type" (producedSpecified) -- and a wording that
        -- narrows none of them spells itself out as AnyPlayer over the trivial Filter
        -- with ManaSpecification.AnyMana.
        --
        -- The TAPPING player is the event's own, the mana ability's controller (CR
        -- 113.8), not the permanent's: Piracy lets a player tap lands they don't
        -- control. Parun.ScenarioSpec's "CR 106.12a alice taps bob's Dryad Arbor
        -- under Piracy" proves both seats.
        --
        -- Both off `board` (CR 603.10), since the rest of the cost the mana pays (CR
        -- 601.2h) may move the permanent, the bearer or what changes them before the
        -- gather: data/scenarios's c-a-m-p-triggers-though pair and
        -- scald-burns-for-a-land-that-was-an-island-only-until-its-cast-sacrificed-stormtide-leviathan
        -- prove it. A permanent its own mana ability's cost sacrificed is not on
        -- `board`: a Matching subject reads its last known information, and an
        -- Attached one is attached to nothing by then (CR 701.3d), as
        -- wild-growth-adds-nothing-for-crystal-vein-sacrificed-for-its-own-mana
        -- proves.
        -- CR 605.1b's first alternative read off the bearer's own mana ability:
        -- Tyvar the Bellicose's "whenever a mana ability of this creature
        -- resolves". Self-scoped, so the whole match is an id comparison -- CR
        -- 605.3b and CR 605.4a leave the ability no object, and
        -- Parun.Engine.Cost.tapForManaWith and
        -- Parun.Engine.Resolve.Effect.performTriggeredManaAbility record the
        -- permanent that stood in for it.
        --
        -- NO projection read beside it, where a Matching TappedForMana arm below
        -- takes one: the condition carries no Filter and no relation, so there is
        -- nothing to ask a view about.
        TriggerCondition.SelfManaAbilityResolves -> case event of
          GameEvent.ManaAbilityResolved resolved -> ManaAbilityResolved.permanent resolved == bearer
          _ -> False
        TriggerCondition.TappedForMana (TappedForManaTrigger.MkTappedForManaTrigger subject relation specified) -> case event of
          GameEvent.TappedForMana tapped
            | PlayerRelation.holds (Game.teams gs) relation you (TappedForMana.player tapped) && producedSpecified gs bearer specified (TappedForMana.mana tapped) ->
                case subject of
                  TappedPermanent.Attached -> maybe False (Set.member bearer . BattlefieldCandidate.attached) (Map.lookup (TappedForMana.permanent tapped) board)
                  TappedPermanent.Matching f -> maybe False (\view -> Filter.matches bearerContext view f) (Event.Binding.postEventView board atEvent gs (TappedForMana.permanent tapped))
            | otherwise -> False
          _ -> False
        -- CR 605.1b's "mana being added to a player's mana pool", read by a
        -- bystander: Caged Sun's "whenever a land's ability causes you to add one or
        -- more mana of the chosen color". The TappedForMana arm's posture --
        -- the adding player against `you` under the relation, the ability's source
        -- against the Filter, the added mana against the specification -- except
        -- that the player is the event's own recipient rather than a controller read
        -- off the board: CR 106.4 names whose pool the mana went to.
        TriggerCondition.AbilityAddsMana (AbilityAddsMana.MkAbilityAddsMana relation f specified) -> case event of
          GameEvent.ManaAdded added
            | PlayerRelation.holds (Game.teams gs) relation you (ManaAdded.player added) && producedSpecified gs bearer specified (ManaAdded.mana added) ->
                maybe False (\view -> Filter.matches bearerContext view f) (Event.Binding.postEventView board atEvent gs (ManaAdded.source added))
            | otherwise -> False
          _ -> False
        -- CR 701.6a: a spell or ability of the payload's kind was countered, by a
        -- spell or ability whose controller the relation admits. The countering
        -- source's controller comes from the event, captured as the counter happened,
        -- and CR 109.5/603.3a fix "you" as the ability's controller.
        --
        -- The kind is read off which event arm was written: rule 701.6a cancels a
        -- spell and an ability by different means, so Baral, Chief of Compliance's
        -- "counters a spell" is silent for a countered ability and Synthetic Echo
        -- Silencer's "an ability is countered" for a countered spell.
        --
        -- The bearer is NOT part of the match -- the Discarder discard's posture rather than
        -- any Self- condition's -- since the bearer is a permanent and the countering is
        -- done by a spell somewhere else.
        --
        -- Neither "can't be countered" gate needs a clause here -- CR 113.6g's on the
        -- spell, CR 613.11's on a permanent's static ability: a spell that can't be
        -- countered is not countered at all (CR 101.2), so `counter` records nothing
        -- and there is no event for this arm to see.
        --
        -- CR 603.10e: the countered spell's caster comes from the event too, as the
        -- spell left the stack. A spell CR 608.2b removes is not countered (Multani's
        -- Presence's ruling) and records no event. data/scenarios/multanis-presence
        -- proves both.
        TriggerCondition.Countered trigger -> Maybe.isJust (Count.countering (Game.teams gs) (Just you) trigger event)
        -- CR 615.13: a prevention effect was applied and prevented some damage, and the
        -- damage it prevented was addressed to a player the relation admits. CR 109.5 /
        -- 603.3a fix "you" as the ability's controller, exactly as a Discarder discard and
        -- Countered do.
        --
        -- The bearer is NOT part of the match: Selfless Squire is a creature watching
        -- damage addressed to its controller, and CR 615.13 says nothing about which
        -- object the ability is on.
        --
        -- ONE fire per recorded event, and the record is already grouped per prevention
        -- effect per batch (Replacement.groupPreventions), which is where CR 615.13's
        -- "one or more simultaneous damage events" is honoured. Nothing here has to
        -- count.
        --
        -- Damage prevented to a PERMANENT is silence rather than a miss: the printed
        -- sentence says "to you", and the recipients the event carries are what
        -- distinguishes the two. One record can hold BOTH, a shield covering a player
        -- and their permanents being one application (Divine Deflection), so the match
        -- is over the map's player entries rather than over a single recipient.
        --
        -- ABOVE 0, which is CR 615.12's case one recipient at a time: an application
        -- that was inert against the damage aimed at this player prevented none of it,
        -- however much of the same batch it stopped elsewhere, and rule 615.13 fires
        -- only where some was prevented.
        TriggerCondition.DamageToPlayerPrevented relation -> case event of
          GameEvent.DamagePrevented prevented ->
            let admits (recipient, amount) =
                  amount > 0 && case recipient of
                    Recipient.ToPlayer pid -> PlayerRelation.holds (Game.teams gs) relation you pid
                    Recipient.ToCreature _ -> False
                    Recipient.ToPlaneswalker _ -> False
                    Recipient.ToBattle _ -> False
                    Recipient.ToObject _ -> False
                    -- Unreachable: CR 406.4's pile is a candidate at CR 601.2c and
                    -- never something damage is dealt to.
                    Recipient.ToPile _ -> False
             in Foldable.any (Foldable.any admits . Map.toList) (DamagePrevented.amounts prevented)
          _ -> False
        -- CR 615.13's other reading: the damage was prevented THIS WAY -- by a
        -- prevention effect the BEARER's own card prints (Phyrexian Vindicator).
        -- Replacement.printedBy is that question, and it plus the Filter below is the
        -- whole of the match: rule 615.13 says nothing about whom the damage was
        -- addressed to, and neither does either printed sentence.
        --
        -- The identity, never the recipient: the Vindicator's shield covers only
        -- itself, so a recipient test would be a second name for a fact the identity
        -- already settles -- and one prevention effect of another object covering the
        -- SAME recipient is exactly the case this arm has to answer False for.
        --
        -- The Filter is over CR 120.1's SOURCES of the damage that did not happen --
        -- Samite Ministration's "damage from a black or red source" -- and fires ONCE
        -- if it admits any of them (Event.Binding.admittedPreventedSources), one
        -- application being one CR 615.13 trigger however many sources it covered.
        -- The bearer contributes only CR 109.5's "you" and the Filter.Context's
        -- source, as in the DealsDamage arm above. viewWithLastKnown:
        -- CR 608.2h's record is what still answers "was it a creature" for a source
        -- gone by now. Proved by judgment-of-alexander-fires-for-a-sacrificed-creature.
        --
        -- Filter.IsSource is meaningless in THIS position where it is meaningful
        -- there: the context's source is the bearer, and the bearer is the object whose
        -- prevention effect applied, never the object that would have dealt the damage.
        TriggerCondition.SelfPreventsDamage f -> case event of
          GameEvent.DamagePrevented prevented ->
            Replacement.printedBy (DamagePrevented.by prevented) == Just bearer
              && not (Map.null (Event.Binding.admittedPreventedSources bearerContext gs f prevented))
          _ -> False
        -- CR 701.19a / 603.7: "when it regenerates this way", a regeneration by
        -- the shield the delayed ability's own resolution (`frozen`) created: of
        -- two activations' shields, the one applied fires its own ability and
        -- not the other's. Proved by
        -- skeleton-scavengers-gets-one-counter-when-one-of-two-shields-is-used.
        TriggerCondition.SelfRegenerates -> case event of
          GameEvent.Regenerated regenerated -> case frozen >>= SourceChoices.resolution of
            Just resolution -> Regenerated.resolution regenerated == Just resolution
            Nothing -> False
          _ -> False
        -- CR 119.3 / 119.9: a player the relation admits gained or lost life, on a
        -- turn the scope admits. The changing player comes off the event, and CR 109.5
        -- / 603.3a fix "you" as the ability's controller; the bearer is not part of the
        -- match. The relation is read as of the event (CR 603.2), so an opponent the
        -- loss knocked out of the game still counts (Parun.SpeedSpec's "CR 603.2 an
        -- opponent the loss knocked out still raises your speed").
        --
        -- No zero check: CR 119.9's "no life gain event" is enforced where each event
        -- is recorded, so a logged change is more than 0. A gain and a loss are
        -- different events (one lifelink hit records both), never a signed change.
        -- The first-time reading is stamped on the event as it happened
        -- (Event.lifeChanged). Batching is not read here: batchScoped and
        -- eventTriggers' dedup are what separate "a player" from "one or more".
        --
        -- An exact amount is this event's: Damage.lifeLostBy records one loss
        -- per player per damage batch, which is Ob Nixilis, Captive Kingpin's
        -- ruling (2023-05-12) totalling combat damage, so three 1/1s are a loss
        -- of 3. A loss Tainted Remedy makes of a lifelink gain is an event of
        -- its own
        -- (docs/decisions/whether-a-lifelink-gains-replacement-loss-joins-the-damages-loss.md).
        -- A batch trigger matches when any admitted player's loss is the amount
        -- (docs/decisions/one-opponent-losing-exactly-the-amount-is-enough.md).
        --
        -- A cause is the loss's own (Event.lifeLost): Font of Agonies' "whenever you
        -- pay life" is CR 119.4's ByPayment, which a damage or an effect's loss
        -- does not carry.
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
        -- CR 603.2 / 122.6: counters of the kind moved the trigger's way on the
        -- holder. The bearer by id, or a permanent the Filter admits, read off the
        -- event's own board sample (CR 603.10), so a later instruction that animates
        -- or steals it changes nothing and the CR 704.5f victim a -1/-1 counter made
        -- still matches; the bearer frames that match as the Filter.Context's source.
        -- data/scenarios/trigger's Crawling Barrens and Press into Service scenarios
        -- prove it.
        -- A player holder is admitted only by the holder's relation, read against
        -- `you` (All Will Be One's "a permanent or player").
        --
        -- No "one or more" conjunct: each counter record exists only where its count
        -- changed, and settleCounters records one per settled placement. How many
        -- triggers one match makes is the grouping's, read by
        -- Parun.Engine.Event.Trigger's `batchScoped` and `eventOccurrences`, never
        -- by this matcher (CR 603.2c).
        --
        -- A threshold crosses the way the counters moved. Going on it is CR 715.2b's
        -- "was less than N and became at least N", `n <= after` rather than equality
        -- because one placement can cross several chapters; read ahead (CR 702.155a)
        -- narrows it to equality on the turn the Saga entered, through
        -- Saga.chapterTriggers, which gates on Keyword.ReadAhead and so is inert for
        -- every other permanent. A removal crosses nothing going up, so a Saga whose
        -- lore counters were taken off and put back fires its chapters again. Coming
        -- off it is CR 310.12b's last counter at N = 0. The projection is lazy and
        -- asked after `after == n`, so it is forced only where the readings differ,
        -- and reads the game the placement left (CR 603.10): proved by
        -- data/scenarios/trigger/cr-603-10-a-saga-humility-strips-still-skipped-its-read-ahead-chapters.json.
        TriggerCondition.CountersChange counterTrigger -> case countersMoved gs you counterTrigger event of
          Nothing -> False
          Just (holder, before, after) ->
            ( case (CounterTrigger.holder counterTrigger, holder) of
                (CounterHolder.Self, _) -> holder == Right bearer
                (CounterHolder.Permanent f _, Right oid) -> maybe False (\view -> Filter.matches (putterContext (Event.Binding.counterPutter event)) view f) (Event.Binding.postEventView board atEvent gs oid)
                (CounterHolder.Permanent _ players, Left pid) -> maybe False (\relation -> PlayerRelation.holds (Game.teams gs) relation you pid) players
            )
              && case (CounterTrigger.motion counterTrigger, CounterTrigger.threshold counterTrigger, holder) of
                (_, Nothing, _) -> True
                (CounterMotion.Put _, Just n, Right oid) -> Saga.chapterTriggers (Saga.readAheadRestricted (Projection.project oid atEvent) gs oid) before after n
                (CounterMotion.Put _, Just n, Left _) -> before < n && n <= after
                (CounterMotion.Removed _, Just n, _) -> after <= n && n < before
              -- "If it's the first time counters have been put on that creature this
              -- turn" (CR 603.4) asks about the triggering event, so it reads the same
              -- on resolution and is matched here, as "for the first time each turn"
              -- in a trigger event is (CR 603.2): the holder's first placement of
              -- the trigger's kind in the log is in the matched event's group. An id
              -- names one object (CR 400.7), and a later placement, the bonus counter
              -- included, is never the first.
              && case CounterTrigger.frequency counterTrigger of
                TriggerFrequency.EveryTime -> True
                TriggerFrequency.FirstTimeEachTurn ->
                  firstThisTurn (placedOn (CounterTrigger.kind counterTrigger) holder) groupEvents event gs
              -- CR 102.1: Brotherhood Scribe's "during your turn".
              && admitsTurn (CounterTrigger.scope counterTrigger)
        -- CR 717.2a: the BEARER's class level crossed N going up. "When this Class
        -- becomes level N" is printed inside the level-N section, so CR 717.2a's static
        -- half is what grants it, and CR 603.10 is what lets it see its own arrival:
        -- "becomes level N" is not on that rule's exhaustive look-back list, so the
        -- abilities checked are the ones existing immediately AFTER the level changed.
        --
        -- `before < n` is what stops a later bar re-firing an earlier section's
        -- trigger: a Class going from level 2 to level 3 crosses 3 and nothing else.
        --
        -- `n <= after` rather than `n == after`, CountersChange's reading of the
        -- same shape: one write can cross several thresholds, so a Class set straight
        -- from level 1 to level 3 fires both sections' triggers. No level bar can do
        -- that (CR 717.2a's "only if this Class is level N-1"), which is why the two
        -- readings coincide for every printing in `data/cards/` -- Effect.SetClassLevel
        -- is an opcode, not a bar, and this is the reading the rule states.
        --
        -- Saga.crossed says the same sentence for lore counters and is deliberately not
        -- reused: it is over Naturals, and its haddock ties it to CR 715.2b and to the
        -- agreement CR 704.5s's state-based action needs with it. A class level is a
        -- ClassLevel and has no state-based action to agree with.
        TriggerCondition.SelfBecomesClassLevel n -> case event of
          GameEvent.ClassLevelSet (ClassLevelChange.MkClassLevelChange oid before after) -> oid == bearer && before < n && n <= after
          _ -> False
        -- CR 601.2i's "any abilities that trigger when a spell is cast": a spell the
        -- Filter admits became cast. The bearer frames the match rather than being it,
        -- as for a Matching Enters -- it is the Filter.Context's source, and its
        -- controller is the perspective CR 109.5 gives "you" in "whenever YOU CAST an
        -- instant or sorcery spell".
        --
        -- The CASTER comes from the event and is handed to the view as the spell's
        -- controller, which is what makes Filter.HeldBy Holder.Controller You answer the printed
        -- "you". Not read off the object: Event.changeZone stamps Object.enteredUnder
        -- only for a battlefield entry, so a stack object falls back to its OWNER
        -- (Projection.defaultControllerOf) -- the same player for every cast in the
        -- pool today, and the wrong one the moment a card lets somebody cast a card
        -- they do not own. CR 601.2a settles it the other way: the player casting the
        -- spell is its controller.
        --
        -- The spell is read LIVE off the stack rather than from a snapshot, which is
        -- what separates this arm from Leaves'. CR 601.2i's trigger event is
        -- the spell BECOMING cast, and CR 601.2a leaves it on the stack "until it
        -- resolves, it's countered, or a rule or effect moves it elsewhere" -- none of
        -- which can have happened before the scan, since the cast is the last thing
        -- Cast.castSpell does. So no CR 608.2h fallback is reachable, and the `Nothing`
        -- below is the id naming nothing at all, about which no Filter can honestly
        -- answer.
        --
        -- The TurnScope is the second half, and it comes from the GAME STATE rather
        -- than from the event: GameEvent.SpellCast records the caster and the spell,
        -- never the turn, and CR 601.2i's trigger is checked in the same settle the
        -- cast happened in -- so the active player standing now is the one the cast
        -- happened under. Read against `you`, CR 109.5's controller of the ability (CR
        -- 603.3a), exactly as the StepBegins arm above reads its own.
        --
        -- A Self subject is "when you cast this spell" (Desolation Twin): the spell
        -- that became cast IS the bearer, a bare comparison of ids and no Filter at
        -- all, so nothing about the spell is read and no CR 608.2h fallback is
        -- reachable. The bearer is the STACK object, which is the same id
        -- GameEvent.SpellCast carries: CR 601.2a puts the card on the stack as it is
        -- cast and leaves it there, so eventTriggersGiven's `spellCast` source offers
        -- exactly that incarnation. Its scope is @Relative AnyPlayer@ (CR 601.2i says nothing
        -- about whose turn it is, and no printing narrows its own cast by one), and a
        -- spell's own cast is the first of its kind, so its ordinal is one.
        TriggerCondition.SpellCast (SpellCast.MkSpellCast subject scope fromZone ordinal comparison window copies while_ thisWay) ->
          let -- What a cast and a copy are both asked: whose turn, which phase,
              -- which spell -- the bearer, or one the Filter admits as its
              -- controller sees it -- and the state the cast happens in.
              admits link controller spell =
                -- "During combat" off the running turns, the TurnScope's reason:
                -- the event happened in this same settle, so the step each turn
                -- stands in now is its step there.
                Turn.duringRunningTurn scopeNamed gs window scope you
                  && case subject of
                    ActingPermanent.Self -> spell == bearer
                    -- The spell and the pools it is compared with, read off the
                    -- game the cast left (CR 603.2): CR 704.3's state-based
                    -- actions can bury a creature its cast shrank (Maro) before
                    -- the gather. data/scenarios's
                    -- volo-guide-to-monsters-skips-a-spell-sharing-a-type-with-a-creature-its-cast-killed
                    -- proves it.
                    ActingPermanent.Matching f -> Filter.matches (leftPile atEvent bearer link spell (contextOn atEvent)) (Projection.viewOfSpell controller spell atEvent) f
                  -- Social Snub's "while you control a creature", asked of the
                  -- game the cast left (CR 601.2i) and never re-checked, as
                  -- AttackerTrigger.while is (CR 603.4 is for an "if").
                  -- data/scenarios's
                  -- social-snub-copies-itself-though-its-only-creature-dies-before-the-trigger-is-put
                  -- proves it.
                  && maybe True (Condition.holds (Projection.viewWithLastKnownAnywhere atEvent) bearerContext atEvent bearer) while_
              ordinalOf caster spell = case subject of
                ActingPermanent.Self -> Just 1
                ActingPermanent.Matching f -> castOrdinal bearerContext f fromZone caster spell gs
           in case event of
                GameEvent.SpellCast (SpellWasCast.MkSpellWasCast caster spell _ _ castFrom _ _ _ _ link _ permission _ _) -> case Game.lookupObject spell gs of
                  Nothing -> False
                  Just _ ->
                    -- Curse of Shaken Faith's "or copies a spell" watches no cast, a
                    -- cast copy (CR 707.12) included.
                    copies /= Copies.OnlyCopies
                      && admits link caster spell
                      -- CR 607.2h: cast under the bearer's own permission.
                      && (not thisWay || permission == Just bearer)
                      -- CR 601.2a's zone, read off the EVENT and not off the spell: rule
                      -- 400.7 left the stack incarnation with no memory of it. A
                      -- condition that names no zone admits every cast, which is what
                      -- almost every printing writes.
                      && maybe True (\z -> castFrom == Just z) fromZone
                      -- Clarion Spirit's "your SECOND spell each turn", asked LAST so the
                      -- log walk happens only for a cast the rest of the condition
                      -- already admits. Ichneumon Druid's "other than the first"
                      -- compares AtLeast 2.
                      && maybe True (\n -> maybe False (\k -> Filter.compares comparison (toInteger k) (toInteger n)) (ordinalOf caster spell)) ordinal
                -- Magecraft's "or copy" (CR 707.10): the player who copied the spell,
                -- the copy's controller, is the one whose "you copy" this is -- not
                -- the copied spell's. data/scenarios/copy's
                -- Twincast-and-magecraft case proves it. A copy left no zone and is
                -- no cast of the turn, so a zone or an ordinal never admits it.
                GameEvent.SpellCopied (SpellWasCopied.MkSpellWasCopied copier copy) ->
                  copies /= Copies.NoCopies
                    && Maybe.isNothing fromZone
                    && Maybe.isNothing ordinal
                    && Maybe.isJust (Game.lookupObject copy gs)
                    && admits Nothing copier copy
                _ -> False
        -- CR 602.2b / 601.2i: the Filter over the ability on the stack, its
        -- controller the activator (CR 602.2a), read live for SpellCast's reason --
        -- the activation is the last thing Activate.activateAbilityWith does, so the
        -- ability is still on the stack -- and its source through CR 113.7a's last
        -- known information (Filter.FromSource), so a source sacrificed to pay the
        -- cost still answers. An activation that put nothing on the stack (CR
        -- 605.3b) is read off Projection.viewOfUnstackedAbility instead, its facts
        -- off the event. CR 605.1a's kind is Filter.IsActivatedAbility's whichKind,
        -- answered on both roads by the view's facts. The scenario
        -- elrond-moon-reader-draws-once-when-a-creature-s-mana-ability-is-activated
        -- proves the mana road, and
        -- runic-armasaur-draws-when-an-opponent-rerolls-with-goblin-bookie the
        -- roll window's, and
        -- unbound-flourishing-triggers-on-wizard-s-rockets-mana-ability-and-copies-nothing
        -- the activation cost the event carries, and
        -- avalanche-of-sector-7-pings-an-opponent-only-for-an-artifact-they-control
        -- the activator the Filter names as "that player".
        --
        -- CR 603.10: activating looks back in time under no CR 603.10a-g
        -- exception, so a source the costs took away has nothing attached to
        -- it once they are paid, while one that dies only afterwards (CR 704.3)
        -- still has -- its characteristics are last known, its attachments the
        -- event's board's (`attachedAtEvent`). The scenarios
        -- imprison-ignores-a-t-ability-whose-cost-sacrificed-the-enchanted-creature
        -- and
        -- illusionists-bracers-copies-the-ability-whose-cost-leaves-walking-ballista-to-die
        -- prove each.
        TriggerCondition.AbilityActivated f -> case event of
          GameEvent.AbilityActivated activated ->
            let activator = AbilityWasActivated.player activated
                admits view = Filter.matches (activatorContext activator) (attachedAtEvent board atEvent gs view) f
             in case AbilityWasActivated.ability activated of
                  Just abilId -> Maybe.isJust (Game.lookupObject abilId gs) && admits (Projection.viewOfSpell activator abilId gs)
                  Nothing -> admits (Projection.viewOfUnstackedAbility activator (AbilityWasActivated.source activated) (AbilityWasActivated.facts activated) (AbilityWasActivated.activationCost activated) gs)
          _ -> False
        -- CR 601.2i / 602.2b / 603.3 / 707.10: whatever arrived on the stack, read live off
        -- the stack for SpellCast's reason, as its controller sees it -- a cast,
        -- an activation that reached the stack, a copy, or a triggered ability
        -- placed. One event per arrival, so CR 603.2c fires it once. An object
        -- gone by the gather (CR 603.3d's ability with no legal target) admits
        -- nothing. data/scenarios/grip-of-chaos proves each road.
        TriggerCondition.PutOntoStack f ->
          let arrived controller oid = Maybe.isJust (Game.lookupObject oid gs) && Filter.matches bearerContext (Projection.viewOfSpell controller oid gs) f
           in case event of
                GameEvent.SpellCast cast -> arrived (SpellWasCast.player cast) (SpellWasCast.spell cast)
                GameEvent.SpellCopied copied -> arrived (SpellWasCopied.player copied) (SpellWasCopied.copy copied)
                GameEvent.AbilityActivated activated -> maybe False (arrived (AbilityWasActivated.player activated)) (AbilityWasActivated.ability activated)
                GameEvent.AbilityPutOntoStack put -> arrived (AbilityPutOntoStack.controller put) (AbilityPutOntoStack.ability put)
                _ -> False
        -- CR 601.2c / 603.2c: a permanent or a player became the target of a spell or
        -- ability. A Self subject is the bearer, a bare comparison of ids in a Self
        -- SpellCast's shape and for its reason -- nothing about the targeted bearer is
        -- read, so no projection can come up empty.
        --
        -- The targeting object is read only under a `sourceFilter` (CR 115.1b's "an
        -- Aura spell"), off `atEvent`, where CR 601.2a has put the spell on the stack
        -- before rule 601.2c names its targets. data/scenarios's
        -- brine-comber-makes-a-spirit-on-entering-and-when-an-aura-spell-targets-it
        -- proves it.
        --
        -- The RELATION is read off the event's own controller field rather than off the
        -- board, which is what CR 405.4 asks for: the answer wanted is who controlled
        -- the targeting object as it was announced, and by the time a ward trigger is
        -- gathered that object may already have changed hands or left.
        --
        -- Rule 702.21a's own relation is Opponent; You is admitted because the
        -- condition is stated over a PlayerRelation, and a card printing the other half
        -- would read the same field. The kind and the relation are read the same way
        -- under every subject.
        --
        -- A Matching subject is the same rule from a BYSTANDER's side: Professor Hojo
        -- asks nothing of the targeting object's controller and everything of the
        -- permanents it named, and Diffusion Sliver asks both; the relation is read
        -- off the event's controller field for the Self subject's CR 405.4 reason.
        --
        -- The KIND conjunct: CR 112.1 makes a spell a card on the stack, while CR
        -- 602.2b and CR 603.3d route an activated and a triggered ability through the
        -- same rule 601.2c, so Dormant Gomazoa's "a spell" must not untap on Ravenous
        -- Rats' targeted discard. "An ACTIVATED ability" is CR 113.3b alone, so a
        -- condition that did not ask would draw off a triggered ability too.
        -- data/scenarios/leaves-trigger's activated-against-triggered pair is what
        -- proves it.
        --
        -- CR 109.2 scopes the Filter to the BATTLEFIELD, which is the arm's other
        -- rules content and belongs here rather than in each card's Filter: a target
        -- is any Recipient, so a creature SPELL on the stack its controller named
        -- would otherwise satisfy "creatures you control". The condition's `zones`
        -- widens that: Surrak, Elusive Hunter's "or a creature spell you control"
        -- (CR 112.1, 115.1) reads a target on the stack too, as it stood once the
        -- group was recorded, the spell's controller its caster's (CR 112.2), and
        -- Psychic Battle's "chooses one or more targets" one in any zone.
        -- data/scenarios's surrak-elusive-hunter-draws-when-an-opponent-targets-a-creature-spell-you-control
        -- proves it.
        --
        -- Membership and view both off `board`, CR 603.10's sample of the
        -- announcement (Event.becameTarget takes it before any cost is paid), not the
        -- board at the CR 117.5 gather: a permanent named as a target and sacrificed
        -- to pay for it was a target while it stood. data/scenarios/leaves-trigger's
        -- "Professor Hojo sees a target its own cost sacrificed" proves it.
        --
        -- Firing ONCE for the whole announcement under OneOrMore is
        -- Event.Trigger.batchScoped's answer and not this function's:
        -- matchesTriggerGiven sees one event at a time and answers the same for both
        -- batchings, which is its contract.
        --
        -- A subject including a player admits one named as a target who stands in its
        -- relation to CR 109.5's "you" -- CR 603.3a's controller of the bearer as the
        -- ability triggered, not the bearer: Dormant Gomazoa's "whenever you become
        -- the target of a spell" alone, Leyline of Combustion's "you and/or at least
        -- one permanent you control" beside a permanent, and Loki, God of Mischief's
        -- "a player or permanent" any player beside any permanent.
        --
        -- Valiant's "for the first time each turn" (rulings 2024-07-26: "hasn't yet
        -- been the target of a spell or ability you control this turn") narrows the
        -- event, not the ability: the first targeting of this target this turn by a
        -- road and controller the condition admits is the matched one. Event.becameTarget
        -- records one event per target per announcement, and an id names one object
        -- (CR 400.7), so a creature that left and returned is targeted for the first
        -- time again.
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
        -- CR 709.5h: the bearer is the permanent that was given the designation, and
        -- the door named is the one it was given for. A bare comparison of an id and a
        -- name, in a Self Enters' shape and for its reason -- nothing about the entrant's
        -- characteristics is read, so there is no CR 608.2h fallback to reach for.
        --
        -- The half is checked as well as the bearer, which is the arm's whole content:
        -- CR 709.5h fires "when a player unlocks a PARTICULAR half", so a Room whose
        -- other door was the one that opened must not fire this ability.
        TriggerCondition.SelfHalfUnlocked half -> case event of
          GameEvent.HalfUnlocked (HalfUnlocked.MkHalfUnlocked oid _ name _) -> oid == bearer && name == half
          _ -> False
        -- CR 708.7 through CR 603.2: a Self subject is the permanent that turned over.
        -- A Self Enters' shape -- a bare comparison of ids, with nothing about the
        -- permanent's characteristics read, so no CR 608.2h fallback is reachable.
        --
        -- The BEARER check is what keeps one player's face-up Skirk Marauder from
        -- firing off a different permanent turning over; the Skirk Marauder scenario
        -- cr-603-2 in data/scenarios/face-down seats a second face-down permanent
        -- on the same board to prove it.
        --
        -- Nothing here asks whether the permanent had ALREADY entered the battlefield.
        -- CR 708.7 leaves turning face up something only a permanent can be doing, and
        -- Event.performTurnFaceUp is the sole writer of this event -- CR 708.3's
        -- face-down ENTRY writes a Moved event and never this one, which is what makes
        -- CR 708.8's last sentence fall out rather than needing a clause.
        --
        -- A Matching subject is the other written form, read by a bystander:
        -- "whenever a permanent is turned face up". Matching Enters' shape against
        -- Self Enters', and for its reason -- the bearer frames the match rather than
        -- being it. The bearer is the Filter.Context's source (so `Not IsSource` would
        -- be an "another"), and its controller is the perspective CR 109.5 gives "you"
        -- in Deathmist Raptor's "a permanent YOU CONTROL is turned face up".
        --
        -- NO comparison against the bearer at all, which is the whole difference from
        -- the Self subject: Aven Farseer bears no morph ability and so can never be the
        -- permanent that turned over, and a bearer check here would make its ability
        -- dead text. the Aven Farseer scenario in data/scenarios/face-down
        -- (cr-708-7) is what proves the scope, asserting the
        -- counter's landing place by object id on a board where the watcher and the
        -- subject are two permanents.
        --
        -- Read off `board`, CR 603.10's battlefield immediately after the event
        -- (Event.Binding.postEventView), as a Matching Enters is: before it, CR 708.2
        -- shows none of the card's characteristics, and by the scan its new
        -- protection may have shed an Aura (CR 704.5m). The scenarios
        -- secret-plans-draws-though-turning-akroma-face-up-sheds-control-magic and
        -- fatal-mutation-destroys-a-white-knight-whose-protection-sheds-it prove it.
        --
        -- The player who turned it is read against CR 109.5's "you" (Growing Dread's
        -- "whenever you turn"), not the permanent's controller: an effect can turn
        -- another player's permanent face up (Hauntwoods Shrieker). The scenarios
        -- growing-dread-ignores-an-opponent-turning-your-permanent-face-up and
        -- growing-dread-counts-you-turning-an-opponents-permanent-face-up prove it.
        TriggerCondition.TurnedFaceUp trigger -> case event of
          GameEvent.TurnedFaceUp t ->
            PlayerRelation.holds (Game.teams gs) (TurnedFaceUpTrigger.player trigger) you (TurnedFaceUp.player t)
              && case TurnedFaceUpTrigger.permanent trigger of
                ActingPermanent.Self -> TurnedFaceUp.object t == bearer
                ActingPermanent.Matching f -> maybe False (\view -> Filter.matches bearerContext view f) (Event.Binding.postEventView board atEvent gs (TurnedFaceUp.object t))
          _ -> False
        -- CR 701.27f through CR 603.2: a Self subject is the permanent that
        -- transformed, and the names the event carries are what it turned INTO, which
        -- `intoItself` asks for: one of the bearer's own names now, CR 201.5's
        -- reading of a printed name, so Olag copying Brutal Cathar except its name
        -- asks for "Olag, Ludevic's Hubris"
        -- (cr-201-5-olag-as-brutal-cathar-triggers-its-transforms-into-under-its-own-name),
        -- and a Cubwarden over a Wildsong Howler for "Cubwarden"
        -- (cr-731-2i-702-145c-a-cubwarden-over-a-nightbound-werewolf-turns-with-the-day-and).
        -- TurnedFaceUp's Self subject above is the neighbouring shape, plus the name
        -- -- and CR 701.27b is why they are two conditions rather than one, turning
        -- over and turning face up being different game actions.
        --
        -- The face turned into is read off the EVENT, not the board: a permanent
        -- that transformed twice before the CR 117.5 scan shows only its last face,
        -- which would answer this arm wrong on both events. Parun.Types.Transformed
        -- carries the sample for that reason. The bearer's own name is read at the
        -- scan (viewWithLastKnown, so a bearer gone since is still read, CR 608.2h).
        -- For a Self bearer the sample is the bearer just after the turn, so the two
        -- differ only when it turned again before the scan, and then the ability the
        -- scan reads is the shown face's, whose name is the one read here.
        --
        -- An intersection rather than equality because CR 709.4a admits several names
        -- and CR 708.2a admits none; a permanent with no name matches no named face,
        -- which is the rule's own answer rather than a guard.
        --
        -- A Matching subject is CR 701.27f's OTHER written form, read by a bystander:
        -- "whenever a permanent you control transforms into a non-Human creature" (Cult
        -- of the Waxing Moon).
        -- TurnedFaceUp's Matching shape against its Self one, one rule along --
        -- the bearer frames the match rather than being it, contributing CR 109.5's
        -- perspective and the Filter.Context's source and nothing else.
        --
        -- The CHARACTERISTICS come off the event and everything else off the board,
        -- which is what Count.overlaySnapshot is for: CR 701.27f pins the specified
        -- characteristic to the instant the turn finished, and a wholly live read
        -- would answer wrong for a permanent that turned twice before the CR 117.5
        -- scan, which is the argument Parun.Types.Transformed makes for carrying the
        -- sample. Its zone is the battlefield, the only one a permanent turns over in.
        --
        -- The CONTROLLER and the ATTACHMENTS come off the event too, and for CR
        -- 603.10's reason rather than CR 701.27f's: that rule pins the whole appearance
        -- of the objects to immediately after the event, and CR 109.3 keeps both axes
        -- out of an object's characteristics, so neither can ride the snapshot. The
        -- board this arm is handed has had state-based actions run over it (CR 117.5),
        -- and CR 704.5n is the one that moves -- an Equipment on a permanent that just
        -- turned into a noncreature has already fallen off. Proved by
        -- data/scenarios/transform/cr-603-10-704-5n-the-heirloom-turns-over-though-the-unattach-beat-the-scan.json.
        --
        -- The controller is written over the LIVE view before the snapshot is folded in
        -- rather than after, so Count.viewOfSnapshot derives its half against the same
        -- player CR 603.3a will read. Nothing in data/cards/ tells the two readings
        -- apart -- the control axis is a regression fence here, not a proved behaviour.
        --
        -- Each attacher's own appearance is rebuilt from the board at the scan: the
        -- event carries their ids, which is what CR 603.10's "objects involved in the
        -- event" needs for a HasAttached, and viewWithLastKnownAnywhere so an attacher
        -- that has since left is still read (CR 608.2h).
        --
        -- viewWithLastKnown rather than viewOfObject: a permanent that turned over and
        -- left before the CR 117.5 boundary is still read as it was on the battlefield
        -- (CR 608.2h).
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
        -- CR 603.2: a permanent performed the watched action. The EVENT and nothing
        -- else -- each action's own rule places the moment it is recorded
        -- (Parun.Types.PermanentAction), and CR 701.44b and CR 701.50f fire even where
        -- some or all of the action was impossible.
        --
        -- The Self subject is a bare id comparison with no view, so a bearer that has
        -- since left is still answered about the event. A Filter subject describes
        -- the ACTOR, so the bearer only frames the match (the Filter.Context's source,
        -- its controller CR 109.5's "you"), and the actor is read through
        -- viewWithLastKnown: CR 701.44c and CR 701.50b ask for a gone actor as it last
        -- was, and the permanent turned face down is seen with CR 708.2's listed
        -- characteristics. An actor that is gone AND filed no last known information
        -- answers False.
        --
        -- A revealed-card Filter ("explores a land card") reads the snapshot the act
        -- recorded, the card as it was revealed (Nicanzil, Current Conductor's ruling
        -- of 2023-11-10), never the card now; an act that revealed nothing matches no
        -- such Filter. The scenarios nicanzil-current-conductor-* prove it.
        --
        -- A payer relation asks that one of the players who paid for the act holds
        -- it against `you`, the bearer's controller (CR 109.5): Hibernation's End's
        -- "whenever you pay", proved by
        -- data/scenarios/hibernations-end-does-not-trigger-when-another-player-pays-its-cumulative-upkeep.
        --
        -- CR 607.2h: a linked trigger asks for an exert made through its own
        -- paragraph. The scenarios cr-607-2h-* under combat-cost prove it.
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
        -- CR 708.9: the cause alone. The permanent is gone by the scan (CR 400.7) and
        -- the condition names nothing else, so there is no view to read. A face-up
        -- merged permanent's face-down component is no face-down permanent, so its
        -- reveal (RevealCause.LeavingFaceDownComponent) does not match.
        TriggerCondition.FaceDownPermanentLeavesRevealed -> case event of
          GameEvent.Revealed r -> Revealed.cause r == RevealCause.LeavingFaceDown
          -- CR 708.9: the departure reveals the card to everyone; a look is not it.
          GameEvent.Looked {} -> False
          _ -> False
        -- CR 702.134c: the creature the BEARER IS ATTACHED TO mentored another. The
        -- event's first id is rule 702.134c's "first creature", the mentor, and this arm
        -- asks only whether that is the bearer's host -- the pairing with the second
        -- creature is the event's, decided where the mentor ability resolved.
        --
        -- CR 301.5a's "equipped creature" read off Object.attachedTo, which is where the
        -- Equipment records it, through Recipient.objectOf for CR 303.4's other
        -- destination: an Equipment attached to nothing, or an Aura enchanting a player,
        -- has no host id to compare and answers False.
        --
        -- A LIVE read: nothing here is a zone change, so CR 603.10a's look-back does
        -- not reach this condition, and the
        -- attachment as it stands when the trigger is gathered is CR 603.2's own
        -- reading of "equipped creature".
        TriggerCondition.AttachedCreatureMentors -> case event of
          GameEvent.Mentored (Mentored.MkMentored mentor _) ->
            (Recipient.objectOf =<< Object.attachedTo =<< Game.lookupObject bearer gs) == Just mentor
          _ -> False
        -- CR 702.110b: a creature exploited a creature -- its controller sacrificed
        -- one as rule 702.110a's ability resolved.
        --
        -- A Self exploiter is PermanentActs' Self reading, line for line and for its
        -- reasons: a bare id comparison, no view. A Matching one (Skull Skaab) puts
        -- the event's id to a Filter instead.
        --
        -- Both Filters are read through viewWithLastKnown, PermanentSacrificed's
        -- posture and CR 603.10a's look-back: the exploit IS a sacrifice, so the
        -- exploited creature is gone by the time this is asked -- a token has ceased
        -- to exist outright -- and the exploiter may be that same creature. Nothing
        -- is a creature that is gone and filed no last known information, about which
        -- no Filter can answer.
        TriggerCondition.Exploits (ExploitTrigger.MkExploitTrigger exploiterSubject exploitedFilter) -> case event of
          GameEvent.Exploited (Exploited.MkExploited exploiter exploited) ->
            let admits oid f = maybe False (\view -> Filter.matches bearerContext view f) (Projection.viewWithLastKnown oid gs oid)
                exploiterAdmitted = case exploiterSubject of
                  ActingPermanent.Self -> exploiter == bearer
                  ActingPermanent.Matching f -> admits exploiter f
             in exploiterAdmitted && admits exploited exploitedFilter
          _ -> False
        -- CR 702.122e: a Vehicle role is the BEARER becoming crewed, which that rule
        -- defines as a crew ability of the bearer RESOLVING. PermanentActs' Self
        -- reading, line for line and for its reasons -- a bare id comparison, no view
        -- and no Filter, so a Vehicle that has since left the battlefield is still
        -- answered about the event.
        --
        -- CR 702.122b: a Crewer role is the BEARER crewing a Vehicle, which that rule
        -- makes true of a creature as it is tapped to pay a Vehicle's crew cost --
        -- GameEvent.Crewed, written at the payment, and not the Vehicle's resolution.
        -- CR 702.171c's saddling likewise, off GameEvent.Saddled; the role's keyword
        -- picks which, so a creature that saddled never reads as one that crewed.
        -- A bare membership test for the same reasons, read off the EVENT's set and
        -- not off the board: rule 702.122b is about what was tapped to pay, which
        -- nothing on the battlefield afterwards records -- a creature tapped for any
        -- other reason is not among these.
        TriggerCondition.Crews role -> case (role, event) of
          (CrewRole.Vehicle frequency, GameEvent.BecameCrewed ev) ->
            Crewing.vehicle ev == bearer && case frequency of
              TriggerFrequency.EveryTime -> True
              -- Mighty Servant of Leuk-o's "for the first time each turn", counted the way
              -- `attacks` counts declarations and for its reasons: the
              -- crewing being matched is already logged when the scan reaches here, so
              -- "the first time" is "the only one so far", and Engine.handoffTurn
              -- clearing the log is what makes it "each turn".
              TriggerFrequency.FirstTimeEachTurn -> crewingsOf bearer gs <= 1
          (CrewRole.Crewer KeywordFamily.Crew, GameEvent.Crewed ev) -> Set.member bearer (Crewing.crewedBy ev)
          (CrewRole.Crewer KeywordFamily.Saddle, GameEvent.Saddled ev) -> Set.member bearer (Saddling.saddledBy ev)
          (CrewRole.Enlister, GameEvent.Enlisted ev) -> Enlisted.enlister ev == bearer
          _ -> False
        -- CR 702.112b: a permanent the Filter admits was given the renowned designation.
        -- The permanent is read as it stands (viewWithLastKnown for CR 608.2h, a designation
        -- being no zone change), and the bearer contributes only CR 109.5's perspective
        -- and the Filter.Context's source -- which is what makes Filter.IsSource the
        -- self-scoped reading.
        TriggerCondition.PermanentBecomesDesignated (PermanentBecomesDesignated.MkPermanentBecomesDesignated wanted f) -> case event of
          -- The designations must MATCH, not merely both be present: Valeron Wardens'
          -- renown trigger must not fire when a creature you control becomes monstrous.
          GameEvent.BecameDesignated (BecameDesignated.MkBecameDesignated got oid)
            | got /= wanted -> False
            | otherwise -> case Projection.viewWithLastKnown oid gs oid of
                Nothing -> False
                Just view -> Filter.matches bearerContext view f
          _ -> False
        -- CR 709.5i: "such an ability triggers when that permanent has one of the two
        -- unlocked designations and gets the other, or when it has neither designation
        -- and gains both." The whole of that sentence is the flag the event carries,
        -- decided where the designation was written; this arm reads it and asks who
        -- unlocked the permanent.
        --
        -- NOT scoped to the bearer, which is where this parts company with
        -- SelfHalfUnlocked above: Balemurk Leech is a creature watching every Room on
        -- the board, so the bearer contributes only CR 109.5's perspective through
        -- `you`.
        --
        -- The relation is resolved against the player who UNLOCKED, which is rule
        -- 709.5i's own subject ("when a player 'fully unlocks' a permanent") read
        -- through CR 109.5's "you". The Room's CONTROLLER is the other reading and is
        -- rejected: the printed sentence puts "you" in the subject position and leaves
        -- "a Room" unqualified, so it is the act and not the permanent that "you"
        -- selects. The two readings agree on every printing, every printed unlock
        -- naming a Room its own controller controls; the actor is carried on the event
        -- because by the time this runs the board may have moved on.
        TriggerCondition.RoomFullyUnlocked relation -> case event of
          GameEvent.HalfUnlocked (HalfUnlocked.MkHalfUnlocked _ actor _ fully) ->
            fully && PlayerRelation.holds (Game.teams gs) relation you actor
          _ -> False
        -- CR 603.10a's sacrifice family: the log entry Event.sacrificeIn writes is the
        -- whole of the answer, which is exactly what makes the condition worth having.
        -- CR 700.4 makes every sacrifice a death, so the Moved event the same sacrifice
        -- records is indistinguishable from a destruction's or a mill's -- an arm that
        -- read the zone change instead would fire on both.
        --
        -- BOTH halves of the printed sentence are compared, against the two fields the
        -- event carries. CR 701.21a's sacrificing player is related to CR 109.5's `you`
        -- -- Vengeful Tracker's "an opponent" -- and the permanent is put to the Filter.
        -- Mayhem Devil's unrestricted wording spells itself out as AnyPlayer over the
        -- trivial Filter rather than as an absent payload.
        --
        -- viewWithLastKnown aimed at the sacrificed permanent twice over, Leaves'
        -- posture and CR 603.10a's own look-back: this event is recorded BEFORE the
        -- move, so by the time the trigger is gathered the permanent has left the
        -- battlefield, and a TOKEN has ceased to exist outright -- CR 111.7's
        -- parenthetical says the ability triggers anyway, which a live read could not
        -- honour. A Treasure sacrificed for mana is the case.
        --
        -- Nothing is a permanent that is gone AND filed no last known information, about
        -- which no Filter can honestly answer.
        --
        -- A narrowed cause is CR 702.82b's "is devoured" (Kresh the Bloodbraided
        -- Avatar): only the sacrifices a devour row made, which the event carries.
        --
        -- A cast keyword is CR 601.2's "while casting a spell with [keyword]" (Foul
        -- Emissary): a spell the trigger's controller was casting as the sacrifice
        -- happened, with that keyword then, whatever made the sacrifice -- the card's
        -- ruling names Ashnod's Altar activated mid-cast.
        TriggerCondition.PermanentSacrificed (SacrificeTrigger.MkSacrificeTrigger (PlayerActsOn.MkPlayerActsOn relation f) _ cause whileCasting) -> case event of
          GameEvent.PermanentSacrificed ev
            | PlayerRelation.holds (Game.teams gs) relation you (PermanentWasSacrificed.player ev),
              Foldable.all (== PermanentWasSacrificed.cause ev) cause,
              Foldable.all (\designator -> Foldable.any (\spell -> CastUnderWay.player spell == you && Foldable.any (Keyword.designates designator) (CastUnderWay.keywords spell)) (PermanentWasSacrificed.whileCasting ev)) whileCasting ->
                let victim = PermanentWasSacrificed.permanent ev
                 in case Projection.viewWithLastKnown victim gs victim of
                      Nothing -> False
                      Just view -> Filter.matches bearerContext view f
          -- CR 700.4 again, from this side: a sacrifice DOES record a Moved event, and
          -- matching it here would answer twice for one sacrifice.
          GameEvent.Moved {} -> False
          _ -> False
        -- CR 603.1b: "a triggered ability may have more than one trigger condition".
        -- `any`, because the printed sentence joins them with "and whenever": each
        -- clause is its own occasion for the ability to trigger. Two clauses matching
        -- the SAME event fire the ability once here, which is also the right answer --
        -- CR 603.2 matches an event against "a triggered ability's trigger event", and
        -- the ability is one ability.
        --
        -- Damage and the loss of life it results in are one event too (CR 120.4d),
        -- logged as two, so a loss is no second occasion where its damage was one
        -- (Sahir, Visitor in Darkness;
        -- docs/decisions/whether-damage-and-the-life-it-costs-trigger-one-ability-twice.md).
        TriggerCondition.AnyOf conditions ->
          let matched each = Foldable.any (\c -> matchesAt bindings frozen board atEvent beforeEvent groupEvents gs bearer you c each) conditions
           in matched event && not (Foldable.any matched (damageCausing groupEvents event))
        -- CR 609.1: the narrowed condition, on an event a spell or ability's effect
        -- caused, that spell or ability's controller related to CR 109.5's "you" the
        -- way a Discarder discard relates the discarder. The controller is the one the
        -- event recorded as it happened (Moved.causedBy), so a later change of
        -- control cannot reach back.
        --
        -- Under toController, that controller is CR 603.2's "that player" of the
        -- narrowed condition too: the scenario
        -- widespread-panic-ignores-a-search-a-spell-makes-another-player-perform.
        TriggerCondition.CausedBy narrowed ->
          let actor = Map.lookup Binding.triggerPlayer (Binding.playerSlots (Event.Binding.eventBindingsOver board atEvent gs Nothing Map.empty bearer you (CausedBy.condition narrowed) event))
           in maybe False (causeAdmitted bearerContext atEvent gs bearer you narrowed) (Event.Binding.causeOf event)
                && matchesAt bindings frozen board atEvent beforeEvent groupEvents gs bearer you (CausedBy.condition narrowed) event
                && (not (CausedBy.toController narrowed) || fmap Cause.controller (Event.Binding.causeOf event) == actor)
        -- CR 715.2d's watcher. At ChapterMoment.Triggers it is CR 603.3b's second
        -- class, the one condition in this type whose event is another ability
        -- triggering: "whenever the final chapter ability of a Saga you control
        -- triggers". At ChapterMoment.Resolves its event is the ability finishing its
        -- resolution (CR 608.2n), filed after it left the stack: Tom Bombadil's
        -- "resolves", whose ruling of 2023-06-16 has it see the chapter that returned
        -- it. Proved by data/scenarios/trigger's Tom Bombadil scenarios.
        --
        -- Either event carries the triggered ability's SOURCE, its CONTROLLER as it
        -- triggered (CR 603.3a) and the ABILITY, and all three are read:
        --
        --   * the ability must be a chapter ability (CR 715.2b, through Saga.chapterOf,
        --     so this and the CountersChange arm above cannot drift about what a
        --     chapter symbol is);
        --   * its chapter must be the source's FINAL chapter number (CR 715.2d), which
        --     is why the source's projection is read rather than the event alone;
        --   * the source must be a Saga with one or more chapter abilities
        --     (Saga.tracksLore, CR 715.4 / 704.5s's own phrase). CR 715.2d gives a
        --     permanent with no chapter abilities a final chapter number of 0, so
        --     without that conjunct a "{r0}" chapter ability on any permanent at all
        --     would match -- no card prints one, and the gate is still the one the
        --     rule states.
        --
        -- NOT self-scoped: Historian's Boon is an enchantment watching somebody else's
        -- permanent, so the bearer contributes only CR 109.5's perspective through
        -- `you`, which the PlayerRelation reads the event's controller against.
        --
        -- The source is read off the game the event left (CR 603.10's first sentence):
        -- a Saga that has since lost its abilities had them as its chapter triggered.
        -- Proved by
        -- data/scenarios/trigger/cr-603-10-historians-boon-sees-the-final-chapter-of-a-saga-humility-then-strips.json.
        -- A Saga gone from that game, as one its own chapter returned is, answers with
        -- its last known information (CR 608.2h, Projection.projectWithLastKnown) --
        -- the copy's chapters for a Saga that was a copy, not the printed card's. A
        -- Saga state-based actions destroyed before the trigger was placed is seen by
        -- either road. Proved by
        -- data/scenarios/trigger/cr-608-2h-the-watcher-reads-the-dead-saga-s-last-known-information.json
        -- and, for the copy,
        -- data/scenarios/trigger/cr-707-2-a-copy-of-the-saga-answers-with-the-copy-s-chapters.json.
        --
        -- CR 508.3 for WatchedAbility.CausedByOwnAttack: the ability's source
        -- is among the creatures whose attacking was its trigger event
        -- (Binding.attackCausers), so "whenever a creature you control attacks"
        -- counts only the firing its own bearer's attack caused -- proved by
        -- data/scenarios/firebender-ascension-counts-only-an-ability-its-own-creatures-attack-caused.json.
        -- CR 508.3d's "whenever you attack" is such an event too, by Isshin,
        -- Two Heavens as One's ruling of 2022-02-18 on the same construction,
        -- and counts where its bearer attacked: proved by
        -- data/scenarios/firebender-ascension-counts-a-whenever-you-attack-ability-of-an-attacker.json.
        -- Which creatures a count or CR 508.3f's event leaves out is
        -- docs/decisions/which-abilities-a-creature-attacking-causes-to-trigger.md.
        --
        -- CR 603.6a for WatchedAbility.CausedByEntry: the ability's firing event was
        -- a permanent entering, whichever side of the move its condition names, and
        -- not an event riding the entry (Engine.triggeredEvent's entrants; Strict
        -- Proctor's ruling of 2021-04-16 on "enters with" effects). Proved by
        -- data/scenarios's Strict Proctor scenarios. The entrant is read off the
        -- game its entry left (atEntry), not one state-based actions have changed
        -- since: proved by
        -- data/scenarios/aboleth-spawn-copies-an-ability-of-an-enchantment-that-was-a-creature-only-as-it-entered.json.
        TriggerCondition.AbilityWatch (AbilityWatch.MkAbilityWatch watched relation) ->
          let ownAttack record = case AbilityTriggered.source record of
                TriggerSource.Sourceless -> False
                TriggerSource.OfObject srcId ->
                  PlayerRelation.holds (Game.teams gs) relation you (AbilityTriggered.controller record)
                    && Set.member srcId (Map.findWithDefault Set.empty TriggeringMove.Attacking (AbilityTriggered.causers record))
              -- The watcher's relation reads the ability's controller, sourceless or
              -- not. That is an entrant's controller too when the ability is the
              -- entrant's own (CR 603.3a), Aboleth Spawn's "under an opponent's
              -- control".
              byEntry entry record =
                let entered entrant = maybe False (\view -> Filter.matches bearerContext view (CausingEntry.entrant entry)) (Projection.viewWithLastKnown entrant (atEntry gs entrant) entrant)
                    borne entrant = case CausingEntry.bearer entry of
                      EntryBearer.AnyObject -> True
                      EntryBearer.TheEntrant -> AbilityTriggered.source record == TriggerSource.OfObject entrant
                 in PlayerRelation.holds (Game.teams gs) relation you (AbilityTriggered.controller record)
                      && Foldable.any (\entrant -> borne entrant && entered entrant) (Map.findWithDefault Set.empty TriggeringMove.Entering (AbilityTriggered.causers record))
              finalChapter record = case AbilityTriggered.source record of
                -- A SOURCELESS inherent ability (CR 726.2, CR 702.179d) is never a
                -- chapter ability of a Saga, there being no Saga behind it to read lore
                -- counters off.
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
                _ -> False
        -- CR 603.7: a Bound subject is "when you lose control of the creature" -- Ray
        -- of Command's third sentence. The slot is read out of CR 603.7c's captured environment, so the
        -- creature this asks about is the one the spell targeted rather than whatever
        -- creature happens to change hands.
        --
        -- Binding.objectSlots and not Binding.objectsOf: the printed sentence is about
        -- ONE creature, and a slot holding a group or several targets names none of them
        -- here rather than any one of them.
        --
        -- `before == you` and nothing about `after`, because losing control is the whole
        -- of what the sentence asks. Event.sampleControl only mints the event when the
        -- two players differ, so no separate "and somebody else has it now" conjunct is
        -- needed for the match to mean a change.
        --
        -- The `== Just oid` conjunct is a REGRESSION FENCE rather than a proven
        -- behaviour: no board in the pool can tell it from `Map.member slot`. The only
        -- control changes a Ray of Command board sees are the reversions of the creatures
        -- its controller stole, all in one CR 514.2 sweep, and the ability taps its slot
        -- whichever of them matched -- CR 603.7b spending the one shot either way. A card
        -- whose controller can lose control of a DIFFERENT permanent while this entry is
        -- armed is what would observe it.
        --
        -- A Self subject (CR 603.10d) is the bearer itself changing hands away from
        -- `you`, the controller the scan offers it under for this event
        -- (Event.Trigger's controllerFor).
        --
        -- A Matching subject (CR 603.10d) is "an opponent gains control of a permanent
        -- from you": the new controller related to `you`, and the permanent as it
        -- looked immediately before the change. data/scenarios's Zidane, Tantalus
        -- Thief scenarios prove it.
        --
        -- A Gains direction (CR 603.10) is the bearer changing hands TO `you`, the
        -- controller it has after the change (Event.Trigger's looksBack answers
        -- False for it); "from another player" is the sampled change itself, as above.
        -- Parun.Codec.ControlTrigger refuses any subject but Self.
        -- data/scenarios's Risky Move scenarios prove it.
        TriggerCondition.ControlChanges (ControlTrigger.MkControlTrigger direction subject) ->
          let -- Khârn the Betrayer's and Duplicity's rulings: a permanent leaving
              -- the battlefield, or the game (CR 800.4a), leaves its controller's
              -- control, under whom last known information files it. Nobody gains
              -- it, so a Matching subject's taker never matches.
              -- data/scenarios/duplicity/duplicity-destroyed-puts-its-exiled-cards-into-the-graveyard.json
              -- proves the Self subject, and
              -- data/scenarios/zenos-yae-galvus-forgets-its-choice-when-a-later-resolution-chooses-nothing.json
              -- the Bound one (Ray of Command's creature murdered).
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
        -- CR 309.4c: "when YOU move your venture marker into THIS room", so the
        -- mover must be the ability's controller, the dungeon card the marker is on
        -- must be the bearer, and the room must be this ability's own.
        -- Event.Trigger.inherentTriggers reaches it, with Dungeon.abilities' rooms.
        -- The mover test is a regression fence: CR 309.4 puts a player's marker only
        -- on a dungeon card they own, so the mover is always the controller.
        TriggerCondition.RoomEntered room -> case event of
          GameEvent.VentureMarkerEntered (VentureMarkerEntered.MkVentureMarkerEntered mover oid entered) -> mover == you && oid == bearer && entered == room
          _ -> False
        -- CR 603.2: this player performed the watched action, the relation reading
        -- the actor against CR 109.5's "you", the ability's controller (CR 603.3a).
        -- The EVENT and nothing else: each keyword action's own rule places the
        -- moment it is recorded (Parun.Types.PlayerAction), and several of them --
        -- CR 701.22d, 701.25d, 701.54d, 701.68d -- say it fires even where some or
        -- all of the action was impossible.
        --
        -- "For the first time each turn" narrows the EVENT (Parun.Types.TriggerFrequency),
        -- as Discards' does: no act the rest of the trigger admits is in the turn's
        -- log ahead of this event's group, read whether or not the bearer was there
        -- to see it (Whispering Snitch's ruling of 2018-10-05). Scenarios whispering-snitch-fires-on-the-first-surveil-each-turn-only and
        -- whispering-snitch-does-not-fire-when-a-surveil-before-it-entered-was-the-first
        -- prove it.
        TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger watched frequency) ->
          let admits e = case Game.actOf e of
                Just acted ->
                  PlayerActed.action acted == PlayerActed.action watched
                    && PlayerRelation.holds (Game.teams gs) (PlayerActed.player watched) you (PlayerActed.player acted)
                Nothing -> False
           in admits event && case frequency of
                TriggerFrequency.EveryTime -> True
                TriggerFrequency.FirstTimeEachTurn -> firstThisTurn admits groupEvents event atEvent
        -- CR 603.9: a player lost the game. A relation is read off the loser
        -- alone, as damagedIs reads one, never through Players.table's roster,
        -- which has dropped them; Game.teams is read off the settings (CR 800.2),
        -- so they are judged against the team they played on. Any other
        -- reference reads the bearer's choice (CR 607.2d) or a slot of the
        -- creating effect (CR 603.7), Miss Highwater's "they". Scenario
        -- miss-highwater-copies-nothing-when-another-player-loses.
        TriggerCondition.PlayerLosesGame ref -> case event of
          GameEvent.LostTheGame loser -> case ref of
            PlayerRef.Relative relation -> PlayerEffect.inScopeWithin (Just bearer) (Just you) loser you gs (PlayerScope.Related relation)
            _ -> maybe False (Foldable.elem loser) (scopeNamed ref)
          _ -> False
        -- CR 305.1: "whenever you play a land from exile" (Urianger Augurelt). The
        -- player is the one who played it, which CR 305.1 makes the special
        -- action's taker; the zone is the one it was played from, any for Nothing
        -- (Fastbond's "whenever you play a land").
        TriggerCondition.PlayerPlaysLand p -> case event of
          GameEvent.LandPlayed played ->
            PlayerRelation.holds (Game.teams gs) (PlaysLand.player p) you (LandPlayed.player played)
              && Foldable.all ((== LandPlayed.from played) . CastOrigin.FromZone) (PlaysLand.from p)
              -- CR 607.2h: played under the bearer's own permission.
              && (not (PlaysLand.thisWay p) || LandPlayed.permission played == Just bearer)
              -- The land as it arrived (CR 400.7i), read the way a Matching Enters
              -- reads an entrant, so Fires of Mount Doom's Filter.IsBound names the
              -- permanent Cast.playLand's follow moved the binding onto.
              && maybe False (\view -> Filter.matches (leftPile gs bearer (LandPlayed.exiledWith played) (LandPlayed.land played) bearerContext) view (PlaysLand.filter p)) (Event.Binding.postEventView board atEvent gs (LandPlayed.land played))
          _ -> False
        -- CR 701.62b: Paranormal Analyst's "whenever you manifest dread", which an
        -- empty library still fires -- why it watches the keyword action's own event
        -- rather than the moves inside it.
        TriggerCondition.PlayerManifestsDread relation -> case event of
          GameEvent.ManifestedDread ev -> PlayerRelation.holds (Game.teams gs) relation you (ManifestedDread.player ev)
          _ -> False
        -- CR 700.17: "whenever you face a dilemma", the player who chose the modes
        -- read against CR 109.5's "you".
        TriggerCondition.PlayerFacesDilemma relation -> case event of
          GameEvent.Instructed ev -> Instructed.act ev == InstructedAct.FaceDilemma && Foldable.any (PlayerRelation.holds (Game.teams gs) relation you) (Instructed.player ev)
          _ -> False
        -- CR 700.13: "whenever you commit a crime", the criminal read against CR
        -- 109.5's "you".
        TriggerCondition.PlayerCommitsCrime relation -> case event of
          GameEvent.CommittedCrime ev -> PlayerRelation.holds (Game.teams gs) relation you (CommittedCrime.player ev)
          _ -> False
        -- CR 700.14: the payment took the player's total from under N to at least
        -- N. Both totals come off the event, stamped as the cost was paid, so a
        -- later payment past N fires nothing (the rulings of 2024-07-26).
        TriggerCondition.PlayerExpends (PlayerExpends.MkPlayerExpends relation n) -> case event of
          GameEvent.Expended ev ->
            Expended.before ev < n
              && Expended.after ev >= n
              && PlayerRelation.holds (Game.teams gs) relation you (Expended.player ev)
          _ -> False
        -- CR 706.2: one die's RESULT, after every modifier, or one roll's
        -- natural result where the condition reads that, compares as stated with
        -- the stated number or the die's highest, the roller read against CR
        -- 109.5's "you" as PlayerActs does. Per die rather than per instruction, since each die
        -- is its own roll, and each reroll is one too, read at the face it came up
        -- (docs/decisions/which-result-a-rerolls-trigger-reads.md). A roll to
        -- visit is a die roll (CR 701.52a), so any roll reads its die too; only
        -- a roll to visit reads RolledToVisit, the one result CR 706.6 leaves
        -- it.
        TriggerCondition.PlayerRollsResult watched ->
          let statedFor settled number = case number of
                RolledNumber.Stated n -> n
                -- CR 706.1a: a dN's outcomes run from 1 to N.
                RolledNumber.Highest -> DieResult.sides settled
              rolledBy settled =
                DieResult.reading settled == RollTrigger.reading watched
                  && Filter.compares (RollTrigger.comparison watched) (toInteger (DieResult.result settled)) (toInteger (statedFor settled (RollTrigger.result watched)))
                  && PlayerRelation.holds (Game.teams gs) (RollTrigger.roller watched) you (DieResult.roller settled)
           in case (RollTrigger.roll watched, event) of
                (RollKind.AnyRoll, GameEvent.DieResultSettled settled) -> rolledBy settled
                (RollKind.ToVisit, GameEvent.RolledToVisit rolled) -> rolledBy rolled
                _ -> False
        -- CR 702.159a / 701.52a: its controller rolled to visit, and the result is
        -- lit up on this Attraction. The lights are its printing's (Game.lightsOf);
        -- being an Attraction is read off CR 603.10's board, which
        -- data/scenarios/attraction's
        -- cr-701-52a-an-attraction-that-is-no-longer-an-artifact-is-not-visited
        -- proves.
        TriggerCondition.Visit -> case event of
          GameEvent.RolledToVisit rolled ->
            DieResult.roller rolled == you
              && Set.member (DieResult.result rolled) (Game.lightsOf bearer gs)
              && maybe False (Set.member Subtype.Attraction . PC.subtypes . BattlefieldCandidate.characteristics) (Map.lookup bearer board)
          _ -> False
        -- CR 311.7: chaos ensued, whether the planar die's chaos symbol (CR 901.9b)
        -- or a resolving spell or ability said so; chaos ensuing for one particular
        -- object reaches that object's chaos ability alone (The Fertile Lands of
        -- Saulvinia's ruling). eventTriggersGiven's `chaosEnsuedOn` offers a plane
        -- still in its planar deck.
        TriggerCondition.ChaosEnsues -> case event of
          GameEvent.ChaosEnsued on -> maybe True (== bearer) on
          _ -> False
        -- "At the beginning of the game": a new game, a restart (CR 728.1) or a
        -- subgame (CR 730.2) began (Parun.Engine.Setup.beginGame).
        TriggerCondition.GameBegins -> case event of
          GameEvent.GameBegan -> True
          _ -> False
        -- CR 732.1a: either direction, never the game's first designation, which
        -- Parun.Engine.Daytime.becomes records no event for.
        TriggerCondition.DaytimeChanges -> case event of
          GameEvent.DaytimeChanged _ -> True
          _ -> False
        -- CR 701.38a / 701.38c: any vote, whoever cast its ballots.
        TriggerCondition.PlayersFinishVoting -> case event of
          GameEvent.VoteFinished _ -> True
          _ -> False
        -- CR 901.8 / 901.9c: the roller, read against CR 109.5's "you" as
        -- PlayerActs does, rolled the planar die, or rolled the stated face as
        -- the roll's result, which a reroll's event carries none of
        -- (docs/decisions/which-face-of-a-rerolled-planar-die-a-trigger-reads.md).
        TriggerCondition.PlayerRollsPlanarDie wanted -> case event of
          GameEvent.PlanarDieRolled rolled -> Foldable.all ((== PlanarDieRolled.face rolled) . Just) (PlanarDieTrigger.face wanted) && PlayerRelation.holds (Game.teams gs) (PlanarDieTrigger.player wanted) you (PlanarDieRolled.roller rolled)
          _ -> False
        -- CR 701.32b / 904.9: "When you set this scheme in motion", against the
        -- event naming this very scheme -- and CR 312.5's encounter and CR 701.31d's
        -- "When you planeswalk to", the same move off a planar deck.
        --
        -- A Matching subject is My Laughter Echoes' "whenever you set a non-ongoing
        -- scheme in motion": the player is CR 109.5's "you", and CR 314.4 has the
        -- bearer face up as the scheme was set, read off the game filed after that
        -- one event (CR 701.32c sets several one at a time) -- proved by
        -- data/scenarios/archenemy/cr-701-32c-my-laughter-echoes-misses-the-scheme-set-in-motion-before-it.json.
        TriggerCondition.TurnedUpOffDeck subject -> case event of
          GameEvent.TurnedUpOffDeck e -> case subject of
            ActingPermanent.Self -> TurnedUpOffDeck.card e == bearer
            ActingPermanent.Matching f ->
              TurnedUpOffDeck.player e == you
                && Set.member bearer (GameState.command atEvent)
                && maybe False (\view -> Filter.matches bearerContext view f) (Projection.viewWithLastKnown (TurnedUpOffDeck.card e) gs (TurnedUpOffDeck.card e))
          _ -> False
        -- CR 701.31d: "When you planeswalk away from [this plane]", against the
        -- planeswalk naming this very plane among those walked away from. The bearer
        -- is the id it had face up, which eventTriggersGiven's `walkedAwayFrom` offers.
        TriggerCondition.SelfPlaneswalkedAwayFrom -> case event of
          GameEvent.TurnedUpOffDeck e -> Set.member bearer (TurnedUpOffDeck.awayFrom e)
          _ -> False
        -- CR 705.2: this player won or lost a coin flip, the relation reading the
        -- flipper against CR 109.5's "you" as PlayerActs does. Tavern Scoundrel is
        -- the You form of a win and Karplusan Minotaur of a loss.
        --
        -- The OUTCOME is a bar here, where PlayerAction.RollDice deliberately has none: CR
        -- 705.2 names the win itself, so a lost flip is a recorded event a win must not
        -- match. CR 705.2's last sentence is why one seat answers -- "no other players
        -- are involved" -- so the losing side of a won flip is nobody.
        --
        -- A flip with NO outcome (CR 705.2's first sentence) is neither won nor lost:
        -- Nothing is the flip nobody called, where Just False is the call that missed,
        -- and it answers False under either outcome. That is what makes
        -- CoinFlipped.won's Maybe observable.
        TriggerCondition.FlipsCoin (CoinFlipTrigger.MkCoinFlipTrigger relation outcome) -> case event of
          GameEvent.CoinFlipped flipped ->
            CoinFlipped.won flipped == Just (outcome == FlipOutcome.Won)
              && PlayerRelation.holds (Game.teams gs) relation you (CoinFlipped.flipper flipped)
          _ -> False
        -- CR 702.170a / 702.170c: the bearer's own card became plotted. Self-scoped, so the
        -- match is the id and nothing else -- and the id the event carries is the
        -- CR 400.7 incarnation in exile, which is the bearer here because
        -- Event.eventTriggers finds this ability through its exile scan rather than
        -- on the battlefield (zonesTriggeredFrom below).
        TriggerCondition.SelfBecomesPlotted -> case event of
          GameEvent.Plotted plotted -> plotted == bearer
          _ -> False
        -- CR 701.3a read from the HOST (a Host end): something became attached to the
        -- BEARER, and the Filter narrows WHAT. Two questions, and the split is the condition's
        -- shape -- a bare id comparison for the host (a Self Enters) and a Filter
        -- read for the attachment (a Matching TurnedFaceUp's), which is why the
        -- condition carries one Filter and matches on two objects.
        --
        -- Recipient.objectOf and not equality on the whole Recipient: CR 701.3a's
        -- destination is tagged by the attaching permanent's own rules text
        -- (Parun.Engine.Attach.attachmentFor), so an Aura arrives as a ToCreature and
        -- an Equipment as a ToCreature while nothing promises the bearer would be
        -- named the same way twice. A ToPlayer host has no object and declines here,
        -- which is right: the bearer of this condition is a permanent.
        --
        -- Every Attaches read is off `board`, CR 603.10's battlefield immediately
        -- after the event (CR 603.2e), since what follows can move control or shed
        -- an Aura before the scan. The scenarios
        -- siona-makes-a-soldier-though-blue-ward-then-costs-her-controller-the-creature,
        -- siona-makes-a-soldier-though-the-same-eureka-then-costs-her-controller-the-creature
        -- and
        -- siona-makes-one-soldier-when-eureka-gives-her-controller-the-creature-between-two-auras
        -- prove it. The Neither end's context is framed on that game by the same rule,
        -- which no scenario tells apart.
        --
        -- CR 701.3a read from the ATTACHMENT (an Attachment end): the BEARER became
        -- attached, and the Filter narrows what it went ONTO. The Host end's mirror,
        -- and the two questions swap sides -- a bare id comparison for the attachment, a Filter
        -- read for the host.
        --
        -- Recipient.objectOf and not equality on the whole Recipient, the Host end's
        -- reason. A ToPlayer host declines here: CR 702.5a's enchanted player is no
        -- object for the Filter to read, and Enormous Energy Blade's "a creature" would
        -- not admit one anyway. That decline is what makes the host binding guaranteed
        -- given a match, which eventBindingSlots needs.
        --
        -- CR 701.3d read from the attachment (Unattaches): the BEARER became
        -- unattached, and the Filter narrows what it came OFF. Structurally the
        -- Attachment end with the other event, which is what the two rules are.
        --
        -- viewWithLastKnown, not the board after the event, is load-bearing: CR 701.3d
        -- counts the HOST leaving its zone as becoming unattached, so the ordinary case
        -- is a host that no longer exists, and CR 603.10c is the rule that says this
        -- ability looks back at it.
        --
        -- A Host bearer becoming UNattached (CR 701.3d read from the host) is the
        -- same comparison over the other event; no card prints it.
        --
        -- CR 603.2 read by a bystander (Neither): no id comparison, a Filter at each
        -- end. The host's reads the attachment at Binding.attachingObject, Eriette,
        -- the Beguiler's "less than or equal to that Aura's mana value"; a player
        -- host declines, the Attachment end's reason.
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
        -- CR 123.3: a player the relation names put a sticker of one of these kinds
        -- on an object the filter admits, read as it is or as it last was.
        TriggerCondition.PlacesSticker (PlacesSticker.MkPlacesSticker relation kinds onto) -> case event of
          GameEvent.StickerPut put ->
            PlayerRelation.holds (Game.teams gs) relation you (StickerPut.placer put)
              && Set.member (StickerPut.kind put) kinds
              && case Projection.viewWithLastKnown (StickerPut.object put) gs (StickerPut.object put) of
                Nothing -> False
                Just view -> Filter.matches bearerContext view onto
          _ -> False

-- CR 106.12a's second half: did an activation that produced @produced@ produce
-- the mana this condition specified? The narrowing half of the
-- TappedForMana arm above, where PlayerRelation.holds and
-- Filter.matches are the other two.
--
-- CR 607.2d's link is resolved by reading ObjectChoices.colors off the BEARER,
-- which is the object the triggered ability is on: Gauntlet of Power's "of the
-- chosen color" means the colour its own "As this artifact enters, choose a
-- color" settled. Parun.Engine.Production.produced resolves ManaProduction.Chosen
-- the same way and off the same field, and a permanent with nothing chosen
-- narrows to nothing here for that function's reason -- a colour the engine
-- invented would be a player's choice made for them.
--
-- EXHAUSTIVE with no wildcard: a specification the rule adds owes an answer
-- here, and -Werror is what makes it.
producedSpecified :: GameState.GameState -> ObjectId.ObjectId -> ManaSpecification.ManaSpecification -> Set.Set ManaType.ManaType -> Bool
producedSpecified gs bearer specified produced = case specified of
  -- CR 106.12a's first half, "is tapped for mana": Parun.Engine.Cost.applyManaTriggers
  -- records the event only where the activation produced mana, so there is
  -- nothing left to ask.
  ManaSpecification.AnyMana -> True
  ManaSpecification.ChosenColor ->
    Foldable.any (\color -> Set.member (ManaType.Colored color) produced) (Maybe.fromMaybe Set.empty (Game.currentChoice Chosen.Colors bearer gs))
  -- data/scenarios/ultima-origin-of-oblivion/ prove it for colorless.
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
    Monad.guard (Recipient.playerOf (DamageEvent.target ev) == Just (LifeChange.player change) && not (DamageEvent.dealtByInfect ev))
    pure dealt
  _ -> []

-- CR 603.2c: whether one damager's damage in an event is one occurrence of the
-- trigger, however many recipients it reached.
damageBatched :: DamageTrigger.DamageTrigger -> Bool
damageBatched watched = Set.null (DamageTrigger.recipients watched) || DamageTrigger.frequency watched == TriggerFrequency.FirstTimeEachTurn || DamageTrigger.batching watched == Batching.OneOrMore

-- CR 609.1: whether a CausedBy condition admits `cause` -- its controller
-- related as stated to CR 109.5's "you", under a sourceKeyword an ability of
-- the bearer that a keyword of the family represents (CR 702.72c), under a
-- sourceKind a spell or ability of that kind (CR 112.1 / 113.3), and under a
-- sourceFilter one whose source the Filter admits as it stood when the event
-- happened, `atEvent` (CR 113.7). data/scenarios/keyword-trigger's Mistbind
-- Clique scenarios prove the second clause, the firesong-and-sunspeaker
-- scenarios the last two.
causeAdmitted :: Filter.Context -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> CausedBy.CausedBy condition -> Cause.Cause -> Bool
causeAdmitted context atEvent gs bearer you narrowed cause =
  PlayerRelation.holds (Game.teams gs) (CausedBy.controller narrowed) you (Cause.controller cause)
    && Foldable.all (\family -> Cause.source cause == bearer && Cause.keyword cause == Just family) (CausedBy.sourceKeyword narrowed)
    && Foldable.all (\kind -> Cause.kind cause == Just kind) (CausedBy.sourceKind narrowed)
    && Foldable.all (\f -> maybe False (\view -> Filter.matches context view f) (Projection.viewWithLastKnownAnywhere atEvent (Cause.source cause))) (CausedBy.sourceFilter narrowed)

-- CR 607.2a: `context` with the played card, as `arrived`, still in the
-- bearer's pile it left (`link`, off the play's event), so an
-- IsExiledWithSource reads the card as it was in exile (Voltaic Visionary's
-- "a card exiled with this creature"). The scenarios named for Voltaic
-- Visionary prove it.
leftPile :: GameState.GameState -> ObjectId.ObjectId -> Maybe ExileLink.ExileLink -> ObjectId.ObjectId -> Filter.Context -> Filter.Context
leftPile gs bearer link arrived context = case Game.linkSeenBy bearer gs =<< link of
  Just l -> context {Filter.sourceExiled = Map.insert arrived l (Filter.sourceExiled context)}
  Nothing -> context

-- CR 603.10: an activated ability's view with its source's attachments as they
-- stood immediately after the activation: the board sample's for a permanent on
-- it, none for a source the costs had already taken away.
attachedAtEvent :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> GameState.GameState -> Filter.View -> Filter.View
attachedAtEvent board atEvent gs view =
  let attach source = case Filter.identity source of
        Just oid
          | Just candidate <- Map.lookup oid board -> source {Filter.attachedViews = Filter.attachedViews (Projection.sampledView board atEvent oid candidate gs)}
          | Maybe.isNothing (Game.lookupObject oid atEvent) -> source {Filter.attachedViews = []}
        _ -> source
   in view {Filter.abilitySource = fmap attach (Filter.abilitySource view)}
