{-# LANGUAGE Safe #-}

-- The trigger scan (CR 603.2, CR 603.10): which abilities trigger on a batch of
-- events, the look-back and batch scoping that decide where a source is read
-- from, delayed triggers coming due, and the state triggers. Asks
-- Parun.Engine.Event.Match per condition and Parun.Engine.Event.Binding per
-- match. Split out of Parun.Engine.Event.Core for size; nothing here raises an
-- event, so it sits beside the loop rather than above it.
module Parun.Engine.Event.Trigger where

import Control.Monad ((>=>))
import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Lazy as Map.Lazy
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Semigroup as Semigroup
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Battle as Battle
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.EffectZone as EffectZone
import qualified Parun.Engine.Event.Binding as Event.Binding
import qualified Parun.Engine.Event.Match as Match
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.PlayerDesignation as PlayerDesignation
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Referent as Referent
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Vanguard as Vanguard
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilityPutOntoStack as AbilityPutOntoStack
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.Announced as Announced
import qualified Parun.Types.AttachDirection as AttachDirection
import qualified Parun.Types.AttachmentTrigger as AttachmentTrigger
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackedTrigger as AttackedTrigger
import qualified Parun.Types.AttackerBlocked as AttackerBlocked
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.AttackerUnblocked as AttackerUnblocked
import qualified Parun.Types.Ballot as Ballot
import qualified Parun.Types.BallotChoice as BallotChoice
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
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.BlocksDeclared as BlocksDeclared
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardAbilities as CardAbilities
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.ChoseSecretly as ChoseSecretly
import qualified Parun.Types.ClassLevelChange as ClassLevelChange
import qualified Parun.Types.CoinFlipped as CoinFlipped
import qualified Parun.Types.CommittedCrime as CommittedCrime
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.ControlChanged as ControlChanged
import qualified Parun.Types.ControlDirection as ControlDirection
import qualified Parun.Types.ControlSubject as ControlSubject
import qualified Parun.Types.ControlTrigger as ControlTrigger
import qualified Parun.Types.Convoking as Convoking
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.CounterChange as CounterChange
import qualified Parun.Types.CounterGrouping as CounterGrouping
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.Countering as Countering
import qualified Parun.Types.CountersPlaced as CountersPlaced
import qualified Parun.Types.Crewing as Crewing
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamagePrevented as DamagePrevented
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.Discarded as Discarded
import qualified Parun.Types.Drew as Drew
import qualified Parun.Types.Enlisted as Enlisted
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Expended as Expended
import qualified Parun.Types.Exploited as Exploited
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FacedDilemma as FacedDilemma
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HalfUnlocked as HalfUnlocked
import qualified Parun.Types.HeldBoard as HeldBoard
import qualified Parun.Types.KeptDrawUnrevealed as KeptDrawUnrevealed
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.LandPlayed as LandPlayed
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Looked as Looked
import qualified Parun.Types.ManaAbilityResolved as ManaAbilityResolved
import qualified Parun.Types.ManaAdded as ManaAdded
import qualified Parun.Types.ManifestedDread as ManifestedDread
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Mentored as Mentored
import qualified Parun.Types.MillTrigger as MillTrigger
import qualified Parun.Types.Milled as Milled
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.MulliganDeclared as MulliganDeclared
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.PendingTrigger as PendingTrigger
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Types.PermanentWasSacrificed as PermanentWasSacrificed
import qualified Parun.Types.PlanarDieRolled as PlanarDieRolled
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerCountersPlaced as PlayerCountersPlaced
import qualified Parun.Types.PlayerCountersRemoved as PlayerCountersRemoved
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerated as Regenerated
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.Saddling as Saddling
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SecretChoice as SecretChoice
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.SpellWasCopied as SpellWasCopied
import qualified Parun.Types.StateTrigger as StateTrigger
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.StickerPut as StickerPut
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TappedForMana as TappedForMana
import qualified Parun.Types.TappedToPay as TappedToPay
import qualified Parun.Types.Transformed as Transformed
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerEntry as TriggerEntry
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnWindow as TurnWindow
import qualified Parun.Types.TurnedFaceUp as TurnedFaceUp
import qualified Parun.Types.TurnedUpOffDeck as TurnedUpOffDeck
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.UnblockedTrigger as UnblockedTrigger
import qualified Parun.Types.VentureMarkerEntered as VentureMarkerEntered
import qualified Parun.Types.VoteFinished as VoteFinished
import qualified Parun.Types.Voted as Voted
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- CR 603.10's "objects that exist immediately after an event", taken of the
-- battlefield: every permanent standing on it, the player controlling it, the
-- projection its abilities are read out of, what is attached to it, and its
-- counters.
--
-- The whole battlefield rather than a diff or an overrides-only map, because all
-- five of the answers the scan wants can move and only a full reading tells
-- "unchanged" from "not there". The controller half is the one that used to be
-- kept alone, as a layer-2 overrides map; folding it in here costs nothing extra,
-- since the projection this walks is the same one the controller walk needs.
--
-- Projected ONCE for the whole board rather than per permanent, Projection.project
-- rerunning the whole-board gather fold on every call. Twice where the event
-- earned a player a designation, which CR 702.131d and CR 702.195c apply first.
--
-- CR 611.2b: a duration the event itself ended is over by then, though the
-- settle has yet to sweep it. data/scenarios/leaves-trigger/cr-603-10-a-sludge-strider-handed-back-sees-the-artifact-that-left-not-the-one-that-entered.json
-- proves it.
battlefieldCandidates :: GameState.GameState -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics)
battlefieldCandidates unswept =
  let gs = Expiry.sweep Expiry.Settle unswept
      pcs = Projection.projectAll gs
      sampled board = battlefieldCandidatesGiven board (Projection.controlGrants gs)
   in case PlayerDesignation.owing pcs gs of
        Nothing -> sampled pcs gs
        Just designated -> sampled (Projection.projectAll designated) designated

-- The same sample over a board and grant list the caller already took of that
-- same `gs`. An empty board (Snapshot.onDemand's) is projected here whole, and
-- a permanent the board misses afresh (Projection.projectGiven).
battlefieldCandidatesGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [Projection.ControlGrant] -> GameState.GameState -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics)
battlefieldCandidatesGiven pcs grants gs =
  let projected = if Map.null pcs then Projection.projectAll gs else pcs
   in Map.fromList
        ( Maybe.mapMaybe
            (\oid -> fmap (\ctrl -> (oid, BattlefieldCandidate.MkBattlefieldCandidate {BattlefieldCandidate.controller = ctrl, BattlefieldCandidate.characteristics = Projection.projectGiven projected oid gs, BattlefieldCandidate.attached = Game.attachments oid gs, BattlefieldCandidate.counters = Projection.countersOf oid gs})) (Projection.controllerOfGiven grants oid gs))
            (Set.toAscList (GameState.battlefield gs))
        )

-- CR 702.70a: a keyword can BE a triggered ability, so a permanent's
-- abilities are its printed-and-granted ones plus the ones rule 702 mints
-- from its keywords. Derived from POST-LAYER counts, so Humility takes them
-- away and a layer-6 grant adds them without special-casing. Shared by both
-- candidate sources, so a live and a last-known permanent read alike.
-- CR 310.12b's Siege ability is minted off the same finished projection, rule
-- 310 giving it and no card printing it; Battle.triggeredAbilitiesOf reads
-- PC.lostAbilities, so Humility takes it like the keywords, and the scan
-- never learns which rule produced any of these.
--
-- Through Projection.mintedTriggeredAbilitiesOf, which applies no CR 612 text
-- change to the words rule 702 writes (CR 702.1). Rule 310.12b's Siege ability is minted without
-- that function too.
abilitiesOf :: PC.ProjectedCharacteristics -> [TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)]
abilitiesOf pc = PC.triggeredAbilities pc <> Projection.mintedTriggeredAbilitiesOf pc <> Battle.triggeredAbilitiesOf pc

-- CR 113.6m's "functions ONLY in that zone", asked of a permanent read AS
-- BEING ON THE BATTLEFIELD: a Squee, Goblin Nabob standing there does not
-- see its own upkeep, because the ability that watches for it functions in
-- the graveyard. The mirror of the filter
-- Parun.Engine.Activatable.abilitiesForGiven puts on its battlefield arm.
--
-- Applied to every reading that says "this permanent was on the
-- battlefield": the live `onBattlefield` set, eventTriggersGiven's two
-- group-scoped unions (`laterGroups` and `sameGroup`), which recover a permanent that WAS
-- on the battlefield at this event and has left by the CR 117.5 boundary,
-- and `leftBattlefield` -- CR 603.10a's look-back at the permanent THIS
-- event removed. Last known information (CR 608.2h) is how a departed
-- permanent is read, not a statement about which zone it is being read IN,
-- so the zone CR 113.6m compares against is the battlefield either way.
--
-- Safe for `leftBattlefield` because `zonesFunctionedIn`'s
-- `conditionPutsSelfInto` reads the rule's own exception: a dies trigger
-- whose effect names the graveyard it just died into is exempted back to
-- the battlefield default, the same way `enchantedObjectLeaves` exempts an
-- Aura's own death trigger. Endless Cockroaches ("when this creature dies,
-- return it to its owner's hand") is the shape the rule means, though its
-- own payload never reaches the exception today: its effect states no
-- ORIGIN, which is the zone CR 113.6m pins to, so
-- Parun.Engine.EffectZone.zonesFunctionedFrom already names no zone for it
-- (Parun.ZoneTriggerSpec's `becameSlotSpec` proves the trigger fires either
-- way). Ivory Gargoyle's delayed-trigger pair (CR 113.6m's final
-- sentence, #2500) is what reaches the exception instead, its delayed
-- payload stating the graveyard it moves the card out of:
-- `Parun.LeavesTriggerSpec.ivoryGargoyleSpec` proves a mutation dropping the
-- exception empties this event's own candidate list.
--
-- The delayed map is the projection's too (CR 707.2), so a copy reads the
-- text it copied. A granted ability's arm carries its delayed ability
-- (Parun.AbilitySlotLintSpec's quoted-arm lint) and EffectZone reads it off
-- the arm, so the host's map never has to hold the grantor's text;
-- a lending card's is filed in it under that card's name
-- (Binding.delayedAsRead).
-- Parun.Engine.Activatable.abilitiesForGiven carries the same pairing and
-- the same note.
battlefieldAbilitiesOf :: PC.ProjectedCharacteristics -> [(TriggerCondition.TriggerCondition, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))]
battlefieldAbilitiesOf pc = Maybe.mapMaybe (functionsIn (PC.subtypes pc) (PC.delayedAbilities pc) Zone.Battlefield) (abilitiesOf pc)

-- CR 603.10's first sentence, per EVENT GROUP: the permanents that existed
-- immediately after the event, with the abilities and the CR 603.3a
-- controller each of them had THEN. The three readings the live board gets
-- wrong are the three this recovers, and each has a board that tells them
-- apart: a permanent that entered later in the batch was not there to be
-- checked against an earlier event, one whose abilities were stripped after
-- the event still triggered on it (Parun.TriggerSpec's "abilities as of the
-- event"), and one whose layer-2 controller changed after it (CR 514.2's
-- "until end of turn" ending between CR 514.1's discard and CR 514.3a's
-- placement) triggered under the old one.
--
-- Out of the record and into the pair the rest of the scan's unions use.
-- Only the STORED shape is named (#126); eventTriggersGiven's `candidates`
-- unions this with sibling maps that are computed there and never serialized.
--
-- `battlefieldAt` is the sample, and its fallback to the LIVE board is the
-- honest reading for an event this module never recorded: a fixture that
-- appends to the log directly has no sampled board, and the game as it
-- stands is the only one there is. Lazy, so a scan whose every group is
-- sampled never projects it.
onBattlefieldOf :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> Map.Map ObjectId.ObjectId (PlayerId.PlayerId, [(TriggerCondition.TriggerCondition, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))])
onBattlefieldOf =
  Map.map
    (\candidate -> (BattlefieldCandidate.controller candidate, battlefieldAbilitiesOf (BattlefieldCandidate.characteristics candidate)))

-- The trigger sources an event scan reads off the game as it stands rather
-- than off an event: the zones CR 113.6 lets a non-permanent's abilities
-- function in. Each is a function of the board alone, so many scans of one
-- board share one (Mana.triggeredYields), and eventTriggersGiven's `commandAt`
-- takes `standingCommand` alone of each filed board: the fields stay lazy.
data Standing = MkStanding
  { standingGraveyards :: Map.Map ObjectId.ObjectId (PlayerId.PlayerId, [(TriggerCondition.TriggerCondition, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))]),
    standingExile :: Map.Map ObjectId.ObjectId (PlayerId.PlayerId, [(TriggerCondition.TriggerCondition, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))]),
    standingStated :: Map.Map ObjectId.ObjectId (PlayerId.PlayerId, [(TriggerCondition.TriggerCondition, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))]),
    standingCommand :: Map.Map ObjectId.ObjectId (PlayerId.PlayerId, [(TriggerCondition.TriggerCondition, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))])
  }

-- `gs`'s Standing.
standingOf :: GameState.GameState -> Standing
standingOf gs =
  let -- CR 113.6k and CR 113.6m: every card in every graveyard carrying at least
      -- one ability those rules put there. The one source that widens the SCANNED
      -- ZONE rather than recovering an object an event names, which is why the
      -- walk itself happens once outside the event loop; what an individual event
      -- may see of the answer is eventTriggersGiven's `arrivedLater` subtraction.
      --
      -- Narrow by construction, which keeps a large graveyard cheap: membership is
      -- decided by `functionsIn` over the card's ability face first
      -- (Projection.abilityFaceOf: the printing with any copy stamp laid over it,
      -- so a duplicate of a Clone of Bloodghast passes) -- a total case over a
      -- closed condition type and a walk of the ability's own effects, no
      -- projection and no board walk -- and only a card passing it, or any card
      -- while a grant of a keyword minting one is in force
      -- (`graveyardGrantInForce`), is projected.
      -- Cards contributing nothing are dropped rather than carried as empty
      -- entries.
      --
      -- The abilities offered are the PROJECTION's (CR 613.1 names no zone), so
      -- Yixlid Jailer's "cards in graveyards lose all abilities" silences them --
      -- Parun.ZoneTriggerSpec's "CR 613.1f Yixlid Jailer keeps a milled Narcomoeba
      -- from triggering" proves it. A card whose ability face has no such
      -- ability is projected only while a keyword grant or a triggered-ability
      -- grant is in force (`graveyardGrantInForce`), which is how Kami of
      -- Mourning's perpetual grant is seen -- Parun.ZoneTriggerSpec's "CR 113.6m a
      -- Kami of Mourning grant returns the card when a greater creature dies".
      -- The controller is the OWNER, CR 113.8's second clause: a card in a
      -- graveyard has no controller (CR 108.4).
      --
      -- CR 603.10a does not apply to what this serves -- a card ENTERING a
      -- graveyard is on none of its look-back list -- so CR 603.10's normal first
      -- sentence governs: an event is checked against the objects that existed
      -- immediately after IT, not against the board at the end of the batch. This
      -- read is the whole graveyard as it stands, so eventTriggersGiven's
      -- `arrivedLater` narrows it per event group. A card that has left the
      -- graveyard by the boundary is the one this read cannot reach;
      -- eventTriggersGiven's `leftZone` is its source, and `ceased` a token's.
      --
      -- Its `_ -> Nothing` arm is what keeps the two disjoint: `Game.lookupObject`
      -- fails for an id that has ceased, and a ceased id is exactly the one the
      -- other source answers for.
      --
      -- The KEYWORD-MINTED abilities join the printed ones and are NOT filtered by
      -- `functionsIn`, `exileCandidate`'s split below and for its reason: CR
      -- 702.59a states the zone itself -- "functions only while the card with
      -- recover is in a player's graveyard" -- so rule 113.6's default has already
      -- been overridden by the rule that mints it.
      -- Parun.Engine.Keyword.graveyardTriggeredAbilitiesOf is what decides which
      -- keywords reach this: recover, and CR 702.55a's haunt on an instant or
      -- sorcery -- which is why it is handed the face's card TYPES as well.
      graveyardCandidate oid = case Game.lookupObject oid gs of
        Just obj
          | Just face <- Projection.abilityFaceOf oid obj gs ->
              let inGraveyard subtypes cardTypes triggered keywords = Maybe.mapMaybe (functionsIn subtypes (Face.delayedAbilities face) Zone.Graveyard) triggered <> fmap whole (Keyword.graveyardTriggeredAbilitiesOf cardTypes keywords)
               in case inGraveyard (Set.fromList (TypeLine.subtypes (Face.typeLine face))) (TypeLine.types (Face.typeLine face)) (Face.triggeredAbilities face) (Face.keywordSet face) of
                    [] | not graveyardGrantInForce -> Nothing
                    _ ->
                      let pc = Projection.project oid gs
                       in case inGraveyard (PC.subtypes pc) (PC.cardTypes pc) (PC.triggeredAbilities pc) (Map.keysSet (PC.keywords pc)) of
                            [] -> Nothing
                            abilities -> Just (oid, (Object.owner obj, abilities))
        _ -> Nothing
      -- Does anything grant a keyword that mints a graveyard trigger? A thunk,
      -- `exileGrantInForce`'s twin. Haunt mints only on an instant or sorcery,
      -- so the roster is asked with both types: a superset.
      -- A triggered ability granted outright counts too (CR 613.1f), in the same
      -- walk.
      graveyardGrantInForce = Projection.mintingOrTriggeredGrantInForce (Keyword.graveyardTriggeredAbilitiesOf Projection.spellStaticTypes) gs
      inGraveyards =
        Map.fromList
          (Foldable.concatMap (Maybe.mapMaybe graveyardCandidate . Foldable.toList) (Map.elems (GameState.graveyard gs)))
      -- CR 113.6k's third zone, `inGraveyards` one zone over: every card in exile
      -- carrying an ability that functions from there. Rule 702.55c is the
      -- sentence it exists for -- "triggered abilities of cards with haunt that
      -- refer to the haunted creature can trigger in the exile zone" -- and CR
      -- 113.6k's own example is the card that bears one.
      --
      -- FILTERED BY `functionsIn`, unlike the command zone's source: there the rule
      -- at issue is CR 113.6p, which is about the OBJECT, and every emblem or
      -- vanguard ability would fail a condition test; here the rule at issue IS CR
      -- 113.6k, so the filter is the gate itself. Without it an exiled Doomed
      -- Traveler would be offered its dies trigger, and an exiled Desolation Twin
      -- its cast trigger, from a zone CR 113.6 says neither functions in.
      --
      -- ONE STANDING SCAN over the whole zone, computed outside the event loop for
      -- `inGraveyards`' reason: a haunting card sits in exile indefinitely and no
      -- event names it, so nothing narrower could find it.
      --
      -- Abilities come from the PROJECTION (CR 613.1 names no zone), so Delay's
      -- "it gains suspend" mints suspend's two triggered abilities on the card it
      -- exiled -- data/scenarios/special-action/cr-702-62a-the-countered-spell-*.json proves it.
      -- Gated so the scan does not project every exiled card: a card is
      -- projected only when its ability face (Projection.abilityFaceOf) yields
      -- such an ability, some grantor writes a keyword that mints one,
      -- or some grantor hands out a triggered ability (`exileGrantInForce`).
      --
      -- The controller is the OWNER (CR 108.4a), for `inGraveyards`' reason: CR
      -- 108.4 gives a card in exile no controller at all, so Blind Hunter's "you
      -- gain 2 life" pays the player who owns the haunting card.
      -- A card exiled FACE DOWN is skipped: CR 406.3a leaves it no
      -- characteristics, so it bears no ability to function from anywhere. The
      -- sibling gates are Parun.Engine.Projection's, which drop the same card's
      -- static abilities and replacement rows. A REGRESSION FENCE rather than a
      -- proof: no card in data/cards both reaches exile face down and prints a
      -- triggered ability that functions there -- parun's face-down exilers are
      -- foretell (CR 702.143a), Ignorant Bliss and Extract Power -- so removing
      -- this guard leaves the suite green.
      --
      -- The KEYWORD-MINTED abilities join the printed ones and are NOT filtered
      -- by `functionsIn`, which is the whole difference between the two halves
      -- of this list: CR 702.62a states the zone itself -- "the second and third
      -- are triggered abilities that FUNCTION IN THE EXILE ZONE" -- so rule
      -- 113.6's default has already been overridden by the rule that mints them,
      -- and asking again would only re-derive it from a condition (an upkeep)
      -- that says nothing about exile. Parun.Engine.Keyword.exileTriggeredAbilitiesOf
      -- is what decides which keywords reach this: suspend. CR 702.35a's
      -- madness trigger is `exiledForMadness`'s, off the discard event.
      exileCandidate oid = case Game.lookupObject oid gs of
        Just obj
          | not (Object.exiledFaceDown obj),
            Just face <- Projection.abilityFaceOf oid obj gs ->
              let inExileZone subtypes triggered keywords = Maybe.mapMaybe (functionsIn subtypes (Face.delayedAbilities face) Zone.Exile) triggered <> fmap whole (Keyword.exileTriggeredAbilitiesOf keywords)
                  onFace = inExileZone (Set.fromList (TypeLine.subtypes (Face.typeLine face))) (Face.triggeredAbilities face) (Face.keywords face)
               in if Foldable.null onFace && not exileGrantInForce
                    then Nothing
                    else
                      let pc = Projection.project oid gs
                       in case inExileZone (PC.subtypes pc) (PC.triggeredAbilities pc) (PC.keywords pc) of
                            [] -> Nothing
                            abilities -> Just (oid, (Object.owner obj, abilities))
        _ -> Nothing
      -- Does anything grant a keyword that mints an exile trigger, or a triggered
      -- ability outright? A thunk:
      -- only an exiled card whose ability face yields none forces it.
      exileGrantInForce = Projection.mintingOrTriggeredGrantInForce (Keyword.exileTriggeredAbilitiesOf . Map.fromSet (const 1)) gs
      inExile = Map.fromList (Maybe.mapMaybe exileCandidate (Set.toAscList (GameState.exile gs)))
      -- CR 113.6b's zones that no source above stands in: a card in a hand, a
      -- library, the ante zone or the command zone, or a spell on the stack,
      -- whose triggered ability STATES that it functions there (Summitfest
      -- Closing Ceremony's covercast). The battlefield, graveyard and exile
      -- sources need nothing new, since `functionsIn` answers the stated set.
      --
      -- ONE STANDING SCAN, `inExile`'s shape and for its reason: the card sits
      -- in its zone indefinitely and the event it watches names somebody else.
      -- Gated so the scan does not build a face for every card in every
      -- library (#1935's cost): Projection.mayStateZone's set of the printings
      -- whose faces state the zone first, and a card is projected only when its
      -- ability face states the zone it is in, or some grantor hands out a
      -- triggered ability that states a zone (`statedGrantInForce`). That grant
      -- limb is a REGRESSION FENCE rather than a proof: no card in data/cards
      -- grants a triggered ability that states its zones, so dropping it leaves
      -- the suite green.
      --
      -- The command zone's emblems, vanguards and planes are `inCommand`'s
      -- (CR 113.6p), so they are left out here and the two stay disjoint. A
      -- spell the event cast is `spellCast`'s too, and a revealed miracle
      -- `revealedInHand`'s; eventTriggersGiven's `candidates` lists both ahead
      -- of this, so the left bias hands that id their keyword-minted superset.
      --
      -- The controller is the OWNER off the stack (CR 113.8's second clause:
      -- CR 108.4 gives such a card no controller) and the spell's controller on
      -- it (CR 113.8's first).
      --
      -- Not implemented: Arena keeps a covercast trigger from a hidden zone
      -- hidden from opponents; here it is put on the stack in the open (#6391).
      statesHere zone = Foldable.any (Set.member zone . TriggeredAbility.functionsFrom) . Face.triggeredAbilities
      statingIn zone = Projection.statingPrintings (statesHere zone) gs
      statedCandidate zone stating oid = case Game.lookupObject oid gs of
        Just obj
          | statedGrantInForce || Projection.mayStateZone stating obj,
            Just face <- Projection.abilityFaceOf oid obj gs,
            statedGrantInForce || statesHere zone face,
            not (zone == Zone.Command && Vanguard.functionsFromCommandZone oid gs) ->
              let pc = Projection.project oid gs
                  controller = if zone == Zone.Stack then Maybe.fromMaybe (Object.owner obj) (Projection.controllerOf oid gs) else Object.owner obj
               in case Maybe.mapMaybe (functionsIn (PC.subtypes pc) (PC.delayedAbilities pc) zone) (PC.triggeredAbilities pc) of
                    [] -> Nothing
                    abilities -> Just (oid, (controller, abilities))
        _ -> Nothing
      statedGrantInForce =
        Projection.grantInForce
          ( \m -> case m of
              Modification.GainAbility (GrantedAbility.Triggered ability) -> not (Set.null (TriggeredAbility.functionsFrom ability))
              _ -> False
          )
          gs
      inStatedZones =
        Map.fromList
          ( Projection.foldZoneCards GameState.hand (Maybe.maybeToList . statedCandidate Zone.Hand (statingIn Zone.Hand)) gs
              <> Projection.foldZoneCards GameState.library (Maybe.maybeToList . statedCandidate Zone.Library (statingIn Zone.Library)) gs
              <> Maybe.mapMaybe (statedCandidate Zone.Stack (statingIn Zone.Stack)) (Game.allStacks gs)
              <> Maybe.mapMaybe (statedCandidate Zone.Command (statingIn Zone.Command)) (Set.toAscList (GameState.command gs))
              <> Maybe.mapMaybe (statedCandidate Zone.Ante (statingIn Zone.Ante)) (Set.toAscList (GameState.ante gs))
          )
      -- CR 114.4 / CR 113.6p: "abilities of emblems function in the command zone".
      -- The third source that widens the SCANNED ZONE rather than recovering an
      -- object an event names, so it is computed once outside the event loop as
      -- `onBattlefield` and `inGraveyards` are.
      --
      -- NOT filtered through `functionsIn`, where `inGraveyards` is. CR 113.6k
      -- decides one CONDITION at a time and answers for the ability's usual zone;
      -- CR 114.4 is about the OBJECT, and says every ability of this one functions
      -- here. Filtering would drop them all: an emblem's "at the beginning of your
      -- upkeep" is a condition that triggers perfectly well from the battlefield,
      -- so CR 113.6's default sends it there and the emblem would never be asked.
      --
      -- EMBLEMS AND VANGUARDS, where a graveyard walk takes the whole zone, for
      -- the reason Parun.Engine.CombatRestriction.inForce narrows the same walk:
      -- the command zone also holds a commander and a dungeon card, whose
      -- abilities CR 113.6 leaves functioning on the battlefield and CR 309.4c
      -- mints rather than prints. Vanguard.functionsFromCommandZone is that list
      -- (CR 113.6p), read the same way by all four walks over this zone, and
      -- reading the rulebook's own list is not casing on an effect's identity. CR
      -- 313.4 / CR 902.7 put the vanguard card on it in the same words -- "its
      -- triggered abilities may trigger" -- so it takes the same unfiltered walk
      -- and for the same reason.
      --
      -- The controller is the OWNER: CR 114.2 makes an emblem both owned and
      -- controlled by the player it was created for, and createEmblem leaves
      -- Object.enteredUnder empty so Projection.defaultControllerOf answers the
      -- same. CR 603.3a's control sample is not consulted, and cannot disagree:
      -- CR 110.2 gives a PERMANENT a controller, and CR 114.5 says an emblem is
      -- not one, so no layer-2 effect (CR 613.1b) has an emblem to move.
      --
      -- Abilities come from the emblem's own card, which is the whole of it (CR
      -- 114.3) -- no projection is involved: an emblem
      -- is not a creature, so the pool's CR 613.1f removers never reach it.
      -- CR 902.6 gives the vanguard card the same owner-is-controller answer CR
      -- 114.2 gives an emblem, so the two share this line as well: rule 902.6's
      -- "the controller of a face-up vanguard card is its owner". A face-up
      -- plane card's is the planar controller instead (CR 901.6), which
      -- Plane.commandControllerOf answers.
      commandCandidate oid = case Game.lookupObject oid gs of
        Nothing -> Nothing
        Just obj ->
          if not (Vanguard.functionsFromCommandZone oid gs)
            then Nothing
            else case Projection.abilityFaceOf oid obj gs of
              Nothing -> Nothing
              Just face -> case Face.triggeredAbilities face of
                [] -> Nothing
                abilities -> Just (oid, (Plane.commandControllerOf oid obj gs, fmap whole abilities))
      inCommand =
        Map.fromList
          (Maybe.mapMaybe commandCandidate (Set.toAscList (GameState.command gs)))
   in MkStanding
        { standingGraveyards = inGraveyards,
          standingExile = inExile,
          standingStated = inStatedZones,
          standingCommand = inCommand
        }

-- CR 603.10, FIRST sentence: the battlefield as it stood immediately after the
-- event `group` names, which is the board that rule checks a trigger condition
-- against. `recordEvent` files one sample per group; the live board answers for a
-- group no sample names, `eventTriggers`' fallback and its reason.
battlefieldAt :: EventGroup.EventGroup -> GameState.GameState -> Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics)
battlefieldAt group gs = Map.findWithDefault (battlefieldCandidates gs) group (Snapshots.battlefieldWhenTriggered (GameState.snapshots gs))

-- CR 113.7a: the delayed abilities `oid`'s rules text declared as an ability of
-- it triggered, which the pending trigger freezes (PendingTrigger.delayed). Read
-- off `board`, the CR 603.10 sample its abilities came from, so the rest of the
-- triggering resolution cannot change them, and off its projection or last known
-- information (Projection.delayedSnapshotOf) for a bearer the sample does not
-- hold. data/scenarios/copy's Mirrorweaved Clone of Harried Dronesmith
-- scenario proves the freeze, and its Protean Hydra and Synthetic Shifting
-- Sting scenario the sample's.
delayedAsTriggered :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> ObjectId.ObjectId -> GameState.GameState -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))
delayedAsTriggered board oid gs = maybe (Projection.delayedSnapshotOf oid gs) (PC.delayedAbilities . BattlefieldCandidate.characteristics) (Map.lookup oid board)

-- CR 603.10: the board "immediately after" a permanent entered includes what its
-- as-enters effects did, since they are part of the entry (CR 614.1c). So the
-- CR 603.10 sample filed under the entry's event group is taken again now --
-- a watcher Ixidron turned face down sees nothing enter. the scenario
-- data/scenarios/face-down/cr-614-1c-603-10-a-watcher-ixidron-turns-face-down-does-not-see-it-enter.json
-- proves it. CR 613.7m's chosen stamps are part of the entry too, so
-- Parun.Engine.Restamp.settle resamples after it reassigns them. Only an existing
-- sample is replaced; a group without one reads the live board anyway
-- (`battlefieldAt`).
resampleEntry :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
resampleEntry oid gs = case Game.entryGroup oid gs of
  Nothing -> gs
  Just group -> gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.battlefieldWhenTriggered = Map.Lazy.adjust (const (battlefieldCandidates gs)) group (Snapshots.battlefieldWhenTriggered (GameState.snapshots gs))}}

-- CR 603.4: file `gs` as the board after every unscanned event that has none
-- yet (Snapshots.boardAfterEvent). Called where an event is over with whatever
-- else its instruction or action does: as each instruction of a resolution
-- finishes (CR 608.2c, Resolve.applyEffectWith), between the steps of one
-- instruction (Resolve.Common.inTurn, Amass.amass) and between a step's
-- turn-based actions (Engine.runTurnBasedActions), as each draw, manifest, cloak
-- and card moved "until" of a sequence finishes (CR 121.2, 701.40e, 701.58e;
-- Resolve.Arms.Zones.moveToZone), before what an
-- event's "until" returns or phases in (CR 610.3, MoveDuration.returnDue; CR
-- 610.4, Phasing.phaseInDue), as each part of a cost is paid
-- (CR 601.2h, Cost.payPart), as each spell is cast (CR 601.2i,
-- Cast.castProposed), as each land is played (CR 305.1, Cast.playLand) and
-- before each state-based action check
-- (Sba.performStateBasedActions). The first filing stands, and a group a
-- `simultaneously` bracket still holds open is left for the filing after it
-- closes (CR 608.2f). Each board's own copy of the field is empty.
--
-- The open-group exemption is a regression fence: filing the open group too
-- leaves the suite green, no pool card reading an intervening "if" off a
-- multi-instruction CR 608.2f group.
--
-- Each of those moments is also one a CR 603.8 state trigger can be armed at,
-- so the board is held for those too (`holdBoard`).
fileBoards :: GameState.GameState -> GameState.GameState
fileBoards = fileBoardsAfter . holdBoard

-- `fileBoards`' CR 603.4 half.
fileBoardsAfter :: GameState.GameState -> GameState.GameState
fileBoardsAfter gs =
  let filed = Snapshots.boardAfterEvent (GameState.snapshots gs)
      open group = Bookkeeping.eventGroupDepth (GameState.bookkeeping gs) > 0 && group == Bookkeeping.nextEventGroup (GameState.bookkeeping gs)
      unfiled = Seq.takeWhileR (\logged -> Map.notMember (LoggedEvent.group logged) filed) (Seq.drop (Natural.toIntSaturating (TurnRegisters.scannedThrough (GameState.turn gs))) (TurnRegisters.events (GameState.turn gs)))
      groups = filter (not . open) (fmap LoggedEvent.group (Foldable.toList unfiled))
      board = withoutFiledBoards gs
   in if Foldable.null groups then gs else gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.boardAfterEvent = Foldable.foldl' (\m group -> Map.insert group board m) filed groups}}

-- CR 603.8: keep `gs` for the next scan (Snapshots.heldBoards) if a state
-- trigger is armed on it that no board held already accounts for: "as soon as
-- the game state matches", even for a moment within a resolution.
-- data/scenarios/between-instructions' cr-603-8-* scenarios prove it.
--
-- Not while an event is open (CR 608.2f), but for the check around a lost
-- game's replacement (Scratch.bracketsAroundReplacement), nor while a
-- permanent's as-enters effects run (CR 614.12): neither board ever stands.
-- Fences: no scenario arms a state trigger on either.
holdBoard :: GameState.GameState -> GameState.GameState
holdBoard gs =
  let held = Snapshots.heldBoards (GameState.snapshots gs)
      latest = heldBoard (withoutFiledBoards gs)
      accounted = Foldable.foldl' widenArmed [] (fmap HeldBoard.armed held)
      partway = Bookkeeping.eventGroupDepth (GameState.bookkeeping gs) > Scratch.bracketsAroundReplacement (GameState.scratch gs) || not (Map.null (Scratch.enteringSubjects (GameState.scratch gs)))
   in if partway || Foldable.null (newlyArmed accounted (HeldBoard.armed latest))
        then gs
        else gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.heldBoards = held <> [latest]}}

-- CR 603.8: `board`, which carries no filed boards of its own, beside what is
-- armed on it.
heldBoard :: GameState.GameState -> HeldBoard.HeldBoard GameState.GameState
heldBoard board = HeldBoard.MkHeldBoard {HeldBoard.board = board, HeldBoard.armed = stateTriggersArmedOn Nothing board}

-- Could this permanent bear a CR 603.8 state trigger? Read without projecting
-- it: the abilities it starts from, or anything in force granting one, which is
-- taken to reach every permanent. A superset of what its projection holds: a
-- lend, a full text and an exchanged text box are taken to bring one, since what
-- they bring is on another object, which may have left. The scenarios
-- data/scenarios/between-instructions/cr-603-8-cloudshift-on-the-only-other-creature-costs-a-*
-- prove the three. Bind the partial application outside a loop, which then asks
-- about the grants once.
mayBearStateTrigger :: GameState.GameState -> ObjectId.ObjectId -> Bool
mayBearStateTrigger gs =
  let states ability = case TriggeredAbility.condition ability of
        TriggerCondition.StateIs _ -> True
        _ -> False
      -- A merged permanent, or a copy of one, has its other components'
      -- abilities too (CR 702.140e), which its ability face lacks where the
      -- topmost one has halves (Projection.View.copiableReadingOf). A fence: no
      -- scenario merges under such a card.
      merged oid = case Game.lookupLayerOne oid gs of
        Nothing -> False
        Just obj -> not (Seq.null (Game.componentsOf (Object.source obj))) || Foldable.any (not . Foldable.null . PC.mergedDonors) (Game.copyStampOf obj)
      brings m = case m of
        Modification.GainCardAbilities lend -> CardAbilities.triggered lend
        Modification.HasFullText _ -> True
        Modification.ExchangeTextBoxes -> True
        _ -> Projection.grantsAbilityWhere (\g -> case g of GrantedAbility.Triggered ability -> states ability; _ -> False) m
      granted = Projection.grantInForce brings gs
   in \oid -> granted || merged oid || Foldable.any (Foldable.any states . Face.triggeredAbilities) (Projection.abilityFaceOfId oid gs)

