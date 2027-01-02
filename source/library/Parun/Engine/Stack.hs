{-# LANGUAGE Safe #-}

module Parun.Engine.Stack where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.AbilityZone as AbilityZone
import qualified Parun.Engine.AttachRestriction as AttachRestriction
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.CardAdvantage as CardAdvantage
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Carry as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Delayed as Event
import qualified Parun.Engine.Event.Entry as Event
import qualified Parun.Engine.Event.Leave as Event
import qualified Parun.Engine.Event.Merge as Event
import qualified Parun.Engine.Event.Outside as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.LoopTally as LoopTally
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Resolve as Resolve
import qualified Parun.Engine.Resolve.Common as Resolve
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Restart as Restart
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CarryOver as CarryOver
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.ControlDuration as ControlDuration
import qualified Parun.Types.DelayedKind as DelayedKind
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.InherentTriggerSource as InherentTriggerSource
import qualified Parun.Types.InterveningCheck as InterveningCheck
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerControl as PlayerControl
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Relocation as Relocation
import qualified Parun.Types.ResolutionMoment as ResolutionMoment
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Runner as Runner
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnWindow as TurnWindow
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

resolveTopWith :: Game.Type.Game Result.Result -> Game.Type.Game ()
resolveTopWith runSubgame = do
  -- The object to resolve is put on top first, where all below looks for it.
  State.modify' (\gs -> gs {GameState.turn = (GameState.turn gs) {TurnRegisters.stack = PlayerEffect.resolutionOrder gs}})
  State.gets (TurnRegisters.stack . GameState.turn) >>= resolveIfTop runSubgame . take 1

-- resolveTopWith while the object it began with, if any, is still on top: one
-- that left with its owner (CR 800.4a) as it began to resolve leaves the next
-- object waiting (CR 117.4).
resolveIfTop :: Game.Type.Game Result.Result -> [ObjectId.ObjectId] -> Game.Type.Game ()
resolveIfTop runSubgame began = Restart.from $ do
  top <- State.gets (take 1 . TurnRegisters.stack . GameState.turn)
  Monad.when (top == began) (resolveNow runSubgame top)

resolveNow :: Game.Type.Game Result.Result -> [ObjectId.ObjectId] -> Game.Type.Game ()
resolveNow runSubgame top = do
  Foldable.for_ (take 1 top) (State.modify' . beginResolutionControl)
  -- CR 104.4b: what this resolution leads to is one link past it.
  Foldable.for_ (take 1 top) (State.modify' . Game.overBookkeeping . LoopTally.resolving)
  -- CR 807.5b: what the resolution does, the resolving object caused.
  Game.byStackObject (markedResolution (runnerAmid top runSubgame) (take 1 top))
  State.modify' (endResolutionControl Map.empty)
  -- CR 400.11: what a search held out there for a later clause and no clause
  -- brought in stays out there.
  State.modify' Event.discardOutsideFinds

-- CR 608.1: the top object resolved, between the log's two marks.
markedResolution :: Runner.Runner -> [ObjectId.ObjectId] -> Game.Type.Game ()
markedResolution runSubgame top = do
  before <- State.get
  let marked = top >>= \oid -> Maybe.maybeToList (Resolve.resolutionOf oid before)
      note moment = Foldable.for_ marked (Resolve.noteResolving moment)
  note ResolutionMoment.Begins
  resolveOneWith runSubgame
  -- CR 728.1: a game restarted meanwhile never saw it begin.
  same <- State.gets (sameGame before)
  Monad.when same $ do
    Foldable.for_ marked (CardAdvantage.noteResolved before)
    note ResolutionMoment.Ends

sameGame :: GameState.GameState -> GameState.GameState -> Bool
sameGame before after = MatchScope.gameNumber (GameState.match before) == MatchScope.gameNumber (GameState.match after)

-- What the resolution of the first of `under` reaches from here, the rest of
-- them resolving beneath it.
runnerAmid :: [ObjectId.ObjectId] -> Game.Type.Game Result.Result -> Runner.Runner
runnerAmid under runSubgame = Runner.MkRunner {Runner.subgame = runSubgame, Runner.resolveSpell = resolveAmid under runSubgame}

-- CR 608.1 out of turn: this spell resolves whole within the instruction of the
-- first of `under`, with no priority, state-based action or trigger between
-- (nah-yeah-resolves-a-spell-beneath-others-before-they-do).
--
-- It is put on top, where all of a resolution looks for it, and runs on an empty
-- Scratch, as one from a priority window does, so nothing it does is an effect of
-- what is resolving around it. That one's Scratch, its place on top and the
-- control it gave (CR 724.2) come back after. No test observes those three, nothing
-- printed doing more after it has another spell resolve.
--
-- Implementation-defined: a spell already resolving doesn't resolve again.
resolveAmid :: [ObjectId.ObjectId] -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> Game.Type.Game ()
resolveAmid under runSubgame oid = do
  before <- State.get
  let onTop ids gs = Foldable.foldr (\x g -> let g1 = Game.removeFromZones x g in g1 {GameState.turn = (GameState.turn g1) {TurnRegisters.stack = x : TurnRegisters.stack (GameState.turn g1)}}) gs ids
      scratched scratch gs = gs {GameState.scratch = scratch}
  Monad.when (Game.isSpell oid before && Foldable.notElem oid under) $ do
    State.modify' (beginResolutionControl oid . scratched Game.blankScratch . onTop [oid])
    markedResolution (runnerAmid (oid : under) runSubgame) [oid]
    same <- State.gets (sameGame before)
    Monad.when same . State.modify' $ \gs ->
      endResolutionControl (GameState.control before) (scratched (GameState.scratch before) (onTop (filter (\x -> Foldable.elem x (Game.allStacks gs)) (take 1 under)) gs))

-- CR 724.2: the rows waiting on `oid` take hold as it begins to resolve, in
-- place, so CR 724.1a's creation order is kept.
beginResolutionControl :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
beginResolutionControl oid gs =
  let wake row
        | PlayerControl.duration row == ControlDuration.WhileResolving oid = row {PlayerControl.duration = ControlDuration.UntilResolutionEnds}
        | otherwise = row
   in gs {GameState.control = fmap (fmap wake) (GameState.control gs)}

-- CR 724.2's lapse: every UntilResolutionEnds row but those `standing`, which
-- belong to a resolution this one ran within (resolveAmid).
--
-- The CR 724.1 row UNDER it survives (CR 724.1a;
-- data/scenarios/game/cr-724-1a-gameplay-word-of-command-over-a-mindslaver-hands-bob-back-to-alice.json).
-- CR 724.1's own expiry stays Parun.Engine.Engine.beginTurnOf's.
--
-- A WhileResolving row outlives the resolution only while its spell is still on
-- the stack: one countered or otherwise gone (CR 400.7) will never resolve.
endResolutionControl :: Map.Map PlayerId.PlayerId (NonEmpty.NonEmpty PlayerControl.PlayerControl) -> GameState.GameState -> GameState.GameState
endResolutionControl standing gs = gs {GameState.control = Map.mapMaybeWithKey (\pid -> outlivesResolution (foldMap Foldable.toList (Map.lookup pid standing)) (Game.allStacks gs)) (GameState.control gs)}

-- Nothing where no row is left: a player under no control has no key.
outlivesResolution :: [PlayerControl.PlayerControl] -> [ObjectId.ObjectId] -> NonEmpty.NonEmpty PlayerControl.PlayerControl -> Maybe (NonEmpty.NonEmpty PlayerControl.PlayerControl)
outlivesResolution standing stack =
  let survives row = case PlayerControl.duration row of
        ControlDuration.UntilTurnEnds -> True
        ControlDuration.UntilCombatEnds -> True
        ControlDuration.UntilResolutionEnds -> Foldable.elem row standing
        ControlDuration.WhileResolving oid -> Foldable.elem oid stack
        -- Lifted by the search that installed it, which ends inside the
        -- resolution; none is left here to keep.
        ControlDuration.WhileSearching -> False
   in NonEmpty.nonEmpty . NonEmpty.filter survives

-- CR 608.2, 608.3. A spell or an ability may create a subgame (CR 730.1a), so
-- the injected runner goes to every branch.
--
-- THE INVARIANT: this dispatches on a CLASSIFICATION -- is-it-a-permanent, read
-- off the type line -- and never on the card's identity.
resolveOneWith :: Runner.Runner -> Game.Type.Game ()
resolveOneWith runSubgame = Mana.producing $ do
  State.modify' rereadCastX
  gs <- State.get
  case TurnRegisters.stack (GameState.turn gs) of
    [] -> pure ()
    oid : rest -> case Game.lookupObject oid gs of
      -- A stack id that does not resolve is a bug elsewhere; drop it rather
      -- than wedging the loop.
      Nothing ->
        State.put
          gs
            { GameState.turn =
                (GameState.turn gs)
                  { TurnRegisters.stack = rest
                  }
            }
      Just obj -> case Object.source obj of
        Source.OfCard printingId -> resolveCardBacked runSubgame oid rest printingId
        -- Never on the stack (CR 701.42a).
        Source.OfMeld _ ->
          State.put
            gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.stack = rest
                    }
              }
        -- Never on the stack (CR 731.2).
        Source.OfMerge _ ->
          State.put
            gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.stack = rest
                    }
              }
        Source.OfToken _ ->
          State.put
            gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.stack = rest
                    }
              }
        Source.OfAbility ActivatedAbilitySource.MkActivatedAbilitySource {ActivatedAbilitySource.source = srcId, ActivatedAbilitySource.ability = ability} -> do
          -- CR 601.3's offer is NOT made here: Resolve's Effect.Search arm makes
          -- it, so it sees the state the player is actually searching from.
          Resolve.resolveAbilityWith runSubgame oid srcId ability
        Source.OfTrigger TriggeredAbilitySource.MkTriggeredAbilitySource {TriggeredAbilitySource.source = srcId, TriggeredAbilitySource.ability = ability} ->
          -- CR 608.2a: an intervening "if" is checked AGAIN as the ability
          -- resolves. This must read alike with Event.interveningHolds, the
          -- gather-time half.
          --
          -- A condition checked on trigger only
          -- (InterveningCheck.OnTriggerOnly, CR 603.2) is not re-checked
          -- (data/scenarios/quakebringer-deals-2-after-its-giant-leaves.json).
          case TriggeredAbility.intervening ability of
            Just cond
              | TriggeredAbility.checked ability == InterveningCheck.OnTriggerAndResolution,
                not (interveningStillHolds gs obj srcId (TriggeredAbility.condition ability) cond) -> do
                  Resolve.noteUnresolved ResolutionMoment.NoLongerTrue oid
                  State.modify' (Game.cease oid)
            _ ->
              let chosen = Binding.modesOf (Object.bindings obj)
                  modal = TriggeredAbility.modal ability
               in do
                    Resolve.resolveModesWith runSubgame oid srcId (Modal.chosenModes chosen modal)
                    afterMadness (TriggeredAbility.condition ability) srcId gs
        -- CR 114.1: an emblem is never on the stack.
        Source.OfEmblem _ ->
          State.put
            gs
              { GameState.turn =
                  (GameState.turn gs)
                    { TurnRegisters.stack = rest
                    }
              }
        Source.OfSpellCopy printingId -> resolveCardBacked runSubgame oid rest printingId
        -- CR 723.3c calls the cast copy a SPELL, so CR 608.1 resolves it like any
        -- other.
        Source.OfCardCopy printingId -> resolveCardBacked runSubgame oid rest printingId
        Source.OfInherentTrigger InherentTriggerSource.MkInherentTriggerSource {InherentTriggerSource.ability = ability} ->
          -- An inherent ability has no source object, so the ability object
          -- itself stands in for one and Object.owner is its controller (CR
          -- 726.2, 702.179d).
          --
          -- CR 608.2a, as in the OfTrigger arm above
          -- (speed/cr-608-2a-gomif-gone-before-the-trigger-resolves-speed-stops-at-4.json).
          -- The view describes `oid` as an object with no characteristics, sound
          -- because an inherent ability's condition reads a PLAYER, never the
          -- object it hangs on.
          case TriggeredAbility.intervening ability of
            Just cond
              | TriggeredAbility.checked ability == InterveningCheck.OnTriggerAndResolution,
                not (interveningStillHolds gs obj oid (TriggeredAbility.condition ability) cond) -> do
                  Resolve.noteUnresolved ResolutionMoment.NoLongerTrue oid
                  State.modify' (Game.cease oid)
            _ ->
              let chosen = Binding.modesOf (Object.bindings obj)
                  modal = TriggeredAbility.modal ability
               in Resolve.resolveModesWith runSubgame oid oid (Modal.chosenModes chosen modal)

