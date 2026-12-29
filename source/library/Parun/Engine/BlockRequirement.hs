{-# LANGUAGE Safe #-}

-- CR 509.1c / 613.11: the continuous effects that REQUIRE a block, applied
-- after the layer system. The only reader of the printed carrier and the stored
-- one. Parun.Engine.Combat asks for requirement INSTANCES and never learns
-- which card produced one, nor which carrier.
module Parun.Engine.BlockRequirement where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Requirement as Requirement
import qualified Parun.Engine.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Engine.Vanguard as Vanguard
import qualified Parun.Types.ActiveBlockRequirement as ActiveBlockRequirement
import qualified Parun.Types.BlockRequirement as BlockRequirement
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.RequiredBlockers as RequiredBlockers
import qualified Parun.Types.RequirementArity as RequirementArity
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.StoredEffects as StoredEffects

-- CR 509.1c: every requirement in force right now, INSTANTIATED against the
-- (blocker, attacker) pairs the defending player may declare -- as a weight on
-- one pair where the sentence states a requirement per creature, and as a SET of
-- pairs where it states one over them all.
--
-- Keyed by the pair, because a declaration obeys an instance exactly when it
-- has that blocker blocking that attacker. Per BLOCKER, not per ability: one
-- Lure over three able creatures is three requirements.
--
-- A MULTISET and not a set, because the rule counts requirements rather than
-- pairs: a Razorgrass Screen ("this creature blocks each combat if able") under
-- a Lure is two requirements on the Lured attacker's pair and one on another's.
-- Proved by blockRequirementSpec's "two requirements on ONE pair count twice".
--
-- The multiplicity counts DISTINCT REQUIREMENTS, not gathering events: every
-- carrier is walked once, and within one of them `attackers` and `candidates`
-- are duplicate-free.
--
-- The GROUP half is Parun.Types.RequirementArity.AnySubject -- "this creature
-- must be blocked if able", obeyed by any single able blocker and counted once
-- however many block -- and its COUNTED third, obeyed only by as many blockers
-- as it asks for (Parun.Types.RequiredBlockers). Widening either half is
-- re-derived at Combat.bestBlockDeclaration: its bound assumes a pair is worth
-- its weight to whichever blocker takes it and a group is worth its weight
-- once.
--
-- `able` is the caller's CR 509.1b restriction check, passed IN so this module
-- never learns the restrictions. Pruning by it changes no answer, only the size
-- of the search.
--
-- `candidates` is CR 509.1a's chosen-from set and `attackers` the attacking
-- creatures; only the caller knows the defending player.
instances ::
  (ObjectId.ObjectId -> ObjectId.ObjectId -> Bool) ->
  [ObjectId.ObjectId] ->
  [ObjectId.ObjectId] ->
  GameState.GameState ->
  Requirement.Instances (ObjectId.ObjectId, ObjectId.ObjectId)
instances able candidates attackers gs =
  let -- Hoisted out of the walk as PlayerEffect.applying hoists them, and both
      -- unforced until some permanent actually declares a requirement.
      anySetter = Projection.anySetsLandSubtype gs
      removed = Projection.abilityRemoval gs
      -- CR 613.1f: what a stored grant gave the permanent, whose gates
      -- Projection.grantedRuleAbilities has asked already, with no CR 612.1
      -- word swap (CR 612.3) -- CombatRestriction.gathered's reading.
      grantedRules = Projection.grantedRuleAbilities gs
      fromGrant source = mconcat (fmap (fromRequirement source []) (RuleAbilities.blockRequirements (grantedRules source)))
      fromPermanent source = case RuleAbilities.blockRequirements (Projection.ruleAbilitiesOf source gs) of
        -- Every permanent in almost every game.
        [] -> mempty
        requirements ->
          -- TWO ability losses, the pair PlayerEffect.applying asks about: a
          -- land whose subtype has been SET to a basic type (CR 305.7), and a
          -- CR 613.1f layer-6 removal (CR 604.2, Humility on Prized Unicorn).
          -- CR 613.6's rescue cannot reach it: CR 613.11 applies a requirement
          -- after every layer, and it is its OWN carrier, never part of a
          -- StaticAbility.
          --
          -- liveAfterLayers, because the projection is finished here, so its
          -- record of the strip is read.
          if Projection.liveAfterLayers anySetter source gs
            && not (removed source)
            then
              -- CR 612.1's word swap over the source's own text, computed HERE
              -- rather than hoisted beside anySetter: readerTextChanges folds
              -- the whole continuous-effect list, and the empty case above
              -- already turned away every permanent that prints no requirement.
              --
              -- The SOURCE's changes and not the attacker's: the attacker
              -- clause below is printed on the card stating the requirement.
              mconcat (fmap (fromRequirement source (Projection.readerTextChanges source gs)) requirements)
            else mempty
      -- One whole-board projection and one grant walk for the whole walk, both
      -- unforced until some permanent actually reaches `named`.
      pcs = Projection.projectAll gs
      grants = Projection.controlGrants gs
      -- CR 613.11 puts these effects after every layer, so the affected set is
      -- read against the FULL projection -- the opposite of
      -- Projection.affects's callers inside the layer fold, which read
      -- characteristics as of their own layer.
      -- Asked of both axes: an Affected is an Affected whether it names the
      -- attacker to be blocked or the creatures required to block it.
      named source clause creature =
        Projection.affectsOn
          pcs
          grants
          source
          creature
          clause
          gs
      -- CR 612.1: a hacked "all creatures able to block Swamps do so" lures
      -- blockers onto Islands. Both of CR 509.1c's axes are rewritten, being
      -- two halves of one sentence printed on the source's card.
      --
      -- An absent clause is UNRESTRICTED on that axis, not empty: Nothing on
      -- the subject is Lure's "all creatures able to", and Nothing on the
      -- attacker is Razorgrass Screen's "each combat": ONE requirement on the
      -- Screen, a group of a pair per attacker it may legally block, obeyed by
      -- blocking any of them. Not a pair each: a Screen under High Ground that
      -- blocks two attackers still obeys one requirement. Proved by the
      -- Razorgrass Screen and High Ground scenario.
      fromRequirement source changes requirement =
        let rewrite clause = if Foldable.null changes then clause else Projection.rewriteAffected changes clause
            narrow field these = case field requirement of
              Nothing -> these
              Just clause -> filter (named source (rewrite clause)) these
            subjects = narrow BlockRequirement.subject candidates
            wanted = narrow BlockRequirement.attacker attackers
            blockersOf attacker = fmap (\blocker -> (blocker, attacker)) (filter (\blocker -> able blocker attacker) subjects)
         in if not (inForce source changes requirement)
              then mempty
              else case BlockRequirement.arity requirement of
                RequirementArity.EachSubject -> case BlockRequirement.attacker requirement of
                  Nothing -> ([], fmap (anyAttacker wanted) subjects, [])
                  Just _ -> (Foldable.concatMap blockersOf wanted, [], [])
                -- ONE group per ATTACKER the object axis names, as Gaea's
                -- Protector says; the subject set is the creatures that could
                -- obey it. Two attackers under one such requirement are two
                -- group requirements.
                --
                -- Nacatl War-Pride's "exactly one" is the same group obeyed by
                -- one blocker only (its ruling: one requirement, not a
                -- requirement plus a restriction). Every creature able to block
                -- the attacker is a member, so the members declared are exactly
                -- its blockers. Gorm the Great's "two or more" is counted over
                -- the same members. Proved by the Nacatl War-Pride and Gorm the
                -- Great scenarios.
                RequirementArity.AnySubject ->
                  let perAttacker = fmap (Set.fromList . blockersOf) wanted
                   in case BlockRequirement.blockers requirement of
                        RequiredBlockers.AtLeast n | n <= 1 -> ([], perAttacker, [])
                        asked -> ([], [], fmap ((,) asked) perAttacker)
      -- CR 509.1c's "or that it must block if some condition is met", read as
      -- an "as long as" clause (CR 611.3a): a gate that does not hold mints
      -- nothing. The opposite polarity to CombatRestriction.inForce's "unless".
      --
      -- Projection.fullView and not a bounded one, because CR 613.11 puts this
      -- effect after every layer. Asked once per REQUIREMENT rather than per
      -- pair: CR 109.5's "you" is the source's controller, so neither creature
      -- could change the answer. Proved by blockRequirementSpec's Seton's
      -- Desire cases.
      inForce source changes requirement = case BlockRequirement.while requirement of
        Nothing -> True
        Just condition ->
          Condition.holds
            (Projection.fullView gs)
            (Projection.sourceContext gs (Projection.controllerOf source gs) source)
            gs
            source
            (if Foldable.null changes then condition else Projection.rewriteCondition changes condition)
      -- CR 509.1c again, off the STORED carrier. No CR 305.7 or CR 604.2 gate
      -- and no CR 612.1 rewrite: a resolution-created requirement has outlived
      -- its source's text (CR 611.2).
      --
      -- Pruned by `able` and by membership as the printed pairs are: a provoked
      -- creature may have left the battlefield or the defending player's
      -- control, and its attacker may have left combat. A Matching class is
      -- read against the live board (CR 611.2c), so a creature that entered
      -- after Alluring Scent resolved is inside it.
      --
      -- The arity is the printed carrier's, with one difference: an AnySubject
      -- requirement's group is keyed by the RESOLUTION as well as the attacker,
      -- since a Named side stores one row per creature and those rows state one
      -- requirement between them. No card writes a Named blocker beside
      -- AnySubject, so that key is a regression fence. The Irresistible Prey
      -- and Joraga Invocation scenarios prove the arity.
      --
      -- A row naming no attacker under EachSubject is the printed carrier's
      -- Razorgrass Screen reading: one group per blocker (Predatory Rampage).
      storedBlockers active = RestrictedCreatures.covered (ActiveBlockRequirement.controller active) (ActiveBlockRequirement.source active) (ActiveBlockRequirement.blocker active) candidates gs
      storedPairs active =
        let wanted = maybe attackers (\side -> RestrictedCreatures.covered (ActiveBlockRequirement.controller active) (ActiveBlockRequirement.source active) side attackers gs) (ActiveBlockRequirement.attacker active)
         in do
              attacker <- wanted
              blocker <- storedBlockers active
              Monad.guard (able blocker attacker)
              pure (blocker, attacker)
      eachRows = filter ((== RequirementArity.EachSubject) . ActiveBlockRequirement.arity) (StoredEffects.blockRequirements (GameState.stored gs))
      storedEach = Foldable.concatMap storedPairs (filter (Maybe.isJust . ActiveBlockRequirement.attacker) eachRows)
      storedBlockerGroups = Foldable.concatMap (fmap (anyAttacker attackers) . storedBlockers) (filter (Maybe.isNothing . ActiveBlockRequirement.attacker) eachRows)
      -- The attackers `blocker` may legally block, as one group: a requirement
      -- naming no attacker, obeyed by blocking any of them.
      anyAttacker these blocker =
        Set.fromList
          (fmap (\attacker -> (blocker, attacker)) (filter (able blocker) these))
      storedGroups =
        Map.elems
          ( Map.fromListWith
              Set.union
              ( do
                  active <- StoredEffects.blockRequirements (GameState.stored gs)
                  Monad.guard (ActiveBlockRequirement.arity active == RequirementArity.AnySubject)
                  pair@(_, attacker) <- storedPairs active
                  pure ((ActiveBlockRequirement.source active, ActiveBlockRequirement.timestamp active, attacker), Set.singleton pair)
              )
          )
      -- CR 113.6p / 902.7: a vanguard's requirement functions from the command
      -- zone, on CombatRestriction.inForce's terms there: no ability-loss gate and
      -- no CR 612.1 rewrite, nothing in the pool reaching an object in that zone.
      -- The Sisters of Stone Death Avatar scenarios in data/scenarios/vanguard
      -- prove it.
      fromCommandZone source
        | Vanguard.functionsFromCommandZone source gs = mconcat (fmap (fromRequirement source []) (RuleAbilities.blockRequirements (Projection.ruleAbilitiesOf source gs)))
        | otherwise = mempty
      gathered =
        fmap (\source -> fromPermanent source <> fromGrant source) (Set.toList (GameState.battlefield gs))
          <> fmap fromCommandZone (Set.toList (GameState.command gs))
      atoms (these, _, _) = these
      sets (_, these, _) = these
      countedSets (_, _, these) = these
   in Requirement.gather (Foldable.concatMap atoms gathered <> storedEach) (Foldable.concatMap sets gathered <> storedBlockerGroups <> storedGroups) (Foldable.concatMap countedSets gathered) []