-- A board to file or hold, which carries none of its own.
withoutFiledBoards :: GameState.GameState -> GameState.GameState
withoutFiledBoards gs = gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.boardAfterEvent = Map.empty, Snapshots.boardBeforeEvent = Map.empty, Snapshots.boardAtControlSample = Nothing, Snapshots.heldBoards = []}}

-- The zone change an event describes, if it is one.
movedOf :: GameEvent.GameEvent -> Maybe ZoneChange.ZoneChange
movedOf event = case event of
  GameEvent.Moved (Moved.MkMoved zc _ _ _ _ _ _ _ _ _ _ _ _ _) -> Just zc
  -- CR 713.8 / CR 731.3: each component card after the leading one DID change
  -- zones, so the event that announces it answers with its zone change like any
  -- other. That is what puts it in front of the two graveyard candidate sources
  -- below -- CR 603.10's subtraction of a card that reached a graveyard later,
  -- and the last-known read for one that has left the graveyard again.
  --
  -- A REGRESSION FENCE rather than a behaviour under test: no card in
  -- data/cards/ reaches either source through this arm, and neutralising the line
  -- leaves the suite green. It is CR 400.7 held to, not coverage.
  GameEvent.CardArrived zc -> Just zc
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
  -- The Moved event emitted by the same discard is the zone change; this one
  -- says the move WAS a discard (CR 701.9a).
  GameEvent.Discarded {} -> Nothing
  GameEvent.Drew {} -> Nothing
  -- CR 701.20b: a reveal is never a zone change, even when the card is about to
  -- make one.
  GameEvent.Revealed {} -> Nothing
  GameEvent.KeptDrawUnrevealed {} -> Nothing
  GameEvent.Looked {} -> Nothing
  GameEvent.Voted {} -> Nothing
  GameEvent.VoteFinished {} -> Nothing
  GameEvent.ChoseSecretly {} -> Nothing
  GameEvent.Announced {} -> Nothing
  GameEvent.ChoiceRevealed {} -> Nothing
  GameEvent.AttackerDeclared {} -> Nothing
  GameEvent.BecameBlocking {} -> Nothing
  GameEvent.BlocksDeclared {} -> Nothing
  GameEvent.AttackerBlocked {} -> Nothing
  GameEvent.AttackerUnblocked _ -> Nothing
  -- The Moved event `counter` records alongside this one is rule 701.6a's zone
  -- change; this one only says the move WAS a countering. The Discarded case.
  GameEvent.SpellCountered _ -> Nothing
  -- And the sibling is not a zone change at all: CR 701.6a's removed ability
  -- leaves no zone for a Moved event to name.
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
  GameEvent.FacedDilemma {} -> Nothing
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

-- CR 801.7: does this event happen entirely within @you@'s range of influence --
-- every object it involves controlled by (or, a battle, protected by) a player
-- in range, and every player it involves in range? Always, under an unlimited
-- range, and for no perspective at all: CR 801.18's planar source
-- (Plane.rangePerspective).
--
-- CR 801.7a: an object is read as it stood after the event where the board
-- sample holds it, and otherwise from last known information -- so a permanent
-- that left the battlefield is read under the controller it left with, whatever
-- graveyard it went to. A player who left the game after the event is judged by
-- the seat they held (Game.wasInRangeOf). An object nobody controls cuts
-- nothing.
--
-- CR 805.4: under shared team turns a step that begins is every active
-- player's step, so it is within range when any player whose turn it is lies
-- in range -- however far the active player the event names sits, and always
-- for a member of the active team. Which members a CR 805.4d per-player trigger
-- names is stepTriggerPlayers's question. Parun.RangeOfInfluenceSpec's "CR
-- 805.4/801.7 a teammate two seats from the active player still sees the
-- team's own step begin" and "CR 805.4d/801.7 each player's upkeep triggers for
-- exactly the in-range members of a shared team turn" prove it.
eventWithinRange :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> GameState.GameState -> Maybe PlayerId.PlayerId -> GameEvent.GameEvent -> Bool
eventWithinRange board gs perspective event = case perspective of
  Nothing -> True
  Just you
    | Map.null (RangeOfInfluence.unwrap (GameSettings.rangeOfInfluence (MatchScope.settings (GameState.match gs)))) -> True
    | otherwise ->
        let (objects, players) = participants event
            reaches pid = Game.wasInRangeOf you pid gs
            controllerAt oid = case Map.lookup oid board of
              Just candidate -> Just (BattlefieldCandidate.controller candidate)
              Nothing -> Monad.join (Game.liveOrLastKnown (const (Projection.controllerOf oid gs)) (Just . LastKnown.controller) oid gs)
            protectorAt oid = Monad.join (Game.liveOrLastKnown Object.protector LastKnown.protector oid gs)
            objectWithin oid = case controllerAt oid of
              Nothing -> True
              Just pid -> reaches pid || maybe False reaches (protectorAt oid)
            -- A partial case with a wildcard: only a step beginning is shared by
            -- the turn's players.
            playerWithin pid =
              reaches pid || case event of
                GameEvent.StepBegan _ -> Foldable.any (\mate -> Turn.sharesTurn gs pid mate && reaches mate) (GameState.seating gs)
                _ -> False
         in Foldable.all playerWithin players && Foldable.all objectWithin objects