-- CR 107.3e / 107.3i / 608.2h: a cast trigger about to resolve reads the X its
-- spell has now, or last had on the stack, not the one it was cast with
-- (Geometer's Arthropod's ruling, 2026-03-20). Both numbers its placement
-- stored are read again: a "when you cast this spell" ability's own X
-- (unbound-flourishing-doubles-the-x-hydroid-krasis-gains-and-draws-by), and
-- "that spell's X" (unbound-flourishing-doubles-the-x-geometers-arthropod-looks-at).
rereadCastX :: GameState.GameState -> GameState.GameState
rereadCastX gs = Maybe.fromMaybe gs $ do
  oid <- Maybe.listToMaybe (TurnRegisters.stack (GameState.turn gs))
  obj <- Game.lookupObject oid gs
  Source.OfTrigger TriggeredAbilitySource.MkTriggeredAbilitySource {TriggeredAbilitySource.source = srcId, TriggeredAbilitySource.ability = ability} <- Just (Object.source obj)
  (slot, spell) <- case TriggeredAbility.condition ability of
    TriggerCondition.SpellCast (SpellCast.MkSpellCast ActingPermanent.Self _ _ _ _ _ _ _ _ _) -> Just (Binding.variableX, srcId)
    _ -> fmap ((,) Binding.castSpellX) (Map.lookup Binding.castSpell (Binding.objectSlots (Object.bindings obj)))
  cast <- Foldable.asum [Game.lookupObject spell gs, Map.lookup spell (Snapshots.stackArchive (GameState.snapshots gs))]
  n <- Binding.amountOf Binding.variableX (Object.bindings cast)
  let reread o = o {Object.bindings = Map.adjust (const (Binding.toAmount n)) slot (Object.bindings o)}
  pure gs {GameState.objects = Map.adjust reread oid (GameState.objects gs)}

