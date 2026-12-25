{-# LANGUAGE Safe #-}

-- CR 101.2 / 122.6 / 613.11: the continuous effects that FORBID counters being put
-- on an object or removed from one. One of the modules on the axis CR 613.11 reaches past the layer
-- system (alongside Parun.Engine.PlayerEffect, Parun.Engine.BlockRequirement,
-- Parun.Engine.AttackRequirement, Parun.Engine.CombatRestriction,
-- Parun.Engine.AttackCost, Parun.Engine.ObjectRestriction,
-- Parun.Engine.UntapRestriction, Parun.Engine.AttachRestriction and
-- Parun.Engine.EntryRestriction). None is a layer, and no layer of
-- Parun.Engine.Projection rewrites them.
--
-- The only reader of Parun.Types.CounterRestriction. Its callers ask a Bool about
-- one object, one kind and one act, and never learn which card produced it.
--
-- Of a PLACEMENT two places ask, for the reason Parun.Engine.ObjectRestriction's header gives
-- about its own two: CR 101.2 makes the "can't" beat the "can", so a refused
-- placement must neither be WRITTEN (CR 122.6's two roads: counters put on a
-- permanent already on the battlefield, Parun.Engine.Event.Core.putCountersTogether,
-- and counters an object is given as it enters,
-- Parun.Engine.Replacement.matchingEnteringCounters, with Event.settleCounters
-- fencing both) nor be reached around by CR 122.5's move, whose third impossibility is "the second object
-- can't have counters put onto it" (Parun.Engine.Resolve's Effect.MoveCounters
-- arm). Gating only the first would still take the counter OFF the source, which
-- rule 122.5 forbids outright. A third, CR 118.3's: a cost putting counters on
-- the object can't be paid (Parun.Engine.Cost.canPayComponent).
--
-- Of a REMOVAL (CR 122.1) one place refuses it, Event.Counters.removeCountersPure,
-- and every cost, prompt and move that takes counters off reads `removable`, so
-- none offers a counter that would stay (CR 118.3, 122.5, 608.2d).
--
-- Asked AHEAD of CR 616.1's replacement loop: a placement that can't happen
-- admits only a self-replacement (CR 614.17c), and no CounterR is one.
module Parun.Engine.CounterRestriction where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterRestriction as CounterRestriction
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.RuleAbilities as RuleAbilities

-- CR 101.2 with CR 122.6: does an effect in force right now say that counters of
-- `kind` CAN'T BE PUT ON `oid`, or can't be removed from it? Solemnity's second
-- sentence, Melira, Sylvok Outcast's second, and Suncleanser's first mode; Fear
-- of Sleep Paralysis's third for a removal.
--
-- Parun.Engine.EntryRestriction.prohibited's body, gate for gate, and every step of
-- its argument holds here unchanged: the same CR 305.7 and CR 613.1f ability
-- losses are asked of the SOURCE, the same CR 612.1 word swap is applied to its
-- affected set, and CR 613.11 is why the set is read against the FULL projection
-- rather than a layer-bounded one.
--
-- A Bool about ONE object and ONE kind rather than a set over a candidate list,
-- which is the shape of the question rather than a narrowing: the kind is a
-- property of the individual placement or removal, and every caller holds exactly
-- one.
prohibited :: CounterAct.CounterAct -> ObjectId.ObjectId -> CounterKind.CounterKind Keyword.Keyword -> GameState.GameState -> Bool
prohibited act oid kind live =
  let -- CR 614.17a: with what left in the event `oid` is entering in.
      gs = Game.entryBoard live
      anySetter = Projection.anySetsLandSubtype gs
      removed = Projection.abilityRemoval gs
      -- The object's projection and the grant walk, taken once for every
      -- source rather than once per source; both unforced until some
      -- permanent actually reaches `named`.
      view = Projection.project oid gs
      grants = Projection.controlGrants gs
      -- CR 613.11 puts these effects after every layer, so the affected set is
      -- read against the FULL projection.
      named source affected =
        Projection.affectsUnder
          grants
          source
          oid
          affected
          view
          gs
      -- CR 613.1f: what a stored grant gave the permanent, whose gates
      -- Projection.grantedRuleAbilities has asked already, with no CR 612.1
      -- word swap (CR 612.3) -- CombatRestriction.gathered's reading.
      grantedRules = Projection.grantedRuleAbilities gs
      fromGrant source = Foldable.any (fromRestriction source []) (RuleAbilities.counterRestrictions (grantedRules source))
      fromPermanent source = case RuleAbilities.counterRestrictions (Projection.ruleAbilitiesOf source gs) of
        -- Every permanent in almost every game.
        [] -> False
        restrictions ->
          Projection.liveAfterLayers anySetter source gs
            && not (removed source)
            && Foldable.any (fromRestriction source (Projection.readerTextChanges source gs)) restrictions
      -- The CR 305.7 anySetter gate and the CR 612.1 rewrite are REGRESSION FENCES
      -- rather than proven behaviour, exactly as Parun.Engine.EntryRestriction's
      -- header records of its own: neither printing in the pool is a land, and no
      -- card in data/cards text-changes a Solemnity or a Melira. The CR 604.2
      -- ability-loss gate is likewise unproven here. They are copied from
      -- Parun.Engine.EntryRestriction because the CR states them and an
      -- inconsistency between six carriers is the worse answer.
      fromRestriction source changes restriction =
        let affected = CounterRestriction.affected restriction
         in -- Nothing is Solemnity's "counters", every kind; Just is Melira's
            -- "-1/-1 counters" and refuses that kind alone.
            CounterRestriction.act restriction == act
              && maybe True (== kind) (CounterRestriction.kind restriction)
              && Projection.prohibitionStands gs source affected
              && named source (if Foldable.null changes then affected else Projection.rewriteAffected changes affected)
      -- CR 611.2a: a resolution's stored row (Suncleanser), every kind, read
      -- beside the printed ones; Parun.Types.ActiveObjectProhibition says why
      -- no ability loss reaches it.
      -- Each is a placement's: no resolution forbids a removal.
      stored = act == CounterAct.Put && Set.member oid (RestrictedCreatures.prohibited Prohibition.Counters [oid] gs)
   in -- CR 614.17a / 614.17d: a permanent entering beside `oid` has no effect
      -- that already exists (Projection.abilitySources). Proved by the scenario
      -- counter-restriction/cr-614-17d-solemnity-returned-beside-arcbound-worker-leaves-it-its-counter.
      stored || Foldable.any (\source -> fromPermanent source || fromGrant source) (Projection.abilitySources gs)

-- CR 122.1 / 101.2: the counters on `oid` that can be removed from it, by kind.
removable :: GameState.GameState -> ObjectId.ObjectId -> Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Type.Natural
removable gs oid =
  Map.filterWithKey
    (\kind n -> n > 0 && not (prohibited CounterAct.Remove oid kind gs))
    (foldMap Object.counters (Game.lookupObject oid gs))