-- CR 801.7: the objects and players an event involves, which is what "happens
-- entirely within" a range is asked of. The event as its trigger event names
-- it: CR 801.7's example has "becomes blocked" leave out the blocker and the
-- defending player, so AttackerBlocked names the attacker alone.
--
-- A TOTAL case, looksBack's reason: a new event must be read against the rule
-- rather than silently counted in range.
participants :: GameEvent.GameEvent -> ([ObjectId.ObjectId], [PlayerId.PlayerId])
participants event =
  let recipient r = (Maybe.maybeToList (Recipient.objectOf r), Maybe.maybeToList (Recipient.playerOf r))
      attacked t = case t of
        AttackTarget.OfPlayer pid -> ([], [pid])
        AttackTarget.OfPlaneswalker oid -> ([oid], [])
        AttackTarget.OfBattle oid -> ([oid], [])
      -- CR 801.7a: a permanent leaving the battlefield is read before the
      -- event, under the id last known information files it by; anything else
      -- as it arrived.
      moved zc =
        if ZoneChange.from zc == Zone.Battlefield
          then ZoneChange.departed zc
          else ZoneChange.object zc
      one oid = ([oid], [])
      player pid = ([], [pid])
      abilityParticipants t =
        let source = case AbilityTriggered.source t of
              TriggerSource.OfObject oid -> [oid]
              TriggerSource.Sourceless -> []
         in (source, [AbilityTriggered.controller t])
      -- CR 701.38a: the voter and, for CR 701.38b's object or player choice,
      -- what they voted for.
      ballotParticipants ballot =
        player (Ballot.voter ballot) <> case Ballot.choice ballot of
          BallotChoice.ForObject snapshot -> one (ObjectSnapshot.object snapshot)
          BallotChoice.ForWord _ -> ([], [])
          BallotChoice.ForPlayer pid -> player pid
   in case event of
        GameEvent.Moved m -> one (moved (Moved.change m))
        GameEvent.CardArrived zc -> one (moved zc)
        GameEvent.DamageDealt d -> ([DamageEvent.source d], []) <> recipient (DamageEvent.target d)
        GameEvent.DamagePrevented p -> (Map.keys (DamagePrevented.amounts p), []) <> foldMap (foldMap recipient . Map.keys) (DamagePrevented.amounts p)
        GameEvent.Regenerated r -> one (Regenerated.permanent r)
        GameEvent.StepBegan b -> player (StepBegan.player b)
        GameEvent.SpellCast c -> ([SpellWasCast.spell c], [SpellWasCast.player c])
        GameEvent.SpellCopied c -> ([SpellWasCopied.copy c], [SpellWasCopied.player c])
        GameEvent.AbilityPutOntoStack c -> ([AbilityPutOntoStack.ability c], [AbilityPutOntoStack.controller c])
        GameEvent.BecameMonarch crowned -> player (Crowned.player crowned)
        GameEvent.TookInitiative pid -> player pid
        GameEvent.MulliganDeclared d -> player (MulliganDeclared.player d)
        GameEvent.PickedToChooseStarter pid -> player pid
        GameEvent.StartingPlayerDetermined pid -> player pid
        GameEvent.Discarded d -> ([Discarded.card d], [Discarded.player d])
        GameEvent.Milled m -> (Foldable.toList (Milled.cards m), [Milled.player m])
        GameEvent.Drew d -> player (Drew.player d)
        GameEvent.AttackerDeclared a -> one (AttackerDeclared.attacker a)
        GameEvent.BecameAttacked a -> ([], [BecameAttacked.attacker a]) <> attacked (BecameAttacked.target a)
        GameEvent.AttackersDeclared pid -> player pid
        GameEvent.BecameBlocking b -> ([BecameBlocking.blocker b, BecameBlocking.attacker b], [])
        GameEvent.AttackerBlocked b -> one (AttackerBlocked.attacker b)
        GameEvent.AttackerUnblocked u -> one (AttackerUnblocked.attacker u)
        GameEvent.BlocksDeclared b -> one (BlocksDeclared.blocker b)
        GameEvent.Revealed r -> ([Revealed.card r], [Revealed.player r])
        GameEvent.KeptDrawUnrevealed k -> player (KeptDrawUnrevealed.player k)
        GameEvent.Looked l -> ([Looked.card l], Set.toList (Looked.audience l))
        GameEvent.Voted v -> ballotParticipants (Voted.ballot v)
        -- The trigger event names the voters, not what they voted for.
        GameEvent.VoteFinished v -> ([], Set.toList (VoteFinished.voters v))
        GameEvent.ChoseSecretly c -> ([SecretChoice.object (ChoseSecretly.choice c)], [SecretChoice.player (ChoseSecretly.choice c)])
        GameEvent.ChoiceRevealed c -> ([SecretChoice.object c], [SecretChoice.player c])
        GameEvent.Announced a -> ([Announced.object a], [Announced.player a])
        GameEvent.SpellCountered c -> ([Countering.countered c, Countering.source c], [])
        GameEvent.AbilityCountered c -> ([Countering.countered c, Countering.source c], [])
        GameEvent.LifeLost c -> player (LifeChange.player c)
        GameEvent.LifeGained c -> player (LifeChange.player c)
        GameEvent.AbilityActivated a -> (Maybe.maybeToList (AbilityWasActivated.ability a) <> [AbilityWasActivated.source a], [AbilityWasActivated.player a])
        GameEvent.CountersPut c -> one (CountersPlaced.object c)
        GameEvent.PlayerCountersPut c -> player (PlayerCountersPlaced.player c)
        GameEvent.PlayerCountersRemoved c -> player (PlayerCountersRemoved.player c)
        GameEvent.CountersRemoved c -> one (CounterChange.object c)
        GameEvent.HalfUnlocked h -> ([HalfUnlocked.object h], [HalfUnlocked.actor h])
        GameEvent.TurnedFaceUp t -> one (TurnedFaceUp.object t)
        GameEvent.PermanentActed acted -> one (PermanentActed.permanent acted)
        GameEvent.Transformed t -> one (Transformed.object t)
        GameEvent.BecameDesignated d -> one (BecameDesignated.object d)
        GameEvent.Mentored m -> ([Mentored.mentor m, Mentored.mentored m], [])
        GameEvent.Exploited e -> ([Exploited.exploiter e, Exploited.exploited e], [])
        -- "Becomes crewed" names the Vehicle alone, the way "becomes blocked"
        -- names the attacker; Crewed is the crewing creatures' own event.
        GameEvent.BecameCrewed c -> one (Crewing.vehicle c)
        GameEvent.Convoked c -> (Convoking.spell c : Set.toList (Convoking.convokedBy c), [])
        GameEvent.Crewed c -> (Crewing.vehicle c : Set.toList (Crewing.crewedBy c), [])
        GameEvent.Saddled c -> (Saddling.mount c : Set.toList (Saddling.saddledBy c), [])
        GameEvent.Enlisted e -> ([Enlisted.enlister e, Enlisted.enlisted e], [])
        GameEvent.PermanentSacrificed p -> ([PermanentWasSacrificed.permanent p], [PermanentWasSacrificed.player p])
        GameEvent.AbilityTriggered t -> abilityParticipants t
        GameEvent.TriggeredAbilityFinished t -> abilityParticipants t
        -- CR 801.7a: read under the controller it had before the change, which
        -- is what TriggerCondition.ControlChanges, the condition this event
        -- matches, asks about under every Loses subject; under Gains, the
        -- player it was gained from (Risky Move's "from another player").
        GameEvent.ControlChanged c -> player (ControlChanged.before c)
        GameEvent.VentureMarkerEntered v -> ([VentureMarkerEntered.dungeon v], [VentureMarkerEntered.player v])
        GameEvent.BecameTarget t -> ([BecameTarget.source t], []) <> recipient (BecameTarget.targeted t)
        GameEvent.BecameAttached a -> ([BecameAttached.attachment a], []) <> recipient (BecameAttached.host a)
        GameEvent.BecameUnattached a -> ([BecameUnattached.attachment a], []) <> recipient (BecameUnattached.host a)
        GameEvent.LeftTheGame l -> one (LeftTheGame.object l)
        GameEvent.ArrivedUnseen oid -> one oid
        GameEvent.PlayerActed acted -> player (PlayerActed.player acted)
        GameEvent.CountedAct counted -> player (CountedAct.player counted)
        GameEvent.LandPlayed l -> ([LandPlayed.land l], [LandPlayed.player l])
        GameEvent.LostTheGame pid -> player pid
        GameEvent.ManifestedDread d -> (Foldable.toList (ManifestedDread.cards d), [ManifestedDread.player d])
        GameEvent.FacedDilemma d -> ([FacedDilemma.object d], [FacedDilemma.player d])
        GameEvent.CommittedCrime c -> ([CommittedCrime.object c], [CommittedCrime.player c])
        GameEvent.Expended e -> player (Expended.player e)
        GameEvent.DieResultSettled r -> player (DieResult.roller r)
        GameEvent.RolledToVisit r -> player (DieResult.roller r)
        GameEvent.PlanarDieRolled r -> player (PlanarDieRolled.roller r)
        GameEvent.TurnedUpOffDeck e -> ([TurnedUpOffDeck.card e], [TurnedUpOffDeck.player e])
        GameEvent.ChaosEnsued on -> (Maybe.maybeToList on, [])
        GameEvent.DaytimeChanged _ -> ([], [])
        GameEvent.GameBegan -> ([], [])
        GameEvent.ClassLevelSet c -> one (ClassLevelChange.object c)
        GameEvent.Plotted oid -> one oid
        GameEvent.BecameTapped t -> one (BecameTapped.permanent t)
        GameEvent.TappedToPay t -> one (TappedToPay.permanent t)
        GameEvent.BecameUntapped oid -> one oid
        GameEvent.TappedForMana t -> one (TappedForMana.permanent t)
        GameEvent.ManaAdded m -> ([ManaAdded.source m], [ManaAdded.player m])
        GameEvent.ManaAbilityResolved m -> one (ManaAbilityResolved.permanent m)
        GameEvent.CoinFlipped c -> player (CoinFlipped.flipper c)
        GameEvent.StickerPut put -> ([StickerPut.object put], [StickerPut.placer put])
        GameEvent.ActivatedAbilityResolved a -> one (ActivatedAbilitySource.source a)
        GameEvent.TriggeredAbilityResolved t -> one (TriggeredAbilitySource.source t)

-- CR 603.10a: is this one of the conditions the game "looks back in time" for?
--
-- The rule states a CLOSED list of four families -- "leaves-the-battlefield
-- abilities, abilities that trigger when a player sacrifices a permanent,
-- abilities that trigger when a card leaves a graveyard, and abilities that
-- trigger when an object that all players can see is put into a hand or library"
-- -- and CR 603.10b through CR 603.10g add six more; the arms below say which
-- of those parun answers True for. Everything else takes CR 603.10's first
-- sentence.
--
-- A TOTAL case, with no wildcard, which is the whole reason this is a function
-- rather than a guard at the use site: a new condition must be READ against that
-- list, and a wildcard would silently give it whichever answer was convenient.
-- -Werror is what makes that a compile error rather than a rules bug.
--
-- Not a case on an EFFECT's identity. CR 603.10a enumerates trigger CONDITIONS,
-- the way rule 702 enumerates keywords, so asking which family a condition falls
-- in is reading the rulebook rather than reading a card.
--
-- The answer decides whether a bearer that left the battlefield in the event's
-- OWN group is offered for this ability, and at which moment one still standing
-- must have it (`acrossEvent`). A bearer that left at a later group is offered
-- either way (CR 603.10's first sentence), and a condition's own matcher still
-- has the last word.
looksBack :: TriggerCondition.TriggerCondition -> Bool
looksBack condition = case condition of
  -- CR 603.10a is about a bearer that left the battlefield, and CR 309.2c keeps a
  -- dungeon card in the command zone until it leaves the game.
  TriggerCondition.RoomEntered _ -> False
  -- Not on CR 603.10a's list either: the event says a player ACTED rather than
  -- that anything left a zone, whatever cards the act moved -- and CR 309.2c
  -- takes a completed dungeon card out of the GAME rather than to a zone. So CR
  -- 603.10's first sentence governs.
  TriggerCondition.PlayerActs _ -> False
  -- None of these is on CR 603.10a's list, and none is a zone change at all:
  -- CR 701.44a does move cards but its event says the keyword action COMPLETED
  -- rather than that anything left a zone, and CR 702.170b's exile is a card
  -- leaving a HAND. So CR 603.10's first sentence governs.
  TriggerCondition.PlayerPlaysLand _ -> False
  TriggerCondition.PlayerManifestsDread _ -> False
  TriggerCondition.PlayerFacesDilemma _ -> False
  TriggerCondition.PlayerCommitsCrime _ -> False
  TriggerCondition.PlayerExpends _ -> False
  TriggerCondition.SelfBecomesPlotted -> False
  -- Not on CR 603.10a's list, and no zone change: a permanent acts where it
  -- stands -- CR 701.43c can only exert one ON the battlefield, CR 702.100b's
  -- and CR 702.149a's counters go on a permanent there, and CR 731.2c keeps a
  -- mutated permanent the same object. An explore or connive moves cards, but
  -- its event says the keyword action COMPLETED, not that anything left a zone.
  -- Phasing out is CR 603.10b's own entry; phasing in is not on the list.
  TriggerCondition.PermanentActs watched -> PermanentActed.action (PermanentActsTrigger.acted watched) == PermanentAction.PhaseOut
  TriggerCondition.PlacesSticker _ -> False
  -- Not on CR 603.10a's list, and CR 706.1's roll is no zone change: it moves
  -- no object at all, so CR 603.10's first sentence governs.
  TriggerCondition.PlayerRollsResult _ -> False
  TriggerCondition.Visit -> False
  TriggerCondition.ChaosEnsues -> False
  TriggerCondition.DaytimeChanges -> False
  TriggerCondition.PlayersFinishVoting -> False
  TriggerCondition.GameBegins -> False
  TriggerCondition.PlayerRollsPlanarDie _ -> False
  TriggerCondition.TurnedUpOffDeck _ -> False
  -- CR 603.10g: on the rule's list of exceptions, though no zone change of a
  -- permanent. eventTriggersGiven's `walkedAwayFrom` is the source it decides for.
  TriggerCondition.SelfPlaneswalkedAwayFrom -> True
  TriggerCondition.FlipsCoin _ -> False
  -- CR 603.10a's list does not reach an attachment either. CR 701.3a moves a
  -- permanent ONTO another one without changing its zone, and the one route that
  -- is a zone change -- CR 608.3c's Aura spell arriving attached -- leaves both
  -- objects on the battlefield for a live read, whichever end the bearer is.
  --
  -- CR 603.10c NAMES the Unattaches direction: "abilities that trigger specifically when an
  -- object becomes unattached look back in time". The rule earns it -- CR 701.3d
  -- counts the attachment leaving the battlefield as becoming unattached, so the
  -- bearer is routinely gone by the CR 117.5 boundary.
  TriggerCondition.AttachmentChanges t -> AttachmentTrigger.direction t == AttachDirection.Unattaches
  -- CR 603.10f names this one too, and CR 800.4a is why: the loser's
  -- permanents leave the game in the departure's own event group:
  -- data/scenarios's
  -- sengir-the-dark-baron-triggers-as-it-leaves-the-game-with-the-player-who-lost.
  TriggerCondition.PlayerLosesGame _ -> True
  -- CR 603.6c's family too: CR 708.9's reveal happens only as the permanent
  -- leaves the battlefield, by a move or with its owner, so this triggers on
  -- that departure. A watcher swept
  -- up in the same batch is offered it (the Day of Judgment scenario in
  -- data/scenarios/face-down).
  TriggerCondition.FaceDownPermanentLeavesRevealed -> True
  -- CR 603.10a's third family, named in that rule's own list: "abilities that
  -- trigger when a card leaves a graveyard", and its fourth, where the trigger
  -- names a hand or library as the destination (Kithkin Brinefarer's "put into
  -- your hand from your library"); Match.leavesZone asks each move whether all
  -- players could see it. A card leaving any other zone for anywhere else is in
  -- neither. The batch reading is in the same family: CR 603.10a names the
  -- family without counting its members. A Self subject is load-bearing here:
  -- by CR 113.6k the bearer IS the departing card, so only the look-back finds
  -- it at all.
  TriggerCondition.LeavesZone t -> Match.leavesZoneLooksBack t
  -- CR 603.10a's fourth family, "put into a hand or library", which are CR
  -- 400.2's two hidden zones, and its first where the trigger names the
  -- battlefield as an origin (CR 603.6c). The rule narrows the fourth to an
  -- object all players could see; Match.putIntoZone asks that of each move,
  -- since it is a fact about the event rather than the trigger. Any other
  -- arrival is outside the family: CR 603.6c's last sentence puts "from
  -- anywhere" outside it, and CR 603.10's normal reading applies.
  --
  -- The answer decides a bearer that left for another zone while a visible card
  -- entered a library in the same group, and a bearer that is that card.
  -- Parun.LeavesTriggerSpec's "CR 603.10a an exiled Seeker looks back at" cases
  -- are the proof.
  TriggerCondition.PutIntoZone t -> Match.putIntoZoneLooksBack t
  -- Not on CR 603.10a's list at all: that rule names leaves-the-battlefield
  -- abilities, sacrifices, cards leaving a graveyard and objects put into a hand
  -- or library, and a permanent becoming tapped is none of them. It stays on the
  -- battlefield, so the ordinary CR 603.10 reading -- the board as it is now --
  -- is the right one. Becoming untapped (CR 701.26b) leaves it standing too.
  TriggerCondition.BecomesTapState _ -> False
  -- Not on CR 603.10a's list either, the arm above's reason: the permanent
  -- tapped for mana is standing on the battlefield when the ability is
  -- gathered.
  TriggerCondition.TappedForMana _ -> False
  -- CR 605.1b's mana-added event: the same answer, for the same reason.
  TriggerCondition.AbilityAddsMana {} -> False
  -- CR 605.3b's resolution is not on that list either: the bearer whose mana
  -- ability resolved is standing on the battlefield as the ability is gathered.
  TriggerCondition.SelfManaAbilityResolves -> False
  -- CR 603.10a's second family in as many words: "abilities that trigger when a
  -- player sacrifices a permanent".
  TriggerCondition.PermanentSacrificed {} -> True
  -- CR 603.1b: one ability, several conditions. It looks back if ANY of them
  -- does -- the ability is on the rule's list if the rule reaches it at all, and
  -- a condition that does not look back is unaffected, since its own matcher
  -- still has to admit the candidate.
  TriggerCondition.AnyOf conditions -> Foldable.any looksBack conditions
  TriggerCondition.CausedBy narrowed -> looksBack (CausedBy.condition narrowed)
  -- CR 708.8 leaves the permanent on the battlefield, so there is no departure
  -- for a look-back to recover and the live read is what CR 603.10's first
  -- sentence asks for. Either subject.
  TriggerCondition.TurnedFaceUp _ -> False
  -- CR 712.15 is the same claim about transforming, and states it outright: the
  -- permanent "doesn't become a new object", so there is no departure for CR
  -- 603.10a to look back at, whoever is watching it.
  TriggerCondition.Transforms _ -> False
  -- CR 702.112b's designation is given to a permanent that stays where it is, so
  -- there is no departure here either.
  TriggerCondition.PermanentBecomesDesignated {} -> False
  -- Nor here: rule 702.134a's counter goes on a
  -- creature that CR 508.1k has made an attacking creature, and a permanent leaving
  -- the battlefield is removed from combat (CR 506.4) rather than mentored.
  TriggerCondition.AttachedCreatureMentors -> False
  -- CR 603.10a's second family: rule 702.110b's exploit IS a sacrifice, so these
  -- trigger when a player sacrifices a permanent -- and the sacrificed creature
  -- may be the bearer itself, which the Colonel Autumn ruling says still
  -- triggers. Proved by Parun.CardTriggerSpec's "CR 702.110b Skull Skaab
  -- exploiting itself still triggers".
  TriggerCondition.Exploits {} -> True
  -- Not on the list: rule 702.122e's Vehicle is on the battlefield when its own
  -- crew ability resolves, so there is no departure to look back past.
  -- Nor here: rule 702.122a's cost taps the crewer, which is not a departure
  -- either.
  TriggerCondition.Crews _ -> False
  -- Entries, not departures (CR 603.6a). The rule's own CR 603.6a checks "all
  -- permanents on the battlefield (including the newcomers)" AFTER the event.
  TriggerCondition.Enters _ -> False
  -- Turn structure, the stack, damage, life, counters and the rest: none names a
  -- zone change at all, so CR 603.10a's list cannot reach them.
  TriggerCondition.StepBegins {} -> False
  TriggerCondition.StateIs _ -> False
  TriggerCondition.DealsDamage _ -> False
  TriggerCondition.IsDealtDamage _ -> False
  TriggerCondition.PlayerIsDealtDamage _ -> False
  TriggerCondition.PermanentsDealDamageToPlayer _ -> False
  TriggerCondition.CreatureDealtCombatDamageToMonarch _ -> False
  TriggerCondition.CreaturesDealtCombatDamageToInitiative -> False
  TriggerCondition.PlayerTookInitiative -> False
  TriggerCondition.SelfRevealedForMiracle -> False
  TriggerCondition.RevealedThisWay _ -> False
  TriggerCondition.Discards _ -> False
  TriggerCondition.Mills _ -> False
  TriggerCondition.PlayerDrawsNthCard {} -> False
  TriggerCondition.Attacks _ -> False
  TriggerCondition.Blocks _ -> False
  -- CR 603.6c's leaves-the-battlefield abilities, which CR 603.10a names first;
  -- a destination narrows the family without leaving it, and the batch reading
  -- is in it too (CR 603.10a names the family without counting it), which is
  -- what offers a bearer swept up in its own batch the group-mates that left
  -- beside it (the rule's own Example). Haunted is inert -- its bearer is a card
  -- in exile, which no look-back source offers -- but the rule decides it.
  -- Bound is the one subject outside: its bearer is a CR 603.7 delayed entry the
  -- store keeps rather than the log, and its match reads the bound id rather
  -- than any characteristic, so nothing needs a snapshot to answer from.
  TriggerCondition.Leaves t -> case LeavesTrigger.permanent t of
    LeavingPermanent.Bound _ -> False
    _ -> True
  -- CR 603.10e names this one, and False is unobservable: CR 701.6a moves no
  -- permanent, so no bearer leaves in the counter's own group.
  TriggerCondition.Countered _ -> False
  TriggerCondition.DamageToPlayerPrevented _ -> False
  TriggerCondition.SelfPreventsDamage _ -> False
  -- CR 603.10a's list names no regeneration.
  TriggerCondition.SelfRegenerates -> False
  -- CR 603.10a's list names no life change.
  TriggerCondition.LifeChanges _ -> False
  -- CR 603.10a's list names no counter placement or removal, so the normal
  -- reading applies: the abilities checked are the ones existing immediately
  -- after the event.
  TriggerCondition.CountersChange _ -> False
  TriggerCondition.SelfBecomesClassLevel _ -> False
  TriggerCondition.SpellCast {} -> False
  TriggerCondition.AbilityActivated _ -> False
  TriggerCondition.PutOntoStack _ -> False
  -- CR 601.2c makes a permanent a target while it is still on the battlefield,
  -- so there is nothing gone for CR 603.10a to look back at, whatever the
  -- subject or batching.
  TriggerCondition.BecomesTargeted {} -> False
  TriggerCondition.SelfHalfUnlocked _ -> False
  TriggerCondition.RoomFullyUnlocked _ -> False
  -- CR 715.2d's watcher names no zone change at all -- its event is another
  -- ability triggering or finishing its resolution -- so CR 603.10a's four
  -- families cannot reach it. Its bearer is a permanent standing on the
  -- battlefield watching a Saga, and CR 603.10's first sentence is what reads
  -- it.
  TriggerCondition.AbilityWatch _ -> False
  -- CR 726.1's crowning names no zone change either -- it moves a DESIGNATION,
  -- not an object -- so none of CR 603.10a's four families reaches it.
  TriggerCondition.PlayerBecomesMonarch _ -> False
  -- CR 603.10d: a Self subject's bearer stays, but under the controller it
  -- had before. CR 603.10d names a Bound subject too, but its subject is a
  -- permanent still on the battlefield, Event.sampleControl sampling nowhere
  -- else, and its bearer is a CR 603.7 delayed entry the store keeps rather
  -- than the log. A Matching subject's bearer may be among the permanents
  -- taken, and answers to its controller before (Zidane, Tantalus Thief's
  -- ruling).
  -- A Gains direction is CR 603.10's ordinary rule: Risky Move is read under the
  -- controller it has after the change, the player who gained it.
  TriggerCondition.ControlChanges (ControlTrigger.MkControlTrigger direction subject) -> case direction of
    ControlDirection.Gains -> False
    ControlDirection.Loses -> case subject of
      ControlSubject.Self -> True
      ControlSubject.Bound _ -> False
      ControlSubject.Matching _ -> True
  -- CR 603.10a's look-back is a question about which event fired the ability, and
  -- a reflexive is fired by none. Its bearer is a CR 603.7 delayed entry too.
  TriggerCondition.Reflexive -> False

-- The condition less its look-back ones (looksBack), an AnyOf keeping its other
-- disjuncts (CR 603.1b); Nothing where none is left.
withoutLookBack :: TriggerCondition.TriggerCondition -> Maybe TriggerCondition.TriggerCondition
withoutLookBack = disjunctsWhere (not . looksBack)

-- `withoutLookBack`'s converse: the look-back conditions alone.
onlyLookBack :: TriggerCondition.TriggerCondition -> Maybe TriggerCondition.TriggerCondition
onlyLookBack = disjunctsWhere looksBack

-- The condition if `keep` admits it, an AnyOf keeping the disjuncts it admits
-- (CR 603.1b); Nothing where none is left.
disjunctsWhere :: (TriggerCondition.TriggerCondition -> Bool) -> TriggerCondition.TriggerCondition -> Maybe TriggerCondition.TriggerCondition
disjunctsWhere keep condition = case condition of
  TriggerCondition.AnyOf conditions -> case Maybe.mapMaybe (disjunctsWhere keep) conditions of
    [] -> Nothing
    kept -> Just (TriggerCondition.AnyOf kept)
  _ -> if keep condition then Just condition else Nothing

-- Each ability with its condition cut down by `narrow`, less those with none left.
narrowedBy :: (TriggerCondition.TriggerCondition -> Maybe TriggerCondition.TriggerCondition) -> [(TriggerCondition.TriggerCondition, ability)] -> [(TriggerCondition.TriggerCondition, ability)]
narrowedBy narrow = Maybe.mapMaybe (\(condition, ability) -> fmap (flip (,) ability) (narrow condition))

-- CR 603.10: the abilities one object is offered for an event, given those it
-- had immediately before it and those it has immediately after: what looks back
-- (looksBack) from the first, everything else from the second. An AnyOf whose
-- disjuncts divide between the two stays whole where the object had it at both
-- moments, and otherwise keeps the disjuncts its one moment answers for:
-- data/scenarios/leaves-trigger's Daxos freed of Lignify scenario proves it.
acrossEvent :: (Eq ability) => [(TriggerCondition.TriggerCondition, ability)] -> [(TriggerCondition.TriggerCondition, ability)] -> [(TriggerCondition.TriggerCondition, ability)]
acrossEvent before after =
  let step unmatched entry
        | not (looksBack (fst entry)) = (unmatched, [entry])
        | Foldable.elem entry unmatched = (List.delete entry unmatched, [entry])
        | otherwise = (unmatched, narrowedBy withoutLookBack [entry])
      -- Narrowing `gone` is a regression fence: no board in the suite strips such
      -- an AnyOf with the event its other disjunct names.
      (gone, kept) = Traversable.mapAccumL step (filter (looksBack . fst) before) after
   in Foldable.concat kept <> narrowedBy onlyLookBack gone

-- CR 603.2c: does this condition's trigger event CONTAIN the occurrences, or IS
-- each occurrence its trigger event? "Whenever one or more
-- other creatures you control die" names the whole CR 704.3 / CR 608.2f batch, so
-- a sweep that buries three contains one occurrence of it; "whenever another
-- creature you control dies" names each death, so the same sweep contains three,
-- which is the rule's own Example.
--
-- Read by the two scans that gather triggers -- eventTriggers for an object's own
-- ability and delayedPending for a CR 603.7 entry -- and only to decide how many
-- pending triggers one Parun.Types.EventGroup may yield per (bearer, ability).
-- matchesTriggerGiven sees one event at a time and so answers the same for both
-- readings -- that is its contract, and this predicate is what keeps it intact.
-- A gatherer that forgot to ask it fired a batch condition once per member; see
-- #2384.
--
-- A total case over TriggerCondition and never a wildcard, for looksBack's reason:
-- the fork is one CR 603.2c forces on every zone-change and event-watching
-- condition, so a new one must be classified rather than defaulted. Everything but
-- the batch reading is per-occurrence, which is the rule's SECOND sentence -- one
-- event containing several occurrences triggers repeatedly -- where the batch
-- reading is its FIRST, one trigger event and so one trigger. But a future "whenever one or more" printing on any other
-- event would answer True here, so the arms are written out rather than folded.
--
-- CR 603.1b lets one ability carry several conditions, and only the branches
-- `matches`, the matcher over the one event asked about, admits have a say: Lo
-- and Li, Royal Advisors' "discards a card or mills one or more cards" triggers
-- once per discard and once per mill, which data/scenarios's "Lo and Li, Royal
-- Advisors" scenarios prove. An event answering to a per-occurrence branch is an
-- occurrence of its own, whatever batch branch it also answers to.
batchScoped :: (TriggerCondition.TriggerCondition -> Bool) -> TriggerCondition.TriggerCondition -> Bool
batchScoped matches condition = case condition of
  TriggerCondition.RoomEntered _ -> False
  -- Per-occurrence, and for PlayerAction.RollDice indistinguishable from the
  -- batch reading of Feywild Trickster's "one or more dice": one Effect.RollDie's
  -- throw records exactly one roll however many dice CR 706.1's count threw. A
  -- reroll (CR 706.2b) records another, but it is a separate, later roll, so a
  -- batch reading would fire for it too. Chira, All In's coins, random discards,
  -- targets and modes are recorded so, and an instruction doing two of them is
  -- two occurrences
  -- (docs/decisions/how-often-chira-triggers-for-one-instruction-doing-two-of-the-things-it-names.md).
  TriggerCondition.PlayerActs _ -> False
  TriggerCondition.PlayerLosesGame _ -> False
  TriggerCondition.PlacesSticker _ -> False
  TriggerCondition.PlayerPlaysLand _ -> False
  TriggerCondition.PlayerManifestsDread _ -> False
  TriggerCondition.PlayerFacesDilemma _ -> False
  TriggerCondition.PlayerCommitsCrime _ -> False
  TriggerCondition.PlayerExpends _ -> False
  TriggerCondition.SelfBecomesPlotted -> False
  TriggerCondition.PlayerRollsResult _ -> False
  TriggerCondition.Visit -> False
  TriggerCondition.ChaosEnsues -> False
  TriggerCondition.DaytimeChanges -> False
  TriggerCondition.PlayersFinishVoting -> False
  TriggerCondition.GameBegins -> False
  TriggerCondition.PlayerRollsPlanarDie _ -> False
  TriggerCondition.TurnedUpOffDeck _ -> False
  TriggerCondition.SelfPlaneswalkedAwayFrom -> False
  TriggerCondition.FlipsCoin _ -> False
  -- Per-occurrence, either direction: CR 701.3d's routes each unattach one
  -- permanent from one host, and no printing reads a batch of them.
  TriggerCondition.AttachmentChanges _ -> False
  -- CR 603.2c, off the field, a Leaves' answer one zone over: Kishla Skimmer's
  -- "whenever a card leaves your graveyard" is the rule's second sentence, so a
  -- resolution that moved two cards out of one graveyard fires it twice, while
  -- "one or more cards leave your graveyard" (Spirit Mascot) names the whole
  -- CR 608.2f group Parun.Engine.Resolve brackets. Proved by
  -- Parun.LeavesTriggerSpec's "CR 603.2c two cards leaving alice's graveyard at
  -- once put ONE counter on the Mascot".
  TriggerCondition.LeavesZone t -> LeavesZoneTrigger.batching t == Batching.OneOrMore
  -- The arrival side of the same reading: Planar Void's printing is singular,
  -- while Dutiful Knowledge Seeker's "one or more cards are put into a library"
  -- names the whole group once.
  TriggerCondition.PutIntoZone t -> PutIntoZoneTrigger.batching t == Batching.OneOrMore
  -- Thoughtleech's "whenever an Island ... becomes tapped" has no "one or
  -- more", so each permanent a tapping event taps is its own occurrence. The
  -- untap direction the same way, CR 502.3's simultaneous batch included:
  -- Mesmeric Orb triggers once per permanent the step untaps.
  --
  -- OneOrMore beside a OneOrMore Leaves: "one or more nontoken Merfolk you
  -- control become tapped" (Deeproot Pilgrimage) is one trigger event per
  -- tapping, however many it tapped -- a cost's taps, CR 508.1f's attackers, or
  -- one Effect.Tap -- so long as each of those sites brackets its loop.
  TriggerCondition.BecomesTapState watched -> BecomesTapState.batching watched == Batching.OneOrMore
  -- Teferi's Imp's "whenever this creature phases out" is per actor, while The
  -- War Doctor's "one or more other permanents phase out" is one occurrence for
  -- Parun.Engine.Phasing.phaseOutSet's whole group, indirect riders included
  -- (CR 702.26g).
  TriggerCondition.PermanentActs watched -> PermanentActsTrigger.batching watched == Batching.OneOrMore
  -- CR 106.12a names one resolution of one mana ability, so one occurrence;
  -- no printing of it says "one or more".
  TriggerCondition.TappedForMana _ -> False
  -- Caged Sun's "one or more" counts MANA within one addition, not events:
  -- Parun.Types.ManaAdded is already one per player per activation.
  TriggerCondition.AbilityAddsMana {} -> False
  -- One resolution, one occurrence -- CR 605.3b resolves one activation at a
  -- time, and Tyvar the Bellicose's rider counts triggerings and not events.
  TriggerCondition.SelfManaAbilityResolves -> False
  -- OneOrMore beside a OneOrMore Discards: "whenever you sacrifice one or more
  -- Foods" (Camellia, the Seedmiser) names a whole Event.sacrificeIn bracket --
  -- a cost's sacrifices, or one Effect.Sacrifice's -- as one trigger event,
  -- unsplit by batchPartition since "one or more players sacrifice" (Evin,
  -- Waterdeep Opportunist) names every sacrificer together, and no printing
  -- reads "a player sacrifices one or more" (MTGJSON AtomicCards, `sacrifices?
  -- one or more`, 2026-11-16). EachOccurrence (Mayhem Devil) is CR 603.2c's
  -- second sentence.
  TriggerCondition.PermanentSacrificed t -> SacrificeTrigger.batching t == Batching.OneOrMore
  TriggerCondition.AnyOf conditions -> Foldable.all (batchScoped matches) (filter matches conditions)
  TriggerCondition.CausedBy narrowed -> batchScoped matches (CausedBy.condition narrowed)
  TriggerCondition.TurnedFaceUp _ -> False
  TriggerCondition.FaceDownPermanentLeavesRevealed -> False
  TriggerCondition.Transforms _ -> False
  TriggerCondition.PermanentBecomesDesignated {} -> False
  TriggerCondition.AttachedCreatureMentors -> False
  TriggerCondition.Exploits {} -> False
  TriggerCondition.Crews _ -> False
  -- CR 603.2c: OneOrMore is one occurrence for the whole entry event
  -- (Dunbarrow Revivalist's boon).
  TriggerCondition.Enters t -> EntersTrigger.batching t == Batching.OneOrMore
  TriggerCondition.StepBegins {} -> False
  TriggerCondition.StateIs _ -> False
  -- CR 603.2c: "deals damage" naming no recipient is one occurrence per damage
  -- event and damager -- a CR 510.2 step, or one CR 608.2f instruction, damaging
  -- several recipients is one trigger event, its amount summed by
  -- batchBindings, and batchPartition splits it per damager (Noble Purpose's two
  -- creatures connecting are two). A named recipient is one occurrence per
  -- recipient: CR 510.1b sends an unblocked attacker's damage to the one player
  -- or battle it attacks. "For the first time each turn" is one occurrence per
  -- damager however many players it reached (Stensia's "one or more players"),
  -- and so is OneOrMore every time (Briarbridge Patrol's "one or more
  -- creatures").
  TriggerCondition.DealsDamage watched -> Set.null (DamageTrigger.recipients watched) || DamageTrigger.frequency watched == TriggerFrequency.FirstTimeEachTurn || DamageTrigger.batching watched == Batching.OneOrMore
  -- "Is dealt damage" is one occurrence per damaged permanent however many
  -- sources dealt it at once (Ripjaw Raptor's and Fungusaur's rulings), split
  -- by batchPartition, or one for the whole batch where wholeBatch says so
  -- (Magmatic Galleon); "a source deals damage to" (Belltower Sphinx) is one
  -- per damage event, so per source.
  TriggerCondition.IsDealtDamage watched -> PermanentIsDealtDamage.batching watched == Batching.OneOrMore
  -- CR 603.2c: simultaneous damage to the player is one event of their being
  -- dealt damage -- Lich's ruling sacrifices "for that damage simultaneously".
  -- Split per damaged player, and per damaged planeswalker, by batchPartition.
  TriggerCondition.PlayerIsDealtDamage _ -> True
  -- A True beside a OneOrMore Leaves: CR 510.2 deals every combat damage of a step
  -- simultaneously, Parun.Engine.Damage.dealWave brackets the step as one
  -- Parun.Types.EventGroup, and "one or more artifact creatures ... deal combat
  -- damage" (Pia Nalaar, Chief Mechanic) names that whole group as its trigger
  -- event, which occurs once per damaged player or battle and, where the filter names
  -- one, damagers' controller (Event.Binding's batchPartition) -- where
  -- DealsDamage naming a player is CR 603.2c's second sentence and fires once
  -- per damager. Noncombat damage
  -- (The Thing, Ben Grimm's "deal damage") is grouped as its event is, the
  -- PlayerIsDealtDamage arm's simultaneity.
  TriggerCondition.PermanentsDealDamageToPlayer _ -> True
  -- CR 726.2 prints "whenever A CREATURE deals combat damage to the monarch",
  -- CR 603.2c's second sentence: one trigger per damaging creature.
  TriggerCondition.CreatureDealtCombatDamageToMonarch _ -> False
  -- CR 727.2's own "one or more creatures a player controls deal combat
  -- damage", the True beside PermanentsDealDamageToPlayer's, split per
  -- damagers' controller by batchPartition. A take is one occurrence per
  -- taker, so the arm below is False.
  TriggerCondition.CreaturesDealtCombatDamageToInitiative -> True
  TriggerCondition.PlayerTookInitiative -> False
  TriggerCondition.SelfRevealedForMiracle -> False
  TriggerCondition.RevealedThisWay _ -> False
  -- OneOrMore beside a OneOrMore Leaves: "whenever you discard one or more cards"
  -- (Magmakin Artillerist) names a whole CR 608.2f / 601.2h discard as one
  -- trigger event per discarder (Event.Binding's batchPartition), where
  -- EachOccurrence is CR 603.2c's second sentence. Only as
  -- good as the brackets around every caller discarding several cards at once
  -- -- a cost, Effect.Discard, connive, the cleanup discard -- since an
  -- unbracketed loop gives each card a group of its own.
  TriggerCondition.Discards discardTrigger -> DiscardTrigger.batching discardTrigger == Batching.OneOrMore
  -- CR 603.2c again, and for a trigger naming no miller the batch spans the
  -- players milling at once (The Wise Mothman's ruling). Split per miller
  -- otherwise, by batchPartition. EachOccurrence is one per card
  -- (`eventOccurrences`), Glowing One's ruling.
  TriggerCondition.Mills t -> MillTrigger.batching t == Batching.OneOrMore
  TriggerCondition.PlayerDrawsNthCard {} -> False
  -- CR 508.3b / 805.10b: one combined declaration attacks a target once, but
  -- Parun.Engine.Combat records one GameEvent.BecameAttacked per (attacking
  -- player, target) pair, CR 508.3e's arity, bracketed as one group. "Is
  -- attacked" names no attacking player, so the group is the trigger event and
  -- Event.Binding.batchPartition splits it per attacked target. Parun.TeamSpec's
  -- "CR 508.3b a player two teammates attack is attacked once" is the proof.
  TriggerCondition.Attacks (AttackTrigger.Attacked t) -> Maybe.isNothing (AttackedTrigger.attacker t)
  -- CR 603.2c: "one or more creatures ... attack you and aren't blocked" is one
  -- occurrence per attacking player (Coveted Jewel's 2018-07-13 ruling), split
  -- by batchPartition; Combat.declareBlockers brackets the declaration's
  -- GameEvent.AttackerUnblocked records as one group.
  TriggerCondition.Attacks (AttackTrigger.Unblocked t) -> UnblockedTrigger.batching t == Batching.OneOrMore
  TriggerCondition.Attacks _ -> False
  -- Rule 509.3e's "one or more" is once-per-declaration already, structurally:
  -- its events (GameEvent.BlocksDeclared, GameEvent.AttackerBlocked) are minted
  -- at that arity by Parun.Engine.Combat, so EachOccurrence leaves it alone.
  -- OneOrMore is CR 603.2c's batch over CREATURES, "one or more creatures you
  -- control become blocked" (Neyith of the Dire Hunt): one trigger for the
  -- whole Parun.Types.EventGroup of a combat's declarations, which
  -- Combat.declareBlockers brackets, or of one effect's blocks. data/scenarios/card-trigger/'s
  -- neyith-of-the-dire-hunt-draws-once-for-two-blocked-attackers is the proof.
  TriggerCondition.Blocks t -> BlockTrigger.batching t == Batching.OneOrMore
  -- CR 603.2c: OneOrMore names a whole CR 608.2f / 704.3 batch, which
  -- Parun.Engine.Resolve brackets as one Parun.Types.EventGroup -- "whenever one
  -- or more other creatures you control die" (Vengeful Townsfolk), "one or more
  -- noncreature permanents are returned to hand" (Tameshi, Reality Architect).
  -- EachOccurrence is CR 603.2c's second sentence: Justice, Vance Astrovik fires
  -- once per permanent returned.
  TriggerCondition.Leaves t -> LeavesTrigger.batching t == Batching.OneOrMore
  TriggerCondition.Countered _ -> False
  TriggerCondition.DamageToPlayerPrevented _ -> False
  -- Per PREVENTION, which is what the record already is: groupPreventions
  -- collapsed the batch to one entry per applying instance -- over recipients as
  -- well as events -- so rule 615.13's "one or more simultaneous damage events"
  -- is spent before this is asked; the DamageToPlayerPrevented arm above's
  -- reasoning, one identity over.
  TriggerCondition.SelfPreventsDamage _ -> False
  -- One record per application, which is one regeneration.
  TriggerCondition.SelfRegenerates -> False
  -- "Whenever one or more players gain life" (and CR 702.179d's "one or more
  -- opponents lose life") names the whole CR 608.2f batch as its trigger event,
  -- so "each player gains 4 life" is one occurrence; "a player" is CR 603.2c's
  -- second sentence and fires once for each.
  TriggerCondition.LifeChanges lifeTrigger -> LifeTrigger.batching lifeTrigger == Batching.OneOrMore
  -- CR 603.2c's FIRST sentence for EachBatch, beside a OneOrMore Leaves and a
  -- OneOrMore LifeChanges: "one or more counters ... on one or more permanents"
  -- names the whole group as the trigger event, which occurs once. The other
  -- groupings name each permanent, or each counter (`eventOccurrences`).
  -- An EachPermanent is batch-scoped too, split per permanent by
  -- batchPartition: GameEvent.CountersPut is one record per kind and putter, so
  -- a +1/+1 and a shield counter put together, or two teammates' -1/-1 counters
  -- (the team scenario
  -- cr-510-2-auntie-ool-triggers-once-for-two-teammates-infect-blockers), would
  -- otherwise be two occurrences.
  TriggerCondition.CountersChange counterTrigger -> case CounterTrigger.grouping counterTrigger of
    CounterGrouping.EachBatch -> True
    CounterGrouping.EachPermanent -> True
    CounterGrouping.EachCounter -> False
  TriggerCondition.SelfBecomesClassLevel _ -> False
  TriggerCondition.SpellCast {} -> False
  TriggerCondition.AbilityActivated _ -> False
  TriggerCondition.PutOntoStack _ -> False
  -- A True beside a OneOrMore Leaves and a OneOrMore LifeChanges, and the whole of
  -- what separates this constructor from the two singular arms above: CR 603.2c's
  -- FIRST sentence, "one or more creatures you control become the target of an
  -- activated ability" naming the whole rule 601.2c announcement as one trigger
  -- event, so an activation that names three of them contains one occurrence.
  --
  -- This arm answers for nothing unless Event.becameTarget BRACKETS its
  -- per-recipient loop: oncePerBatch collapses within one Parun.Types.EventGroup,
  -- and an unbracketed loop gives each recipient a group of its own. That
  -- bracket is what makes rule 601.2c's one announcement one group, and the two
  -- lines are proved together -- Parun.LeavesTriggerSpec's "one card drawn, not
  -- two" reads three when either is undone.
  --
  -- The BEARER there is Synthetic Target Scryer and not Professor Hojo: Hojo
  -- prints "this ability triggers only once each turn", and
  -- Engine.withinTurnLimit collapses a second firing whatever this answers, so
  -- the printed card cannot separate CR 603.2c's two sentences.
  -- The per-occurrence reading, ward's and "a creature", is CR 603.2c's second
  -- sentence.
  TriggerCondition.BecomesTargeted c -> BecomesTargetedTrigger.batching c == Batching.OneOrMore
  TriggerCondition.SelfHalfUnlocked _ -> False
  TriggerCondition.RoomFullyUnlocked _ -> False
  TriggerCondition.AbilityWatch _ -> False
  TriggerCondition.PlayerBecomesMonarch _ -> False
  TriggerCondition.ControlChanges _ -> False
  TriggerCondition.Reflexive -> False

-- The log cut into its CR 704.3 / CR 608.2f events: one block per
-- Parun.Types.EventGroup, in log order, blocks and members alike.
--
-- Groups are non-decreasing along the log -- Event.recordEvent only mints a fresh
-- one or repeats the frozen one -- so the members of one event are contiguous and
-- an adjacent grouping is exact rather than approximate. That holds of any
-- order-preserving SUBLIST of the log too, filtering dropping members and never
-- reordering them, which is what lets delayedPending cut its already-matched
-- events with this same knife.
--
-- One function because two scans ask the question. eventTriggers asks it of the
-- whole batch and delayedPending of a CR 603.7 entry's matches, and a second
-- reading of "which events happened at once" could drift from this one without
-- anything noticing; see #2385. NonEmpty because a group with no members cannot
-- occur, which spares both callers an impossible arm.
eventGroups :: [LoggedEvent.LoggedEvent] -> [NonEmpty.NonEmpty LoggedEvent.LoggedEvent]
eventGroups = NonEmpty.groupBy (\a b -> LoggedEvent.group a == LoggedEvent.group b)

-- CR 400.7d / 702.82b: what the bearer recorded of the costs paid for the spell
-- it was and of what it devoured, carried onto an ability it triggers
-- (Binding.triggeredRecord): the ability's slot objects are its own
-- (Resolve.Slots.slotBindings). Off the bearer's last known information once it
-- is gone (CR 608.2h).
-- data/scenarios/voracious-dragon-deals-twice-the-goblins-it-devoured.json
-- proves the carry, and
-- voracious-dragon-dead-before-its-trigger-still-counts-the-goblins-it-devoured
-- and adipose-offspring-dead-before-its-trigger-still-counts-the-emerge-sacrifice
-- the last-known half.
bearerRecord :: GameState.GameState -> ObjectId.ObjectId -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Map.Map SlotName.SlotName Binding.Type.Binding
bearerRecord gs oid ability =
  Binding.triggeredRecord
    (Map.keysSet (Slots.triggeredAbilitySlots ability))
    (maybe (foldMap LastKnown.record (Game.lastKnownOf oid gs)) Object.bindings (Game.lookupObject oid gs))

-- CR 608.2k: what the bearer was attached to on `at`, the board its condition
-- was read against, under Binding.attachedHost for an ability that refers to it
-- (Referent.hostReferredTo): Aggression's "that creature" stays the one the Aura
-- was on as it triggered (its 2006-10-15 ruling).
-- data/scenarios/aggression-moved-in-response-still-destroys-the-creature-it-was-on.json
-- proves it. Bound unnamed it would be an object the ability refers to
-- (arrivalsIfRead). `delayed` is the declarations its arms name.
hostIfReferredTo :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> GameState.GameState -> ObjectId.ObjectId -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Map.Map SlotName.SlotName Binding.Type.Binding
hostIfReferredTo delayed at bearer ability =
  if Referent.hostReferredTo delayed (Right ability)
    then maybe Map.empty (\host -> Binding.setAttachedHost host Map.empty) (Game.hostWithLastKnown bearer at)
    else Map.empty

-- The slots an ability reads, those of the delayed abilities it arms included
-- (CR 603.7c), or Nothing where the slot walk cannot tell the whole of the
-- reads (Slots.deferredSlots).
slotsRead :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Maybe (Set.Set SlotName.SlotName)
slotsRead delayed ability =
  let declared = Binding.delayedAsRead (TriggeredAbility.name ability) delayed
      deferred = fmap Set.unions (traverse (Slots.deferredSlots declared) (Modal.allEffects (TriggeredAbility.modal ability)))
   in fmap (Set.union (Map.keysSet (Slots.triggeredAbilitySlots ability))) deferred

-- CR 609.7a: the event's objects that a condition's own words never name, kept
-- only where the ability refers to them, since one bound unread would be a source
-- it refers to (Resolve.Common.referredToSources). Which those are is
-- `unnamed`'s:
--
--   - a Leaves condition's CR 400.7e new objects, Binding.became and the
--     Attached form's Binding.departedCard. Rancor's and Journey to Eternity's
--     "return it" refer to that card; Doomed Traveler's and Screams from
--     Within's text never does.
--   - a PermanentSacrificed one's `became`, the same new object: Prowling
--     Geistcatcher exiles it, Mortician Beetle never mentions it. The permanent
--     sacrificed is Binding.departedPermanent, which the condition names.
--   - an AbilityActivated one's `became`, the source of the ability its event
--     names: Haunting Wind's "that artifact", not Burning-Tree Shaman. Its
--     sacrificedPermanent too, which Ashnod the Uncaring's "if" alone asks of.
--   - an Enters one's Binding.attachedHost: Claustrophobia taps the enchanted
--     creature, Angelic Gift never mentions it.
--   - a SpellCast one's Binding.castSpellTargets, narrowed to the targets the
--     ability describes where it refers to those alone
--     (Referent.spellTargetsReferredTo); `matching` answers which they are.
--
-- Another condition's slot is the object it watched (a damaged permanent, CR
-- 603.2c's batch key), the arrival its event IS (CR 603.6) or the permanent an
-- attachment came to, so an AnyOf asks only the branches that can bind the slot:
-- Kai Winn, Faithless Leader's spell-cast branch binds no `became`, so its
-- activation branch's source goes unread too
-- (cr-609-7a-an-activation-trigger-also-watching-casts-refers-to-the-source-only-if-it-names-it).
--
-- An ability this one arms reads a slot off the environment the arm captures
-- (CR 603.7c), so its reads count: Ivory Gargoyle's delayed return keeps the
-- card, Blood Spatter Analysis's "when you do" does not
-- (cr-609-7a-a-dies-trigger-that-arms-another-refers-to-the-card-only-if-either-names-it).
-- `delayed` is the declarations its arms name. Kept too wherever the slot walk
-- cannot tell the whole of the reads (Slots.deferredSlots). The scenarios
-- cr-609-7a-a-creature-s-dies-trigger-refers-to-its-graveyard-card-only-if-it-returns-it,
-- cr-609-7a-an-aura-s-dies-trigger-refers-to-the-host-s-card-only-if-it-returns-it,
-- cr-609-7a-a-sacrifice-trigger-refers-to-the-sacrificed-creature-and-not-its-graveyard-card,
-- cr-609-7a-an-aura-s-enters-trigger-refers-to-its-host-only-if-it-names-it
-- and, for a delayed trigger,
-- cr-609-7a-a-delayed-dies-trigger-refers-to-the-graveyard-card-only-if-it-returns-it
-- prove it.
arrivalsIfRead :: ([Filter.Type.Filter Keyword.Type.Keyword] -> Set.Set Recipient.Recipient) -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName Binding.Type.Binding
arrivalsIfRead matching delayed ability bindings =
  let unnamed slot condition = case condition of
        TriggerCondition.Leaves {} -> slot == Binding.became || slot == Binding.departedCard
        TriggerCondition.PermanentSacrificed {} -> slot == Binding.became
        TriggerCondition.AbilityActivated {} -> slot == Binding.became || slot == Binding.sacrificedPermanent
        TriggerCondition.Enters {} -> slot == Binding.attachedHost
        TriggerCondition.SpellCast {} -> slot == Binding.castSpellTargets
        TriggerCondition.AnyOf conditions -> Foldable.all (unnamed slot) (filter (binds slot) conditions)
        TriggerCondition.CausedBy narrowed -> unnamed slot (CausedBy.condition narrowed)
        _ -> False
      binds slot condition = Set.member slot (Set.union (Event.Binding.eventBindingSlots condition) (Event.Binding.eventBindingSlotsSometimes condition))
      named = slotsRead delayed ability
      ifNamed slot = Foldable.all (Set.member slot) named
      unread = do
        (slot, referredTo) <-
          [ (Binding.became, ifNamed Binding.became),
            (Binding.departedCard, ifNamed Binding.departedCard),
            (Binding.sacrificedPermanent, ifNamed Binding.sacrificedPermanent),
            (Binding.attachedHost, Referent.hostReferredTo delayed (Right ability)),
            (Binding.castSpellTargets, Foldable.all (not . Foldable.null) described)
          ]
        Monad.guard (droppable slot && not referredTo)
        pure slot
      droppable slot = Map.member slot bindings && unnamed slot (TriggeredAbility.condition ability)
      described = Referent.spellTargetsReferredTo delayed ability
      narrow = case described of
        Just filters@(_ : _) | droppable Binding.castSpellTargets -> Binding.setCastSpellTargets (matching filters)
        _ -> id
   in narrow (Map.withoutKeys bindings (Set.fromList unread))

-- CR 805.4d: the players a step beginning triggers this ability once each for,
-- or Nothing where it triggers once. An ability that reads CR 603.2b's "that
-- player" (Binding.triggerPlayer) through its effects, targets or CR 603.4
-- intervening "if" triggers once per player whose step it is (stepPlayers)
-- and who is within @you@'s range (CR 801.7, the event each copy names being
-- that player's step); one that does not triggers once, however many share the
-- turn.
--
-- A partial case with a wildcard: this answers about one condition and one
-- event shape, and every other pair keeps its single trigger.
stepTriggerPlayers :: GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Maybe [PlayerId.PlayerId]
stepTriggerPlayers gs bearer you cond event ability = case (cond, event) of
  (TriggerCondition.StepBegins (StepBegins.MkStepBegins wanted _ scope), GameEvent.StepBegan (StepBegan.MkStepBegan began _))
    | began == wanted && Map.member Binding.triggerPlayer (Slots.triggeredAbilitySlots ability) -> Just (filter (\player -> Game.wasInRangeOf you player gs) (Match.stepPlayers gs bearer scope you))
  (TriggerCondition.AnyOf conditions, _) -> Maybe.listToMaybe (Maybe.mapMaybe (\c -> stepTriggerPlayers gs bearer you c event ability) conditions)
  (TriggerCondition.CausedBy narrowed, _) -> stepTriggerPlayers gs bearer you (CausedBy.condition narrowed) event ability
  _ -> Nothing

-- CR 805.4d: the trigger once per player whose step this is, each naming its own
-- "that player" (Binding.triggerPlayer), where stepTriggerPlayers says the
-- ability reads that player; the trigger alone otherwise. Shared by
-- eventTriggers and inherentTriggers.
stepCopies :: GameState.GameState -> ObjectId.ObjectId -> PlayerId.PlayerId -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> PendingTrigger.PendingTrigger -> [PendingTrigger.PendingTrigger]
stepCopies gs bearer you cond event ability one =
  let for player = one {PendingTrigger.bindings = Binding.setTriggerPlayer player (PendingTrigger.bindings one)}
   in maybe [one] (fmap for) (stepTriggerPlayers gs bearer you cond event ability)

-- CR 603.2c's second sentence for an event recorded once for several
-- occurrences: "whenever a [kind] counter is removed from this" triggers once for
-- each counter one event moved (an EachCounter CountersChange, Protean Hydra's
-- ruling), and "whenever a player mills a nonland card" once for each such card
-- (Glowing One's ruling). `matches` is the matcher over this event and
-- `admitted` how many cards a mill trigger admits, so an AnyOf counts only a
-- branch that matched. Nothing for every other condition, which keeps its single
-- trigger. Parun.EventSpec's Protean Hydra cases and data/scenarios/mill-trigger's
-- Glowing One prove it.
eventOccurrences :: (TriggerCondition.TriggerCondition -> Bool) -> (MillTrigger.MillTrigger -> Milled.Milled -> Natural.Type.Natural) -> TriggerCondition.TriggerCondition -> GameEvent.GameEvent -> Maybe Natural.Type.Natural
eventOccurrences matches admitted cond event = case cond of
  TriggerCondition.CountersChange counterTrigger
    | CounterTrigger.grouping counterTrigger == CounterGrouping.EachCounter && matches cond -> fmap snd (Event.Binding.countersMovedOn event)
  TriggerCondition.Mills t
    | Batching.EachOccurrence <- MillTrigger.batching t,
      GameEvent.Milled milled <- event,
      matches cond ->
        Just (admitted t milled)
  TriggerCondition.AnyOf conditions -> Maybe.listToMaybe (Maybe.mapMaybe (\c -> eventOccurrences matches admitted c event) conditions)
  TriggerCondition.CausedBy narrowed -> eventOccurrences matches admitted (CausedBy.condition narrowed) event
  _ -> Nothing

-- CR 603.2 / 603.10: every event is checked against every permanent currently
-- on the battlefield, not only the object the event names -- a step trigger
-- belongs to a permanent with nothing to do with the event.
--
-- "Currently" is the word CR 603.10's first sentence corrects, and the battlefield
-- reading here is per EVENT GROUP for that reason: each group's permanents, their
-- abilities and their controllers are the ones Snapshots.battlefieldWhenTriggered
-- sampled as the group was recorded, never the board the scan finds. The sample is
-- one projectAll per group rather than per (event, permanent) pair --
-- Projection.project reruns the whole-board `gather` fold on every call, which made
-- this scan quadratic in board size.
--
-- The battlefield is not the only scanned zone -- every GRAVEYARD and the whole
-- EXILE zone are scanned for the abilities CR 113.6k puts there, a spell that
-- just became cast is offered from the STACK for the same rule, the card a player
-- revealed as they drew it is offered from their HAND for it too, and an EMBLEM is
-- offered from the command zone under CR 114.4. The rest of the command zone is
-- unscanned here: a dungeon card's room abilities are minted by CR 309.4c
-- rather than printed, leaving this scan nothing on a face to read, and
-- inherentTriggers gathers them.
--
-- Two holes are left in the BATTLEFIELD half of that reading, and last known
-- information fills both. A permanent that left WITHIN its own group is missing
-- from that group's sample, the sample being taken as the last of the group's
-- members is recorded and CR 704.3's whole destruction batch being one group; and
-- a group nothing sampled has no reading but the live board, which the departed
-- are not on either.
--
-- So each event ALSO contributes the permanents that left the battlefield at a
-- LATER EVENT GROUP in the same batch, read from CR 608.2h last known information
-- -- `laterGroups` below, which the sample outranks wherever both hold the same id.
-- Four things make that exact rather than approximate:
--
--   * The same reading, one event later. A permanent removed by a later event
--     existed immediately after this one, which is what the rule asks. It reaches
--     the event's own newcomer for free: a creature entering as a 0/0 and buried
--     by CR 704.5f leaves at a later group than its entry.
--   * No double fire, structurally: `lastKnown` is written by the zone change that
--     DELETES an id, and CR 400.7 mints a fresh id per move, so no id is in both.
--   * The right snapshot: `lastKnown` holds the permanent as it was on the
--     battlefield, continuous effects applied, which CR 603.10 demands.
--   * A canonical place in the order: candidates are a Map keyed by ObjectId and
--     traversed ascending, so extras sort in rather than being appended.
--
-- CR 603.10a is the other half of that rule, the exception rather than the normal
-- case. Every event contributes the permanents that left at its OWN group, its
-- own departure among them (`sameGroup`) -- for a look-back condition alone,
-- since only those read "the appearance of objects immediately prior to the
-- event" -- and a permanent still standing is offered its look-back abilities as
-- it had them then (`standingThrough`). The last-known reading is what the rule
-- asks for rather than a repair for a late boundary.
--
-- Which conditions those are is `looksBack`, a total case over TriggerCondition
-- and never a wildcard: CR 603.10a states a closed list, so a condition the rule
-- has not been read against must be classified rather than defaulted.
--
-- The GRAVEYARD and EXILE half has a hole of the same shape, and last known
-- information fills it the same way: a card that left either zone before the boundary is not
-- in the zone the boundary scan walks, so `leftLater` offers it,
-- from CR 608.2h, to every event of a strictly earlier group -- `laterGroups`
-- one zone over, and `leftSame` offers a card that left at the event's
-- own group to its look-back abilities, `sameGroup` one zone over. A token or
-- copy that ceased to exist there is `ceasedAt`'s. The other
-- direction is narrowed rather than widened: the
-- zone the boundary scan walks holds cards the batch put there, and
-- `arrivedLater` withholds each of them from every event of a strictly earlier
-- group.
--
-- The battlefield's arrival side is narrowed the same way: a permanent that
-- ENTERED later in the batch and left again before the boundary is withheld from
-- the batch's earlier events (`arrivedOnBattlefieldLater`), which is the mirror
-- of `arrivedLater` one zone over.
--
-- Events outer, permanents inner (ascending by id): the deterministic canonical
-- order the CR 603.3b ordering prompt indexes into. Groups do not disturb it --
-- they decide which permanents an event is offered, never in what order.
--
-- CR 603.2c's batch conditions do not disturb it either, which is why they are a
-- DEDUP (`oncePerBatch` below) rather than a second pass: dropping every match
-- after a group's first leaves each surviving trigger at the position its earliest
-- matching event gave it, where appending the batch's triggers to the block would
-- have moved them.
eventTriggers :: [LoggedEvent.LoggedEvent] -> GameState.GameState -> [PendingTrigger.PendingTrigger]
eventTriggers events gs = eventTriggersGiven Nothing (standingOf gs) events gs

-- `eventTriggers` over a `standing` taken once for many scans of one board,
-- and offering only the trigger sources in `scope` (every one for Nothing):
-- its answer is the whole scan's, less the triggers of sources outside it.
-- `standing` MUST be `gs`'s own up to its log, Mana.triggeredYields' reason.
eventTriggersGiven :: Maybe (Set.Set ObjectId.ObjectId) -> Standing -> [LoggedEvent.LoggedEvent] -> GameState.GameState -> [PendingTrigger.PendingTrigger]
eventTriggersGiven scope standing events gs =
  let -- The scope, applied to every source alike, so the triggers it leaves
      -- are exactly the whole scan's triggers from objects in it.
      restrict m = maybe m (Map.restrictKeys m) scope
      inStatedZones = restrict (standingStated standing)
      -- CR 603.10 in the command zone: the objects there immediately after the
      -- group's events, offered every ability, and those there immediately
      -- before, offered what looks back (CR 603.10a) -- each read off the game
      -- filed at that moment, or the live one (`standing`) for a group none is
      -- filed for. So a plane turned up later saw nothing of what came before
      -- it, and one since turned down (CR 311.6) is offered what it saw. An
      -- object new to the zone in this very group loses its look-back abilities,
      -- `notYetThere`'s narrowing. That half is a regression fence: no board in
      -- the suite turns a plane up beside a permanent leaving.
      --
      -- A plane that left in the group is controlled by the planar controller
      -- after it: CR 901.6 names the new one before the old one leaves.
      --
      -- data/scenarios/planechase's cr-603-10-* and cr-603-10a-* scenarios prove it.
      commandAt group =
        let snapshots = GameState.snapshots gs
            held = restrict . standingCommand . standingOf
            after = maybe (restrict (standingCommand standing)) held (Map.lookup group (Snapshots.boardAfterEvent snapshots))
            keeping p = Map.filter (not . Foldable.null . snd) . Map.map (fmap (filter (p . looksBack . fst)))
         in case Map.lookup group (Snapshots.boardBeforeEvent snapshots) of
              Nothing -> after
              Just board ->
                let before = held board
                    heir oid (controller, abilities) = (if Plane.isPlanarCard oid board then Maybe.fromMaybe controller (Game.lookupObject oid board >>= \obj -> Plane.planarControllerOf obj (Match.gameAfter group gs)) else controller, abilities)
                 in Map.unions [Map.intersection after before, keeping not (Map.difference after before), Map.mapWithKey heir (keeping id (Map.difference before after))]
      -- The command zone immediately after the event, whose objects `commandAt`
      -- offers.
      commandAfter = GameState.command . flip Match.gameAfter gs . LoggedEvent.group
      -- The permanent this event took OFF the battlefield, read from
      -- CR 608.2h last known information -- both the abilities and the objects'
      -- appearance immediately prior to the event, which is what CR 603.10 says
      -- looking back means. Both live in the single `lastKnown` record, written
      -- from the pre-move state by the zone change that deleted the id, so the
      -- ability is read as it existed on the battlefield and CR 603.3a's
      -- controller is who controlled the permanent as it left.
      --
      -- Possible only because Moved names BOTH ids: `object` is the CR 400.7
      -- incarnation in the destination zone, which `lastKnown` knows nothing
      -- about, while `departed` is the key it files under.
      --
      -- Keyed by that departing id, which by construction no longer exists, so
      -- this source collides with no other -- one entry per id means one pass of
      -- `forOne` without leaning on Map.unions' bias.
      --
      -- EVERY battlefield departure contributes, not only the deaths: which
      -- destinations a condition accepts is the CONDITION's business, and keeping
      -- that out of the candidate source is what let CR 603.6c's wider "leaves the
      -- battlefield" arrive as a matcher arm alone.
      --
      -- The `to /= Battlefield` guard is CR 603.6c's own word "another": the
      -- pseudo-move recordMintedArrival emits for a permanent minted straight onto
      -- the battlefield is not a departure.
      --
      -- The departing id is what the placed trigger carries as its SOURCE (CR
      -- 113.7a). CR 603.6c's arriving incarnation is a SECOND slot rather than a
      -- different value in this one -- eventBindings binds it under `became`.
      --
      -- Empty for a permanent that ceased without a zone change running over it,
      -- which files no last known information. That hole is the two group-scoped
      -- unions' too.
      --
      -- Every caller below wants the SAME set out of one recovery now: the
      -- abilities CR 113.6m leaves functioning on the battlefield, whether the
      -- permanent recovered stood there through the event (`laterGroups`,
      -- `sameGroup`) or was taken off BY it (`leftBattlefield`, CR 603.10a's
      -- look-back). It takes the departing id as well as the characteristics: CR
      -- 113.6m's final sentence reads the CR 603.7 declarations, which the
      -- characteristics carry (PC.delayedAbilities).
      -- CR 603.10d: the permanent this event took out of a player's control,
      -- offered for its look-back abilities under the player who lost it. Where a
      -- board before the change is filed and the permanent still stands,
      -- `standingThrough` offers it instead: that entry names the new controller
      -- and `forOne`'s controllerFor answers each look-back condition from the
      -- board before, so a Gains condition (CR 603.10, Risky Move) beside a
      -- granted undying is read under the player who gained it:
      -- data/scenarios/risky-move-holding-a-granted-undying-triggers-when-you-gain-control-of-it.json
      -- proves it.
      --
      -- CR 603.10b: likewise the permanent this event phased out, which no board
      -- after it holds, offered under its controller on the board before, the
      -- one Parun.Engine.Phasing.phaseOutSet always files. Offered for its OWN
      -- event alone, so a bearer phasing out beside others does not see theirs:
      -- The War Doctor's ruling (2023-10-13), which
      -- data/scenarios/the-war-doctor-phasing-out-with-its-aura-gets-no-time-counter.json
      -- proves.
      lookedBackAt onBattlefield logged =
        let filed oid = case boardBefore (LoggedEvent.group logged) of
              Just board | Set.member oid (GameState.battlefield board) -> Just board
              _ -> Nothing
            lookingBack = filter (looksBack . fst)
         in case LoggedEvent.event logged of
              GameEvent.ControlChanged (ControlChanged.MkControlChanged oid before _)
                | Maybe.isJust (filed oid), Map.member oid onBattlefield -> Map.empty
                | otherwise -> case lookingBack (maybe (foldMap snd (Map.lookup oid onBattlefield)) (battlefieldAbilitiesOf . Projection.project oid) (filed oid)) of
                    [] -> Map.empty
                    kept -> Map.singleton oid (before, kept)
              GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.PhaseOut oid _ _ _ _) -> case filed oid of
                Just board | Just controller <- Projection.controllerOf oid board -> Map.singleton oid (controller, lookingBack (battlefieldAbilitiesOf (Projection.project oid board)))
                _ -> Map.empty
              _ -> Map.empty
      -- The board filed immediately before the events of a group
      -- (Snapshots.boardBeforeEvent), where one is.
      boardBefore group = Map.lookup group (Snapshots.boardBeforeEvent (GameState.snapshots gs))
      -- CR 603.10: the permanents standing after a group's events, each with the
      -- abilities it had before them where it looks back (`acrossEvent`), off
      -- the two samples. One the earlier sample lacks keeps what it has:
      -- `newlyThere` narrows an arrival. data/scenarios/leaves-trigger's Relic
      -- Vial, Vampiric Sliver, Humility and Decaying Soil scenarios prove it.
      standingThrough prior board =
        let earlier = onBattlefieldOf prior
         in Map.mapWithKey (\oid (controller, abilities) -> (controller, maybe abilities (\(_, before) -> acrossEvent before abilities) (Map.lookup oid earlier))) (onBattlefieldOf board)
      leftBattlefield event = case event of
        GameEvent.Moved (Moved.MkMoved zc _ _ _ _ _ _ _ _ _ _ _ _ _)
          | ZoneChange.from zc == Zone.Battlefield && ZoneChange.to zc /= Zone.Battlefield ->
              case Map.lookup (ZoneChange.departed zc) (Snapshots.lastKnown (GameState.snapshots gs)) of
                Nothing -> Map.empty
                Just lk ->
                  Map.singleton
                    (ZoneChange.departed zc)
                    (LastKnown.controller lk, battlefieldAbilitiesOf (LastKnown.characteristics lk))
        -- CR 800.4a's removal, recovered the same way and from the same record:
        -- the permanent is not on the battlefield at the CR 117.5 boundary
        -- because it is not in the game at all, so last known information is the
        -- only reading of it there is. The id is its own -- nothing was minted
        -- for it to become -- and it too no longer exists, so this collides with
        -- no other source.
        --
        -- Battlefield only: CR 730.4a's crossing records the event for a card
        -- leaving any main-game zone, and a card in a graveyard has no
        -- battlefield abilities to offer.
        GameEvent.LeftTheGame (LeftTheGame.MkLeftTheGame oid from _ _)
          | from == Zone.Battlefield -> case Map.lookup oid (Snapshots.lastKnown (GameState.snapshots gs)) of
              Nothing -> Map.empty
              Just lk -> Map.singleton oid (LastKnown.controller lk, battlefieldAbilitiesOf (LastKnown.characteristics lk))
          | otherwise -> Map.empty
        GameEvent.Milled {} -> Map.empty
        GameEvent.ArrivedUnseen _ -> Map.empty
        GameEvent.PlayerActed _ -> Map.empty
        GameEvent.CountedAct _ -> Map.empty
        GameEvent.LandPlayed {} -> Map.empty
        GameEvent.LostTheGame _ -> Map.empty
        GameEvent.ManifestedDread {} -> Map.empty
        GameEvent.FacedDilemma {} -> Map.empty
        GameEvent.CommittedCrime {} -> Map.empty
        GameEvent.Expended {} -> Map.empty
        GameEvent.DieResultSettled _ -> Map.empty
        GameEvent.RolledToVisit _ -> Map.empty
        GameEvent.PlanarDieRolled _ -> Map.empty
        GameEvent.TurnedUpOffDeck _ -> Map.empty
        GameEvent.ChaosEnsued _ -> Map.empty
        GameEvent.DaytimeChanged _ -> Map.empty
        GameEvent.GameBegan -> Map.empty
        GameEvent.ClassLevelSet _ -> Map.empty
        GameEvent.Plotted _ -> Map.empty
        GameEvent.PermanentActed _ -> Map.empty
        GameEvent.BecameAttacked _ -> Map.empty
        GameEvent.AttackersDeclared _ -> Map.empty
        GameEvent.BecameTapped _ -> Map.empty
        GameEvent.TappedToPay _ -> Map.empty
        GameEvent.BecameUntapped _ -> Map.empty
        GameEvent.TappedForMana _ -> Map.empty
        GameEvent.ManaAdded _ -> Map.empty
        GameEvent.ManaAbilityResolved _ -> Map.empty
        GameEvent.CoinFlipped {} -> Map.empty
        GameEvent.StickerPut _ -> Map.empty
        GameEvent.ActivatedAbilityResolved _ -> Map.empty
        GameEvent.TriggeredAbilityResolved _ -> Map.empty
        GameEvent.TriggeredAbilityFinished _ -> Map.empty
        GameEvent.CardArrived _ -> Map.empty
        GameEvent.Moved {} -> Map.empty
        GameEvent.DamageDealt _ -> Map.empty
        GameEvent.DamagePrevented {} -> Map.empty
        GameEvent.Regenerated {} -> Map.empty
        GameEvent.StepBegan {} -> Map.empty
        GameEvent.SpellCast {} -> Map.empty
        GameEvent.SpellCopied _ -> Map.empty
        GameEvent.AbilityPutOntoStack _ -> Map.empty
        GameEvent.BecameMonarch _ -> Map.empty
        GameEvent.TookInitiative _ -> Map.empty
        GameEvent.MulliganDeclared _ -> Map.empty
        GameEvent.PickedToChooseStarter _ -> Map.empty
        GameEvent.StartingPlayerDetermined _ -> Map.empty
        GameEvent.Discarded {} -> Map.empty
        GameEvent.Drew {} -> Map.empty
        GameEvent.Revealed {} -> Map.empty
        GameEvent.KeptDrawUnrevealed {} -> Map.empty
        GameEvent.Looked {} -> Map.empty
        GameEvent.Voted {} -> Map.empty
        GameEvent.VoteFinished {} -> Map.empty
        GameEvent.ChoseSecretly {} -> Map.empty
        GameEvent.Announced {} -> Map.empty
        GameEvent.ChoiceRevealed {} -> Map.empty
        GameEvent.AttackerDeclared {} -> Map.empty
        GameEvent.BecameBlocking {} -> Map.empty
        GameEvent.BlocksDeclared {} -> Map.empty
        GameEvent.AttackerBlocked {} -> Map.empty
        GameEvent.AttackerUnblocked _ -> Map.empty
        GameEvent.SpellCountered _ -> Map.empty
        GameEvent.AbilityCountered _ -> Map.empty
        GameEvent.HalfUnlocked {} -> Map.empty
        GameEvent.TurnedFaceUp _ -> Map.empty
        GameEvent.Transformed {} -> Map.empty
        GameEvent.BecameDesignated {} -> Map.empty
        GameEvent.Mentored {} -> Map.empty
        GameEvent.Exploited {} -> Map.empty
        GameEvent.BecameCrewed _ -> Map.empty
        GameEvent.Convoked _ -> Map.empty
        GameEvent.Saddled _ -> Map.empty
        GameEvent.Enlisted {} -> Map.empty
        GameEvent.Crewed _ -> Map.empty
        GameEvent.PermanentSacrificed {} -> Map.empty
        GameEvent.AbilityTriggered {} -> Map.empty
        GameEvent.AbilityActivated _ -> Map.empty
        GameEvent.LifeLost {} -> Map.empty
        GameEvent.LifeGained {} -> Map.empty
        GameEvent.CountersPut {} -> Map.empty
        GameEvent.PlayerCountersPut {} -> Map.empty
        GameEvent.PlayerCountersRemoved {} -> Map.empty
        GameEvent.CountersRemoved {} -> Map.empty
        GameEvent.ControlChanged {} -> Map.empty
        GameEvent.VentureMarkerEntered {} -> Map.empty
        GameEvent.BecameTarget {} -> Map.empty
        GameEvent.BecameAttached {} -> Map.empty
        GameEvent.BecameUnattached {} -> Map.empty
      -- CR 603.10a's look-back at the permanent this event removed: the
      -- abilities it had that functioned on the battlefield, `battlefieldAbilitiesOf`
      -- above's filter and `conditionPutsSelfInto`'s exception both applying.
      -- CR 400.7f's own datum, and part of the one thing `eventBindings` is told
      -- that it could not read off the event it was handed: for each permanent
      -- this batch put from the battlefield into a graveyard, the id it BECAME
      -- there. `departed` is the key because that is the id a borne trigger
      -- carries as its source (CR 113.7a), so `pend` below can ask it about the
      -- bearer.
      --
      -- Battlefield to GRAVEYARD alone, that being the only destination the rule
      -- names ("in its owner's graveyard"); every other departure contributes
      -- nothing, and a bearer with no entry gets Nothing.
      --
      -- The whole scanned batch rather than one group, because the rule's second
      -- sentence is the CR 704.5m burial, which happens at a strictly later SBA
      -- pass than the host's death. No wider than the rule even so: a permanent
      -- whose graveyard arrival was EARLIER than the event was not on the
      -- battlefield when it happened, so none of the candidate sources below
      -- offers its abilities and no trigger of its is ever gathered to ask about.
      becameInGraveyard =
        Map.fromList
          ( Maybe.mapMaybe
              (fmap (\zc -> (ZoneChange.departed zc, ZoneChange.object zc)) . Game.diedChange . LoggedEvent.event)
              events
          )
      -- CR 400.7e's new object for the sacrifice a CR 603.10a look-back event
      -- names by its pre-move id, which is why the WHOLE table goes to
      -- eventBindings: nothing on GameEvent.PermanentSacrificed names what the
      -- permanent became. Every PUBLIC destination, the rule's "in the zone it
      -- moved to ... if that zone is a public zone", so Rest in Peace's exile
      -- (CR 614.1) is found as a graveyard is; a hand or library contributes
      -- nothing. Every card a melded or merged permanent became (CR 713.8c,
      -- 731.3c).
      becameInPublicZone =
        Map.fromList
          ( Maybe.mapMaybe
              (publicDeparture . LoggedEvent.event)
              events
          )
      publicDeparture event = case event of
        GameEvent.Moved m
          | let change = Moved.change m,
            ZoneChange.from change == Zone.Battlefield,
            not (Game.isHiddenZone (ZoneChange.to change)) ->
              Just (ZoneChange.departed change, Moved.arrivals m)
        _ -> Nothing
      -- The batch cut into its CR 704.3 / CR 608.2f events, by the one reading of
      -- simultaneity delayedPending shares (`eventGroups` above).
      groups = eventGroups events
      -- `leftBattlefield` over one event group, computed ONCE per group and
      -- shared by `laterGroups` and `sameGroup` below.
      perGroup = fmap (Map.unions . fmap (leftBattlefield . LoggedEvent.event)) groups
      -- CR 603.10's first sentence, per EVENT GROUP: the permanents still on the
      -- battlefield when each event happened that have left by the CR 117.5
      -- boundary. Entry i is the union of `leftBattlefield` over the events at a
      -- strictly LATER group -- so neither an event's own departure nor a
      -- SIMULTANEOUS one is in its entry. That is not an optimisation: a
      -- permanent removed by this same event does not exist immediately after it,
      -- and reaches it only through the look-back below.
      --
      -- Strictly later GROUP, never strictly later index: two events of one group
      -- happened at the same time, so neither is "after" the other, and ordering
      -- them by the order the implementation happened to record them in is the
      -- order-dependence this whole binding exists to remove (#615).
      --
      -- A right scan over the groups rather than a lookup table: scanr shares each
      -- suffix's union with the one before, so the batch costs one pass, and a
      -- whole-board combat death batch that collapses into ONE group now costs one
      -- union rather than one per death. `drop 1` is the alignment, shifting
      -- scanr's "from i onward" to "from i+1 onward".
      --
      -- The controller and abilities here are the ones the permanent had as it
      -- LEFT, one moment after the event that triggered them rather than at it --
      -- so this is the SECOND reading of such a permanent, and loses to the first.
      -- `onBattlefieldOf` above already holds it, sampled at the event itself,
      -- because a permanent that departs at a later group was still standing when
      -- this group's sample was taken; Map.unions is left-biased and that entry
      -- comes first. What is left for this binding is the group the sample does not
      -- name, where last known information is the only reading there is.
      --
      -- CR 113.6m applies here the same way it applies to `leftBattlefield` now:
      -- this permanent WAS on the battlefield when the event happened, so one of
      -- its abilities that functions only in a graveyard was no more watching
      -- then than it is now. The behaviour's proving case is Squee, Goblin Nabob
      -- leaving the battlefield after an upkeep began in the same batch, in
      -- Parun.TriggerSpec's `bystanderZoneSpec` -- which reaches the same answer
      -- through the sample above, that being the reading that wins. The filter is
      -- kept identical here so the two cannot disagree on the fallback path.
      --
      -- NARROWED by `arrivedOnBattlefieldLater` below, the mirror question this
      -- recovery does not otherwise ask: a permanent the batch put onto the
      -- battlefield AFTER this event did not exist immediately after it, so its
      -- departure at a later group makes it no witness rather than one.
      laterGroups = List.zipWith Map.withoutKeys (drop 1 (List.scanr Map.union Map.empty perGroup)) arrivedOnBattlefieldLater
      -- The ids a BATTLEFIELD arrival in this block minted, keyed the way
      -- `leftBattlefield` keys a departure: ZoneChange.object is the incarnation
      -- that stood on the battlefield, and ZoneChange.departed names that same
      -- incarnation when it leaves, so the two coincide on exactly the permanent
      -- this narrowing is about. `leftZone`'s argument one zone over.
      --
      -- CR 111.3's token and a conjured card, which no rule covers, come through too:
      -- recordMintedArrival writes from == to == Battlefield, which fails every
      -- departure test and passes this arrival one -- so a token created partway
      -- through a batch and buried by CR 704.5f before the boundary is withheld
      -- from the batch's earlier events for the same reason a returning card is.
      arrivalsOnBattlefieldIn block = Set.fromList (Maybe.mapMaybe (arrivedOnBattlefieldAt . LoggedEvent.event) (Foldable.toList block))
      arrivedOnBattlefieldAt event = fmap ZoneChange.object (Game.enteredBattlefieldChange event)
      -- CR 603.10's first sentence on the battlefield's ARRIVAL side, and
      -- `arrivedLater`'s mirror: entry i holds the ids that reached the
      -- battlefield at a STRICTLY LATER group, which `laterGroups` subtracts.
      --
      -- Strictly later for `arrivedLater`'s reason, which is CR 603.6a: two events
      -- of one group happened at the same time, so a permanent that entered
      -- alongside the event did exist immediately after it and keeps its place --
      -- the simultaneous newcomer the whole grouping exists to preserve.
      --
      -- That boundary is UNOBSERVABLE on any board this module recorded, and no
      -- card can be found that reaches it: the only id the `drop 1` keeps is one
      -- that arrived at this very group and departed at a later one, and such an
      -- id is on the battlefield when `recordEvent` samples the group's last
      -- member -- so `onBattlefieldOf` already holds it, and Map.unions' left
      -- bias makes the sample outrank whatever this narrowing does to `later`.
      -- The one path where it decides anything is the sample's fallback to the
      -- LIVE board, which is a fixture appending to the log directly. Written
      -- strictly all the same: the two narrowings have to state the same
      -- boundary, since the day a sample goes missing on a real board is not the
      -- day to discover they disagreed about simultaneity.
      --
      -- Narrowing `laterGroups` alone, never the sample: `battlefieldAt` already
      -- reads the board as it stood at each group, so a permanent that had not
      -- arrived is missing from it. What is left is this recovery, which is per
      -- BATCH -- it asks only whether an id departed later, never whether it had
      -- arrived yet.
      --
      -- Not applied to `sameGroup`, which is CR 603.10a's look-back at "the
      -- appearance of objects immediately prior to the event": a permanent that
      -- both arrived and departed in the event's OWN group is the case the two
      -- narrowings have to answer alike, and `arrivedLater` leaves it alone.
      arrivedOnBattlefieldLater = drop 1 (List.scanr (Set.union . arrivalsOnBattlefieldIn) Set.empty groups)
      -- The ids an arrival in `zone` in this block minted, keyed by the ARRIVING
      -- incarnation -- ZoneChange.object, the key the live read would hold them
      -- under, and the key `leftZone` files the same card's later departure
      -- under (`leftZone` argues that the two ids coincide).
      arrivalsIn zone block = Set.fromList (Maybe.mapMaybe (arrivedAt zone . LoggedEvent.event) (Foldable.toList block))
      arrivedAt zone event = case movedOf event of
        Just zc | ZoneChange.to zc == zone -> Just (ZoneChange.object zc)
        _ -> Nothing
      -- CR 603.10's first sentence on the ARRIVAL side, and `laterGroups`' mirror:
      -- a card that reached a graveyard at a STRICTLY LATER group did not exist
      -- immediately after this group's events, so it is no witness to them and is
      -- subtracted from the live read below. Strictly later for `laterGroups`'
      -- reason -- two events of one group happened at the same time, so a card
      -- buried by an event of the SAME group did exist immediately after it, and
      -- keeping the two boundaries aligned is what stops the arrival and departure
      -- narrowings from disagreeing about simultaneity.
      --
      -- Subtracting from the live read rather than reconstructing each group's
      -- graveyard: a card that was in a graveyard BEFORE the batch has no arrival
      -- event in the log this scan reads, so it is in no entry here and survives
      -- every subtraction, which is the answer the rule wants. A Set and a right
      -- scan for `laterGroups`' reasons, `drop 1` being the same alignment.
      arrivedLater zone = drop 1 (List.scanr (Set.union . arrivalsIn zone) Set.empty groups)
      -- CR 603.10's first sentence on the graveyard's DEPARTURE side, and
      -- `laterGroups`' graveyard and exile twin: entry i holds every card that left
      -- `zone` at a STRICTLY LATER group, recovered from CR 608.2h last known
      -- information. It was in the graveyard immediately after group i's events,
      -- so what CR 113.6k and 113.6m let function there is checked against them --
      -- Bloodghast's landfall seeing a land that entered before the same
      -- resolution returned it to hand, or CR 702.55c's Blind Hunter leaving exile
      -- to pay a cost its haunted creature was sacrificed for
      -- (data/scenarios/leaves-trigger's cr-702-55c-blind-hunter-spent-* prove
      -- it). Strictly later because a card removed by
      -- this group's own event did not exist immediately after it; the look-back
      -- exception is `leftSame` below.
      --
      -- A card that was there before the batch and one the batch put there are
      -- served alike; the second is narrowed by `arrivedLater` in `zoneAt`
      -- below, so it reaches no event before its own arrival. Parun.ZoneTriggerSpec's
      -- Travel Through Caradhras case is the proving board. Both boundaries --
      -- strictly later, and that narrowing -- are regression fences: loosening
      -- either leaves the suite green, since no board in the suite offers a
      -- first-sentence graveyard condition the event that removes its card, and
      -- none buries a watcher after the event it would wrongly see.
      leftLater zone = drop 1 (List.scanr (Map.union . Map.unions . fmap (leftZone zone . LoggedEvent.event)) Map.empty groups)
      -- CR 603.10a's third family, `sameGroup`'s twin: a card that left `zone`
      -- at the event's OWN group, offered for its look-back abilities
      -- only -- CR 113.6k's "when this card leaves your graveyard", whose bearer
      -- is the departing card itself and so is gone by the CR 117.5 boundary.
      -- Disjoint from `leftLater`'s entry, an id departing at exactly
      -- one group. Proved by Parun.ZoneTriggerSpec's "CR 603.10a a card's own
      -- leaves-your-graveyard trigger sees its own departure".
      -- In exile a regression fence: no board in the suite has a haunting card
      -- leave in the event its creature dies in.
      leftSame zone = fmap (Map.filter (not . Foldable.null . snd) . Map.map (fmap (filter (looksBack . fst))) . Map.unions . fmap (leftZone zone . LoggedEvent.event) . NonEmpty.toList) groups
      -- CR 111.7 / 704.5e: the tokens and copies the batch put into `zone` that
      -- have ceased to exist there. No event says so, unlike a departure, so the
      -- filed boards say how long each stood: an ability is checked against the
      -- board after the group, or, looking back (CR 603.10a), the board before
      -- it. It was there immediately after the group that put it there, even when
      -- no filed board holds it: one state-based action check both buries a token
      -- and ends it. `notYetThere` drops its look-back conditions for that group.
      -- So a dying token copy of Kozilek, Butcher of Truth triggers, and a token
      -- Nether Traitor sees the deaths after its own up to the check that ends it:
      -- data/scenarios/leaves-trigger's cr-111-7-*, cr-704-5e-*, cr-702-55a-a-*
      -- and cr-603-10a-a-token-* prove it. In exile a regression fence: no board
      -- in the suite gives a token a trigger that functions there.
      ceased zone = Map.unions (fmap (recordedIn zone) (filter (\oid -> Maybe.isNothing (Game.lookupObject oid gs)) (Set.toAscList (foldMap (arrivalsIn zone) groups))))
      ceasedAt zone =
        let gone = ceased zone
            standsIn board oid = maybe False ((== zone) . Object.zone) (Game.lookupObject oid board)
            at block arrived =
              let group = LoggedEvent.group (NonEmpty.head block)
                  after = Match.gameAfter group gs
                  before = Map.findWithDefault after group (Snapshots.boardBeforeEvent (GameState.snapshots gs))
               in Map.filter (not . Foldable.null . snd) (Map.mapWithKey (\oid -> fmap (filter (\(condition, _) -> Set.member oid arrived || standsIn (if looksBack condition then before else after) oid))) gone)
         in zipWith at groups (arrivedSame zone)
      -- CR 603.10a on the ARRIVAL side: a look-back condition is checked against
      -- "the appearance of objects immediately prior to the event", when a card
      -- the event's OWN group put into a graveyard was not there yet. So such a
      -- card keeps only its first-sentence conditions for that group -- the
      -- Nether Traitor ruling, "if Nether Traitor and another creature are put
      -- into your graveyard at the same time, Nether Traitor's ability won't
      -- trigger". Parun.ZoneTriggerSpec's "CR 603.10a a Kami of Mourning grant
      -- does not see the death that buried its own card" proves it.
      arrivedSame zone = fmap (arrivalsIn zone) groups
      notYetThere arrived =
        Map.filter (not . Foldable.null . snd) . Map.mapWithKey (\oid entry -> if Set.member oid arrived then fmap (filter (not . looksBack . fst)) entry else entry)
      -- The graveyards, or exile, each group's events are checked against: the
      -- live read, plus what departed later, looks back at its own departure or
      -- ceased to exist, less what arrived later, and less the look-back
      -- conditions of what arrived in this very group. What looks back is read
      -- off the board before the group where one is filed (`acrossEvent`): a
      -- Nether Traitor does not see the Yixlid Jailer silencing it die.
      zoneAt zone standingIn =
        let throughGroup block current = case boardBefore (LoggedEvent.group (NonEmpty.head block)) of
              Nothing -> current
              Just board ->
                Map.filter (not . Foldable.null . snd) $
                  Map.mergeWithKey
                    (\_ (_, before) (controller, after) -> Just (controller, acrossEvent before after))
                    (fmap (fmap (\before -> acrossEvent before [])))
                    (fmap (fmap (acrossEvent [])))
                    (restrict (standingIn (standingOf board)))
                    current
         in List.zipWith6
              (\block same later gone arrived here -> notYetThere here (Map.withoutKeys (throughGroup block (Map.unions [restrict (standingIn standing), later, same, gone])) arrived))
              groups
              (leftSame zone)
              (leftLater zone)
              (ceasedAt zone)
              (arrivedLater zone)
              (arrivedSame zone)
      graveyardAt = zoneAt Zone.Graveyard standingGraveyards
      exileAt = zoneAt Zone.Exile standingExile
      -- CR 603.10a, the other half of that rule: for a LOOK-BACK condition the
      -- board that matters is "the appearance of objects immediately prior to the
      -- event", on which every permanent this same event removed was still
      -- standing. So a bearer that departed in the event's OWN group is offered
      -- alongside the strictly-later ones.
      --
      -- CR 603.10a's own Example is this and nothing else: an artifact watching
      -- creatures die "triggers twice, even though the artifact goes to its
      -- owner's graveyard at the same time as the creatures". Meren of Clan Nel
      -- Toth dying to Day of Judgment beside a Goblin Piker is that Example with
      -- an experience counter in place of the life, and Parun.TriggerSpec proves
      -- it for BOTH object-id orders.
      --
      -- Narrowed to the conditions that rule lists, by `looksBack` below, and
      -- narrowed HERE rather than at the match: admitting the bearer for a
      -- CR 603.10 first-sentence condition would say a permanent existed
      -- immediately after the event that removed it. The other direction is the
      -- one that would answer the sequential case wrong -- a Meren destroyed by
      -- one part of a resolution must not see creatures buried by a LATER part,
      -- which is a different group and so absent from this entry.
      --
      -- Not deduplicated against the entry above: an id departs at exactly one
      -- group, so the two maps are disjoint. The event's own departure is here
      -- too. An AnyOf keeps its look-back disjuncts alone (CR 603.1b): Sludge
      -- Strider does not see an artifact enter as it leaves.
      sameGroup = fmap (Map.map (fmap (narrowedBy onlyLookBack))) perGroup
      -- CR 113.6k / 702.29c: the discarded card, cycled or not, where no standing
      -- scan finds it: in a library a redirect revealed it into (Wheel of Sun and
      -- Moon), in the command zone its owner put it into instead of that library
      -- (CR 903.9b), or gone since from the zone it landed in, a commander CR 903.9a
      -- moved out of exile. The graveyard is `inGraveyards`' and exile `inExile`'s.
      --
      -- A card nobody saw, Library of Leng's, triggers nothing (CR 603.2f, its
      -- characteristics being undefined besides: CR 701.9c). The command zone is
      -- public (CR 400.2). The quagnoth-*, titanbones-* and
      -- into-the-command-zone discard scenarios prove each.
      --
      -- Abilities come from the PROJECTION or its last known record (CR 613.1
      -- names no zone, CR 608.2h). The controller is the OWNER, CR 113.8's second
      -- clause (CR 108.4).
      discardedCard event = case event of
        GameEvent.Discarded discarded
          | Count.findableAfterMove gs (Discarded.card discarded) ->
              let oid = Discarded.card discarded
                  offered owner zone pc = case Maybe.mapMaybe (functionsIn (PC.subtypes pc) (PC.delayedAbilities pc) zone) (PC.triggeredAbilities pc) of
                    [] -> Map.empty
                    abilities -> Map.singleton oid (owner, abilities)
               in case Game.lookupObject oid gs of
                    Just obj
                      | Game.isHiddenZone (Object.zone obj) || Object.zone obj == Zone.Command -> offered (Object.owner obj) (Object.zone obj) (Projection.project oid gs)
                      | otherwise -> Map.empty
                    Nothing -> case Game.lastKnownOf oid gs of
                      Nothing -> Map.empty
                      Just lk -> offered (LastKnown.owner lk) (LastKnown.zone lk) (LastKnown.characteristics lk)
        _ -> Map.empty
      -- A card this event took OUT of a graveyard, or of exile, recovered from CR
      -- 608.2h last known information: the twin of `leftBattlefield`, and what
      -- `leftLater` above offers to the batch's earlier events. Corpse
      -- Churn milling Narcomoeba and returning it in one resolution is the board
      -- for a card the batch itself put there, in Parun.ZoneTriggerSpec's
      -- `graveyardTriggerSpec`.
      --
      -- Keyed by `ZoneChange.departed`, the incarnation in that zone: the id
      -- `ZoneChange.object` named when it ARRIVED, which is the id `arrivedLater`
      -- subtracts, the id the live read would have offered, and the one
      -- `matchesTriggerGiven` compares against for a Self PutIntoZone.
      -- The two ids coincide by construction, and that is the hinge of this source.
      --
      -- Abilities from the last known projection rather than a printed face: a
      -- ceased id has no face to look up, and `LastKnown` carries none. So a
      -- granted ability is seen here -- Oglor, Devoted Assistant's perpetual
      -- leaves-your-graveyard trigger, for a card that has already left, and
      -- Parun.ZoneTriggerSpec's "CR 603.10a Oglor's perpetual grant fires as the
      -- milled card leaves the graveyard" proves it. The KEYWORD-MINTED abilities
      -- join them unfiltered, as in `standingOf`: haunt still targets and recover
      -- still asks for its payment with no card left to move.
      -- data/scenarios/leaves-trigger's cr-702-59a-grim-harvest-delved-* proves
      -- it for recover.
      --
      -- The controller is `LastKnown.controller`, which for a graveyard card is
      -- the OWNER and so agrees with `standingOf` -- CR 113.8's second clause,
      -- CR 108.4 giving a card in a graveyard or exile no controller. Not asserted
      -- by the
      -- read but true of the write: `changeZoneAttaching` computes it as
      -- Projection.controllerOf, which bottoms out at Object.enteredUnder and then
      -- the owner, and only a CR 613.1b layer-2 effect could move it -- those
      -- reach permanents (CR 110.2), never a card in a graveyard.
      --
      -- `functionsIn` is CR 113.6k's own gate, as it is for `standingOf` and
      -- not for `leftBattlefield`: without it a departed Doomed
      -- Traveler would be offered its dies trigger from a graveyard, and a
      -- "whenever another creature dies" watcher would be offered ITS trigger for
      -- the very move that buried it -- CR 400.7 having minted a fresh id, the
      -- "another" test compares two different ids and passes. Proved by
      -- Parun.ZoneTriggerSpec's "CR 113.6k a battlefield-only trigger on a card
      -- that arrived in a graveyard and left it is not offered": Come Back Wrong
      -- destroys a Meren of Clan Nel Toth and returns her in one resolution, and
      -- removing this filter hands her controller an experience counter for her
      -- own death.
      --
      -- Disjoint from the live read by construction, not by Map.union's bias: an
      -- id in `lastKnown` is one the same write deleted from GameState.objects,
      -- and CR 400.7 mints a fresh id per move, so `standingOf` drops it.
      --
      -- Unprinted: a card exiled face down (CR 406.3a) whose own ability would
      -- trigger there; its record is filed face up and would be offered.
      leftZone zone event = case movedOf event of
        Just zc | ZoneChange.from zc == zone && Game.leftOrigin zc -> recordedIn zone (ZoneChange.departed zc)
        _ -> Map.empty
      -- The abilities functioning in `zone` of an object that ceased there.
      recordedIn zone oid = case Map.lookup oid (Snapshots.lastKnown (GameState.snapshots gs)) of
        Just lk
          | LastKnown.zone lk == zone ->
              let pc = LastKnown.characteristics lk
                  minted = case zone of
                    Zone.Graveyard -> Keyword.graveyardTriggeredAbilitiesOf (PC.cardTypes pc) (Map.keysSet (PC.keywords pc))
                    Zone.Exile -> Keyword.exileTriggeredAbilitiesOf (PC.keywords pc)
                    _ -> []
               in case Maybe.mapMaybe (functionsIn (PC.subtypes pc) (PC.delayedAbilities pc) zone) (PC.triggeredAbilities pc) <> fmap whole minted of
                    [] -> Map.empty
                    abilities -> Map.singleton oid (LastKnown.controller lk, abilities)
        _ -> Map.empty
      -- CR 702.35a's SECOND ability, for the card its first ability exiled:
      -- minted off the madness ability the discard RECORDED as applied
      -- (Discarded.madness), `spellCast`'s event scope, and not off the exiled
      -- card's keywords now. The trigger fires on the discard (CR 603.2), so a
      -- madness Falkenrath Gorger granted still triggers after the Gorger has
      -- left -- state-based actions run before triggers are gathered (CR
      -- 117.5). The controller is the OWNER, `inExile`'s reason. Parun.CastSpec's "CR 702.35a the
      -- Gorger dying before the trigger is gathered still casts the Vampire"
      -- proves the grant case.
      exiledForMadness event = case event of
        GameEvent.Discarded (Discarded.MkDiscarded _ oid _ (Just payload) _ _)
          | Just obj <- Game.lookupObject oid gs ->
              Map.singleton oid (Object.owner obj, [whole (Keyword.madnessCast payload)])
        _ -> Map.empty
      -- CR 603.10g: the planes and phenomena a planeswalk walked away from, read
      -- back in time. Each that is gone by the scan -- turned face down into a
      -- new object (CR 901.7a) or out of the game with its owner (CR 901.10) --
      -- has its printed face read from CR 608.2h last known information, keyed
      -- by the id it had face up. One still face up (CR 901.11c on the CR
      -- 901.10 road) is `commandAt`'s. That gate is
      -- unobserved: without it the union's bias hands the id to this source
      -- instead, which offers the same trigger under the same controller. A plane that left with its owner is walked away
      -- from (CR 701.31d) and still triggers, as Sanctum of Serra's ruling
      -- says. Its look-back abilities only, `sameGroup`'s narrowing. CR
      -- 901.6's controller is the planar controller, which is the player who
      -- planeswalked (CR 701.31a): the record would name the departing owner
      -- for a plane that left with them (CR 800.4p).
      walkedAwayFrom logged = case LoggedEvent.event logged of
        GameEvent.TurnedUpOffDeck e ->
          Map.fromList
            ( do
                oid <- Set.toAscList (TurnedUpOffDeck.awayFrom e)
                Monad.guard (Set.notMember oid (commandAfter logged))
                Just face <- [Game.faceOfWithLastKnown oid gs]
                let abilities = filter (looksBack . fst) (fmap whole (Face.triggeredAbilities face))
                Monad.guard (not (Foldable.null abilities))
                pure (oid, (TurnedUpOffDeck.player e, abilities))
            )
        _ -> Map.empty
      -- CR 311.7's last case: chaos ensuing for one plane card still in its
      -- planar deck, revealed, triggers that card's chaos ability, controlled
      -- by the current planar controller. Read through last known information
      -- (CR 608.2h), so a card the resolving effect has moved on since still
      -- triggers. One face up is `commandAt`'s. The abilities are those that
      -- trigger from the command zone, where a planar card lies.
      -- Parun.PlanechaseSpec's "CR 311.7 Pools of Becoming triggers each
      -- revealed plane's chaos ability" proves it.
      --
      -- Implementation-defined: in Grand Melee, the worked turn's planar
      -- controller, CR 311.7 naming one "current planar controller" of
      -- several.
      chaosEnsuedOn logged = case LoggedEvent.event logged of
        GameEvent.ChaosEnsued (Just oid)
          | Set.notMember oid (commandAfter logged),
            Just face <- Game.faceOfWithLastKnown oid gs,
            Plane.isPlanarFace face,
            abilities@(_ : _) <- filter (Set.member Zone.Command . zonesTriggeredFrom . fst) (fmap whole (Face.triggeredAbilities face)) ->
              Map.singleton oid (Plane.planarController gs, abilities)
        _ -> Map.empty
      -- CR 113.6k's other zone: the spell that just became cast, offered from the
      -- STACK, where CR 601.2a leaves it. Desolation Twin's "when you cast this
      -- spell" is borne by an object that is on nobody's battlefield and in
      -- nobody's graveyard, so no source above can reach it.
      --
      -- Scoped to the CAST EVENT rather than computed once over TurnRegisters.stack,
      -- which is `discardedCard`'s shape. Not for want of a controller: CR 405.4's
      -- caster is stamped into Object.enteredUnder by changeZoneCasting, and
      -- Projection.defaultControllerOf reads it back, so a standing scan would
      -- find the caster rather than falling back to the owner. The narrower scope
      -- is what the WORK asks for -- a Self SpellCast is the only condition
      -- zonesTriggeredFrom puts on the stack and it matches no other event, so a
      -- standing scan of every spell would answer alike at more cost. An
      -- ability that states it functions on the stack (CR 113.6b) and watches
      -- some other event is `inStatedZones`' instead.
      --
      -- The KEYWORD-MINTED abilities join the printed ones and are NOT filtered by
      -- `functionsIn`, `exileCandidate`'s split above and for its reason: CR
      -- 702.85a states the zone itself -- "functions only while the spell with
      -- cascade is on the stack" -- so rule 113.6's default has already been
      -- overridden by the rule that mints it.
      -- Parun.Engine.Keyword.stackTriggeredAbilitiesOf is what decides which
      -- keywords reach this: cascade and storm.
      --
      -- The abilities and keywords are the PROJECTION's (CR 613.1 names no
      -- zone), so Imoti, Celebrant of Bounty's granted cascade triggers --
      -- data/scenarios/keyword-trigger/cr-613-1f-imoti-grants-a-six-drop-spell-cascade.json
      -- proves it. The delayed declarations are the projection's too
      -- (CR 707.2); the face only gates a spell with a card behind it.
      spellCast event = case event of
        GameEvent.SpellCast (SpellWasCast.MkSpellWasCast caster spell _ _ _ _ _ _ _ _ _ _ _ _) -> case Game.faceOf spell gs of
          Nothing -> Map.empty
          Just _ ->
            let pc = Projection.project spell gs
             in case Maybe.mapMaybe (functionsIn (PC.subtypes pc) (PC.delayedAbilities pc) Zone.Stack) (PC.triggeredAbilities pc) <> fmap whole (Keyword.stackTriggeredAbilitiesOf (PC.keywords pc)) of
                  [] -> Map.empty
                  abilities -> Map.singleton spell (caster, abilities)
        -- CR 707.10: a copy is not cast, so no "when you cast this spell" fires.
        GameEvent.SpellCopied _ -> Map.empty
        GameEvent.AbilityPutOntoStack _ -> Map.empty
        GameEvent.Discarded {} -> Map.empty
        GameEvent.Drew {} -> Map.empty
        GameEvent.Moved {} -> Map.empty
        GameEvent.DamageDealt _ -> Map.empty
        GameEvent.DamagePrevented {} -> Map.empty
        GameEvent.Regenerated {} -> Map.empty
        GameEvent.StepBegan {} -> Map.empty
        GameEvent.BecameMonarch _ -> Map.empty
        GameEvent.TookInitiative _ -> Map.empty
        GameEvent.MulliganDeclared _ -> Map.empty
        GameEvent.PickedToChooseStarter _ -> Map.empty
        GameEvent.StartingPlayerDetermined _ -> Map.empty
        GameEvent.Revealed {} -> Map.empty
        GameEvent.KeptDrawUnrevealed {} -> Map.empty
        GameEvent.Looked {} -> Map.empty
        GameEvent.Voted {} -> Map.empty
        GameEvent.VoteFinished {} -> Map.empty
        GameEvent.ChoseSecretly {} -> Map.empty
        GameEvent.Announced {} -> Map.empty
        GameEvent.ChoiceRevealed {} -> Map.empty
        GameEvent.AttackerDeclared {} -> Map.empty
        GameEvent.BecameBlocking {} -> Map.empty
        GameEvent.BlocksDeclared {} -> Map.empty
        GameEvent.AttackerBlocked {} -> Map.empty
        GameEvent.AttackerUnblocked _ -> Map.empty
        GameEvent.SpellCountered _ -> Map.empty
        GameEvent.AbilityCountered _ -> Map.empty
        GameEvent.HalfUnlocked {} -> Map.empty
        GameEvent.TurnedFaceUp _ -> Map.empty
        GameEvent.PermanentActed _ -> Map.empty
        GameEvent.Transformed {} -> Map.empty
        GameEvent.BecameDesignated {} -> Map.empty
        GameEvent.Mentored {} -> Map.empty
        GameEvent.Exploited {} -> Map.empty
        GameEvent.BecameCrewed _ -> Map.empty
        GameEvent.Convoked _ -> Map.empty
        GameEvent.Saddled _ -> Map.empty
        GameEvent.Enlisted {} -> Map.empty
        GameEvent.Crewed _ -> Map.empty
        GameEvent.PermanentSacrificed {} -> Map.empty
        GameEvent.AbilityTriggered {} -> Map.empty
        GameEvent.AbilityActivated _ -> Map.empty
        GameEvent.LifeLost {} -> Map.empty
        GameEvent.LifeGained {} -> Map.empty
        GameEvent.CountersPut {} -> Map.empty
        GameEvent.PlayerCountersPut {} -> Map.empty
        GameEvent.PlayerCountersRemoved {} -> Map.empty
        GameEvent.CountersRemoved {} -> Map.empty
        GameEvent.ControlChanged {} -> Map.empty
        GameEvent.VentureMarkerEntered {} -> Map.empty
        GameEvent.BecameTarget {} -> Map.empty
        GameEvent.BecameAttached {} -> Map.empty
        GameEvent.BecameUnattached {} -> Map.empty
        GameEvent.LeftTheGame _ -> Map.empty
        GameEvent.ArrivedUnseen _ -> Map.empty
        GameEvent.Milled {} -> Map.empty
        GameEvent.PlayerActed _ -> Map.empty
        GameEvent.CountedAct _ -> Map.empty
        GameEvent.LandPlayed {} -> Map.empty
        GameEvent.LostTheGame _ -> Map.empty
        GameEvent.ManifestedDread {} -> Map.empty
        GameEvent.FacedDilemma {} -> Map.empty
        GameEvent.CommittedCrime {} -> Map.empty
        GameEvent.Expended {} -> Map.empty
        GameEvent.DieResultSettled _ -> Map.empty
        GameEvent.RolledToVisit _ -> Map.empty
        GameEvent.PlanarDieRolled _ -> Map.empty
        GameEvent.TurnedUpOffDeck _ -> Map.empty
        GameEvent.ChaosEnsued _ -> Map.empty
        GameEvent.DaytimeChanged _ -> Map.empty
        GameEvent.GameBegan -> Map.empty
        GameEvent.ClassLevelSet _ -> Map.empty
        GameEvent.Plotted _ -> Map.empty
        GameEvent.BecameAttacked _ -> Map.empty
        GameEvent.AttackersDeclared _ -> Map.empty
        GameEvent.BecameTapped _ -> Map.empty
        GameEvent.TappedToPay _ -> Map.empty
        GameEvent.BecameUntapped _ -> Map.empty
        GameEvent.TappedForMana _ -> Map.empty
        GameEvent.ManaAdded _ -> Map.empty
        GameEvent.ManaAbilityResolved _ -> Map.empty
        GameEvent.CoinFlipped {} -> Map.empty
        GameEvent.StickerPut _ -> Map.empty
        GameEvent.ActivatedAbilityResolved _ -> Map.empty
        GameEvent.TriggeredAbilityResolved _ -> Map.empty
        GameEvent.TriggeredAbilityFinished _ -> Map.empty
        GameEvent.CardArrived _ -> Map.empty
      -- CR 113.6k's last zone: the card a player just revealed from their HAND as
      -- they drew it (CR 702.94a, CR 121.9). The ability is borne by an object that
      -- is on nobody's battlefield, in nobody's graveyard and on no stack -- rule
      -- 701.20b moved it nowhere -- so no source above can reach it.
      --
      -- Scoped to the reveal EVENT rather than computed once over every hand,
      -- which is `discardedCard`'s and `spellCast`'s shape rather than `inExile`'s.
      -- The reason is the rule: rule 702.94a's trigger fires on a reveal and
      -- nothing else. An ability that states it functions in a hand (CR
      -- 113.6b) watches events that name somebody else, so `inStatedZones`'
      -- standing walk is its source instead.
      --
      -- FILTERED BY `functionsIn`, like `inExile` and unlike the command zone's
      -- emblem source: the rule at issue here IS CR 113.6k. Without it a drawn
      -- Doomed Traveler would be offered its dies trigger from a hand.
      --
      -- The abilities are the ability face's (Projection.abilityFaceOf) plus the
      -- ones rule 702 MINTS from the card's keywords -- and miracle's is entirely
      -- the latter, so dropping the mint would leave this source with nothing to
      -- find. The keywords are the
      -- PROJECTION's (CR 613.1), Event.offerMiracleReveal's read, so a miracle an
      -- effect granted in the hand mints the trigger its reveal was offered for.
      -- Only the revealed ability's own trigger, of the card's miracle abilities
      -- (Keyword.revealedForMiracle).
      --
      -- The controller is the OWNER, CR 113.8's second clause, for `inGraveyards`'
      -- reason: CR 108.4 gives a card in a hand no controller. Rule 702.94a's
      -- reveal is one a player makes from their own hand, so the owner is also the
      -- revealer, and CR 109.5's "you" lands on the same seat either way.
      revealedInHand event = case event of
        GameEvent.Revealed (Revealed.MkRevealed _ oid (RevealCause.ForMiracle cost) _) -> case Game.lookupObject oid gs of
          Just obj | Just face <- Projection.abilityFaceOf oid obj gs ->
            case Maybe.mapMaybe (functionsIn (Set.fromList (TypeLine.subtypes (Face.typeLine face))) (Face.delayedAbilities face) Zone.Hand) (Face.triggeredAbilities face <> Keyword.handTriggeredAbilitiesOf (Keyword.revealedForMiracle cost (Map.keysSet (Projection.keywordsOf oid gs)))) of
              [] -> Map.empty
              abilities -> Map.singleton oid (Object.owner obj, abilities)
          _ -> Map.empty
        GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.Ordinary _) -> Map.empty
        -- CR 607.2h: the linked trigger is on the battlefield permanent whose
        -- static revealed the card, which the battlefield scan finds.
        GameEvent.Revealed (Revealed.MkRevealed _ _ (RevealCause.AsDrawnUnder _) _) -> Map.empty
        GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.LeavingFaceDown _) -> Map.empty
        GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.LeavingFaceDownComponent _) -> Map.empty
        GameEvent.Revealed (Revealed.MkRevealed _ _ RevealCause.FaceDownSpell _) -> Map.empty
        GameEvent.KeptDrawUnrevealed {} -> Map.empty
        GameEvent.Looked {} -> Map.empty
        GameEvent.Voted {} -> Map.empty
        GameEvent.VoteFinished {} -> Map.empty
        GameEvent.ChoseSecretly {} -> Map.empty
        GameEvent.Announced {} -> Map.empty
        GameEvent.ChoiceRevealed {} -> Map.empty
        GameEvent.Discarded {} -> Map.empty
        GameEvent.Drew {} -> Map.empty
        GameEvent.Moved {} -> Map.empty
        GameEvent.DamageDealt _ -> Map.empty
        GameEvent.DamagePrevented {} -> Map.empty
        GameEvent.Regenerated {} -> Map.empty
        GameEvent.StepBegan {} -> Map.empty
        GameEvent.SpellCast {} -> Map.empty
        GameEvent.SpellCopied _ -> Map.empty
        GameEvent.AbilityPutOntoStack _ -> Map.empty
        GameEvent.BecameMonarch _ -> Map.empty
        GameEvent.TookInitiative _ -> Map.empty
        GameEvent.MulliganDeclared _ -> Map.empty
        GameEvent.PickedToChooseStarter _ -> Map.empty
        GameEvent.StartingPlayerDetermined _ -> Map.empty
        GameEvent.AttackerDeclared {} -> Map.empty
        GameEvent.BecameBlocking {} -> Map.empty
        GameEvent.BlocksDeclared {} -> Map.empty
        GameEvent.AttackerBlocked {} -> Map.empty
        GameEvent.AttackerUnblocked _ -> Map.empty
        GameEvent.SpellCountered _ -> Map.empty
        GameEvent.AbilityCountered _ -> Map.empty
        GameEvent.HalfUnlocked {} -> Map.empty
        GameEvent.TurnedFaceUp _ -> Map.empty
        GameEvent.PermanentActed _ -> Map.empty
        GameEvent.Transformed {} -> Map.empty
        GameEvent.BecameDesignated {} -> Map.empty
        GameEvent.Mentored {} -> Map.empty
        GameEvent.Exploited {} -> Map.empty
        GameEvent.BecameCrewed _ -> Map.empty
        GameEvent.Convoked _ -> Map.empty
        GameEvent.Saddled _ -> Map.empty
        GameEvent.Enlisted {} -> Map.empty
        GameEvent.Crewed _ -> Map.empty
        GameEvent.PermanentSacrificed {} -> Map.empty
        GameEvent.AbilityTriggered {} -> Map.empty
        GameEvent.AbilityActivated _ -> Map.empty
        GameEvent.LifeLost {} -> Map.empty
        GameEvent.LifeGained {} -> Map.empty
        GameEvent.CountersPut {} -> Map.empty
        GameEvent.PlayerCountersPut {} -> Map.empty
        GameEvent.PlayerCountersRemoved {} -> Map.empty
        GameEvent.CountersRemoved {} -> Map.empty
        GameEvent.ControlChanged {} -> Map.empty
        GameEvent.VentureMarkerEntered {} -> Map.empty
        GameEvent.BecameTarget {} -> Map.empty
        GameEvent.BecameAttached {} -> Map.empty
        GameEvent.BecameUnattached {} -> Map.empty
        GameEvent.LeftTheGame _ -> Map.empty
        GameEvent.ArrivedUnseen _ -> Map.empty
        GameEvent.Milled {} -> Map.empty
        GameEvent.PlayerActed _ -> Map.empty
        GameEvent.CountedAct _ -> Map.empty
        GameEvent.LandPlayed {} -> Map.empty
        GameEvent.LostTheGame _ -> Map.empty
        GameEvent.ManifestedDread {} -> Map.empty
        GameEvent.FacedDilemma {} -> Map.empty
        GameEvent.CommittedCrime {} -> Map.empty
        GameEvent.Expended {} -> Map.empty
        GameEvent.DieResultSettled _ -> Map.empty
        GameEvent.RolledToVisit _ -> Map.empty
        GameEvent.PlanarDieRolled _ -> Map.empty
        GameEvent.TurnedUpOffDeck _ -> Map.empty
        GameEvent.ChaosEnsued _ -> Map.empty
        GameEvent.DaytimeChanged _ -> Map.empty
        GameEvent.GameBegan -> Map.empty
        GameEvent.ClassLevelSet _ -> Map.empty
        GameEvent.Plotted _ -> Map.empty
        GameEvent.BecameAttacked _ -> Map.empty
        GameEvent.AttackersDeclared _ -> Map.empty
        GameEvent.BecameTapped _ -> Map.empty
        GameEvent.TappedToPay _ -> Map.empty
        GameEvent.BecameUntapped _ -> Map.empty
        GameEvent.TappedForMana _ -> Map.empty
        GameEvent.ManaAdded _ -> Map.empty
        GameEvent.ManaAbilityResolved _ -> Map.empty
        GameEvent.CoinFlipped {} -> Map.empty
        GameEvent.StickerPut _ -> Map.empty
        GameEvent.ActivatedAbilityResolved _ -> Map.empty
        GameEvent.TriggeredAbilityResolved _ -> Map.empty
        GameEvent.TriggeredAbilityFinished _ -> Map.empty
        GameEvent.CardArrived _ -> Map.empty
      forOne prior board arrived logged (oid, (sampled, abilities)) =
        let event = LoggedEvent.event logged
            -- CR 603.3a's "at the time it triggered" is, for a look-back ability
            -- (CR 603.10), immediately before the event, so a bearer standing
            -- through it answers to its controller on the board before.
            -- Zidane, Tantalus Thief's ruling refutes the after board on a bearer
            -- that stays and changes hands. data/scenarios's "Funeral March stays
            -- while its stealer leaves" and "Angelic Sleuth stolen by a conceding
            -- player" scenarios prove it. `back` is whether the half of the
            -- condition the event answers looks back (`answering`).
            controllerFor back = case boardBefore (LoggedEvent.group logged) of
              Just before
                | back,
                  Map.member oid board,
                  Set.member oid (GameState.battlefield before) ->
                    Maybe.fromMaybe sampled (Projection.controllerOf oid before)
              _ -> sampled
            -- CR 603.10: the board before the event for a look-back condition,
            -- the one after it for any other.
            readAgainst back =
              Maybe.fromMaybe
                (Match.gameAfter (LoggedEvent.group logged) gs)
                (Monad.guard back *> boardBefore (LoggedEvent.group logged))
            -- CR 113.7a: frozen off the sample the ability itself came from
            -- (`standingThrough`). A regression fence: no card is granted a
            -- look-back ability declaring a delayed one by what leaves with the
            -- event.
            declared back = delayedAsTriggered (if back && Map.member oid board && Map.member oid prior then prior else board) oid gs
            -- The bearer's own slot environment, so a condition naming a slot
            -- (a Bound TriggerCondition.ControlChanges) is read the same way here as it
            -- is for a CR 603.7 delayed entry. Empty for a bearer that has since
            -- left, there being no object to ask -- whether it arrived here out of
            -- last known information or out of a sample taken while it stood.
            bindings = maybe Map.empty Object.bindings (Game.lookupObject oid gs)
            -- Each entry pairs the conditions that function in the bearer's zone
            -- (`functionsIn`) with the ability as printed, which is what the
            -- pending trigger carries.
            -- CR 801.7: and the event happened within the controller's range,
            -- or anywhere for a planar bearer (CR 801.18).
            -- CR 613.11: and no effect silences the ability whatever its
            -- event (Match.bearerTriggers, Nowhere to Run).
            -- CR 901.12c: a planar bearer's "you" is each member of the planar
            -- team, so its condition matches any member's act, and the ability
            -- triggers once, controlled by the planar controller (CR 311.7,
            -- 901.6; Plane.planarYous).
            --
            -- `matched` asks it of one half of a condition (`halves`) or of one
            -- branch, for the controller that half answers to.
            matched branch = Foldable.any (\you -> Match.matchesTriggerGiven bindings Nothing board (LoggedEvent.group logged) gs oid you branch event) (Plane.planarYous oid (controllerFor (looksBack branch)) gs)
            -- CR 603.10a, 603.10b: a permanent that was not on the battlefield
            -- immediately before the event, because the event's own group put it
            -- there or phased it in (CR 702.26b), sees nothing of that group
            -- with its look-back conditions, `notYetThere`'s reading one zone
            -- over. Asked of the match alone, so the pending trigger keeps
            -- the printed condition its bindings are read by. The Goblin Welder
            -- scenarios with Magnetic Mine and Ichor Wellspring, and
            -- data/scenarios/phasing/cr-603-10b-the-war-doctor-phasing-in-does-not-see-breezekeeper-phase-out.json,
            -- prove it.
            newlyThere = Map.member oid board && (Set.member oid arrived || maybe False (Set.notMember oid . GameState.battlefield) (boardBefore (LoggedEvent.group logged)))
            -- CR 603.10: the look-back conditions and the others, judged at
            -- different moments, so each half apart, paired with whether it
            -- looks back.
            halves cond =
              fmap ((,) True) (Maybe.maybeToList (Monad.guard (not newlyThere) *> onlyLookBack cond))
                <> fmap ((,) False) (Maybe.maybeToList (withoutLookBack cond))
            -- The half of the condition the event answers, as whether it looks
            -- back; Nothing where the ability does not trigger.
            -- data/scenarios/leaves-trigger/cr-603-10-a-sludge-strider-handed-back-sees-the-artifact-that-left-not-the-one-that-entered.json
            -- proves the halves have controllers of their own.
            answering (cond, ab) =
              let fires (back, half) =
                    matched half
                      && eventWithinRange board gs (Plane.rangePerspective oid (controllerFor back) gs) event
                      && Match.bearerTriggers gs (controllerFor back) oid ab (LoggedEvent.group logged) back
               in fmap fst (Foldable.find fires (halves cond))
            -- CR 400.7d: an ability of a permanent may read what costs were
            -- paid for the spell it was, so the bearer's record rides on every
            -- ability it triggers, as what it devoured does (bearerRecord).
            pend back (cond, ab) = PendingTrigger.MkPendingTrigger (TriggerSource.OfObject oid) (controllerFor back) ab (Map.unions [bearerRecord gs oid ab, arrivalsIfRead (Match.spellTargetsMatching bindings Nothing (LoggedEvent.group logged) gs oid (controllerFor back) event) (declared back) ab (Event.Binding.eventBindingsOver board (Match.gameAfter (LoggedEvent.group logged) gs) gs (Map.lookup oid becameInGraveyard) becameInPublicZone oid (controllerFor back) cond event), hostIfReferredTo (declared back) (readAgainst back) oid ab]) Nothing (Just (logged :| [])) (EventGroup.next (LoggedEvent.group logged)) (copiesIn (fmap snd abilities) ab) (declared back) Nothing
            -- CR 603.2d: a permanent entering may make an ability of a
            -- permanent trigger additional times (Yarok, the Desecrated),
            -- whichever side of the move its condition names
            -- (docs/decisions/a-silenced-entry-silences-its-departure.md),
            -- but not an event riding the entry
            -- (docs/decisions/an-entrys-own-triggers-are-the-zone-changes.md);
            -- so may a creature dying (Teysa Karlov), for every card the death
            -- puts into a graveyard, a melded or merged creature's second
            -- included (CR 713.8, 731.3), but not an event causing the death, a
            -- sacrifice being its own (GameEvent.PermanentSacrificed, Teysa's
            -- ruling). Whose abilities it doubles is the effect's
            -- (EntriesTrigger.bearers): a permanent for Yarok and Teysa (CR
            -- 110.1), so not a card in a graveyard watching lands enter
            -- (Bloodghast), and The Masamune's creature and its controller's
            -- emblems (CR 114.4). A "triggers only once" limit still caps the
            -- instances: the additional instance is a second triggering
            -- (Yarok's ruling of 2019-07-12), and CR 101.2 puts the limit over
            -- it. Delayed and reflexive triggers are gathered elsewhere and
            -- never multiplied, as CR 603.2d asks. Each effect adds its own, so
            -- one that names the bearer (Sanctum of All) adds to one that names
            -- the entry. So may a permanent leaving the battlefield (Gandalf the
            -- White), dying included, the two counted apart, or leaving the game
            -- with its owner (CR 603.6c). So may a creature attacking (Windcrag
            -- Siege), counted over the creatures whose attacking was the event
            -- (Binding.attackCausers, Firebender Ascension's reading). So may
            -- the controller gaining life (Dr. Beverly Crusher), the gain being
            -- the event. So may the controller casting or copying a spell
            -- (Veyran, Voice of Duality), the cast or the copy being the event,
            -- and a crime or an expend the cast makes being that cast. So may
            -- any player drawing a card (Krang, the All-Powerful), the draw
            -- being the event, a drawn card's move into a hand included. So may
            -- any player turning a permanent face up (Panoptic Projektor), and a
            -- creature dealing combat damage to a player (Felix Five-Boots) or
            -- being dealt damage (Wayta, Trainer Prodigy), the damage being the
            -- event.
            additional back (cond, ab) =
              Match.additionalTriggers gs (controllerFor back) oid ab (LoggedEvent.group logged) back
                + Match.additionalAttackTriggers gs (controllerFor back) oid (LoggedEvent.group logged) back (Event.Binding.attackCausers board (Match.gameAfter (LoggedEvent.group logged) gs) gs oid (controllerFor back) cond event)
                + Match.additionalPlayerTriggers gs (controllerFor back) oid (LoggedEvent.group logged) back event
                + case Game.enteredBattlefieldChange event of
                  Just zc -> Match.additionalMoveTriggers gs (controllerFor back) oid (LoggedEvent.group logged) back zc
                  _ -> case event of
                    GameEvent.LeftTheGame left
                      | LeftTheGame.from left == Zone.Battlefield ->
                          Match.additionalLeavingTriggers gs (controllerFor back) oid (LoggedEvent.group logged) back (LeftTheGame.object left) False
                    _ -> maybe 0 (Match.additionalMoveTriggers gs (controllerFor back) oid (LoggedEvent.group logged) back) (Monad.mfilter ((== Zone.Battlefield) . ZoneChange.from) (movedOf event))
            -- CR 805.4d: one trigger per player whose step this is (stepCopies).
            -- Each paired with which of CR 603.2d's instances it is.
            pends back (cond, ab) =
              let perPlayer = stepCopies gs oid (controllerFor back) cond event ab (pend back (cond, ab))
                  occurrences = maybe perPlayer (\n -> Foldable.concat (List.genericReplicate n perPlayer)) (eventOccurrences (\c -> Match.matchesTriggerGiven bindings Nothing board (LoggedEvent.group logged) gs oid (controllerFor (looksBack c)) c event) (\t -> Natural.length . Event.Binding.admittedMilled gs oid (controllerFor back) t) cond event)
               in do
                    extra <- [0 .. additional back (cond, ab)]
                    trigger <- occurrences
                    pure (extra, trigger)
            -- CR 603.2c's key, for `oncePerBatch` below: which ability of which
            -- bearer this pending trigger came from, or Nothing when the condition
            -- is per-occurrence and every member of the batch is its own trigger
            -- event. Keyed by the ability's POSITION in the bearer's list
            -- (`positioned`) rather than by the ability itself, so a permanent
            -- printing the same batch condition twice keeps both -- no equality on
            -- TriggeredAbility is needed and none is assumed.
            --
            -- And by the seats `batchPartition` names, CR 603.2c's second
            -- sentence inside the batch: Norn's Decree's damagers two opponents
            -- control, and Feline Sovereign's Cats hitting two players, are two
            -- occurrences of one CR 510.2 step.
            --
            -- And by CR 603.2d's instance, so a batch trigger's additional
            -- instances survive as triggers of their own; `oncePerBatch` joins
            -- the batch's bindings without it.
            key (index, (cond, _)) (extra, trigger) =
              if batchScoped matched cond
                then Just ((oid, index :: (Bool, Natural.Type.Natural), Event.Binding.batchPartition cond (PendingTrigger.bindings trigger)), extra :: Natural.Type.Natural)
                else Nothing
            -- Counted among the abilities that look back and those that do not
            -- apart, since one group's events do not all offer one list:
            -- `sameGroup` and `lookedBackAt` keep the look-back abilities alone or
            -- put them first, each in order. Rinoa, Angel Wing's dies trigger
            -- (CR 603.10a) follows one that does not look back, and is one trigger
            -- (CR 603.2c) over her own death and another attacker's:
            -- data/scenarios/rinoa-angel-wing-dying-with-another-attacker-returns-the-other.json
            -- proves it.
            positioned listed =
              let number seen ability =
                    let back = looksBack (fst ability)
                     in (Map.insertWith (+) back 1 seen, ((back, Map.findWithDefault 0 back seen), ability))
               in snd (Traversable.mapAccumL number Map.empty listed)
            keyed indexed = foldMap (\back -> fmap (\pair -> (key indexed pair, snd pair)) (pends back (snd indexed))) (answering (snd indexed))
         in Foldable.concatMap keyed (positioned abilities)
      -- Map.unions is left-biased, so the battlefield reading wins over a
      -- last-known one, a cycled card and a graveyard reading. That rules out a
      -- double fire: one entry per id means one pass of `forOne` per id.
      -- `lookedBackAt` overlaps `onBattlefield` for a control change no board
      -- before is filed for, and wins.
      --
      -- `onBattlefield` and `later` genuinely overlap, and there the bias is
      -- load-bearing rather than belt and braces: a permanent that departs at a LATER group was
      -- still standing when this group's sample was taken, so it is in both
      -- `onBattlefield` and `later`, and the sample's at-the-event reading is the
      -- one CR 603.10 asks for. `same` cannot collide with the sample: it names a
      -- permanent that had already gone when the sample was taken.
      -- `graveyard` overlaps `discardedCard` for a card that has left the
      -- graveyard since, and the winner's read adds only keyword-minted
      -- abilities, none of which a discard can match.
      -- `walkedAwayFrom` overlaps `commandAt` alone, for a plane that left in
      -- the group of its planeswalk, and offers the same look-back abilities.
      -- `chaosEnsuedOn` overlaps nothing either: its card is in a planar deck,
      -- which no other source walks.
      -- `spellCast` overlaps nothing: CR 601.2a keeps its object on the stack,
      -- which no other source reads. Neither does `commandAt`: an object that
      -- changed zones is a new one (CR 400.7). Nor does
      -- `inExile`: CR 400.1 makes exile a zone of its own, and an id in it is in
      -- no other. `revealedInHand` and `spellCast` overlap `inStatedZones`, which
      -- comes last so the bias hands them the id: each offers the stated
      -- abilities the scan would, plus its keyword-minted ones.
      candidates onBattlefield inCommand logged later same graveyard inExile = let event = LoggedEvent.event logged in Map.toAscList (restrict (Map.unions [lookedBackAt onBattlefield logged, onBattlefield, later, same, walkedAwayFrom logged, chaosEnsuedOn logged, spellCast event, revealedInHand event, graveyard, inCommand, Map.unionWith (\(c, a) (_, b) -> (c, a <> b)) inExile (exiledForMadness event), discardedCard event, inStatedZones]))
      scanOne prior board onBattlefield arrived inCommand later same graveyard inExile logged = Foldable.concatMap (forOne prior board arrived logged) (candidates onBattlefield inCommand logged later same graveyard inExile)
      -- The battlefield reading is per GROUP and so is hoisted out of the block:
      -- every event in one group happened at the same time, so they share it. A
      -- group with no events cannot occur, which `eventGroups` states in the type.
      -- A group no trigger condition can read (Match.anyTriggerReads, which
      -- every `fires` passes through) triggers nothing, so it is skipped before
      -- the candidates force its whole-board sample; see #11568.
      scanBlock block later same graveyard inExile =
        if Foldable.any (Match.anyTriggerReads . LoggedEvent.event) block
          then
            let group = LoggedEvent.group (NonEmpty.head block)
                board = battlefieldAt group gs
                prior = foldMap battlefieldCandidates (boardBefore group)
             in oncePerBatch fst (Foldable.concatMap (scanOne prior board (standingThrough (restrict prior) (restrict board)) (arrivalsOnBattlefieldIn block) (commandAt group) later same graveyard inExile) block)
          else []
   in Foldable.concat (List.zipWith5 scanBlock groups laterGroups sameGroup graveyardAt exileAt)

-- CR 603.2c's FIRST sentence, applied to ONE event group's matches: a
-- batch-scoped condition's trigger event is the whole group, which occurs once
-- however many of the group's members matched, where a per-occurrence condition
-- triggers once per member (the rule's second sentence and its own Example, the
-- sweeper that fires a "whenever A land is put into a graveyard" ability once
-- per land). Each entry carries its batch key, Nothing for a per-occurrence
-- match; the key names the ability and `batchPartition`'s seats.
--
-- The FIRST match keeps its place rather than the last, which keeps the
-- canonical order intact: this drops later duplicates and reorders nothing, so
-- a batch trigger sits exactly where its earliest matching event would have put
-- it. Its BINDINGS are every duplicate's, joined by batchBindings, and its
-- EVENTS (PendingTrigger.firedBy) every duplicate's too, since the trigger
-- event is the whole group -- Rakshasa Vizier's "that many" counts every
-- card the group moved.
--
-- `joinOn` names which keys share those: every CR 603.2d instance of
-- one batch trigger is a trigger of the whole batch, though only the instances
-- an entry added survive past the entry's own match. The join reads the least
-- key's members alone -- the first instance, which every matching member has --
-- since each further instance repeats the same events and would count them
-- again: Harmonic Prodigy's second Coalhauler Swine trigger reads the
-- Pyroclasm's 2, not 4.
-- data/scenarios/harmonic-prodigy-killed-by-the-damage-still-doubled-what-it-triggered.json
-- proves it.
--
-- Per GROUP and never per scan: several groups can share one CR 117.5 scan
-- (TurnRegisters.scannedThrough is not bumped until the scan ends), and CR 704.3
-- makes each state-based-action pass its own single event.
-- data/scenarios/zone-trigger/cr-704-3-two-death-groups-in-one-trigger-scan-are-two-trigger-events.json
-- is what tells the two readings apart. Shared by
-- eventTriggers and inherentTriggers.
oncePerBatch :: (Ord j, Ord k) => (k -> j) -> [(Maybe k, PendingTrigger.PendingTrigger)] -> [PendingTrigger.PendingTrigger]
oncePerBatch joinOn entries =
  let canonical =
        Map.fromListWith
          min
          ( do
              (Just batch, _) <- entries
              pure (joinOn batch, batch)
          )
      joined =
        Map.fromListWith
          (flip (<>))
          ( do
              (Just batch, trigger) <- entries
              Monad.guard (Map.lookup (joinOn batch) canonical == Just batch)
              pure (joinOn batch, [trigger])
          )
      joinedFor batch trigger = case Map.lookup (joinOn batch) joined of
        Just (first : rest) ->
          trigger
            { PendingTrigger.bindings = Event.Binding.batchBindings (fmap PendingTrigger.bindings (first :| rest)),
              PendingTrigger.firedBy = Semigroup.sconcat (fmap PendingTrigger.firedBy (first :| rest))
            }
        _ -> trigger
      go seen remaining = case remaining of
        [] -> []
        (k, trigger) : rest -> case k of
          Nothing -> trigger : go seen rest
          Just batch
            | Set.member batch seen -> go seen rest
            | otherwise -> joinedFor batch trigger : go (Set.insert batch seen) rest
   in go Set.empty entries

-- CR 726.2, 727.2, 702.179d, 729.1, 901.8 and 309.4c: the triggered abilities
-- the rulebook rather than a card writes out, each with what it hangs on and the
-- player who controls it, matched against a batch of events the way
-- eventTriggers matches an object's: the same matcher (matchesTriggerGiven), the
-- same CR 603.2c batching (batchScoped, batchPartition, oncePerBatch), the same
-- CR 805.4d per-player copies (stepCopies), the same CR 603.4 check
-- (interveningHolds) and the same CR 603.2d additional instances
-- (PlayerEffect.additionalTriggers). No such ability reads "that player" yet,
-- so stepCopies is a regression fence here.
--
-- Only where the abilities come from differs. The designations' and the planar
-- die's each "has no source" (TriggerSource.Sourceless), so the scan that walks
-- zones for bearers has nowhere to find them; each module names who holds which
-- (Monarch.abilities, Initiative.abilities, Speed.abilities, Rad.abilities,
-- Planechase.abilities), and that player is the "you" the matcher reads. With no
-- bearer, the matcher is handed an id naming no object (Bookkeeping.nextObjectId),
-- so a self-scoped condition could never match; none of these is one. A room
-- ability (Dungeon.abilities) does have a source, the dungeon card, which that
-- scan never offers: it is minted rather than printed, so there is nothing on a
-- face to read. Its bearer is the card, which is what CR 309.4c's "this room"
-- is matched against.
--
-- CR 801.7 asks for the range of influence of the SOURCE's controller, which
-- the sourceless ones lack; CR 801.11 is the rule that reaches them -- an
-- ability "doesn't see objects or events outside its controller's range of
-- influence".
--
-- `held` answers who holds which on a game, and is asked the one filed after
-- each group's events (CR 603.10): a player with no speed when an opponent lost
-- life had no such ability (CR 702.179d), whatever they have by the scan.
-- data/scenarios/speed/cr-702-179d-life-lost-before-you-had-speed-raises-nothing.json
-- proves it.
--
-- Groups outer, then abilities, then events, which the CR 603.3b ordering
-- prompt indexes into. A group no condition can read is skipped, as
-- eventTriggersGiven skips it.
inherentTriggers :: (GameState.GameState -> [(TriggerSource.TriggerSource, PlayerId.PlayerId, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))]) -> [LoggedEvent.LoggedEvent] -> GameState.GameState -> [PendingTrigger.PendingTrigger]
inherentTriggers held events gs =
  let forBlock block =
        if Foldable.any (Match.anyTriggerReads . LoggedEvent.event) block
          then Foldable.concatMap (scanBlock block) (held (Match.gameAfter (LoggedEvent.group (NonEmpty.head block)) gs))
          else []
      scanBlock block (source, you, ability) =
        let board = battlefieldAt (LoggedEvent.group (NonEmpty.head block)) gs
            bearer = case source of
              TriggerSource.OfObject oid -> oid
              TriggerSource.Sourceless -> Bookkeeping.nextObjectId (GameState.bookkeeping gs)
            cond = TriggeredAbility.condition ability
            -- CR 801.11, as eventTriggers asks it: a sourceless ability sees
            -- through its holder's range. The planar arm is a regression
            -- fence: the one bearer here is a dungeon card.
            perspective = case source of
              TriggerSource.OfObject oid -> Plane.rangePerspective oid you gs
              TriggerSource.Sourceless -> Just you
            matched event branch = Match.matchesTriggerGiven Map.empty Nothing board (LoggedEvent.group (NonEmpty.head block)) gs bearer you branch event
            fires event = matched event cond && eventWithinRange board gs perspective event
            frozen = case source of
              TriggerSource.OfObject oid -> delayedAsTriggered board oid gs
              TriggerSource.Sourceless -> Map.empty
            pend logged = PendingTrigger.MkPendingTrigger source you ability (Event.Binding.eventBindingsOver board (Match.gameAfter (LoggedEvent.group logged) gs) gs Nothing Map.empty bearer you cond (LoggedEvent.event logged)) Nothing (Just (logged :| [])) (EventGroup.next (LoggedEvent.group logged)) 1 frozen Nothing
            -- CR 603.2d: a room ability triggers additional times (Hama
            -- Pashar, Ruin Seeker), its dungeon card read as the bearer off the
            -- game after the event; a sourceless ability has no object to name.
            additional = case source of
              TriggerSource.OfObject oid -> PlayerEffect.additionalTriggers you oid ability (Match.gameAfter (LoggedEvent.group (NonEmpty.head block)) gs)
              TriggerSource.Sourceless -> 0
            -- Keyed by the instance too, as eventTriggers keys it, so a batch
            -- trigger's additional instances survive the join.
            key event extra trigger = if batchScoped (matched event) cond then Just (Event.Binding.batchPartition cond (PendingTrigger.bindings trigger), extra :: Natural.Type.Natural) else Nothing
         in oncePerBatch
              fst
              ( do
                  logged <- NonEmpty.toList block
                  let event = LoggedEvent.event logged
                  Monad.guard (fires event)
                  extra <- [0 .. additional]
                  trigger <- stepCopies gs bearer you cond event ability (pend logged)
                  pure (key event extra trigger, trigger)
              )
   in Maybe.mapMaybe (asTriggered gs) (Foldable.concatMap forBlock (eventGroups events))

-- CR 113.6m, read off a TRIGGERED ability: "an ability whose cost or effect
-- specifies that it moves the object it's on out of a particular zone functions
-- only in that zone". The rule says "an ability" -- Parun.Engine.Activate's
-- namesake is the same sentence read off an activated one, and this is the
-- triggered half.
--
-- No COST half. CR 602.1 gives an activated ability "a cost and an effect";
-- CR 603.1 gives a triggered one "a trigger condition and an effect", and no
-- cost at all -- so Parun.Engine.Cost, the other half of
-- AbilityZone.zonesFunctionedIn, has nothing to be asked here. The CONDITION is
-- read instead, and only for the rule's own exception: `enchantedObjectLeaves`
-- below.
--
-- ALL MODES, and every effect of each, for AbilityZone.zonesFunctionedIn's
-- reason: CR 700.2 makes a modal ability's modes alternatives, so a zone stated
-- by any of them is a zone the ability can move its object out of. The zones
-- conjoin as that function's do (EffectZone.conjoin): two the condition does not
-- exempt leave the ability functioning nowhere, a regression fence since no
-- triggered ability in the pool names two.
--
-- Not a case on an effect's identity: Parun.Engine.EffectZone answers the one
-- question, and this folds its answer. The condition case below is not one
-- either -- TriggerCondition is a closed-half type like Phase or Keyword, which
-- design.md section 1 puts on the rulebook's side of the line.
--
-- CR 113.6m's "unless" clause is read here in the one half a trigger condition
-- can satisfy -- the Aura half, `enchantedObjectLeaves` below, gated on the
-- bearer being an Aura. Without it an Aura whose payload names its own source
-- ("when enchanted creature dies, return this card from your graveyard to the
-- battlefield") would be pinned to the graveyard, where its condition can never
-- be checked, and the card would do nothing.
--
-- The SUBTYPES are the rule's own "if the object is an Aura" (CR 205.3h puts
-- Aura among the enchantment types), and are projected rather than printed
-- wherever the caller has a projection -- an object that becomes an Aura in
-- layer 4 is one for CR 113.6m's purposes too.
--
-- Screams from Within, the pool's Aura with that text, is NOT what the clause
-- decides: CR 400.7 replaced its battlefield incarnation, so its payload names
-- Binding.became, and `selfNamingSlots` below reads that slot as the ability's
-- own object only under a condition that puts the BEARER somewhere -- an
-- enchanted creature's death puts the Aura nowhere -- so the fold answers
-- Nothing for it either way. data/cards/synthetic-widowed-blade.json is the card
-- that tells the clause's two sides apart, and Parun.ZoneTriggerSpec proves it.
--
-- The clause's "a previous part of its cost or effect specifies that the object
-- is put into that zone" half belongs to the fold below rather than here, and
-- the fold reads it by construction: Parun.Engine.AbilityZone.zonesFunctionedIn
-- carries the argument, which is CR 400.7's fresh id -- a later part cannot
-- name the reserved source slot for an object an earlier part already moved.
-- See #2501.
--
-- CR 113.6m's FINAL sentence is read by the fold as well: the arm an
-- Effect.ArmDelayedTrigger names is looked up in the `delayed` map this carries,
-- and Parun.Engine.EffectZone walks the ability it finds. Prized Amalgam is the
-- printing it decides -- "return this card from your graveyard to the battlefield
-- tapped at the beginning of the next end step" is its only zone-relevant
-- content, and without the sentence the Amalgam functions on the battlefield,
-- where its trigger can never do anything.
--
-- The `unless` clause governs that sentence too, and is read the same way: the
-- Aura half by `enchantedObjectLeaves` above this fold, the trigger-condition
-- half by `conditionPutsSelfInto` below -- so an ability whose own condition is
-- what put the card in the zone its (possibly delayed) effect names is not
-- pinned there, whether its return is immediate or delayed.
--
-- PER CONDITION, CR 113.6k's second sentence: each condition of a CR 603.1b
-- AnyOf is exempted or pinned on its own, and the ability functions in the
-- union. "When this creature dies or at the beginning of your upkeep, return
-- this card from your graveyard" functions on the battlefield for the death and
-- in the graveyard for the upkeep -- Parun.ZoneTriggerSpec's
-- `anyOfEffectZoneTriggerSpec` proves it on Synthetic Homing Nabob.
zonesFunctionedIn :: Set.Set Subtype.Subtype -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Set.Set Zone.Zone
zonesFunctionedIn subtypes delayed ability = conditionZones subtypes delayed ability (TriggeredAbility.condition ability)

-- `zonesFunctionedIn`'s answer for one condition of the ability, which may be
-- a disjunct of its AnyOf: the effect's pin is the ability's, the exemption
-- the condition's own.
--
-- CR 113.6b ahead of all of it: an ability that states its zones functions
-- only there, whatever its conditions or its effect would otherwise say.
--
-- CR 613.1f: an ability acquired from a lending card arms that card's delayed
-- ability of a name (Binding.delayedAsRead), proved by the scenario
-- koh-the-face-stealer-s-borrowed-graveyard-trigger-does-not-function-on-the-battlefield.
conditionZones :: Set.Set Subtype.Subtype -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> TriggerCondition.TriggerCondition -> Set.Set Zone.Zone
conditionZones subtypes delayed ability
  | not (Set.null (TriggeredAbility.functionsFrom ability)) = const (TriggeredAbility.functionsFrom ability)
  | otherwise =
      let pinned = foldMap (EffectZone.zonesFunctionedFrom (selfNamingSlots (TriggeredAbility.condition ability)) (Binding.delayedAsRead (TriggeredAbility.name ability) delayed)) (Modal.allEffects (TriggeredAbility.modal ability))
          exempted c zone = (Set.member Subtype.Aura subtypes && enchantedObjectLeaves c) || conditionPutsSelfInto c zone
          zonesOf c = case c of
            -- The empty list keeps zonesTriggeredFrom's own reading.
            TriggerCondition.AnyOf cs@(_ : _) -> Set.unions (fmap zonesOf cs)
            _ -> Maybe.fromMaybe (zonesTriggeredFrom c) (EffectZone.conjoin (EffectZone.onlyIn (Set.filter (not . exempted c) pinned)))
       in zonesOf

-- Which slots name "the object it's on" for CR 113.6m, given what the ability
-- watches. CR 113.7a's source slot always; CR 400.7e's `became` as well when the
-- condition is the bearer's OWN arrival somewhere, because then the two are one
-- card and an effect that moves it has to name the incarnation CR 400.7 minted
-- -- Ivory Gargoyle's delayed return, whose payload names it for that reason.
--
-- Read off `conditionPutsSelfInto` rather than a second exhaustive case, and the
-- two questions really are one: a condition that specifies the bearer is put
-- into SOME zone is exactly a condition whose `became` is the bearer. A
-- bystander's death (Yedora, Grave Gardener) binds `became` to somebody else's
-- card, so answering the source slot alone is what keeps CR 113.6m from pinning
-- Yedora's ability to a graveyard it does not live in.
--
-- A self Leaves naming no destination is deliberately outside:
-- `conditionPutsSelfInto` is False for every zone, so this is the source slot
-- alone. See that function's own note -- no printing writes the shape, and the
-- rule's main sentence is what stands for it.
selfNamingSlots :: TriggerCondition.TriggerCondition -> Set.Set SlotName.SlotName
selfNamingSlots condition =
  Set.insert
    Binding.triggerSource
    (if Foldable.any (conditionPutsSelfInto condition) [minBound ..] then Set.singleton Binding.became else Set.empty)

-- CR 113.6m's Aura clause, asked of a trigger condition: does it specify "that
-- the object it enchants leaves the battlefield"? CR 700.4 makes a death one, so
-- the "dies" wording every printing uses is inside the clause.
--
-- CR 603.1b: one ability may have several conditions, and the rule's "its
-- trigger condition" is satisfied by any of them -- the exception is about what
-- the ability can be made to watch, and one watching condition is enough.
--
-- The rule's "if the object is an Aura" is asked SEPARATELY, by the caller
-- above: this reads the condition alone, and `zonesFunctionedIn` conjoins the
-- bearer's projected subtypes (CR 205.3) with it. CR 301.5f is why the split is
-- not a distinction without a difference -- an Equipment's "equipped creature"
-- is the same attachment link and the same TriggerCondition, and the exception
-- still does not reach it. Parun.ZoneTriggerSpec's Synthetic Widowed Blade pair
-- proves it.
--
-- The `_` is a decision, not an omission: CR 113.6m's exception names exactly one
-- family of conditions, so a condition that says nothing about the enchanted
-- object's departure gets the rule's main sentence, which is what False means
-- here.
enchantedObjectLeaves :: TriggerCondition.TriggerCondition -> Bool
enchantedObjectLeaves condition = case condition of
  TriggerCondition.Leaves t -> LeavesTrigger.permanent t == LeavingPermanent.Attached
  -- False, stated rather than left to the wildcard: this watches the SAME
  -- attachment link, but for an event that leaves the enchanted permanent right
  -- where it was, so CR 113.6m's Aura clause has nothing to exempt.
  TriggerCondition.BecomesTapState _ -> False
  -- False for the arm above's reason: the enchanted permanent stays exactly
  -- where it was, so CR 113.6m's Aura clause has nothing to exempt.
  TriggerCondition.TappedForMana _ -> False
  TriggerCondition.AnyOf conditions -> Foldable.any enchantedObjectLeaves conditions
  TriggerCondition.CausedBy narrowed -> enchantedObjectLeaves (CausedBy.condition narrowed)
  _ -> False

-- CR 113.6m's general clause, asked of a trigger condition and the zone a fold
-- pinned: does the condition specify that the OBJECT THE ABILITY IS ON is put
-- into that zone? Endless Cockroaches, "when this creature dies, return it to
-- its owner's hand" -- dying is what puts it in the graveyard, so an effect that
-- named the graveyard would be exempted right back to the battlefield default.
--
-- Self-scoped conditions only: the rule's "its trigger condition" is the
-- ability's OWN watcher, distinct from the Aura disjunct beside it, which is
-- about a DIFFERENT object (the thing enchanted). A Leaves of `Attached` answers
-- False here for that reason -- the enchanted creature dying does not put the
-- Aura itself anywhere.
--
-- A ZONE argument rather than a bare predicate, because the rule compares the
-- condition against the effect's OWN zone: a self "dies" only ever puts the object
-- in the graveyard, so it answers True for that zone and False for any other a
-- (card-data-error) effect might have named.
--
-- The discard arm is what lets an ability returning the card "from your
-- graveyard" trigger where a replacement exiled the card instead, as the
-- mangaras-blessing-exiled-* scenario proves. The put-into-a-zone arm is
-- unobservable today: `zonesTriggeredFrom` already answers that zone, so
-- `functionsIn` reads the same either way.
--
-- A self condition spelled as a bystander constructor narrowed by
-- Filter.IsSource (Biolume Egg's PermanentSacrificed {You, IsSource}) answers
-- False through the `_`, so `selfNamingSlots` leaves `became` out and the
-- graveyard its payload names pins nothing: the battlefield default, which is
-- CR 113.6m's answer once the exemption reads CR 701.21a's graveyard.
-- Parun.LeavesTriggerSpec's `biolumeEggSpec` proves the Egg returns.
--
-- The AnyOf arm serves `selfNamingSlots`; `zonesFunctionedIn` asks each
-- disjunct on its own.
--
-- The `_` is otherwise a decision, `enchantedObjectLeaves`'s reason: every other
-- condition says nothing about the object's own arrival anywhere, so the rule's
-- main sentence stands.
conditionPutsSelfInto :: TriggerCondition.TriggerCondition -> Zone.Zone -> Bool
conditionPutsSelfInto condition zone = case condition of
  -- CR 700.4's "dies" puts the object in the graveyard and nowhere else, and any
  -- other named destination likewise. CR 603.6c's unnarrowed departure names NO
  -- destination, and the rule's exemption is for a condition that "specifies
  -- that the object is put into that zone" -- so the main sentence stands, and
  -- an ability of that shape whose effect names its graveyard functions only
  -- there, where a leaves-the-battlefield condition can never be met. No
  -- printing writes it; the printed shape is "dies".
  TriggerCondition.Leaves (LeavesTrigger.MkLeavesTrigger LeavingPermanent.Self destinations _ _ _ _) -> Foldable.any ((== zone) . OwnedZone.zone) destinations
  -- CR 701.9a: discarding puts the object in the graveyard, cycling's included
  -- (CR 702.29c). ExiledForMadness falls to the `_`: its keyword-minted
  -- ability is scanned in exile without asking `functionsIn` (`exileCandidate`).
  TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger DiscardSubject.Self way _ _)
    | way /= DiscardWay.ExiledForMadness -> zone == Zone.Graveyard
  -- CR 603.6's arrival forms, whatever the origin or CR 608.2n's cause.
  TriggerCondition.PutIntoZone (PutIntoZoneTrigger.MkPutIntoZoneTrigger ActingPermanent.Self _ _ to _ _ _ _) -> zone == to
  TriggerCondition.AnyOf conditions -> Foldable.any (\x -> conditionPutsSelfInto x zone) conditions
  TriggerCondition.CausedBy narrowed -> conditionPutsSelfInto (CausedBy.condition narrowed) zone
  _ -> False

-- CR 113.6, asked of one zone and one triggered ability: does it function from
-- there? Four sentences of that rule in precedence order, each read per
-- condition by `zonesFunctionedIn` above.
--
-- CR 113.6b first: zones the ability states (TriggeredAbility.functionsFrom)
-- are the whole answer, for every condition alike.
--
-- CR 113.6m next, because it is the only one that can name a zone the condition
-- knows nothing about -- Squee, Goblin Nabob's "at the beginning of your upkeep"
-- triggers perfectly well from the battlefield, and only "return this card from
-- your graveyard" says otherwise. "Functions ONLY in that zone" is what makes
-- this an override rather than an addition.
--
-- CR 113.6k next, for a condition that cannot trigger from the battlefield at
-- all -- Narcomoeba's "put into your graveyard from your library".
--
-- CR 113.6's own default last: "abilities of all other objects usually function
-- only while that object is on the battlefield".
--
-- The two rules cannot presently disagree: no printing states an origin zone on
-- an ability whose condition already answers CR 113.6k, and if one did they
-- would both say graveyard. The order is written down so a future card meets a
-- decision rather than an accident.
--
-- The answer is the CONDITION AS IT FUNCTIONS THERE beside the ability as
-- printed, or Nothing. CR 113.6k's second sentence cuts an AnyOf down to the
-- disjuncts that function in the zone, so a disjunct functioning only elsewhere
-- cannot match from it -- Synthetic Homing Nabob's upkeep half on the
-- battlefield, where its dies half functions. An AnyOf every disjunct of which
-- functions here is handed back untouched, and a nested AnyOf is kept or
-- dropped whole. The ability stays whole because it is what goes on the stack,
-- and CR 707.9a's "except it has this ability" copies it from there.
functionsIn :: Set.Set Subtype.Subtype -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> Zone.Zone -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Maybe (TriggerCondition.TriggerCondition, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))
functionsIn subtypes delayed zone ability =
  let here = Set.member zone . conditionZones subtypes delayed ability
      condition = TriggeredAbility.condition ability
   in case condition of
        TriggerCondition.AnyOf cs@(_ : _) -> case filter here cs of
          [] -> Nothing
          kept
            | Foldable.length kept == Foldable.length cs -> Just (condition, ability)
            | otherwise -> Just (TriggerCondition.AnyOf kept, ability)
        _ -> if here condition then Just (condition, ability) else Nothing

-- A candidate whose every condition functions where it is offered -- a source
-- that `functionsIn` does not filter -- paired as `functionsIn` pairs.
whole :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> (TriggerCondition.TriggerCondition, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))
whole ability = (TriggeredAbility.condition ability, ability)

-- CR 113.6k, both sentences: "a trigger condition that can't trigger from the
-- battlefield functions in all zones it can trigger from. OTHER TRIGGER
-- CONDITIONS OF THE SAME TRIGGERED ABILITY MAY FUNCTION IN DIFFERENT ZONES."
-- Which is why the answer is a SET: rule 113.6k's own example is Absolver
-- Thrull's "when this creature enters or the creature it haunts dies", one
-- ability whose first condition functions from the battlefield and whose second
-- functions from exile, and no single zone describes it.
--
-- The graveyard, the stack, exile and the hand are the four non-battlefield
-- answers eventTriggers can act on, being the non-battlefield zones this rule
-- sends it to. The command zone IS scanned too, but by
-- a source CR 114.4 governs rather than this rule. A discarded card's Command
-- answer is `discardedCard`'s, CR 903.9b having put it there.
--
-- One of the three sentences `functionsIn` above reads, and the only one that
-- looks at the CONDITION -- so an ability whose effect already names its zone
-- never reaches this, and no arm below has to think about CR 113.6m.
--
-- A CLASSIFICATION of a trigger condition rather than an effect: it asks which
-- zone a rule 603 condition functions in and never reaches the ability's payload.
--
-- The default is `battlefield`, which is CR 113.6's own: abilities usually
-- function only while the object is on the battlefield. Every `battlefield` arm
-- below is that sentence, not an omission.
zonesTriggeredFrom :: TriggerCondition.TriggerCondition -> Set.Set Zone.Zone
zonesTriggeredFrom cond =
  let battlefield = Set.singleton Zone.Battlefield
   in case cond of
        -- CR 309.4c: "as long as a dungeon card is in the command zone, its abilities
        -- may trigger". The honest answer, and inert: eventTriggers' command-zone source
        -- is CR 114.4's and takes emblems alone, so nothing consults this arm --
        -- inherentTriggers gathers a room ability off Dungeon.abilities.
        TriggerCondition.RoomEntered _ -> Set.singleton Zone.Command
        -- CR 113.6's default: no player's act is a condition that cannot trigger
        -- from the battlefield, so CR 113.6k's exception does not apply. NOT the
        -- graveyard, though Dungeon Crawler watches a completed dungeon from
        -- there: what puts its ability in the graveyard is CR 113.6m, read off its
        -- effect by `zonesFunctionedIn` above -- Squee, Goblin Nabob's road, proved
        -- by data/scenarios/dungeon's "completing a dungeon triggers Dungeon
        -- Crawler out of the graveyard".
        TriggerCondition.PlayerActs _ -> battlefield
        TriggerCondition.PlayerPlaysLand _ -> battlefield
        TriggerCondition.PlayerManifestsDread _ -> battlefield
        TriggerCondition.PlayerFacesDilemma _ -> battlefield
        TriggerCondition.PlayerCommitsCrime _ -> battlefield
        -- CR 113.6's default: Bark-Knuckle Boxer is a creature.
        TriggerCondition.PlayerExpends _ -> battlefield
        -- CR 113.6's default: Withengar Unbound is a creature.
        TriggerCondition.PlayerLosesGame _ -> battlefield
        -- CR 113.6's default: Renegade Krasis and Wildgrowth Walker are creatures,
        -- and no permanent's act is a condition that cannot trigger from the
        -- battlefield. For CR 701.43c's exert it is the only possible answer: an
        -- object that isn't on the battlefield can't be exerted, so a Self bearer is
        -- standing there when its own exert is recorded.
        TriggerCondition.PermanentActs _ -> battlefield
        -- CR 113.6's default. A Good Day to Pie functions from the graveyard by
        -- CR 113.6m instead, its return naming that zone; Parun.StickerSpec's
        -- A Good Day to Pie group proves it.
        TriggerCondition.PlacesSticker _ -> battlefield
        -- CR 113.6's default again: nothing about rolling a die is a condition
        -- that cannot trigger from the battlefield.
        TriggerCondition.PlayerRollsPlanarDie _ -> battlefield
        TriggerCondition.PlayerRollsResult _ -> battlefield
        -- CR 311.7 / 901.7: a chaos ability triggers from the face-up plane.
        TriggerCondition.ChaosEnsues -> Set.singleton Zone.Command
        -- CR 113.6's default: Firmament Sage is a creature. Sunstreak Phoenix
        -- functions from the graveyard by CR 113.6m instead.
        TriggerCondition.DaytimeChanges -> battlefield
        TriggerCondition.PlayersFinishVoting -> battlefield
        -- CR 113.6's default; a vanguard's reaches the command zone by CR 902.7
        -- (Vanguard.functionsFromCommandZone).
        TriggerCondition.GameBegins -> battlefield
        -- CR 904.9 / 312.5: a scheme's set-in-motion ability and a phenomenon's
        -- encounter ability trigger from the card face up in the command zone.
        TriggerCondition.TurnedUpOffDeck _ -> Set.singleton Zone.Command
        -- CR 901.7: a plane's planeswalk-away ability triggers from the card as
        -- it stood face up, read back in time (CR 603.10g).
        TriggerCondition.SelfPlaneswalkedAwayFrom -> Set.singleton Zone.Command
        TriggerCondition.Visit -> battlefield
        TriggerCondition.FlipsCoin _ -> battlefield
        -- CR 113.6's default, and CR 701.3a makes it the only possible answer, for
        -- the exert's reason in PermanentActs' arm: the host of an attachment is a
        -- permanent, so the bearer is on the battlefield whenever this can match.
        --
        -- The battlefield for Unattaches too, even though CR 701.3d's own routes
        -- include the bearer leaving it: this names where the ability FUNCTIONS (CR
        -- 113.6), and CR 603.10c is what lets a bearer that has left be offered
        -- anyway.
        TriggerCondition.AttachmentChanges _ -> battlefield
        -- EXILE, and this arm is CR 113.6k's exception rather than its default:
        -- CR 702.170b's special action exiles the card as it becomes plotted, so
        -- the object bearing Aloe Alchemist's "when this card becomes plotted" is
        -- in exile at the moment it fires and can never be on the battlefield for
        -- it. Answering `battlefield` here would leave the trigger unreachable --
        -- eventTriggers finds this bearer through its exile scan, which is gated on
        -- exactly this answer.
        TriggerCondition.SelfBecomesPlotted -> Set.singleton Zone.Exile
        -- CR 603.6a is an enters-the-battlefield ability; its bearer is on the
        -- battlefield when it fires.
        TriggerCondition.Enters _ -> battlefield
        TriggerCondition.StepBegins {} -> battlefield
        -- CR 709.5c makes an unlocked designation something a permanent ON THE
        -- BATTLEFIELD has, so this condition cannot trigger from a graveyard at all.
        TriggerCondition.SelfHalfUnlocked _ -> battlefield
        -- CR 709.5c again, one object over: the permanent that became fully unlocked is
        -- on the battlefield, and CR 113.6 leaves the WATCHER where it usually is.
        -- Balemurk Leech is a creature and does nothing from a graveyard.
        TriggerCondition.RoomFullyUnlocked _ -> battlefield
        -- THE UNION, which is CR 113.6k's second sentence read literally: each condition
        -- of a multi-condition ability functions where it functions, and the ability is
        -- offered from every zone any of them reaches. Blind Hunter's ability is the
        -- producer -- battlefield for "when this creature enters", exile for "or the
        -- creature it haunts dies" -- and it is the rule's own example.
        --
        -- Offering the ability in both zones cannot double-fire it: `functionsIn`
        -- hands each zone's scan only the conditions that function there.
        --
        -- The empty list falls to CR 113.6's default rather than to the empty union,
        -- which would say the ability functions nowhere. No card writes one.
        TriggerCondition.AnyOf conditions -> case conditions of
          [] -> battlefield
          _ -> Set.unions (fmap zonesTriggeredFrom conditions)
        -- The narrowed condition's zones: the cause asks which effect made the
        -- event, never where the watcher is.
        TriggerCondition.CausedBy narrowed -> zonesTriggeredFrom (CausedBy.condition narrowed)
        -- CR 708.7 is about a PERMANENT being turned face up, and CR 110.1 puts
        -- permanents on the battlefield alone, so CR 113.6k never reaches a Self
        -- subject. A Matching subject's WATCHER is an ordinary permanent doing
        -- its watching from the battlefield -- Aven Farseer is a creature -- so
        -- CR 113.6k's exception, which is for a condition that cannot trigger
        -- from the battlefield at all, does not apply: CR 113.6's default.
        TriggerCondition.TurnedFaceUp _ -> battlefield
        -- CR 701.27a transforms a PERMANENT, which CR 110.1 puts on the battlefield
        -- alone, so CR 113.6k never reaches a Self subject either; and CR 113.6's
        -- default for the watcher's side, a Matching TurnedFaceUp's reason above:
        -- Cult of the Waxing Moon is a creature watching from the battlefield.
        TriggerCondition.Transforms _ -> battlefield
        TriggerCondition.FaceDownPermanentLeavesRevealed -> battlefield
        -- The same default: CR 702.112b's "only permanents can be or become renowned"
        -- keeps the subject on the battlefield, and Valeron Wardens watches from it.
        TriggerCondition.PermanentBecomesDesignated {} -> battlefield
        -- The same default again, from the Equipment's side: CR 301.5c unattaches
        -- an Equipment rather than moving it, so one that equips anything is on the
        -- battlefield, and Aegis of the Legion watches from there -- CR 113.6k's exception
        -- is for a condition that cannot trigger from the battlefield at all.
        TriggerCondition.AttachedCreatureMentors -> battlefield
        -- The same default for the same reason, and more plainly: an Aura enchanting a
        -- permanent is itself a permanent on the battlefield, and CR 113.6k's exception
        -- is for a condition that cannot trigger from there at all.
        TriggerCondition.BecomesTapState _ -> battlefield
        -- The same default and the same reason, one event over; and for a Matching
        -- subject, Autumn Willow, Harmony is a creature watching from the board it
        -- stands on, so CR 113.6k's exception does not apply.
        TriggerCondition.TappedForMana _ -> battlefield
        -- CR 605.1b's mana-added event: the same answer, for the same reason.
        TriggerCondition.AbilityAddsMana {} -> battlefield
        -- CR 113.6's default once more: the bearer's own mana ability resolved,
        -- so the bearer is a permanent on the battlefield.
        TriggerCondition.SelfManaAbilityResolves -> battlefield
        -- The same default from the exploiting creature's own side: rule 702.110a's
        -- ability fires on its bearer's entry, so the bearer is on the battlefield.
        -- From a bystander's side too: Skull Skaab watches from the battlefield,
        -- and CR 113.6k's exception does not apply.
        TriggerCondition.Exploits {} -> battlefield
        -- The same default: CR 702.122a's ability is a Vehicle permanent's, so its
        -- bearer is on the battlefield and CR 113.6k's exception does not apply.
        -- The same default once more: rule 702.122a taps a creature on the
        -- battlefield, so its bearer is there too.
        TriggerCondition.Crews _ -> battlefield
        -- CR 113.6's default: an ability of a permanent functions only while that
        -- permanent is on the battlefield. CR 113.6k's exception is for a trigger
        -- condition that CANNOT trigger from the battlefield, and this one plainly can
        -- -- Mayhem Devil watches every sacrifice from the board it stands on.
        TriggerCondition.PermanentSacrificed {} -> battlefield
        -- CR 603.8's state triggers are not event triggers, so this scan is not their
        -- reader in any zone; stateTriggers below gathers them from the battlefield
        -- and, for CR 113.6p's objects, the command zone.
        TriggerCondition.StateIs _ -> battlefield
        -- CR 113.6's default: a Self bearer is the damage's SOURCE, and a
        -- noncombat source on the stack or in a graveyard is a different object
        -- from this permanent. A bystander (Curiosity) watches from the
        -- battlefield as every other does.
        TriggerCondition.DealsDamage _ -> battlefield
        -- CR 113.6's default again, and the match's own shape on top of it: a Self
        -- reading compares the bearer against the event's RECIPIENT, and CR 120.3's
        -- recipient is a player or a permanent -- so a bearer anywhere but the
        -- battlefield can never be the one damaged. A bystander (Death Pits of
        -- Rath) watches from the battlefield as every other does.
        TriggerCondition.IsDealtDamage _ -> battlefield
        TriggerCondition.PlayerIsDealtDamage _ -> battlefield
        -- The batch reading watches from the battlefield too, for DealsDamage's
        -- reason: its bearer is a bystander.
        TriggerCondition.PermanentsDealDamageToPlayer _ -> battlefield
        TriggerCondition.CreatureDealtCombatDamageToMonarch _ -> battlefield
        TriggerCondition.CreaturesDealtCombatDamageToInitiative -> battlefield
        TriggerCondition.PlayerTookInitiative -> battlefield
        -- CR 302.6 / 508.1a: only a permanent on the battlefield can be declared as an
        -- attacker, and CR 508.1b / 310.5's announcement names a planeswalker the
        -- defending player CONTROLS or a battle they protect, both battlefield
        -- permanents, so CR 113.6k never reaches this.
        TriggerCondition.Attacks _ -> battlefield
        TriggerCondition.Blocks _ -> battlefield
        -- CR 603.10a's look-back is what makes a leaves-the-battlefield trigger one
        -- that CAN trigger from the battlefield, a self subject included: the
        -- bearer is a graveyard card by the time the scan runs, `leftBattlefield`
        -- serves it from CR 608.2h, and neither graveyard source may, or the
        -- ability would be read off the graveyard card and credited to its owner.
        -- A bystander never left at all. Haunted is CR 113.6k's third zone, which
        -- rule 702.55c states outright: only a card Effect.ExileHaunting put in
        -- exile is in GameState.haunting, so exile is the one zone it can trigger
        -- from, and standingOf's `inExile` serves it. A Bound subject's bearer
        -- is a StoredEffects.delayedTriggers entry, so its answer is never consulted.
        TriggerCondition.Leaves t -> case LeavesTrigger.permanent t of
          LeavingPermanent.Haunted -> Set.singleton Zone.Exile
          _ -> battlefield
        -- CR 113.6k's fourth zone: rule 702.94a's reveal happens FROM a hand and rule
        -- 701.20b leaves the card there, so this condition cannot trigger from the
        -- battlefield at all and the hand is the one zone it can. eventTriggers'
        -- `revealedInHand` is what serves it.
        TriggerCondition.SelfRevealedForMiracle -> Set.singleton Zone.Hand
        -- CR 113.6's default: the linked static functions on the battlefield, and
        -- so does its trigger (Rowen).
        TriggerCondition.RevealedThisWay _ -> battlefield
        -- CR 113.6k's exception: CR 701.9a discards a card from a HAND, so a Self
        -- discard can never trigger from the battlefield, and the zone the card
        -- winds up in is the one the scan meets it in: the graveyard rule 701.9a
        -- moves it to, or the exile, library or command zone (CR 903.9b) a
        -- replacement sent it to instead (Quagnoth's 2007-05-01 ruling), cycling's
        -- included (rule 702.29c's second sentence). standingOf's `inGraveyards`
        -- and `inExile` and
        -- eventTriggersGiven's `discardedCard` serve them, and Parun.TriggerSpec's
        -- Bartered Cow cases go red if this answers the battlefield. For
        -- ExiledForMadness it is the exile rule 702.35a's
        -- replacement put it in -- unread in practice, since the exile scan takes
        -- keyword-minted abilities without asking `functionsIn` (`exileCandidate`).
        --
        -- A Discarder is CR 113.6's default: the bearer is a permanent watching a
        -- hand, not the discarded card, so where that card winds up is nothing to
        -- do with where the ability functions.
        TriggerCondition.Discards discardTrigger -> case DiscardTrigger.subject discardTrigger of
          DiscardSubject.Self
            | DiscardTrigger.way discardTrigger == DiscardWay.ExiledForMadness -> Set.singleton Zone.Exile
            | otherwise -> Set.fromList [Zone.Graveyard, Zone.Exile, Zone.Library, Zone.Command]
          DiscardSubject.Discarder _ -> battlefield
        -- CR 113.6's default. Infesting Radroach's graveyard is
        -- TriggeredAbility.functionsFrom's.
        TriggerCondition.Mills _ -> battlefield
        -- CR 113.6's default again: Erudite Wizard watches its controller's draws from
        -- the battlefield. CR 702.94a's miracle answers a hand below, and it is a
        -- different condition -- it watches the REVEAL, not the draw.
        TriggerCondition.PlayerDrawsNthCard {} -> battlefield
        -- The condition this predicate exists for: a card cannot be put into a
        -- graveyard from a library while on the battlefield, and a Self arrival
        -- from anywhere is denied the leaves-the-battlefield look-back by CR
        -- 603.6c's last sentence, so the bearer is never the permanent on the
        -- battlefield -- it is always the card that arrived. CR 113.6k puts the
        -- ability in the one zone it can trigger from, where the scan meets it.
        -- CR 608.2n's cause has put the card there too by the time the ability
        -- is gathered.
        --
        -- A Matching card takes CR 113.6's default instead: the watcher is a
        -- permanent on the battlefield (Planar Void; Dutiful Knowledge Seeker,
        -- whose own move into a library CR 603.10a's look-back finds).
        TriggerCondition.PutIntoZone t -> case PutIntoZoneTrigger.card t of
          ActingPermanent.Self -> Set.singleton (PutIntoZoneTrigger.to t)
          ActingPermanent.Matching _ -> battlefield
        -- CR 113.6k: a card leaving a graveyard is in one until it leaves, so the
        -- zone it leaves is the one a Self subject can trigger from.
        -- eventTriggersGiven's `leftSame` is what serves it, the departure
        -- being its own event. A Matching card takes CR 113.6's default: Kishla
        -- Skimmer watches its controller's graveyard from the battlefield.
        TriggerCondition.LeavesZone t -> case LeavesZoneTrigger.card t of
          ActingPermanent.Self -> Set.singleton (LeavesZoneTrigger.from t)
          ActingPermanent.Matching _ -> battlefield
        -- CR 113.6's default again: the bearer watches from the battlefield.
        TriggerCondition.Countered _ -> battlefield
        -- The same default: Selfless Squire watches damage addressed to its controller from
        -- the battlefield, and a card in a graveyard sees nothing prevented.
        TriggerCondition.DamageToPlayerPrevented _ -> battlefield
        -- CR 113.6's default: the Vindicator's prevention ability functions on the
        -- battlefield, so the trigger paired with it watches from there too.
        TriggerCondition.SelfPreventsDamage _ -> battlefield
        -- CR 113.6's default, the arm above's reason.
        TriggerCondition.SelfRegenerates -> battlefield
        -- CR 113.6's default once more: Ajani's Pridemate has to be on the battlefield
        -- to receive the counter its own ability puts on it, and Exquisite Blood
        -- functions only where the permanent is.
        TriggerCondition.LifeChanges _ -> battlefield
        -- CR 113.6's default: CR 122.1 puts counters on objects, CR 715.3 keeps a
        -- Saga's lore counters on the permanent, and a bystander watches from the
        -- battlefield. Benalish Commander's
        -- "while it's exiled" is the ability stating its zone
        -- (TriggeredAbility.functionsFrom, CR 113.6b), which `conditionZones`
        -- reads ahead of this; data/scenarios/special-action/cr-113-6b-a-suspended-benalish-*.json
        -- proves the exile answer.
        TriggerCondition.CountersChange _ -> battlefield
        TriggerCondition.SelfBecomesClassLevel _ -> battlefield
        -- CR 113.6's default for a Matching subject: Young Pyromancer watches the
        -- stack from the battlefield, and a card in a graveyard sees nothing cast.
        --
        -- CR 113.6k for a Self subject, the second zone it reaches: CR 601.2a moves
        -- the object to the stack to cast it and leaves it there, so at CR 601.2i it
        -- is on the stack and not on the battlefield -- the condition cannot trigger
        -- from there at all. The stack is the one zone it can, and eventTriggers'
        -- `spellCast` is what serves it.
        TriggerCondition.SpellCast c -> case SpellCast.spell c of
          ActingPermanent.Self -> Set.singleton Zone.Stack
          ActingPermanent.Matching _ -> battlefield
        TriggerCondition.AbilityActivated _ -> battlefield
        TriggerCondition.PutOntoStack _ -> battlefield
        -- CR 113.6's default, unlike a Self SpellCast just above: rule 702.21a prints ward on a
        -- permanent, so the bearer watches the announcement from the battlefield. A
        -- bearer on the stack could too, and no card in the pool watches from
        -- there; Surrak, Elusive Hunter watches a spell from the battlefield.
        --
        -- And for a Matching subject: Professor Hojo is a creature, watching the
        -- creatures beside it from the battlefield. And for a You subject: Dormant
        -- Gomazoa is a creature and Amulet of Safekeeping an artifact, both
        -- watching their controller from the battlefield.
        TriggerCondition.BecomesTargeted {} -> battlefield
        -- CR 113.6's default a last time: Historian's Boon is an enchantment watching
        -- the battlefield's Sagas, and a card in a graveyard sees no chapter fire.
        TriggerCondition.AbilityWatch _ -> battlefield
        -- CR 113.6's default once more: Custodi Lich is a creature and watches the
        -- crown from the battlefield, so the card sees no crowning from a graveyard.
        TriggerCondition.PlayerBecomesMonarch _ -> battlefield
        -- CR 113.6's default: a Self or Matching subject's bearer watches from
        -- the battlefield, gaining or losing; a Self bearer losing control by
        -- leaving it is offered from last known information, as every departed
        -- permanent is (Event.Match's leftUnder). A
        -- Bound subject never actually consults it: its only carrier is a CR
        -- 603.7 delayed entry, which Event.delayedPending gathers out of
        -- StoredEffects.delayedTriggers rather than out of a zone. The default is
        -- right anyway -- the event it matches happens on the battlefield.
        TriggerCondition.ControlChanges _ -> battlefield
        -- Never consulted either, and for the same reason: CR 603.12 routes a
        -- reflexive through rule 603.7, so its only carrier is a delayed entry
        -- Event.delayedPending gathers out of StoredEffects.delayedTriggers. EMPTY rather
        -- than CR 113.6's default, which is the honest answer here where it is not for
        -- the arm above: a reflexive is created by a RESOLVING spell or ability and
        -- watches no zone at all, its source having been able to leave before it fires.
        TriggerCondition.Reflexive -> Set.empty

-- CR 603.8: state triggers. For every battlefield permanent, each StateIs ability
-- it bears whose condition is currently TRUE -- once for the bearer, or once per
-- watched permanent meeting it -- and which has no instance of ITSELF for that
-- object already on the stack -- counted, so an object carrying the same
-- state-triggered ability twice arms both (CR 113.2c makes each of them an
-- ability in its own right).
--
-- Armedness is DERIVED, never stored: CR 603.8's three outcomes are all "no longer
-- on the stack", so an instance sitting there is the whole suppression rule and
-- there is no bookkeeping field to leak. The triggered-but-not-yet-placed window
-- (CR 704.3 holds placement until a quiet check) is `stateTriggers`' to span.
--
-- A trigger whose modes are all unfillable would be removed from the stack (CR
-- 603.3c) and re-trigger on the next settle pass while its condition held, which
-- would not terminate. No card in the pool can do that, and the first that could
-- is the one that must revisit this.
--
-- The command zone too, for standingOf's `inCommand` reasons and by the same
-- walk: CR 114.4 makes an emblem's abilities function there, and CR 603.8 does not
-- restrict the bearer. Parun.ZoneTriggerSpec's "CommandZoneStateTrigger" proves it.
--
-- `given` is a Snapshot of `gs`, or of a state differing from it in no field a
-- snapshot reads (Engine.settlePasses). Without one, only the permanents
-- `mayBearStateTrigger` admits and those their conditions read are projected,
-- each once: this runs after every instruction and every draw (`fileBoards`).
stateTriggersOn :: Maybe Snapshot.Snapshot -> GameState.GameState -> [PendingTrigger.PendingTrigger]
stateTriggersOn given gs =
  let bearers = maybe (filter (mayBearStateTrigger gs)) (const id) given (Set.toAscList (GameState.battlefield gs))
      snapshot = Maybe.fromMaybe (Snapshot.each gs) given
      viewOf = Just . Snapshot.views snapshot
      onBattlefield oid = case Projection.controllerOfGiven (Snapshot.grants snapshot) oid gs of
        Nothing -> []
        -- CR 603.3a / 109.5: the ability's controller is its source's, and that is
        -- what "you" in the condition means. Outside the layer fold, so the ViewOf
        -- is the FULL projection rather than the layer-bounded one.
        Just ctrl -> forOne oid ctrl (PC.triggeredAbilities (Projection.projectGiven (Snapshot.projected snapshot) oid gs))
      -- standingOf's `commandCandidate`, read the same way: CR 113.6p's objects
      -- only, unfiltered by `functionsIn` (CR 114.4 is about the object), the owner
      -- as controller (CR 114.2, CR 902.6), and the ability face's (CR 114.3).
      inCommand oid = case Game.lookupObject oid gs of
        Just obj
          | Vanguard.functionsFromCommandZone oid gs,
            Just face <- Projection.abilityFaceOf oid obj gs ->
              forOne oid (Plane.commandControllerOf oid obj gs) (Face.triggeredAbilities face)
        _ -> []
      -- CR 603.8's suppression, COUNTED rather than tested. Scoped to (source,
      -- ability), so two permanents bearing the identical triggered ability
      -- suppress independently -- one instance per source, not one for the whole
      -- board.
      --
      -- A count rather than an "is there one?" because CR 113.2c makes each
      -- instance function independently: one object may carry two identical
      -- state-triggered abilities, and CR 603.8 holds each back only until THAT
      -- ability's own instance leaves the stack. Object.source cannot tell those
      -- two instances apart -- they are equal values -- but it does not have to.
      -- Which of N identical abilities a given instance came from is
      -- unobservable, so N live copies minus K instances already on the stack is
      -- the exact answer: it reproduces the single-ability behavior at N = 1, and
      -- lets one of a twin pair re-arm while the other's instance still sits
      -- there (TriggerSpec, "one instance leaving re-arms ITS ability").
      --
      -- And per watched object, for a subject other than the bearer: an
      -- instance holds back only the object it bound
      -- (docs/decisions/a-state-trigger-watching-several-objects-triggers-per-object.md).
      instancesOnStack srcId ab watched =
        let isInstance sid = case Game.lookupObject sid gs of
              -- The SOURCE and the ABILITY, rather than the whole record: CR
              -- 603.7a's creation moment also rides on that arm, and an instance
              -- of this ability is an instance of it however it got here. As
              -- printed, a text change leaving it the same ability (CR 612.1):
              -- data/scenarios'
              -- dandan-s-ability-on-the-stack-is-not-doubled-by-a-text-change and
              -- dandan-s-ability-triggered-under-one-text-change-is-not-doubled-by-another
              -- prove it.
              Just obj
                | Source.OfTrigger triggered <- Object.source obj ->
                    TriggeredAbilitySource.source triggered == srcId
                      && Maybe.fromMaybe (TriggeredAbilitySource.ability triggered) (TriggeredAbilitySource.printed triggered) == Projection.printedTriggeredAbility srcId gs ab
                      && Foldable.all (\x -> Map.lookup Binding.became (Object.bindings obj) == Just (Binding.toObject x)) watched
              _ -> False
         in Foldable.length (filter isInstance (Game.allStacks gs))
      forOne oid ctrl abilities =
        let context = Projection.sourceContext gs (Just ctrl) oid
            -- Which objects meet the state: Nothing for the bearer, Just each
            -- watched permanent the Filter admits, the condition judged against
            -- it with the ability's source as its context. None does where the
            -- condition reads a choice never made for the source (CR 607.5a;
            -- Lurebound Scarecrow's ruling, 2008-05-01).
            meeting (StateTrigger.MkStateTrigger subject cond) = case subject of
              _ | Condition.readsUndefinedChoice context cond -> []
              ActingPermanent.Self -> Nothing <$ Monad.guard (Condition.holds viewOf context gs oid cond)
              ActingPermanent.Matching f ->
                fmap Just (filter (\x -> maybe False (\view -> Filter.matches context view f) (viewOf x) && Condition.holds viewOf context gs x cond) (Set.toList (GameState.battlefield gs)))
            liveCondition condition = case condition of
              TriggerCondition.StateIs state -> meeting state
              TriggerCondition.Enters _ -> []
              -- CR 309.4c is an EVENT trigger too: the marker MOVING into the room
              -- is what fires it, not the marker sitting there.
              TriggerCondition.RoomEntered _ -> []
              -- CR 603.2 again: a player's act is something that HAPPENS, with
              -- its own log entry, not a state that could be true standing still.
              TriggerCondition.PlayerActs _ -> []
              -- CR 104.3: losing the game happens; it is not a CR 603.8 state.
              TriggerCondition.PlayerLosesGame _ -> []
              -- CR 603.2 event triggers: a land play, a manifest dread, a card
              -- becoming plotted, an explore and a connive are things that HAPPEN,
              -- each with its own log entry, and none of them is a CR 603.8 state
              -- that could be true standing still.
              TriggerCondition.PlayerPlaysLand _ -> []
              TriggerCondition.PlayerManifestsDread _ -> []
              TriggerCondition.PlayerFacesDilemma _ -> []
              TriggerCondition.PlayerCommitsCrime _ -> []
              TriggerCondition.PlayerExpends _ -> []
              TriggerCondition.SelfBecomesPlotted -> []
              -- CR 603.2 again: a permanent's act HAPPENS, with its own log entry,
              -- and leaves no state behind that says it did -- CR 702.100b's and CR
              -- 702.149c's counters are counters like any other, and CR 701.43b
              -- makes "already exerted" no bar to exerting again.
              TriggerCondition.PermanentActs _ -> []
              TriggerCondition.PlacesSticker _ -> []
              -- CR 603.2 once more: a die roll is something that HAPPENS, with its own log
              -- entry, never a CR 603.8 state that could be true standing still.
              TriggerCondition.PlayerRollsResult _ -> []
              TriggerCondition.Visit -> []
              TriggerCondition.ChaosEnsues -> []
              TriggerCondition.DaytimeChanges -> []
              TriggerCondition.PlayersFinishVoting -> []
              TriggerCondition.GameBegins -> []
              TriggerCondition.PlayerRollsPlanarDie _ -> []
              TriggerCondition.TurnedUpOffDeck _ -> []
              TriggerCondition.SelfPlaneswalkedAwayFrom -> []
              TriggerCondition.FlipsCoin _ -> []
              -- CR 603.2 once more: becoming attached is something that HAPPENS,
              -- with its own log entry. Standing attached is a state, but no
              -- condition here asks about it.
              -- And becoming unattached likewise. Standing UNattached is a state
              -- CR 704.5m acts on, but it is a state-based action rather than a
              -- CR 603.8 trigger, and no condition here asks about it.
              TriggerCondition.AttachmentChanges _ -> []
              TriggerCondition.StepBegins {} -> []
              TriggerCondition.DealsDamage _ -> []
              TriggerCondition.IsDealtDamage _ -> []
              TriggerCondition.PlayerIsDealtDamage _ -> []
              TriggerCondition.PermanentsDealDamageToPlayer _ -> []
              TriggerCondition.CreatureDealtCombatDamageToMonarch _ -> []
              TriggerCondition.CreaturesDealtCombatDamageToInitiative -> []
              TriggerCondition.PlayerTookInitiative -> []
              TriggerCondition.Attacks _ -> []
              TriggerCondition.Blocks _ -> []
              -- CR 603.6c's departure is an EVENT: a card lying in a graveyard says
              -- nothing about when it got there, nor which permanent an Aura there
              -- used to enchant.
              TriggerCondition.Leaves _ -> []
              TriggerCondition.SelfRevealedForMiracle -> []
              TriggerCondition.RevealedThisWay _ -> []
              TriggerCondition.Discards _ -> []
              TriggerCondition.Mills _ -> []
              TriggerCondition.PlayerDrawsNthCard {} -> []
              TriggerCondition.LeavesZone _ -> []
              TriggerCondition.PutIntoZone _ -> []
              TriggerCondition.Countered _ -> []
              TriggerCondition.DamageToPlayerPrevented _ -> []
              TriggerCondition.SelfPreventsDamage _ -> []
              TriggerCondition.SelfRegenerates -> []
              TriggerCondition.LifeChanges _ -> []
              -- CR 715.2d's watcher is an EVENT trigger too, and the event is
              -- another ability triggering or finishing its resolution: nothing
              -- about it is a state a settle could re-read.
              TriggerCondition.AbilityWatch _ -> []
              -- CR 603.2 event trigger, not a CR 603.8 state: this fires on a
              -- player BECOMING the monarch, and a settle re-reading "is the
              -- monarch" would fire it again every time until the crown moved.
              TriggerCondition.PlayerBecomesMonarch _ -> []
              -- CR 603.2 event trigger too, and not a state: it fires on control
              -- CHANGING, and a settle re-reading "somebody else controls it" would
              -- fire it again on every pass thereafter.
              TriggerCondition.ControlChanges _ -> []
              -- CR 603.12 sends a reflexive through rule 603.7, and CR 603.8's
              -- state triggers are a different family: nothing about "when you
              -- do" is a state that could be standing true.
              TriggerCondition.Reflexive -> []
              -- CR 709.5h is an EVENT trigger: it fires on the permanent BEING
              -- GIVEN the designation, which CR 709.5c leaves it holding
              -- thereafter, so a state read would fire it again every time the
              -- board settles.
              TriggerCondition.SelfHalfUnlocked _ -> []
              -- A turned-face-up trigger (CR 603.2) is an EVENT trigger for the same
              -- reason: it fires on the
              -- permanent BEING turned face up, and CR 708.8 leaves it face up
              -- thereafter -- so a state read would fire it again every settle,
              -- for as long as the permanent stayed on the battlefield. The
              -- watcher's form more plainly still: a board on which some
              -- permanent is face up says nothing about which of them was ever
              -- TURNED over, so there is no state here to read at all.
              TriggerCondition.TurnedFaceUp _ -> []
              -- CR 701.27a is an EVENT trigger for that reason exactly: CR
              -- 712.15 leaves the permanent on its new face thereafter, so a
              -- state read would fire it again on every settle. The bystander's
              -- form likewise: a board showing a permanent on its back face says
              -- nothing about when it turned over.
              TriggerCondition.Transforms _ -> []
              TriggerCondition.FaceDownPermanentLeavesRevealed -> []
              -- CR 702.112b's designation is exactly that shape once more: the
              -- permanent keeps it, so a state read would fire every settle.
              TriggerCondition.PermanentBecomesDesignated {} -> []
              -- CR 702.134c is an EVENT trigger and leaves no state behind: what it fires
              -- on is a resolution, and the counter that resolution put is a
              -- counter like any other, so the board afterwards says nothing about
              -- which creature mentored which.
              TriggerCondition.AttachedCreatureMentors -> []
              -- CR 701.26a's tap is an EVENT too. A tapped enchanted permanent is
              -- a state the board can read, which is exactly why this must be
              -- False: CR 603.2e says a "becomes" condition does not retrigger
              -- while the state persists, and a state trigger would do nothing but.
              -- CR 701.26b's untap is an EVENT for the identical reason.
              TriggerCondition.BecomesTapState _ -> []
              -- CR 106.12a is an EVENT too, and more plainly than the arm
              -- above: a mana ability having resolved is nothing a later
              -- board read can recover.
              TriggerCondition.TappedForMana _ -> []
              -- CR 605.1b's mana-added event: the same answer, for the same reason.
              TriggerCondition.AbilityAddsMana {} -> []
              -- CR 605.3b's resolution likewise: the counters it puts are
              -- counters like any other, so the board afterwards cannot say a
              -- mana ability was what resolved.
              TriggerCondition.SelfManaAbilityResolves -> []
              -- CR 702.110b the same: it fires on a resolution, and a creature
              -- missing from the battlefield afterwards could have left for any
              -- reason, so the board says nothing about who exploited it.
              TriggerCondition.Exploits {} -> []
              -- CR 702.122e likewise fires on a resolution, and the board
              -- afterwards -- an animated Vehicle -- is CR 702.122a's effect
              -- rather than a record of the crewing.
              -- Rule 702.122b fires on that same resolution, and a tapped
              -- creature is CR 702.122a's cost rather than a record of which
              -- Vehicle it paid for.
              TriggerCondition.Crews _ -> []
              -- CR 701.21a is a game ACTION, so this is an event trigger too: it
              -- fires on the moment the permanent is sacrificed, and the board
              -- afterwards holds no state a read could recover.
              TriggerCondition.PermanentSacrificed {} -> []
              -- CR 715.2b is an EVENT trigger too: it fires on the moment counters
              -- are PUT ON, not on the count standing at or above N -- which is
              -- exactly the difference CR 603.8 draws, and the reason a Saga does
              -- not re-run its final chapter for as long as it sits there.
              TriggerCondition.CountersChange _ -> []
              TriggerCondition.SelfBecomesClassLevel _ -> []
              TriggerCondition.SpellCast {} -> []
              TriggerCondition.AbilityActivated _ -> []
              TriggerCondition.PutOntoStack _ -> []
              TriggerCondition.BecomesTargeted {} -> []
              -- CR 709.5i is an EVENT trigger, for CR 709.5h's reason one arm up:
              -- it fires on the LAST designation arriving, and CR 709.5c leaves
              -- the permanent holding both thereafter, so a state read would fire
              -- it again on every settle.
              TriggerCondition.RoomFullyUnlocked _ -> []
              -- The union, which is matchesTrigger's AnyOf arm read into this
              -- scan: an ability with a CR 603.8 clause is a state trigger,
              -- whatever else it also has. Never non-empty today -- Parun.CardSpec's lint
              -- forbids a StateIs inside an AnyOf, precisely so that an ability
              -- cannot be gathered by this scan and by the event scan at once --
              -- so what this arm really says is that the classification stays
              -- coherent if that lint is ever relaxed.
              TriggerCondition.AnyOf conditions -> Set.toList (Set.fromList (Foldable.concatMap liveCondition conditions))
              TriggerCondition.CausedBy narrowed -> liveCondition (CausedBy.condition narrowed)
            lives = Foldable.concatMap (\ab -> fmap ((,) ab) (liveCondition (TriggeredAbility.condition ab))) abilities
            -- Each live copy against the copies of itself that came earlier in
            -- the list, which gives it a 1-based ordinal among its equals: the
            -- j-th copy is armed exactly when fewer than j instances of it are
            -- already on the stack. That is the N-minus-K subtraction
            -- instancesOnStack describes, written without ever needing an Ord on
            -- a triggered ability.
            armed (before, live) = 1 + Foldable.length (filter (live ==) before) > uncurry (instancesOnStack oid) live
            -- CR 400.7d and 608.2k, the event scan's stamps above on this road
            -- too. A fence: no state trigger in data/cards/ reads either.
            pend (ab, watched) = PendingTrigger.MkPendingTrigger (TriggerSource.OfObject oid) ctrl ab (maybe id Binding.setBecame watched (Map.union (bearerRecord gs oid ab) (hostIfReferredTo (Projection.delayedSnapshotOf oid gs) gs oid ab))) Nothing Nothing (Bookkeeping.nextEventGroup (GameState.bookkeeping gs)) (copiesIn abilities ab) (Projection.delayedSnapshotOf oid gs) Nothing
            -- CR 603.2d: a state trigger triggers additional times like any other,
            -- on a permanent; CR 603.8 holds each back while any is on the stack.
            instances ab = if Set.member oid (GameState.battlefield gs) then 1 + PlayerEffect.additionalTriggers ctrl oid ab gs else 1
         in Foldable.concatMap ((\live -> List.genericReplicate (instances (fst live)) (pend live)) . snd) (filter armed (zip (List.inits lives) lives))
   in -- A stack id whose object can't be found: fail CLOSED, not open. This runs
      -- inside the settleForPriority fixpoint, so a lost suppression loops forever
      -- -- a hang, not a wrong answer -- while failing closed costs at most one
      -- settle pass. Unreachable: Game.cease removes the stack entry and its object
      -- together. Hoisted to the whole function because that is what the per-ability
      -- check it replaces amounted to: one unreadable stack entry suppressed every
      -- ability of every source.
      if Foldable.any (\sid -> Maybe.isNothing (Game.lookupObject sid gs)) (Game.allStacks gs)
        then []
        else Foldable.concatMap onBattlefield bearers <> Foldable.concatMap inCommand (Set.toAscList (GameState.command gs))

-- CR 603.8: a state trigger triggers "as soon as the game state matches", so
-- one armed on any board held since triggers were last placed (`holdBoard`) has
-- triggered although a later action or state-based action check made its
-- condition false,
-- and is gathered off the board it was armed on, CR 603.4's check with it. Each
-- later board adds only the instances of a source's ability, for one watched
-- object (`became`, as stateTriggersOn arms them), beyond what the earlier
-- readings already hold: an instance armed on two boards is one waiting
-- ability, CR 603.8 holding it back until it has left the stack, and it
-- triggered on the first, whose controller has it (CR 603.3a):
-- data/scenarios/between-instructions/cr-603-3a-covetous-dragon-s-ability-is-its-controller-s-as-the-last-artifact-went.json
-- proves it. data/scenarios/trigger's City in a Bottle scenario proves the
-- held board, its Bomb Squad one for a watched object a state-based action
-- then kills, data/scenarios/turn's Synthetic Final Raising one the boards CR
-- 725.1c's check hands on, and
-- data/scenarios/between-instructions' cr-603-8-* ones a board within a
-- resolution.
--
-- `given` is stateTriggersOn's, for `gs` alone.
stateTriggers :: Maybe Snapshot.Snapshot -> GameState.GameState -> [PendingTrigger.PendingTrigger]
stateTriggers given gs = Foldable.foldl' widenArmed [] (fmap HeldBoard.armed (Snapshots.heldBoards (GameState.snapshots gs)) <> [stateTriggersArmedOn given gs])

-- stateTriggersOn, each as it triggers there (`asTriggered`).
stateTriggersArmedOn :: Maybe Snapshot.Snapshot -> GameState.GameState -> [PendingTrigger.PendingTrigger]
stateTriggersArmedOn given gs = Maybe.mapMaybe (asTriggered gs) (stateTriggersOn given gs)

-- `earlier` and what `newlyArmed` finds beyond it.
widenArmed :: [PendingTrigger.PendingTrigger] -> [PendingTrigger.PendingTrigger] -> [PendingTrigger.PendingTrigger]
widenArmed earlier armed = earlier <> newlyArmed earlier armed

-- CR 603.8: the instances among `armed`, one board's, that `earlier` does not
-- hold already (`stateTriggers`).
newlyArmed :: [PendingTrigger.PendingTrigger] -> [PendingTrigger.PendingTrigger] -> [PendingTrigger.PendingTrigger]
newlyArmed earlier armed =
  let key pending = (PendingTrigger.source pending, PendingTrigger.ability pending, Map.lookup Binding.became (PendingTrigger.bindings pending))
      held k = Foldable.length . filter ((== k) . key)
   in fmap snd (filter (\(before, pending) -> held (key pending) before >= held (key pending) earlier) (zip (List.inits armed) armed))

-- CR 603.7a's floor is the watermark's job, and is all an ordinary entry
-- needs. This is the card's OWN further restriction: an ability printed "on
-- your next turn" fires on that one turn and no other, whatever its
-- condition matches. Read against the LIVE turn number, so an entry with no
-- onset is untouched.
delayedArmed :: GameState.GameState -> DelayedTrigger.DelayedTrigger -> Bool
delayedArmed gs entry = case DelayedTrigger.window entry of
  TurnWindow.AnyTurn -> True
  -- The named turn has not begun, so no occurrence counts -- including one
  -- in the turn that armed the ability, which is why the onset exists.
  TurnWindow.NextTurnOf _ -> False
  TurnWindow.OnExtraTurn _ -> False
  -- EQUALITY, not a floor: the printed onset names ONE turn, and once that turn
  -- is over its event is impossible (CR 603.7a), so the window has an upper end
  -- and not merely a lower one.
  TurnWindow.OnTurn n -> n == TurnRegisters.turnNumber (GameState.turn gs)
  -- CR 500.8: the named combat phase is the one under way exactly when the
  -- schedule holds that many combat phases behind it, read at scan time as
  -- Expiry.reachCombatPhase reads it.
  TurnWindow.InCombatPhase behind -> Turn.combatPhasesIn (TurnRegisters.remaining (GameState.turn gs)) == behind
  -- Armed, `delayedSees` bounding which events it still sees.
  TurnWindow.Lapsed _ -> True

-- CR 514.2: a lapsed entry sees the events of the action that ended its
-- duration and earlier, never a later one (the cleanup step's CR 514.3a
-- state-based actions included). Every other window sees every event.
delayedSees :: DelayedTrigger.DelayedTrigger -> LoggedEvent.LoggedEvent -> Bool
delayedSees entry logged = case DelayedTrigger.window entry of
  TurnWindow.Lapsed ended -> LoggedEvent.group logged <= ended
  _ -> True

-- Is this entry's duration already over (TurnWindow.Lapsed)? It is retired by
-- the gather that gives it its last look, whether or not it fired.
hasLapsed :: DelayedTrigger.DelayedTrigger -> Bool
hasLapsed entry = case DelayedTrigger.window entry of
  TurnWindow.Lapsed _ -> True
  _ -> False

-- CR 603.12: is this delayed entry REFLEXIVE? The exception to delayedPending's
-- matching below, and the ONE place the reflexive form differs from an ordinary
-- CR 603.7 entry: it is "checked immediately
-- after being created" and triggers "based on whether the trigger event or
-- events occurred earlier during the resolution of the spell or ability
-- that created them" -- which is a question about the resolution that is
-- over, not about this batch's log. Parun.Engine.Resolve appends such an
-- entry only where that question was answered yes -- from the CR 118.12
-- pay-gate branch that actually ran, and from
-- Resolve.applyClauseEffects, which skips the arm when the preceding
-- instruction neither recorded an event nor changed the state (CR 603.12,
-- 701.28f) -- so the entry's
-- EXISTENCE is the affirmative answer and no event is needed. It
-- therefore fires at the first gather after it was armed, which CR 603.3
-- makes the next time a player would receive priority.
--
-- `delayedArmed` still gates it, so the data cannot say two things at once: an
-- onset would name a turn CR 603.12's "immediately" has already denied, and
-- the entry would sit unfired rather than firing early. No card can reach
-- that -- CardSpec's onset lint needs a controller-scoped condition and this
-- one is not -- so the guard is a fence, not a live branch.
isReflexive :: DelayedTrigger.DelayedTrigger -> Bool
isReflexive entry = TriggeredAbility.condition (DelayedTrigger.ability entry) == TriggerCondition.Reflexive

-- One firing, whatever the batch holds. CR 603.12a's second sentence wants
-- exactly that for a cost payable several times, and delayedPending's `spent`
-- retires the entry immediately after, an expiry-less entry having CR 603.7b's one
-- shot. That rule's FIRST sentence, once per occurrence, is one entry armed per
-- occurrence (TriggerCondition.Reflexive).
reflexiveFiring :: DelayedTrigger.DelayedTrigger -> PendingTrigger.PendingTrigger
reflexiveFiring entry =
  PendingTrigger.MkPendingTrigger
    (TriggerSource.OfObject (DelayedTrigger.source entry))
    (DelayedTrigger.controller entry)
    (DelayedTrigger.ability entry)
    (DelayedTrigger.bindings entry)
    -- CR 603.12: a reflexive ability follows CR 603.7, so it carries the
    -- creation moment too. No card exercises the pairing -- nothing
    -- reflexive transforms -- so this is CR 701.27g as the rule states it
    -- rather than a behaviour a test pins.
    (Just (DelayedTrigger.createdAt entry))
    -- CR 603.12: the entry's existence is the affirmative answer, so there
    -- is no one event this fired from.
    Nothing
    -- CR 603.12: it triggered as it was created, during its parent's
    -- resolution, so a crowning later in that resolution or among the
    -- state-based actions before CR 603.3's placement counts (CR 610.3b).
    -- data/scenarios/trigger/cr-610-3b-a-crowning-before-a-reflexive-exile-reaches-the-stack-keeps-the-creature.json
    -- proves it.
    (DelayedTrigger.armedIn entry)
    1
    -- CR 113.7a: its own text, frozen as it was created. A regression fence:
    -- no reflexive ability in data/cards/ arms another by name (2026-11-13).
    (DelayedTrigger.delayed entry)
    Nothing

-- CR 113.2c: how many instances of `ability` a bearer's list holds, which is
-- PendingTrigger.copies. Two Well Rested grant one creature two.
copiesIn :: [TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Natural.Type.Natural
copiesIn abilities ability = List.genericLength (filter (== ability) abilities)

-- CR 603.7 and CR 603.2c: the occurrences among `grouped` that fire one delayed
-- entry, and the pending trigger each one becomes -- before CR 603.7b's one-shot
-- choice and CR 603.4's check, which delayedPending applies. Pure, so
-- Parun.Engine.Mana's offer reads the same match the payment fires.
delayedMatches :: [LoggedEvent.LoggedEvent] -> GameState.GameState -> (DelayedTrigger.DelayedTrigger -> [LoggedEvent.LoggedEvent], DelayedTrigger.DelayedTrigger -> LoggedEvent.LoggedEvent -> PendingTrigger.PendingTrigger)
delayedMatches grouped gs =
  let -- WHICH events fired the entry, rather than merely whether one did: the
      -- payload reads CR 603.2's event through eventBindings below, so the match
      -- has to hand each event forward.
      matching entry =
        let cond = TriggeredAbility.condition (DelayedTrigger.ability entry)
         in -- The entry's own bindings, which is CR 603.7c's captured environment:
            -- a Bound TriggerCondition.ControlChanges asks about an object named as the
            -- arming spell resolved, and the store is the only thing that still
            -- remembers it.
            if delayedArmed gs entry
              then
                filter
                  ( \logged ->
                      delayedSees entry logged
                        && matched entry logged cond
                        -- CR 801.7, as eventTriggers asks it.
                        && eventWithinRange (battlefieldAt (LoggedEvent.group logged) gs) gs (Plane.rangePerspective (DelayedTrigger.source entry) (DelayedTrigger.controller entry) gs) (LoggedEvent.event logged)
                  )
                  grouped
              else []
      -- CR 901.12c, as eventTriggers asks it: a planar source's "you" is any
      -- member of the planar team (Selesnya Loft Gardens' "whenever you tap a
      -- land for mana").
      matched entry logged branch = Foldable.any (\you -> Match.matchesTriggerGiven (DelayedTrigger.bindings entry) (Just (DelayedTrigger.choices entry)) (battlefieldAt (LoggedEvent.group logged) gs) (LoggedEvent.group logged) gs (DelayedTrigger.source entry) you branch (LoggedEvent.event logged)) (Plane.planarYous (DelayedTrigger.source entry) (DelayedTrigger.controller entry) gs)
      -- `batchScoped` of one event the entry matched.
      batched entry logged = batchScoped (matched entry logged) (TriggeredAbility.condition (DelayedTrigger.ability entry))
      -- CR 603.2c's FIRST sentence on the CR 603.7 path, which is eventTriggers'
      -- `oncePerBatch` asked of a delayed entry: a batch-scoped condition names the
      -- whole Parun.Types.EventGroup as its trigger event, so the group is ONE
      -- occurrence however many of its members matched, where a per-occurrence
      -- condition's trigger event is each member and the whole match list stands.
      --
      -- Per GROUP and never per scan, `oncePerBatch`'s reason exactly: CR 704.3
      -- makes each state-based-action pass its own single event, and several
      -- groups can reach one CR 117.5 scan. Collapsing the scan would be the same
      -- bug in the other direction.
      --
      -- matchesTriggerGiven cannot do this itself: it sees one event at a time and
      -- so answers alike for both readings (`batchScoped` above states that
      -- contract), which is why every gatherer owes the predicate a consultation;
      -- see #2384.
      --
      -- One per `batchPartition` key within the group, eventTriggers' key's
      -- reason: CR 603.2c's second sentence inside the batch. The Raven's
      -- Warning's flyers hitting two players are two occurrences, which
      -- data/scenarios/event-trigger/cr-603-2c-the-ravens-warning-draws-once-per-player-its-flyers-hit.json
      -- proves on this road. Forth Eorlingas!'s "to one or more players" is
      -- one occurrence however many players its Knights hit, which
      -- Parun.LifeTriggerSpec's three-seat Forth Eorlingas! case proves.
      --
      -- A per-occurrence member keeps its place, keyed by its own position.
      occurrences entry =
        let key (index, logged)
              | batched entry logged = Right (partitionOf entry logged)
              | otherwise = Left (index :: Natural.Type.Natural)
         in Foldable.concatMap (fmap snd . ListUtils.nubOrdOn key . zip [0 ..] . NonEmpty.toList) (eventGroups (matching entry))
      memberSlots entry logged = Event.Binding.eventBindingsOver (battlefieldAt (LoggedEvent.group logged) gs) (Match.gameAfter (LoggedEvent.group logged) gs) gs Nothing Map.empty (DelayedTrigger.source entry) (DelayedTrigger.controller entry) (TriggeredAbility.condition (DelayedTrigger.ability entry)) (LoggedEvent.event logged)
      partitionOf entry = Event.Binding.batchPartition (TriggeredAbility.condition (DelayedTrigger.ability entry)) . memberSlots entry
      -- CR 603.2c's first sentence on this path, `oncePerBatch`'s join: a
      -- batch-scoped condition's trigger event is every matching member of the
      -- group that fired it, a per-occurrence one's its own event.
      members entry logged =
        let sameOccurrence other = LoggedEvent.group other == LoggedEvent.group logged && batched entry other && partitionOf entry other == partitionOf entry logged
         in case filter sameOccurrence (matching entry) of
              first : rest | batched entry logged -> first :| rest
              _ -> logged :| []
      eventSlots entry = Event.Binding.batchBindings . fmap (memberSlots entry) . members entry
      pend entry logged =
        PendingTrigger.MkPendingTrigger
          (TriggerSource.OfObject (DelayedTrigger.source entry))
          (DelayedTrigger.controller entry)
          (DelayedTrigger.ability entry)
          -- CR 603.2's event slots over CR 603.7c's captured environment, the way an
          -- object's trigger gets them in eventTriggers -- False Cure's "that
          -- player" is the seat that just gained, not one the arming spell named.
          -- Map.union is left-biased, so a name the arming environment happens to
          -- share is read as THIS firing's, which is what the printed word means.
          -- Except a step's beginning, which names only the seat the turn began
          -- with (Binding.eventBindingsOver) and happens to no player: under CR
          -- 805.4 that seat is a teammate of the one Nafs Asp hit or Elkin Lair
          -- exiled from, so what the arming environment named stands. Proved by
          -- data/scenarios/nafs-asp-under-shared-turns-costs-the-teammate-it-hit.json.
          -- Nothing for CR 400.7f's bearer arrival: this scan looks for events a
          -- delayed entry watches, not for a bearer's own departure, and the
          -- entry's captured environment (CR 603.7c) is where what it knows about
          -- its own object comes from. The empty arrival table beside it for the
          -- same reason -- this scan gathers no batch -- which is why CR 400.7e's
          -- new object is claimed by eventBindingSlotsSometimes and not by the
          -- floor wherever eventBindings reads that table.
          ( case LoggedEvent.event logged of
              GameEvent.StepBegan _ -> Map.union (DelayedTrigger.bindings entry) (eventSlots entry logged)
              _ -> Map.union (arrivalsIfRead (Match.spellTargetsMatching (DelayedTrigger.bindings entry) (Just (DelayedTrigger.choices entry)) (LoggedEvent.group logged) gs (DelayedTrigger.source entry) (DelayedTrigger.controller entry) (LoggedEvent.event logged)) (DelayedTrigger.delayed entry) (DelayedTrigger.ability entry) (eventSlots entry logged)) (DelayedTrigger.bindings entry)
          )
          -- CR 603.7a: what tells the ability this becomes apart from one its
          -- source simply has, once it is on the stack.
          (Just (DelayedTrigger.createdAt entry))
          -- CR 603.2's event, the same members the slots above were read off.
          (Just (members entry logged))
          (EventGroup.next (LoggedEvent.group logged))
          -- One entry is one instance, CR 603.7's ability created on its own.
          1
          -- CR 603.7 / 113.7a: its own text, frozen as it was created
          -- (Projection.delayedReadBy), never its source's as it fires.
          (DelayedTrigger.delayed entry)
          Nothing
   in (occurrences, pend)

-- CR 603.7: delayed abilities whose trigger event is among these events. An entry
-- that TRIGGERS is REMOVED from the store (CR 603.7b) unless it carries a stated
-- duration, which is that rule's own exception -- one of Expiry's sweeps ends
-- those instead. Expiry.firesOnce says which entries are one-shot: also those
-- whose duration ends as it is used, "the next ... this turn". The survivors
-- are returned so the caller can store them back. CR 603.7d-f: the controller
-- travels with the entry, so a delayed ability resolves under whoever controlled
-- the spell that created it even once that spell's source is gone.
--
-- delayedMatches matches its condition only against EVENTS, never live game state -- the
-- turn number `delayedArmed` reads is CR 603.7a's arming gate, which can only withhold a
-- match. So a stored entry whose condition is StateIs would never fire, and
-- without a stated duration would never leave the store. Not a live gap: no card
-- in this pool arms a delayed ability with a StateIs condition.
--
-- CR 603.4 is applied HERE rather than in gatherTriggers, because the surviving
-- store depends on it: "the ability triggers only if [the condition] is [true];
-- otherwise it does nothing", and CR 603.7b bounds how many times the ability
-- TRIGGERS, not how many occurrences of its event it watches. So an entry whose
-- intervening "if" is false at the occurrence has not triggered, nothing is spent
-- against 603.7b's one shot, and it stays armed for the next occurrence. No other
-- 603.7 subrule evicts an entry, so triggering and a stated duration remain its
-- only two exits -- but for a reflexive entry, which CR 603.12 checks once
-- (`spent` below).
delayedPending :: [LoggedEvent.LoggedEvent] -> GameState.GameState -> Game.Type.Game ([PendingTrigger.PendingTrigger], Seq.Seq DelayedTrigger.DelayedTrigger)
delayedPending grouped gs =
  let (occurrences, pend) = delayedMatches grouped gs
      -- Which entries CR 603.7b's second sentence actually ASKS, answered without
      -- asking: the CR 101.4c ordering below has to know before the first
      -- question is raised. The three gates are firedBy's own, read through this
      -- one predicate rather than restated -- a duration other than a one-shot
      -- one lifts the rule entirely, a isReflexive entry never reaches firedBy,
      -- and one candidate is no choice. Nor is a controller who has left asked:
      -- CR 800.4d never puts that ability on the stack.
      asks entry =
        not (isReflexive entry)
          && once entry
          && case eventGroups (occurrences entry) of
            block : _ -> not (Foldable.null (NonEmpty.tail block)) && Foldable.elem (DelayedTrigger.controller entry) (Game.stillPlaying gs)
            [] -> False
      -- CR 603.7b's exception, read through CR 603.2c. A stated duration lifts the
      -- one shot, and 603.2c then applies unmodified -- "it can trigger repeatedly
      -- if one event contains multiple occurrences" -- so every occurrence in the
      -- batch fires the entry once. Centaur Peacemaker's "each player gains 4 life"
      -- is that batch for False Cure, and Parun.EventTriggerSpec's three-seat board
      -- proves the count. What an OCCURRENCE is is `occurrences` above: three for
      -- False Cure's per-seat condition on that batch, one for Forth Eorlingas!'s
      -- batch condition on a combat damage step where two of its tokens connect.
      --
      -- For a one-shot entry, CR 603.7b's two sentences read as two steps over the
      -- GROUPED batch. The first sentence -- "the next time its trigger event
      -- occurs" -- commits the entry to the EARLIEST Parun.Types.EventGroup that
      -- holds an occurrence, so taking the first block stays right. The second
      -- then decides WITHIN that group: occurrences sharing one group are
      -- simultaneous (CR 608.2f), and "the controller of the delayed triggered
      -- ability chooses which event causes the ability to trigger". A batch of
      -- simultaneous occurrences is producible: Parun.Engine.Resolve's life arms
      -- share one EventGroup across the seats they name, which is what Synthetic
      -- Singular Cure reads in Parun.EventTriggerSpec.
      --
      -- That second sentence turns on "its trigger event occurs MORE THAN ONCE",
      -- so a batch-scoped condition reaches it only when one group holds two of
      -- `batchPartition`'s keys: `occurrences` has already left one event per
      -- key, so the block below is otherwise a singleton and the prompt is not
      -- raised. Asking would be a question the rule does not authorise.
      --
      -- Adjacency AND tag equality, which coincide by construction: `eventGroups`
      -- above is where that argument lives, and both scans read that one function
      -- rather than each cutting the log its own way.
      --
      -- One candidate is not a choice, so no prompt is raised -- which is every
      -- board but a PER-OCCURRENCE condition's batch. A batch-scoped one is never
      -- a choice, `occurrences` having left the block a singleton.
      firedBy entry
        | not (once entry) = pure (occurrences entry)
        | otherwise = case eventGroups (occurrences entry) of
            [] -> pure []
            block : _ ->
              let candidates = fmap LoggedEvent.event block
               in if not (asks entry)
                    then pure [NonEmpty.head block]
                    else do
                      let controller = DelayedTrigger.controller entry
                      -- Filtered rather than trusted: every candidate offered
                      -- already matched the entry's condition, and an answer off
                      -- the end falls back to the earliest.
                      answer <- Game.choose (Prompt.ChooseDelayedTriggerEvent (Decide.deciderFor controller gs) controller (DelayedTrigger.source entry) candidates)
                      pure [Replacement.at (NonEmpty.toList block) answer (NonEmpty.head block)]
      store = StoredEffects.delayedTriggers (GameState.stored gs)
      -- CR 603.2 plus CR 603.4: the event matched AND the intervening "if" held,
      -- which together are what "triggered" means. Per occurrence, since CR 603.4
      -- asks about the moment the event occurs. AFTER firedBy rather than inside
      -- it, so a one-shot entry still commits -- to the earliest
      -- group, and within it to the occurrence CR 603.7b's chooser named -- and
      -- then triggers or does not: this docstring's CR 603.4 paragraph has the
      -- entry survive an occurrence whose "if" was false, not skip past it to a
      -- later one in the same batch. Nor is the choice narrowed to the
      -- occurrences whose "if" holds: CR 603.7b gives the controller every event
      -- that OCCURRED, and CR 603.4 then answers for the one they picked.
      triggered entry
        | isReflexive entry = pure (Maybe.mapMaybe (asTriggered gs) (if delayedArmed gs entry then [reflexiveFiring entry] else []))
        | otherwise = fmap (Maybe.mapMaybe (asTriggered gs . pend entry)) (firedBy entry)
      -- Triggering spends the one shot only for a one-shot entry. A reflexive
      -- entry's is spent by the check itself: CR 603.12 has it "checked
      -- immediately after being created", so one whose "if" was false (CR 603.4)
      -- has no later occurrence to wait for. The scenario
      -- earthbender-ascension-triggers-nothing-at-its-third-quest-counter-and-once-at-its-fourth
      -- proves it.
      spent (entry, fired) = (checked entry || not (Foldable.null fired)) && once entry
      checked entry = isReflexive entry && delayedArmed gs entry
      once entry = Expiry.firesOnce gs (DelayedTrigger.source entry) (DelayedTrigger.expiry entry)
   in do
        -- One pass, because `triggered` can ASK: the prompt must be raised once
        -- per entry, and `spent` reads the answer rather than recomputing it.
        --
        -- CR 101.4: two entries with different controllers matched by one batch
        -- are choices made at the same time, so the active player is asked first
        -- and the nonactive players follow in turn order. CR 101.4b is what makes
        -- that order load-bearing rather than cosmetic -- the later chooser knows
        -- what the earlier one named. The seat is the ENTRY's controller (CR
        -- 603.7d-f), which travels with the entry, and not Decide.deciderFor's
        -- decider, whom a control-changing effect can make someone else.
        --
        -- Replacement.seatOf is the shared answer to "how far down APNAP order",
        -- including its fallback: a controller off the seating roster sorts last.
        -- A STABLE sort, so entries sharing a controller reach `ordering` in
        -- arming order, which is where CR 101.4c takes over.
        --
        -- CR 101.4c: within one controller's share, the order the questions are
        -- asked in is itself that player's choice, so it is asked as CR 603.3b's
        -- Prompt.OrderTriggers over the entries that will ask. Only where TWO or
        -- more of theirs ask -- one question has no order to pick, and the rules
        -- authorise no prompt then -- and only over those, an entry that raises
        -- no question having nothing to order. The rest follow in arming order;
        -- their position is unobservable, `asks` being false exactly where
        -- `triggered` cannot ask.
        --
        -- Per controller and not per phase, so that a player makes ALL of their
        -- choices before the next player makes any (CR 101.4, CR 101.4b).
        --
        -- The ASKING is all that is reordered. `outcomes` is reassembled in store
        -- order, because CR 101.4 governs neither of the two things it feeds: the
        -- pending list is CR 603.3b's to order, which Engine.orderPending does,
        -- and the surviving store's order is the arming order every later pass
        -- reads. Parun.EventTriggerSpec's "the store still holds it" is what pins
        -- that second half.
        let seated = List.sortOn (Replacement.seatOf (Game.apnapOrder gs) . DelayedTrigger.controller . snd) (zip [0 :: Int ..] (Foldable.toList store))
            controllers = ListUtils.nubOrd (fmap (DelayedTrigger.controller . snd) seated)
            -- CR 603.3b's entry, built from a STORE entry: the question is asked
            -- before the entry has fired, so the PendingTrigger that
            -- Parun.Engine.Engine.entryOf reads does not exist yet.
            entryOf entry = TriggerEntry.MkTriggerEntry (TriggerSource.OfObject (DelayedTrigger.source entry)) (DelayedTrigger.ability entry)
            ordering pid =
              let mine = filter ((pid ==) . DelayedTrigger.controller . snd) seated
                  asking = filter (asks . snd) mine
               in if Foldable.length asking < 2
                    then pure mine
                    else do
                      -- Filtered rather than trusted: Game.permute keeps the
                      -- offered order for an answer that is not a permutation.
                      answer <- Game.choose (Prompt.OrderTriggers (Decide.deciderFor pid gs) pid (fmap (entryOf . snd) asking))
                      pure (Game.permute asking answer <> filter (not . asks . snd) mine)
            asked (index, entry) = fmap (\fired -> (index, (entry, fired))) (triggered entry)
        answered <- fmap Foldable.concat (traverse (ordering >=> traverse asked) controllers)
        let outcomes = Seq.fromList (fmap snd (List.sortOn fst answered))
        pure (Foldable.concatMap snd outcomes, fmap fst (Seq.filter (\outcome -> not (spent outcome || hasLapsed (fst outcome))) outcomes))

-- CR 603.4: the ability doesn't trigger at all when its intervening "if" is false
-- as the trigger event occurs. Decided at the gather rather than at placement,
-- because "doesn't trigger" must be indistinguishable from "no ability existed",
-- including to the CR 117.5 settle loop's re-run flag -- but READ off the board
-- the event left (`boardWhenTriggered`), not the one the gather sees: a later
-- instruction of the same resolution (CR 608.2c), and each state-based action
-- check CR 704.3 holds placement back for, can change the answer.
-- data/scenarios/trigger's Moonlit Scavengers and Slaughterhouse Bouncer
-- scenarios prove it.
--
-- A SOURCELESS pending trigger (inherentTriggers) is asked too: CR 702.179d's
-- "if your speed is less than 4" and CR 729.1's "if that player has one or more
-- rad counters" are intervening clauses like any printed one.
--
-- CR 608.2h supplies the view rather than fullView, which for a look-back trigger
-- is the difference between reading the clause and reading nothing: CR 603.10a
-- makes the source the permanent as it was immediately before the event, whose id
-- CR 400.7 has since deleted -- and fullView describes a deleted id as an object
-- with no characteristics, quietly answering False to every clause. Stack's CR
-- 608.2a re-check reads the same way, and the two must agree or a trigger would be
-- placed and then removed for disagreeing with itself.
--
-- The trigger's own bindings ride in as the context's slots, BOTH halves, which
-- is what lets CR 702.100a's "if THAT CREATURE's power is greater" read the
-- entrant through Quantity.AgainstSlot rather than the bearer, and CR 603.2's
-- "if THAT PLAYER has seven or more cards in hand" read the seat the event
-- stamped rather than the source's controller (Ebony Owl Netsuke): an
-- intervening "if" may be about the event and not only about the source. Stack's
-- re-check reads the same slots off the placed ability, for the reason the view
-- above must match.
--
-- Which is why the view is the UNSCOPED viewWithLastKnownAnywhere: CR 608.2h is
-- owed to every object the clause reads, and a slot naming an object that has
-- since left would otherwise be described as one with no characteristics.
--
-- Nothing OBSERVES that at this end of the rule, and scoping the view back to the
-- source here leaves the suite green: every ability whose "if" reads an OBJECT
-- slot (evolve, Breathless Knight) has its entrant on the battlefield by
-- construction while its own entry is being gathered, and a PLAYER slot needs no
-- view at all. So this is a fence keeping the two checks reading alike, not a
-- proved behaviour -- the proved one is Stack's re-check.
interveningHolds :: GameState.GameState -> PendingTrigger.PendingTrigger -> Bool
interveningHolds live pending =
  let (gs, oid, context) = triggerFrame live pending
   in dealtAmount pending && case TriggeredAbility.intervening (PendingTrigger.ability pending) of
        Nothing -> True
        Just cond -> Condition.holds (Projection.viewWithLastKnownAnywhere gs) context gs oid cond

-- CR 603.2: the pending trigger as it triggered -- Nothing where CR 603.4's
-- check refuses it, and otherwise carrying each TriggeredAbility.fixed amount
-- read now, off the board and frame interveningHolds reads, rather than as it
-- resolves (Imminent Doom's ruling: "the number of counters it had on it as
-- the ability triggered"). An amount that cannot be evaluated binds nothing,
-- Resolve's BindAmount posture, a negative one (CR 107.1b) among them.
-- data/scenarios/imminent-doom-deals-the-doom-counters-it-had-as-it-triggered.json
-- proves it.
--
-- A look-back ability (CR 603.10a) reads them off the board before its event
-- where its bearer is on that board (Match.bearerBoard): Kodama of the Center
-- Tree's ruling counts the dying Kodama among the Spirits its soulshift X
-- names. data/scenarios/kodama-of-the-center-tree-soulshifts-counting-itself.json
-- proves it.
asTriggered :: GameState.GameState -> PendingTrigger.PendingTrigger -> Maybe PendingTrigger.PendingTrigger
asTriggered live pending
  | interveningHolds live pending =
      let (after, oid, context) = triggerFrame live pending
          condition = TriggeredAbility.condition (PendingTrigger.ability pending)
          gs = Maybe.fromMaybe after $ do
            fired <- PendingTrigger.firedBy pending
            Monad.guard (looksBack condition)
            Match.bearerBoard live oid (LoggedEvent.group (NonEmpty.head fired)) True
          fix bindings (BindAmount.MkBindAmount quantity slot) =
            maybe bindings (\n -> Map.insert slot (Binding.toSignedAmount n) bindings) (Quantity.evaluate (Projection.viewWithLastKnownAnywhere gs) context gs oid quantity)
       in Just pending {PendingTrigger.bindings = Foldable.foldl' fix (PendingTrigger.bindings pending) (TriggeredAbility.fixed (PendingTrigger.ability pending))}
  | otherwise = Nothing

-- The board, subject and frame both CR 603.4's check and `asTriggered` read a
-- pending trigger against.
triggerFrame :: GameState.GameState -> PendingTrigger.PendingTrigger -> (GameState.GameState, ObjectId.ObjectId, Filter.Context)
triggerFrame live pending =
  let gs = boardWhenTriggered live pending
      -- An inherent ability has no source, so an id naming no object stands in
      -- for one, as the ability object itself does at Stack's re-check: either
      -- way the subject has no characteristics, and the clause reads a player.
      oid = case PendingTrigger.source pending of
        TriggerSource.OfObject bearer -> bearer
        TriggerSource.Sourceless -> Bookkeeping.nextObjectId (GameState.bookkeeping gs)
      -- CR 113.7a: the source slot Engine.placeBorne stamps, framed here too, so
      -- Hawkeye, Avenging Archer's "if Hawkeye dealt damage to it" reads a
      -- source that died beside the creature off its last known information at
      -- both checks.
      bindings = case PendingTrigger.source pending of
        TriggerSource.OfObject bearer -> Binding.setTriggerSource bearer (PendingTrigger.bindings pending)
        TriggerSource.Sourceless -> PendingTrigger.bindings pending
   in ( gs,
        oid,
        -- The SOURCE's frame, slots beside it: Ray of Frost's "if enchanted
        -- creature is red" asks the source's CR 303.4b host and Tablet of the
        -- Guilds' "the chosen colors" its CR 607.2d choices. Stack's CR 608.2a
        -- re-check builds the same record so the two checks cannot disagree.
        -- Its recallsDeparted is a regression fence here: no card's clause asks
        -- what a player its trigger event finds already gone controls or holds.
        (Slots.framedByRetargets gs bindings (Projection.framedByBindings gs bindings (Projection.sourceContextFor (TriggeredAbility.name (PendingTrigger.ability pending)) gs (Just (PendingTrigger.controller pending)) oid))) {Filter.boundAmounts = Condition.interveningAmounts bindings (TriggeredAbility.condition (PendingTrigger.ability pending)) oid gs, Filter.recallsDeparted = True}
      )

-- CR 603.2 / 120.1: a damage trigger's amount ("deals 4 or more damage",
-- "deals exactly 1 damage") is part of its trigger event, read off the event's
-- `thatMuch`, which batchBindings has summed over a CR 603.2c batch. Decided
-- beside the CR 603.4 check because the amount can only be read once the batch
-- is joined, and `interveningHolds` is the one gate every gatherer runs after
-- that; it is no intervening "if", so Stack's CR 608.2a re-check does not
-- repeat it.
-- data/scenarios/spinneret-and-spiderling-exiles-for-4-damage-not-3-and-grows-attacking-with-two-spiders.json
-- proves it, and
-- data/scenarios/innocent-bystander-investigates-for-3-damage-not-2-and-sums-two-blockers.json
-- the recipient's floor. An exact amount is each recipient's own (CR 603.2c):
-- data/scenarios/ghyrson-starn-answers-each-recipient-goblin-chainwhirler-deals-1.json.
-- Matoc, Lavamancer's is asked once of all of them (`perRecipient`). It prints
-- an "if", but one about damage already dealt, which CR 608.2a's re-check
-- would answer alike:
-- data/scenarios/matoc-lavamancer-exiles-once-for-each-source-dealing-exactly-2.json.
dealtAmount :: PendingTrigger.PendingTrigger -> Bool
dealtAmount pending =
  admitsAmount
    (Maybe.fromMaybe 0 (Binding.amountOf Binding.eventAmount (PendingTrigger.bindings pending)))
    (dealtToEach (foldMap (fmap LoggedEvent.event . NonEmpty.toList) (PendingTrigger.firedBy pending)))
    (TriggeredAbility.condition (PendingTrigger.ability pending))

-- The damage one source's simultaneous events dealt each recipient, one event
-- each: Replacement.oneEventPerRecipient has joined what landed on one, as
-- data/scenarios/matoc-lavamancer-counts-the-1-damage-redirected-to-a-creature-dealt-1.json
-- shows.
dealtToEach :: [GameEvent.GameEvent] -> [Natural.Type.Natural]
dealtToEach events = do
  GameEvent.DamageDealt ev <- events
  pure (DamageEvent.amount ev)

-- Whether a condition's trigger event may deal this much damage, given also
-- what it dealt each recipient: an AnyOf's where any disjunct's may, since an
-- amount binds only the disjunct printing it.
admitsAmount :: Natural.Type.Natural -> [Natural.Type.Natural] -> TriggerCondition.TriggerCondition -> Bool
admitsAmount dealt each cond = case cond of
  TriggerCondition.DealsDamage watched ->
    let admits n = Filter.compares (DamageTrigger.comparison watched) (toInteger n) (toInteger (DamageTrigger.amount watched))
     in if DamageTrigger.perRecipient watched then Foldable.any admits each else admits dealt
  TriggerCondition.IsDealtDamage watched -> dealt >= PermanentIsDealtDamage.atLeast watched
  TriggerCondition.CausedBy narrowed -> admitsAmount dealt each (CausedBy.condition narrowed)
  TriggerCondition.AnyOf conditions -> Foldable.any (admitsAmount dealt each) conditions
  _ -> True

-- CR 603.4's "when the trigger event occurs": the board `fileBoards` filed
-- under the event's group (`gameAfter`). An ability no event fired (a reflexive
-- one) is answered by `live`.
boardWhenTriggered :: GameState.GameState -> PendingTrigger.PendingTrigger -> GameState.GameState
boardWhenTriggered live pending = case PendingTrigger.firedBy pending of
  Just fired -> Match.gameAfter (LoggedEvent.group (NonEmpty.head fired)) live
  Nothing -> live

-- CR 801.16: the players a triggered ability's placement names as in a loop
-- beside its controller -- the controllers of the continuous effects it
-- needed to trigger. The candidates are the effects applying to its source or
-- to an object its event bound (Projection.effectSourcesOn): frank's Life and
-- Limb making each Saproling a land for alice's Sporemound, frank's
-- Necrosynthesis granting alice's Sporemound the ability itself.
--
-- A source is needed when it belongs to some MINIMAL set of candidates that
-- is enough for the trigger to fire on its own (`firesWithout` the rest).
-- Each of two Life and Limbs is such a set, so both are needed although
-- removing either alone changes nothing; frank's Thelonite Hermit, which only
-- makes each Saproling bigger, is in none. Parun.RangeOfInfluenceSpec's
-- six-seat CR 801.16 loop proves all four boards.
--
-- An effect sourced by the trigger's source or by a bound object is named
-- without the question, and never removed: removing it would remove an object
-- of the event itself.
loopShapers :: PendingTrigger.PendingTrigger -> GameState.GameState -> [PlayerId.PlayerId]
loopShapers pending gs =
  let bearer = case PendingTrigger.source pending of
        TriggerSource.OfObject oid -> [oid]
        TriggerSource.Sourceless -> []
      subjects = bearer <> Foldable.concatMap Set.toList (Map.elems (Binding.slotObjects (PendingTrigger.bindings pending)))
      (direct, open) = List.partition (\x -> Foldable.elem x subjects) (Projection.effectSourcesOn subjects gs)
      named src = case Projection.controllerWithLastKnown src gs of
        Just pid | pid /= PendingTrigger.controller pending -> Just pid
        _ -> Nothing
   in ListUtils.nubOrd (Maybe.mapMaybe named (direct <> Set.toList (neededAmong (Set.fromList open) pending gs)))

-- The union of the minimal subsets of `open` enough for the trigger to fire
-- with every other member of `open` gone, walked smallest first so that a
-- superset of one already found is skipped. None when it fires with all of
-- `open` gone. A board with more candidates than `neededLimit` names them all
-- rather than walk every subset -- never short of the rule, at worst over it.
-- That bound is a regression fence: no spec board reaches it.
neededAmong :: Set.Set ObjectId.ObjectId -> PendingTrigger.PendingTrigger -> GameState.GameState -> Set.Set ObjectId.ObjectId
neededAmong open pending gs
  | firesWithout open pending gs = Set.empty
  | Set.size open > neededLimit = open
  | otherwise =
      let members = Set.toList open
          subsetsOf k xs = case (k :: Int, xs) of
            (0, _) -> [Set.empty]
            (_, []) -> []
            (_, x : rest) -> fmap (Set.insert x) (subsetsOf (k - 1) rest) <> subsetsOf k rest
          step found k =
            found
              <> filter
                (\set -> not (Foldable.any (\y -> Set.isSubsetOf y set) found) && firesWithout (Set.difference open set) pending gs)
                (subsetsOf k members)
       in Set.unions (Foldable.foldl' step [] [1 .. Foldable.length members])

-- `neededAmong`'s bound on the candidates it walks every subset of.
neededLimit :: Int
neededLimit = 8

-- Would this pending trigger still have fired with the continuous effects of
-- every source in `gone` removed -- each off the battlefield and out of the
-- command zone, and every stored effect one of them is the source of dropped?
-- The trigger's own event is scanned again (`eventTriggers`) against that
-- board, with the event's snapshot re-read there (`resnapshot`), and must
-- yield the same ability of the same source under the same controller, its CR
-- 603.4 "if" still holding.
--
-- Answers False -- the effects count -- wherever the question cannot be put: a
-- delayed, reflexive or state trigger, which has no event scan to repeat, and
-- a snapshot `resnapshot` cannot re-read.
--
-- The re-scan reads the live board, not the event's CR 603.10 sample, which
-- holds projections and so cannot be re-projected without `gone`. The two
-- differ only where a CR 704 action between the event and the scan changed a
-- subject the match reads off the sample (Event.Binding.postEventView): an
-- entrant or a combat damager. That matters only for a trigger inside a CR
-- 801.16 loop, which no combat-damage trigger is (CR 508.1 attacks are
-- declared, not mandatory actions); an enters loop reaches it only if a
-- state-based action re-shapes each iteration's entrant, and
-- Parun.RangeOfInfluenceSpec's loops enter permanents none touches.
--
-- The CR 603.4 check is a regression fence rather than a proved behaviour:
-- dropping it leaves Parun.RangeOfInfluenceSpec green, no ability in its loop
-- having an "if".
firesWithout :: Set.Set ObjectId.ObjectId -> PendingTrigger.PendingTrigger -> GameState.GameState -> Bool
firesWithout gone pending gs =
  case (PendingTrigger.firedBy pending, PendingTrigger.createdAt pending, PendingTrigger.source pending) of
    (Just (logged :| _), Nothing, TriggerSource.OfObject _) ->
      let without =
            gs
              { GameState.battlefield = Set.difference (GameState.battlefield gs) gone,
                GameState.command = Set.difference (GameState.command gs) gone,
                GameState.stored = (GameState.stored gs) {StoredEffects.continuousEffects = filter (\e -> Set.notMember (ContinuousEffect.source e) gone) (StoredEffects.continuousEffects (GameState.stored gs))},
                GameState.snapshots =
                  (GameState.snapshots gs)
                    { Snapshots.boardAfterEvent = Map.empty,
                      Snapshots.boardBeforeEvent = Map.empty,
                      Snapshots.battlefieldWhenTriggered = Map.empty
                    }
              }
          same p =
            PendingTrigger.source p == PendingTrigger.source pending
              && PendingTrigger.controller p == PendingTrigger.controller pending
              && PendingTrigger.ability p == PendingTrigger.ability pending
              && interveningHolds without p
       in case resnapshot gs without (LoggedEvent.event logged) of
            Nothing -> False
            Just event' -> Foldable.any same (eventTriggers [LoggedEvent.MkLoggedEvent (Bookkeeping.nextEventGroup (GameState.bookkeeping gs)) event'] without)
    _ -> False

-- CR 603.2: the abilities `event` would trigger were it to leave the game as
-- `gs`, each by its source, controller and text, CR 603.4's "if" holding. A
-- question: nothing is recorded.
triggersOn :: GameEvent.GameEvent -> GameState.GameState -> [(TriggerSource.TriggerSource, PlayerId.PlayerId, TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))]
triggersOn event gs =
  let logged = LoggedEvent.MkLoggedEvent {LoggedEvent.group = Bookkeeping.nextEventGroup (GameState.bookkeeping gs), LoggedEvent.event = event}
      after = Game.overTurn (\registers -> registers {TurnRegisters.events = TurnRegisters.events registers |> logged}) gs
   in fmap (\pending -> (PendingTrigger.source pending, PendingTrigger.controller pending, PendingTrigger.ability pending)) (filter (interveningHolds after) (eventTriggers [logged] after))

-- An event as it would have been recorded on the board `without`: each
-- characteristics snapshot is re-read there, off the object it describes --
-- for a move, the incarnation that LEFT (Parun.Types.Moved) and, for its
-- `arrived`, the one that arrived. The snapshot is
-- kept where that object is gone, as a moved one usually is, or reads the same
-- on both boards; it is replaced where the object still reads as the snapshot
-- on `gs`; and one that has changed since the event and that `without` reads
-- differently cannot be re-read, and answers Nothing.
--
-- Giving up is observed (Parun.RangeOfInfluenceSpec's Thelonite Hermit board,
-- a token minted where it stands, reddens when the re-read answers Nothing);
-- WHICH snapshot the re-read hands on is not, since a CR 603.6a entry is
-- matched against the board rather than the snapshot, and keeping the old one
-- leaves that spec green.
--
-- A TOTAL case, participants' reason: a new event carrying a snapshot must be
-- read here rather than silently kept.
resnapshot :: GameState.GameState -> GameState.GameState -> GameEvent.GameEvent -> Maybe GameEvent.GameEvent
resnapshot gs without event =
  let reread = rereadBy Projection.project
      -- A reveal's or a look's snapshot is what it showed (Event.revealedOn,
      -- Event.look), so it is re-read the same way. A fence rather than a
      -- proof: reading Projection.project here instead reddens nothing in the
      -- suite.
      rereadBy :: (Eq a) => (ObjectId.ObjectId -> GameState.GameState -> a) -> ObjectId.ObjectId -> a -> Maybe a
      rereadBy view oid pc =
        let before = view oid gs
            after = view oid without
         in if not (Map.member oid (GameState.objects gs)) || before == after
              then Just pc
              else if before == pc then Just after else Nothing
      -- CR 611.3a: a snapshot that carries its "as long as" clauses' answers is
      -- re-read with them, since `without` can flip a clause while leaving the
      -- characteristics, which hold each granted ability unasked, the same.
      sampled oid g =
        let pc = Projection.project oid g
         in (pc, Projection.lapsedGrantsOf (Projection.fullView g) pc oid g)
      resample oid pc lapsed = rereadBy sampled oid (pc, lapsed)
      resampleObject snapshot =
        fmap
          (\(pc, lapsed) -> snapshot {ObjectSnapshot.characteristics = pc, ObjectSnapshot.lapsedGrants = lapsed})
          (resample (ObjectSnapshot.object snapshot) (ObjectSnapshot.characteristics snapshot) (ObjectSnapshot.lapsedGrants snapshot))
      rereadBallot ballot = case Ballot.choice ballot of
        BallotChoice.ForObject snapshot -> fmap (\resampled -> ballot {Ballot.choice = BallotChoice.ForObject resampled}) (resampleObject snapshot)
        BallotChoice.ForWord _ -> Just ballot
        BallotChoice.ForPlayer _ -> Just ballot
   in case event of
        GameEvent.Moved m -> do
          pc <- reread (ZoneChange.departed (Moved.change m)) (Moved.characteristics m)
          arrived <- traverse resampleObject (Moved.arrived m)
          Just (GameEvent.Moved m {Moved.characteristics = pc, Moved.arrived = arrived})
        GameEvent.SpellCast c -> do
          (pc, lapsed) <- resample (SpellWasCast.spell c) (SpellWasCast.characteristics c) (SpellWasCast.lapsedGrants c)
          targets <- traverse resampleObject (SpellWasCast.targets c)
          Just (GameEvent.SpellCast c {SpellWasCast.characteristics = pc, SpellWasCast.lapsedGrants = lapsed, SpellWasCast.targets = targets})
        GameEvent.Revealed r -> fmap (\pc -> GameEvent.Revealed r {Revealed.characteristics = pc}) (rereadBy Projection.projectShown (Revealed.card r) (Revealed.characteristics r))
        GameEvent.Looked l -> fmap (\pc -> GameEvent.Looked l {Looked.characteristics = pc}) (rereadBy Projection.projectShown (Looked.card l) (Looked.characteristics l))
        GameEvent.Voted v -> fmap (\b -> GameEvent.Voted v {Voted.ballot = b}) (rereadBallot (Voted.ballot v))
        GameEvent.VoteFinished v -> fmap (\bs -> GameEvent.VoteFinished v {VoteFinished.ballots = bs}) (traverse rereadBallot (VoteFinished.ballots v))
        GameEvent.KeptDrawUnrevealed {} -> Just event
        GameEvent.ChoseSecretly {} -> Just event
        GameEvent.Announced {} -> Just event
        GameEvent.ChoiceRevealed {} -> Just event
        GameEvent.Transformed t -> fmap (\(pc, lapsed) -> GameEvent.Transformed t {Transformed.characteristics = pc, Transformed.lapsedGrants = lapsed}) (resample (Transformed.object t) (Transformed.characteristics t) (Transformed.lapsedGrants t))
        GameEvent.CardArrived {} -> Just event
        GameEvent.SpellCopied {} -> Just event
        GameEvent.AbilityPutOntoStack {} -> Just event
        GameEvent.DamageDealt {} -> Just event
        GameEvent.DamagePrevented {} -> Just event
        GameEvent.Regenerated {} -> Just event
        GameEvent.StepBegan {} -> Just event
        GameEvent.BecameMonarch {} -> Just event
        GameEvent.TookInitiative {} -> Just event
        GameEvent.MulliganDeclared {} -> Just event
        GameEvent.PickedToChooseStarter {} -> Just event
        GameEvent.StartingPlayerDetermined {} -> Just event
        GameEvent.Discarded {} -> Just event
        GameEvent.Milled {} -> Just event
        GameEvent.Drew {} -> Just event
        GameEvent.AttackerDeclared d -> fmap (\resampled -> GameEvent.AttackerDeclared d {AttackerDeclared.snapshot = resampled}) (resampleObject (AttackerDeclared.snapshot d))
        GameEvent.BecameAttacked {} -> Just event
        GameEvent.AttackersDeclared {} -> Just event
        -- Kept, snapshots and all, as CountersPut is: no trigger's match reads
        -- them, only Count.blockPartnersThisTurn's look-back, so a partner
        -- changed since the block gives no reason to give up.
        GameEvent.BecameBlocking {} -> Just event
        GameEvent.AttackerBlocked {} -> Just event
        GameEvent.AttackerUnblocked {} -> Just event
        GameEvent.BlocksDeclared {} -> Just event
        GameEvent.SpellCountered {} -> Just event
        GameEvent.AbilityCountered {} -> Just event
        GameEvent.LifeLost {} -> Just event
        GameEvent.LifeGained {} -> Just event
        GameEvent.AbilityActivated {} -> Just event
        -- Kept, snapshot and all: no trigger's match reads it (Match's
        -- CounterMotion.Put arm asks the board), only Count.snapshotView's
        -- look-back, and a later placement in the same batch changes the
        -- object, which a re-read would answer Nothing for.
        GameEvent.CountersPut {} -> Just event
        GameEvent.CountersRemoved {} -> Just event
        GameEvent.PlayerCountersPut {} -> Just event
        GameEvent.PlayerCountersRemoved {} -> Just event
        GameEvent.HalfUnlocked {} -> Just event
        GameEvent.TurnedFaceUp {} -> Just event
        -- An explore's reveal, re-read as GameEvent.Revealed's is.
        GameEvent.PermanentActed a -> case PermanentActed.revealed a of
          Nothing -> Just event
          Just r -> fmap (\pc -> GameEvent.PermanentActed a {PermanentActed.revealed = Just r {Revealed.characteristics = pc}}) (rereadBy Projection.projectShown (Revealed.card r) (Revealed.characteristics r))
        GameEvent.BecameDesignated {} -> Just event
        GameEvent.Mentored {} -> Just event
        GameEvent.Exploited {} -> Just event
        GameEvent.BecameCrewed {} -> Just event
        GameEvent.Convoked {} -> Just event
        GameEvent.Crewed {} -> Just event
        GameEvent.Saddled {} -> Just event
        GameEvent.Enlisted {} -> Just event
        GameEvent.PermanentSacrificed {} -> Just event
        GameEvent.AbilityTriggered {} -> Just event
        GameEvent.ControlChanged {} -> Just event
        GameEvent.VentureMarkerEntered {} -> Just event
        GameEvent.BecameTarget {} -> Just event
        GameEvent.BecameAttached {} -> Just event
        GameEvent.BecameUnattached {} -> Just event
        GameEvent.LeftTheGame {} -> Just event
        GameEvent.ArrivedUnseen {} -> Just event
        GameEvent.PlayerActed {} -> Just event
        GameEvent.CountedAct {} -> Just event
        GameEvent.LandPlayed {} -> Just event
        GameEvent.LostTheGame {} -> Just event
        GameEvent.ManifestedDread {} -> Just event
        GameEvent.FacedDilemma {} -> Just event
        GameEvent.CommittedCrime {} -> Just event
        GameEvent.Expended {} -> Just event
        GameEvent.DieResultSettled {} -> Just event
        GameEvent.RolledToVisit {} -> Just event
        GameEvent.PlanarDieRolled {} -> Just event
        GameEvent.TurnedUpOffDeck {} -> Just event
        GameEvent.ChaosEnsued {} -> Just event
        GameEvent.DaytimeChanged {} -> Just event
        GameEvent.GameBegan -> Just event
        GameEvent.ClassLevelSet {} -> Just event
        GameEvent.Plotted {} -> Just event
        GameEvent.BecameTapped {} -> Just event
        GameEvent.BecameUntapped {} -> Just event
        -- Kept, snapshot and all, CountersPut's reason: no trigger's match reads
        -- the snapshot, only Count.tappedForManaThisTurn's look-back and
        -- EventShape.TappedToPay's.
        GameEvent.TappedForMana {} -> Just event
        GameEvent.TappedToPay {} -> Just event
        GameEvent.ManaAdded {} -> Just event
        GameEvent.ManaAbilityResolved {} -> Just event
        GameEvent.CoinFlipped {} -> Just event
        GameEvent.StickerPut {} -> Just event
        GameEvent.ActivatedAbilityResolved {} -> Just event
        GameEvent.TriggeredAbilityResolved {} -> Just event
        GameEvent.TriggeredAbilityFinished _ -> Just event