-- CR 400.7k: after a madness trigger resolves, what its exiled card became, unless
-- that is a spell ("wasn't cast") or in a hidden zone ("a public zone"). Only a
-- card still there as it began (`before`), the trigger's own move: see
-- docs/decisions/what-moved-a-madness-card.md. Both zone conditions are the
-- rule's and fences: a move stating its origin already misses such an arrival.
afterMadness :: TriggerCondition.TriggerCondition -> ObjectId.ObjectId -> GameState.GameState -> Game.Type.Game ()
afterMadness condition exiled before = case condition of
  TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger DiscardSubject.Self DiscardWay.ExiledForMadness _ _)
    | Maybe.isJust (Game.lookupObject exiled before) -> do
        now <- State.get
        let found arrival = case fmap Object.zone (Game.lookupObject arrival now) of
              Nothing -> False
              Just Zone.Stack -> False
              Just zone -> not (Game.isHiddenZone zone)
        Foldable.for_ (filter found (Game.arrivalsOf WhichTurn.ThisTurn exiled now)) $ \arrival ->
          State.modify' (Event.findDeclinedMadness exiled arrival)
  _ -> pure ()

-- CR 608.2a's re-check of an intervening "if". `obj` is the ABILITY on the
-- stack, whose Object.owner is CR 109.5's "you". `srcId` is what the condition's
-- own Filter.IsSource means: the bearer for a borne ability, the ability object
-- itself for an inherent one. The TRIGGER CONDITION seeds the announced X the
-- clause may read (CR 107.3m), through the same
-- Parun.Engine.Condition.interveningAmounts Event.interveningHolds uses, so the
-- two checks cannot disagree.
--
-- The view is CR 608.2h's UNSCOPED one: a leaves-the-battlefield ability's
-- source is gone by construction (CR 603.10a), and so may be the entrant at
-- Binding.became (CR 702.100a).
interveningStillHolds :: GameState.GameState -> Object.Object -> ObjectId.ObjectId -> TriggerCondition.TriggerCondition -> Condition.Type.Condition -> Bool
interveningStillHolds gs obj srcId trigger =
  Condition.holds
    (Projection.viewWithLastKnownAnywhere gs)
    -- CR 607.5: the choices of the abilities the trigger came with, which it
    -- froze as it went on the stack, whatever its source has since become.
    (Slots.framedByRetargets gs (Object.bindings obj) (Projection.framedByBindings gs (Object.bindings obj) (Projection.framedWith (SourceContext.choicesOf (Maybe.fromMaybe (Game.acquisitionOf srcId gs) (Game.frozenAcquisition (Object.source obj))) srcId gs) srcId gs (Filter.contextIn gs (Just (Object.owner obj)) (Just srcId)))) {Filter.boundAmounts = Condition.interveningAmounts (Object.bindings obj) trigger srcId gs, Filter.reader = Slots.abilityNameOf (Object.source obj), Filter.recallsDeparted = True})
    gs
    srcId

-- A resolving spell or ability with a PlaySubgame effect would draw here;
-- Engine's live loop uses resolveTopWith.
resolveTop :: Game.Type.Game ()
resolveTop = resolveTopWith (Runner.subgame Resolve.noSubgame)

-- CR 303.4 / 303.4a. Nothing when the slot is unbound, unreachable for a cast
-- Aura, whose slot is a required target.
--
-- The recipient is handed on UNCHANGED, tag and all, so CR 303.4c's re-check
-- (Sba.stillLegalEnchant) can compare the stored value against the same pool's
-- candidates. Not routed through Attach.attachmentFor, which would let a
-- legally targeted Aura whose admission answer differs cancel its own
-- resolution.
enchantedBy :: ObjectId.ObjectId -> GameState.GameState -> Maybe Recipient.Recipient
enchantedBy oid gs = case Game.lookupObject oid gs of
  Nothing -> Nothing
  Just obj -> Map.lookup Card.enchantSlot (Binding.oneBySlot (Binding.targetsOf (Object.bindings obj)))

-- CR 702.140c's "target creature", in the slot rule 702.140a's ability added.
mutatingTarget :: ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
mutatingTarget oid gs = do
  obj <- Game.lookupObject oid gs
  Map.lookup Card.mutateSlot (Binding.objectSlots (Object.bindings obj))

-- CR 608.3 for a resolving spell that has a printing behind it, a card or a
-- copy of one (CR 112.1a). Neither arm asks which it holds: CR 704.5e removes a
-- nonpermanent copy from the graveyard, and the zone-change funnel makes a
-- permanent one a token AS IT ARRIVES (CR 608.3f).
--
-- Unreachable `_`: a PrintingId is minted only by Game.intern, which inserts,
-- and the caller looked the object up.
resolveCardBacked :: Runner.Runner -> ObjectId.ObjectId -> [ObjectId.ObjectId] -> PrintingId.PrintingId -> Game.Type.Game ()
resolveCardBacked runSubgame oid rest printingId = do
  gs <- State.get
  case (Game.lookupObject oid gs, Game.cardOfPrinting printingId gs) of
    (Just obj, Just card) -> do
      -- CR 702.103e / 608.3b. BEFORE the Aura test below: is-it-an-Aura is a
      -- projection read, and CR 702.103b's effect is minted from this very field
      -- (Parun.Engine.Projection.bestowGathered).
      --
      -- Resolve.targetsAllIllegal stands in for CR 702.103e's "its target",
      -- since bestow grants exactly one. A bestowed spell that ALSO printed a
      -- still-legal target would keep resolving as an Aura here, where the rule
      -- reads the enchant slot alone.
      Monad.when (Object.bestowed obj && Resolve.targetsAllIllegal oid gs) $
        State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.bestowed = False}) oid (GameState.objects g)})
      -- Re-read, so every classification below sees the projection the clear
      -- above produced. `obj` is NOT re-read: no field taken off it further
      -- down is the one the clear touches. A REGRESSION FENCE at the Aura test
      -- alone: an unbestowed spell has no enchant slot, so the Aura arm would
      -- hand the same board back.
      --
      -- CR 702.140b. Taken back BEFORE the merge branch below is chosen, which
      -- reads this record. Resolve.targetsAllIllegal stands in for "its target"
      -- as above, mutate adding exactly one (CR 702.140a).
      Monad.when (Object.mutating obj && Resolve.targetsAllIllegal oid gs) $
        State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.mutating = False}) oid (GameState.objects g)})
      gs1 <- State.get
      -- CR 709.3b: a face singled out is classified off THAT half, rather than
      -- Card.combined. What the spell is a copy of decides instead (CR 707.2):
      -- banned-eldraine-card-paid-for-with-black-is-cauldron-familiar-in-every-zone.
      let face = Maybe.fromMaybe (Card.combined card) (Projection.spellFaceOf oid gs1)
          -- CR 712.10 / 709.5d: the half this spell showed on the stack,
          -- carried onto the permanent for the layouts whose rules say so. Read
          -- off `obj` rather than off `face`: the rules carry the object's own
          -- record of which half is up, not the face a fallback resolved to.
          -- Asked of the halves the spell's copiable values give it (CR 709.5b).
          entering = Card.enteringFace (Maybe.fromMaybe card (Game.halvesCardOf obj card)) (Object.face obj)
          -- CR 110.2b: the player who put that spell onto the stack, not always
          -- Object.owner (data/scenarios/cast-restriction's Hostage Taker).
          --
          -- Not Resolve.spellController's projected answer: writing a layer-2
          -- answer into this field would put a control-changing effect on the
          -- wrong side of CR 800.4c's line. A stolen spell's thief controls the
          -- permanent through the layer-2 effect CarryOver.Carried re-keys onto
          -- it
          -- (data/scenarios/special-action/cr-702-62a-the-baloth-bob-aethersnatched-off-the-stack-enters-under-him-without-haste.json).
          controller = Projection.defaultControllerOf obj
          -- Read off `gs1` and not `obj`, since the CR 702.140b clear above may
          -- have taken the record back.
          mutating = maybe False Object.mutating (Game.lookupObject oid gs1)
          -- CR 702.190b. Object.castUsing classifies the cost that was paid,
          -- never the identity of the spell's effect.
          sneak = Keyword.castUsingEntry (Object.castUsing obj)
          -- Resolved against `gs1`, BEFORE the move: the slot the cost bound
          -- lives on the spell, and CR 400.7 deletes that object as it enters.
          -- The returned creature is read by CR 608.2h.
          sneakAttack = sneak >>= \riders -> Resolve.entryAttack Map.empty oid riders gs1
          -- CR 702.50a: epic is a permanent spell's too, ahead of the move that
          -- ends it (the-five-stages-of-grief-gives-a-creature-spell-epic).
          resolved = do
            let by = Resolve.spellController obj oid gs1
            Monad.void (Resolve.noteResolved oid by)
            Resolve.applyEpic oid by
          -- `seed` is CR 303.4's host and `facing` CR 708.4's status.
          entersAs seed facing = do
            resolved
            -- CR 400.7b, stored against the spell so the move's CarryOver.Carried
            -- re-keys it onto the permanent before CR 614.12's entry loop reads
            -- it.
            State.modify' (carryGrants oid)
            arrivals <-
              Event.changeZoneWithCause (Resolve.settleWith runSubgame) Nothing $
                (Relocation.plain oid Zone.Battlefield)
                  { Relocation.host = seed,
                    Relocation.tapped = maybe TapState.Untapped EntryRiders.tapped sneak,
                    Relocation.under = Just controller,
                    Relocation.shown = entering,
                    Relocation.facing = facing,
                    Relocation.carrying = CarryOver.Carried
                  }
            -- After the move, against the instances the permanent has.
            State.modify' (\g -> Foldable.foldr settlePromises g arrivals)
            State.modify' (\g -> Foldable.foldr settleEvoke g arrivals)
            -- CR 400.7d / 707.2: once it has entered as whatever it copied,
            -- the permanent keeps its cast board only for its own abilities.
            State.modify' (\g -> Foldable.foldr (Event.forgetCastBoard snd) g arrivals)
            -- AFTER the move: the permanent has to be on the battlefield before
            -- CR 508.4 can put it in combat. CR 506.3a-c are guards inside that
            -- function rather than here.
            Foldable.for_ sneakAttack (\choice -> Foldable.traverse_ (Combat.putOntoBattlefieldAttacking choice) arrivals)
            armBecame oid obj gs1 arrivals
          entersOrdinarily = entersAs Nothing (Object.facing obj)
       in -- A permanent spell rebounding is exiled in place of entering (Jeskai
          -- Baller's ruling, 2024-11-08).
          if not (Card.isPermanent face) || Resolve.reboundApplies oid controller gs1
            then Resolve.resolveSpellWith runSubgame oid
            else
              -- CR 702.27a prints buyback on instants and sorceries alone; a
              -- permanent spell bought back doesn't enter (Innocuous Insect's
              -- ruling, 2019-11-12).
              if Object.boughtBack obj
                then do
                  resolved
                  Event.changeZone (Resolve.settleWith runSubgame) oid Zone.Hand
                else
                  if mutating
                    then -- CR 702.140c: "as a mutating creature spell resolves, if
                    -- its target is legal, it doesn't enter the battlefield." So
                    -- this branch takes NO zone change: `Event.merge` rewrites the
                    -- target's component list and forgets the spell (CR 731.2b).
                    --
                    -- The side is never elided: CR 731.2a makes the two answers
                    -- differ in the merged permanent's every characteristic.
                    --
                    -- A merge that REFUSES (Event.mergeable) falls through to the
                    -- ordinary entry below. Asked BEFORE the side is, so a player is
                    -- never put a question whose answer the refusal would discard.
                      case mutatingTarget oid gs1 of
                        Just victim | Event.mergeable oid victim gs1 -> do
                          side <- Game.choose (Prompt.ChooseMutateSide (Decide.deciderFor controller gs1) controller oid victim)
                          resolved
                          merged <- Event.merge Projection.withMergedAbilities (Just (PermanentAction.Mutate, controller)) oid victim side
                          -- A FENCE: `mergeable` above asked the same two reads off
                          -- the same board, so this never fires.
                          Monad.unless merged entersOrdinarily
                        _ -> entersOrdinarily
                    else
                      -- `entering` is carried on BOTH branches below: CR 712.10 is
                      -- about the resolving spell. So is CarryOver.Carried, for CR
                      -- 400.7a and CR 400.7c. The move itself performs the re-key,
                      -- before the CR 614.1c entry loop reads the entering
                      -- permanent's own rows (CR 614.12).
                      if not (Set.member (Subtype.Listed ListedSubtype.Aura) (Projection.subtypesOf oid gs1))
                        then -- CR 708.4's last sentence: "the permanent the spell becomes
                        -- will be a face-down permanent". A STATUS CR 400.7
                        -- otherwise forgets, so it is handed to the move.
                        --
                        -- The Aura branch below carries FaceUp: a face-down spell's
                        -- subtypes are the ones the listing names, and no listing
                        -- in the pool names Aura.
                          entersOrdinarily
                        else -- CR 303.4a made this spell target, so CR 608.2b applies
                        -- to it. Off the PROJECTION rather than off the printed type
                        -- line, because CR 702.103b's bestow makes a spell an Aura
                        -- on the stack that prints no such subtype.
                        -- Resolve.targetSlotsOf reads the enchant ability off that
                        -- same projection, so the branch and its target check cannot
                        -- disagree.
                          if Resolve.targetsAllIllegal oid gs1
                            then do
                              Resolve.noteUnresolved ResolutionMoment.NoLegalTarget oid
                              Event.changeZone (Resolve.settleWith runSubgame) oid Zone.Graveyard
                            else
                              -- CR 303.4: an Aura ENTERS attached, so the target is
                              -- seeded into the new incarnation rather than written
                              -- after the move.
                              --
                              -- CR 303.4i / 608.3e: a target that can't be
                              -- enchanted is still legal (CR 608.2b), so the spell
                              -- resolves, but the Aura goes to the graveyard
                              -- instead of entering, a bestowed one too.
                              -- docs/decisions/whether-an-aura-spell-enters-attached-to-a-permanent-that-cant-be-enchanted.md.
                              let host = enchantedBy oid gs1
                                  refused = maybe False (\h -> AttachRestriction.refuses oid h gs1) (host >>= Recipient.objectOf)
                               in if refused
                                    then do
                                      resolved
                                      Event.changeZone (Resolve.settleWith runSubgame) oid Zone.Graveyard
                                    else entersAs host Facing.FaceUp
    _ ->
      State.put
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.stack = rest
                }
          }

-- CR 400.7b: each ability-granting effect another object's static ability is
-- making to the resolving spell is STORED against it, for Event.carryOver to
-- re-key across the move. A grant Event.castForGrant stored as the spell was
-- cast is not stored again.
--
-- Only a grant `functionsOnBattlefield` passes is stored (Parun.PlanechaseSpec's
-- "CR 400.7b a Ridgetop Raptor keeps The Caldaia's blitz and not Hunting
-- Velociraptor's prowl").
--
-- Nor is one from an Aura with Commander enchantment on the spell, which goes on
-- making it from the permanent (Event.keepEnchanted).
carryGrants :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
carryGrants oid gs =
  let subtypes = Projection.subtypesOf oid gs
      stored = StoredEffects.continuousEffects (GameState.stored gs)
      staying = Event.commanderEnchantments oid gs
      isNew row = Set.notMember (ContinuousEffect.source row) staying && functionsOnBattlefield subtypes (ContinuousEffect.modification row) && Foldable.notElem row stored
      rows = filter isNew (Event.staticGrantsTo oid gs)
   in if Foldable.null rows then gs else gs {GameState.stored = (GameState.stored gs) {StoredEffects.continuousEffects = stored <> rows}}

-- CR 400.7d / 702.174a: the gift payments and promises a permanent carried from
-- the spell it was, kept for the instances it has as it enters: its own, and
-- the grants carried onto it (carryGrants). Each payment stays keyed by its
-- instance, so the card's own payoff reads only its own gift's (CR 607.2i).
-- Only promised instances keep an entry, and the promise of the ith becomes Own
-- i, the ordinal Keyword.gift's ith enters trigger reads beside the ith entry
-- of Object.paidCosts.
--
-- A lost instance's payment is dropped with its promise: no ability the
-- permanent has is linked to it (CR 607.2i, 607.5), and an own instance a copy
-- effect overwrote is already gone (Event.unlinkLostPayments). Proved by
-- cr-607-5-scrapshooter-entering-as-essence-of-the-wild-gives-the-host-s-gift-to-bob-and-not-its
settlePromises :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
settlePromises oid gs = case Game.lookupObject oid gs of
  Nothing -> gs
  Just obj ->
    let acquisition = Game.acquisitionOf oid gs
        promises = Maybe.fromMaybe Map.empty (Game.currentChoice Chosen.Players oid gs)
        gifts = do
          Keyword.Type.Gift something <- Map.keys (Object.paidCosts obj)
          pure something
        settle (paid, kept) something =
          let keyword = Keyword.Type.Gift something
              live = Projection.keywordInstances keyword oid gs
              promisedTo which = Map.lookup (PlayerChoice.Promised something which) promises
              promised = do
                which <- live
                Just opponent <- [promisedTo which]
                pure (which, opponent)
              settled = Map.fromList (fmap (\(which, _) -> (which, 1 :: Natural.Natural)) promised)
              unpromised = Map.filterWithKey (\key _ -> not (isPromiseOf something key)) kept
              rekeyed =
                Map.fromList
                  ( do
                      (i, (_, opponent)) <- zip [1 ..] promised
                      pure (PlayerChoice.Promised something (KeywordInstance.Own i), opponent)
                  )
              settledPaid = if Foldable.any (> 0) settled then Map.insert keyword settled paid else Map.delete keyword paid
           in (settledPaid, Map.union rekeyed unpromised)
        isPromiseOf something key = case key of
          PlayerChoice.Promised g _ -> g == something
          PlayerChoice.ChosenPlayer _ -> False
          PlayerChoice.OtherChosenPlayers _ -> False
          PlayerChoice.SecretChooser -> False
          PlayerChoice.Targeted {} -> False
        (paid', promises') = Foldable.foldl' settle (Object.paidCosts obj, promises) gifts
        settledObject = obj {Object.paidCosts = paid'}
     in if Foldable.null gifts then gs else Game.recordChoice Chosen.Players acquisition (const (Just promises')) oid (gs {GameState.objects = Map.insert oid settledObject (GameState.objects gs)})

-- CR 702.74a / 607.5: "if its evoke cost was paid" asks about the instance the
-- trigger belongs to, so a permanent that entered without the instance paid for
-- (Object.castInstance) forgets the payment, an equal instance it kept having
-- none. Settled as it enters and not re-asked: only an enters trigger reads it,
-- and one on the stack outlasts its source's evoke (CR 113.7a). Proved by
-- cr-702-74a-subtlety-evoked-for-its-own-evoke-under-humility-is-not-sacrificed.
settleEvoke :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
settleEvoke oid gs =
  let evoked obj = fmap Keyword.familyOf (Object.castUsing obj) == Just (Just KeywordFamily.Evoke)
      forget obj = obj {Object.castUsing = Nothing, Object.castInstance = Nothing}
   in if Foldable.any evoked (Game.lookupObject oid gs) && not (Projection.hasCastInstance oid gs)
        then gs {GameState.objects = Map.adjust forget oid (GameState.objects gs)}
        else gs

-- CR 400.7b's "an ability ... that functions on the battlefield", asked of one
-- part of a grant: False for the three CR 113.6d puts on the stack, and for
-- anything that is not an ability (a colour, a power), which stops at the move
-- (CR 400.7a).
functionsOnBattlefield :: Set.Set Subtype.Subtype -> Modification.Modification (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
functionsOnBattlefield subtypes modification = case modification of
  Modification.GainKeyword keyword -> Keyword.functionsOnBattlefield keyword
  Modification.GainKeywordAtManaCost keyword -> Keyword.functionsOnBattlefield (Keyword.withCost keyword Nothing)
  Modification.GainAbility ability -> case ability of
    GrantedAbility.Triggered triggered -> Set.member Zone.Battlefield (Trigger.zonesFunctionedIn subtypes Map.empty triggered)
    GrantedAbility.Activated activated -> AbilityZone.functionsIn Zone.Battlefield Map.empty Zone.Battlefield activated
    GrantedAbility.Static static -> Projection.functionsFromZone Zone.Battlefield static
    GrantedAbility.Replacement replacement -> Projection.functionsFromZoneOfRow Zone.Battlefield replacement
    GrantedAbility.Rules _ -> True
    GrantedAbility.Player _ -> True
    GrantedAbility.SelfCostReduction _ -> False
    GrantedAbility.SelfAlternativeCost _ -> False
    GrantedAbility.SelfSpendManaAsThough _ -> False
  _ -> False

-- What a spell's Object.castUsing record buys the permanent it becomes: CR
-- 702.109a's, CR 702.152a's and CR 702.185a's delayed ability (CR 603.7a), and
-- CR 702.62a's haste.
--
-- The arrival is bound under Keyword.becameSlot, so a later zone change leaves
-- the ability naming nothing (CR 603.7c).
--
-- CR 603.7d: the spell is the source and its controller as it resolved the
-- controller. A copy of the spell carries the record too (CR 707.10,
-- Keyword.copiedCastUsing), and so arms its own (Parun.CastSpec's "Dash" group).
-- An arrival a replacement put anywhere but the battlefield arms nothing.
--
-- ONLY WHILE THE SPELL STILL HAS THE KEYWORD IT WAS CAST FOR, read off its
-- projection on the pre-move board (CR 608.3g): a copy of a spell whose blitz
-- an effect granted the original (CR 707.2) arms nothing, and neither does a
-- spell whose granter has left. The row CR 611.3d stores keeps blitz's haste
-- and draw and not its sacrifice, so it is read past
-- (Event.withoutCastForGrant). Of two equal instances, only the one paid for
-- (Object.castInstance, CR 702.152b) counts. The scenarios
-- cr-707-10-a-double-major-copy-of-a-caldaia-blitzed-giant-gets-neither-haste-nor-sacrifice
-- and
-- cr-611-3d-a-hill-giant-blitzed-under-henzie-has-haste-and-draws-after-henzie-dies
-- prove them, and
-- cr-702-152b-a-hill-giant-blitzed-for-henzie-s-instance-stays-once-henzie-dies
-- the instance.
armBecame :: ObjectId.ObjectId -> Object.Object -> GameState.GameState -> Seq.Seq ObjectId.ObjectId -> Game.Type.Game ()
armBecame oid obj gs1 arrivals = do
  gs <- State.get
  let permanents = filter (\arrival -> fmap Object.zone (Game.lookupObject arrival gs) == Just Zone.Battlefield) (Foldable.toList arrivals)
      onStack = Event.withoutCastForGrant (Object.castUsing obj) oid gs1
      stillHas keyword = case Object.castInstance obj of
        Just which -> Foldable.elem which (Projection.keywordInstances keyword oid onStack)
        Nothing -> Map.member keyword (Projection.keywordsOf oid onStack)
      ability = Keyword.resolutionDelayedAbility (Monad.mfilter stillHas (Object.castUsing obj)) >>= Keyword.mintedDelayedAbility
      arm delayed permanent g = Event.armDelayed DelayedKind.Ordinary delayed (Projection.delayedSnapshotOf oid gs1) oid (Game.acquisitionOf oid g) Nothing (Resolve.spellController obj oid gs1) (Map.singleton Keyword.becameSlot (Binding.toObject permanent)) (Just TurnWindow.AnyTurn) Nothing g
      -- CR 603.7g: a delayed ability the cast itself created
      -- (Parun.Engine.Cast.armCastUnder) names the spell under that slot until
      -- now. Ahead of the arming below, whose entries already name a permanent.
      -- Whatever its source: a paid optional addition's is not the spell.
      follow permanent entry = entry {DelayedTrigger.bindings = Map.adjust (Binding.renameObject oid permanent) Keyword.becameSlot (DelayedTrigger.bindings entry)}
  Foldable.for_ permanents (\permanent -> State.modify' (\g -> g {GameState.stored = (GameState.stored g) {StoredEffects.delayedTriggers = fmap (follow permanent) (StoredEffects.delayedTriggers (GameState.stored g))}}))
  Foldable.for_ ability (\delayed -> State.modify' (\g -> Foldable.foldl' (flip (arm delayed)) g permanents))
  -- CR 702.62a's last sentence. "IF YOU CAST A CREATURE SPELL THIS WAY" is asked
  -- of the SPELL, off the projection on the pre-move board, not of whatever the
  -- permanent turns out to be.
  --
  -- "YOU" IS THE CASTER (CR 405.4, defaultControllerOf), not the controller the
  -- spell resolved under, and "until you lose control of the spell" ended for
  -- good (CR 611.2b) if any layer-2 effect ever gave the spell to someone else,
  -- one taken back still being in the list. A caster who kept the spell but not
  -- the permanent is grantHaste's never-started duration.
  -- data/scenarios/special-action/cr-702-62a-the-baloth-alice-snatched-back-from-bob-does-not-attack-the-turn-it-arrives.json
  -- proves the scan; the caster argument is a REGRESSION FENCE behind it.
  let caster = Projection.defaultControllerOf obj
      gaveAway eff = case (ContinuousEffect.modification eff, ContinuousEffect.affected eff) of
        (Modification.SetController pid, Affected.TheseObjects oids) -> pid /= caster && Set.member oid oids
        _ -> False
      keptSpell = not (Foldable.any gaveAway (StoredEffects.continuousEffects (GameState.stored gs1)))
      hasted = if keptSpell && Set.member CardType.Creature (Projection.cardTypesOf oid gs1) then Keyword.castUsingHaste (Object.castUsing obj) else Nothing
  Foldable.for_ hasted $ \duration ->
    Foldable.for_ permanents (grantHaste duration caster)

-- CR 611.2. Stored, so it lands in layer 6 with a timestamp for an
-- ability-remover to be ordered against (CR 613.1f).
--
-- The SOURCE is the permanent itself, which the duration's clause counts
-- through Filter.IsSource. No bindings: the duration can name no slot.
grantHaste :: Duration.Duration -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
grantHaste duration controller permanent =
  State.modify' $ \g ->
    case Expiry.arm Nothing Map.empty controller permanent duration g of
      -- CR 611.2b: the caster does not control the arrival.
      Nothing -> g
      Just expiry ->
        let (ts, g1) = Game.freshTimestamp g
            eff =
              ContinuousEffect.MkContinuousEffect
                { ContinuousEffect.source = permanent,
                  ContinuousEffect.timestamp = ts,
                  ContinuousEffect.expiry = expiry,
                  ContinuousEffect.modification = Modification.GainKeyword Keyword.Type.Haste,
                  ContinuousEffect.textBoxes = Nothing,
                  ContinuousEffect.affected = Affected.TheseObjects (Set.singleton permanent)
                }
         in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.continuousEffects = eff : StoredEffects.continuousEffects (GameState.stored g1)}}
