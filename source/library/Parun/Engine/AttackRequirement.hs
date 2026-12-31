{-# LANGUAGE Safe #-}

-- CR 508.1d / 613.11: the continuous effects that require an attack, past the
-- layer system. Parun.Engine.Combat asks for requirement instances, bare
-- (attacker, target) pairs, and never learns which card or carrier produced one.
module Parun.Engine.AttackRequirement where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Goad as Goad
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Requirement as Requirement
import qualified Parun.Engine.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.ActiveAttackRequirement as ActiveAttackRequirement
import qualified Parun.Types.AttackRequirement as AttackRequirement
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RequiredDefender as RequiredDefender
import qualified Parun.Types.RequirementArity as RequirementArity
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.StoredEffects as StoredEffects

-- CR 508.1d: every requirement in force right now, instantiated against the
-- (creature, target) pairs the active player may declare: as a weight on one
-- pair where the sentence states a requirement per creature, and as a set of
-- pairs where it states one over them all.
--
-- Keyed by the pair, because a declaration obeys an instance exactly when it
-- attacks with that creature and announces that target for it (CR 508.1b). Per
-- creature, not per ability.
--
-- A multiset and not a set, because the rule counts requirements rather than
-- creatures
-- (combat-effect/cr-508-1d-two-requirements-on-one-creature-count-twice).
-- The multiplicity counts distinct requirements, not gathering events: the
-- battlefield walk is over a Set, and `candidates` and `targets` are
-- duplicate-free.
--
-- `candidates` is CR 508.1a's chosen-from set, and it carries the "if able" of
-- "attacks each combat if able". `targets` is CR 508.1b's announcement list.
-- Both are passed in, so this module never learns the restrictions.
--
-- A requirement that does not name its object mints one pair per target; one
-- creature can obey only one of those (CR 508.1b).
--
-- The multiset's total is an upper bound on CR 508.1d's maximum, which
-- Combat.attackCeilingGiven computes: a creature restricted by its
-- declaration's size mints an instance, yet no legal declaration may obey every
-- instance at once.
--
-- The group half is Parun.Types.RequirementArity.AnySubject: one requirement
-- per opponent, obeyed by any single announcement in that player's set. Its
-- atoms are announcements and not creatures, so a group narrowed on the object
-- axis is a set of pairs
-- (data/scenarios/combat-cost/cr-508-1d-trove-of-temptation-is-obeyed-by-attacking-its-controller-s-planeswalker-not-carol.json).
--
-- attackCeilingGiven is exact only while a pair requirement is a weight on one
-- pair and a group is obeyed by one witness announcement. A third arity, obeyed
-- by some number of subjects between one and all, is neither, and -Werror would
-- say nothing: re-derive the argument there before adding one.
instances :: [ObjectId.ObjectId] -> [AttackTarget.AttackTarget] -> GameState.GameState -> Requirement.Instances (ObjectId.ObjectId, AttackTarget.AttackTarget)
instances candidates targets gs =
  let gathered = gathering candidates targets gs
   in Requirement.gather
        (Foldable.concatMap (\(atoms, _, _, _) -> atoms) gathered)
        (Foldable.concatMap (\(_, sets, _, _) -> sets) gathered)
        []
        (Foldable.concatMap (\(_, _, _, conditionals) -> fmap (\(triggers, subjects, announcements) -> (Set.fromList triggers, List.genericLength subjects, announcements)) conditionals) gathered)

-- CR 506.7: the candidates some per-creature requirement in force names, read
-- off its subject axis alone. Not the creatures of `instances`' pairs: a
-- requirement naming a defender not among `targets` mints no pair (Alluring
-- Siren's ruling) yet still requires the creature to attack
-- (data/scenarios/firkraag-cunning-instigator-rewards-a-creature-required-to-attack-a-player-it-cannot-attack.json).
-- A requirement on the player (RequirementArity.AnySubject) requires no
-- creature. A requirement conditioned on the declaration requires its creatures
-- only when `declared` holds one of its trigger creatures
-- (wars-toll-marks-every-creature-of-the-attacking-opponent-as-having-had-to-attack.json).
-- The untriggered half is a regression fence: such an entry's creatures all stay
-- home, and Filter.HadToAttackThisCombat is asked only of a creature dealing
-- combat damage.
required :: [ObjectId.ObjectId] -> [AttackTarget.AttackTarget] -> Set.Set ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId
required candidates targets declared gs =
  let gathered = gathering candidates targets gs
      triggered (triggers, _, _) = Foldable.any (\(creature, _) -> Set.member creature declared) triggers
   in Set.fromList
        ( Foldable.concatMap (\(_, _, subjects, _) -> subjects) gathered
            <> Foldable.concatMap (\(_, _, _, conditionals) -> Foldable.concatMap (\entry@(_, subjects, _) -> if triggered entry then subjects else []) conditionals) gathered
        )

-- The walk behind `instances` and `required`: per requirement, its pairs, its
-- groups, the creatures its subject axis names, and, for one conditioned on the
-- declaration, its trigger announcements, its creatures and their pairs.
gathering :: [ObjectId.ObjectId] -> [AttackTarget.AttackTarget] -> GameState.GameState -> [([(ObjectId.ObjectId, AttackTarget.AttackTarget)], [Set.Set (ObjectId.ObjectId, AttackTarget.AttackTarget)], [ObjectId.ObjectId], [([(ObjectId.ObjectId, AttackTarget.AttackTarget)], [ObjectId.ObjectId], [(ObjectId.ObjectId, AttackTarget.AttackTarget)])])]
gathering candidates targets gs =
  let -- Hoisted out of the walk as BlockRequirement.instances hoists them, and
      -- both unforced until some permanent actually declares a requirement.
      anySetter = Projection.anySetsLandSubtype gs
      removed = Projection.abilityRemoval gs
      -- CR 613.1f: what a stored grant gave the permanent, whose gates
      -- Projection.grantedRuleAbilities has asked already, with no CR 612.1
      -- word swap (CR 612.3).
      grantedRules = Projection.grantedRuleAbilities gs
      fromGrant source = mconcat (fmap (fromRequirement source []) (RuleAbilities.attackRequirements (grantedRules source)))
      fromPermanent source = case RuleAbilities.attackRequirements (Projection.ruleAbilitiesOf source gs) of
        -- Every permanent in almost every game.
        [] -> ([], [], [], [])
        requirements ->
          -- CR 305.7's basic-land subtype set, and CR 604.2 against a CR 613.1f
          -- layer-6 removal. BlockRequirement.instances argues why CR 613.6
          -- cannot rescue a requirement that has started to apply, and why CR
          -- 613.11 lets the CR 305.7 gate, liveAfterLayers, read the finished
          -- projection.
          if Projection.liveAfterLayers anySetter source gs
            && not (removed source)
            then
              -- CR 612.1's word swap, computed here rather than hoisted beside
              -- anySetter: readerTextChanges folds the whole
              -- continuous-effect list, and the empty case above already turned
              -- away every permanent that prints no requirement.
              --
              -- The source's changes and not the required creature's: the
              -- subject clause below is printed on the card stating the
              -- requirement.
              mconcat (fmap (fromRequirement source (Projection.readerTextChanges source gs)) requirements)
            else ([], [], [], [])
      -- One whole-board projection and one grant walk for the whole walk, both
      -- unforced until some permanent actually reaches `named`.
      pcs = Projection.projectAll gs
      grants = Projection.controlGrants gs
      -- CR 613.11 puts these effects after every layer, so the affected set is
      -- read against the FULL projection.
      named source subject creature =
        Projection.affectsOn
          pcs
          grants
          source
          creature
          subject
          gs
      controllerOf creature = Projection.controllerOfGiven grants creature gs
      fromRequirement source changes requirement =
        let rewrite affected = if Foldable.null changes then affected else Projection.rewriteAffected changes affected
            creatures = filter (named source (rewrite (AttackRequirement.subject requirement))) candidates
            announcements = do
              creature <- creatures
              target <- admissible source requirement
              pure (creature, target)
         in if not (inForce source changes requirement)
              then ([], [], [], [])
              else case AttackRequirement.arity requirement of
                RequirementArity.EachSubject -> case AttackRequirement.ifAttacking requirement of
                  Nothing -> (announcements, [], creatures, [])
                  -- CR 508.1d's "attacks if some condition is met", the
                  -- condition being that a creature `trigger` names attacks.
                  -- SameController is one entry per controller of a named
                  -- creature, triggered only by that controller's own, and CR
                  -- 805.10b's combined attack does not merge the active team's
                  -- players
                  -- (wars-toll-on-a-shared-team-turn-requires-only-the-attacking-teammate-s-creatures).
                  -- EveryCandidate is one entry over the whole combined attack
                  -- (cr-508-1d-magnetic-web-on-a-shared-team-turn-requires-the-other-teammate-s-magnetised-creature).
                  Just trigger ->
                    let triggering = filter (named source (rewrite trigger)) candidates
                        entry keep =
                          ( (,) <$> filter keep triggering <*> targets,
                            filter keep creatures,
                            filter (keep . fst) announcements
                          )
                        entries = case AttackRequirement.ifAttackingAmong requirement of
                          CandidateScope.SameController -> fmap (\side -> entry ((== side) . controllerOf)) (Set.toList (Set.fromList (fmap controllerOf creatures)))
                          CandidateScope.EveryCandidate -> [entry (const True)]
                     in ([], [], [], entries)
                -- One group per CONTROLLER of a named creature: "each opponent
                -- must attack" is a requirement on each, which CR 805.10b's
                -- combined attack does not merge (Trove of Temptation's ruling
                -- on Two-Headed Giant;
                -- combat-cost/cr-508-1d-805-10b-trove-of-temptation-requires-an-attacker-of-each-teammate).
                -- The object axis narrows WHOM to attack, so splits no group:
                -- any one of that player's announcements against it obeys the
                -- requirement.
                RequirementArity.AnySubject ->
                  ([], Map.elems (Map.fromListWith Set.union (fmap (\announcement -> (controllerOf (fst announcement), Set.singleton announcement)) announcements)), [], [])
      -- CR 508.1d's object axis. An unnarrowed requirement mints a pair per
      -- announcement CR 508.1b admits; a narrowed one mints only the
      -- announcements against the player it names, and nothing when that player
      -- is not among `targets` (Alluring Siren's ruling), so it raises the
      -- maximum by nothing.
      --
      -- No CR 612.1 rewrite, unlike the subject and the gate: RequiredDefender
      -- names its player structurally rather than by any word the source
      -- prints.
      admissible source requirement = case AttackRequirement.object requirement of
        Nothing -> targets
        Just RequiredDefender.ControllerOfAttached ->
          -- Read LIVE off the source's attachment and the host's controller: CR
          -- 613.11 puts this effect after every layer.
          case Game.hostOf source gs >>= \host -> Projection.controllerOf host gs of
            Nothing -> []
            Just pid -> filter (== AttackTarget.OfPlayer pid) targets
        Just RequiredDefender.OpponentWithMostLife ->
          -- Every opponent tied for the lead, since "an opponent with the most
          -- life" names each of them.
          --
          -- Only those in its controller's range: CR 801.11 lets an ability
          -- read no life total beyond it
          -- (docs/decisions/whether-a-neighbor-out-of-range-is-passed-over.md
          -- counts a seat, which is a position and not information).
          case Projection.controllerOf source gs of
            Nothing -> []
            Just you -> case fmap (\pid -> (pid, lifeOf pid gs)) (filter (\pid -> Game.inRangeOf you pid gs) (Game.opponentsOf you gs)) of
              [] -> []
              lives ->
                let best = Foldable.maximum (fmap snd lives)
                    leaders = fmap fst (filter (\(_, life) -> life == best) lives)
                 in filter (\target -> Foldable.any (\pid -> target == AttackTarget.OfPlayer pid) leaders) targets
        Just RequiredDefender.ControllerOrTheirPlaneswalkers ->
          -- CR 306.6 makes "a planeswalker you control" an announcement CR
          -- 508.1b admits at that same seat, so the requirement is obeyed by
          -- either. A battle is never kept: CR 310.9d hands it a protector
          -- rather than a controller.
          case Projection.controllerOf source gs of
            Nothing -> []
            Just you ->
              filter
                ( \target -> case target of
                    AttackTarget.OfPlayer pid -> pid == you
                    AttackTarget.OfPlaneswalker walker -> Projection.controllerOf walker gs == Just you
                    AttackTarget.OfBattle _ -> False
                )
                targets
        Just (RequiredDefender.Noted card) ->
          -- The source's controller's notes (CR 905.2b). A noted player who has
          -- left the game or is not a defending player this combat is pruned by
          -- membership, so no declaration obeys the requirement.
          let noted pid = do
                DraftNote.Player player <- Foldable.toList (maybe Seq.empty (Map.findWithDefault Seq.empty card . Player.draftNotes) (Map.lookup pid (GameState.players gs)))
                pure player
           in case Projection.controllerOf source gs of
                Nothing -> []
                Just you -> filter (\target -> Foldable.any (\pid -> target == AttackTarget.OfPlayer pid) (noted you)) targets
      -- CR 119.1, as an Integer and not the Natural Parun.Engine.Cost.lifeTotalOf
      -- answers with: CR 104.3b lets a total sit below zero until a state-based
      -- action sees it, and a clamp there would order two such seats alike. The
      -- default is unreachable, Game.opponentsOf naming only seats
      -- GameState.players holds.
      lifeOf :: PlayerId.PlayerId -> GameState.GameState -> Integer
      lifeOf pid state = maybe 0 Player.life (Map.lookup pid (GameState.players state))
      -- CR 508.1d's second shape, "or that it attacks if some condition is
      -- met", read as an "as long as" clause (CR 611.3a): a gate that does not
      -- hold mints nothing. The opposite polarity to
      -- CombatRestriction.inForce's "unless".
      --
      -- Projection.fullView and not a bounded one, because CR 613.11 puts this
      -- effect after every layer.
      inForce source changes requirement = case AttackRequirement.while requirement of
        Nothing -> True
        Just condition ->
          Condition.holds
            (Projection.fullView gs)
            (Projection.sourceContext gs (Projection.controllerOf source gs) source)
            gs
            source
            (if Foldable.null changes then condition else Projection.rewriteCondition changes condition)
      -- CR 508.1d again, off the stored carrier. No CR 305.7 or CR 604.2 gate
      -- and no CR 612.1 rewrite: a resolution-created requirement has outlived
      -- its source's text (CR 611.2).
      --
      -- Pruned by membership as the printed pairs are, a planeswalker target
      -- that has left or changed control included (Gideon Jura's ruling).
      -- Liveness is not re-asked here and must not be: a player who leaves
      -- after CR 703.4h settled the designation stays a defending player, CR
      -- 800.4e dropping the damage, not the attack.
      --
      -- A row whose window has not begun (Expiry.begun) requires nothing yet. A
      -- Matching class is read against the live board (CR 611.2c). A row naming
      -- no defender mints a pair per target.
      fromStored active =
        let obeying = maybe targets (\target -> filter (== target) targets) (ActiveAttackRequirement.defender active)
            creatures = RestrictedCreatures.covered (ActiveAttackRequirement.controller active) (ActiveAttackRequirement.source active) (ActiveAttackRequirement.attacker active) candidates gs
            begun = Expiry.begun gs (ActiveAttackRequirement.expiry active)
         in ( if begun
                then do
                  creature <- creatures
                  target <- obeying
                  pure (creature, target)
                else [],
              [],
              if begun then creatures else [],
              []
            )
      -- CR 701.15b, off the THIRD carrier (Object.goadedBy). TWO requirements
      -- per goader (CR 701.15c), and neither is a CR 508.1c restriction: both
      -- say "if able", so a board admitting no announcement that obeys the
      -- second leaves it unmet rather than making the declaration illegal.
      --
      -- The first mints a pair per target. The second mints one per target that
      -- IS another player: attacking a planeswalker or a battle is not
      -- attacking a player (CR 508.1b).
      --
      -- No CR 305.7 or CR 604.2 gate and no CR 612.1 rewrite: goad is a
      -- designation the game remembers rather than text a permanent still
      -- prints, and a static ability's goad arrives through the projection,
      -- which gated it already.
      fromGoad creature =
        ( do
            goader <- Set.toList (Goad.goadedBy creature gs)
            fmap (\target -> (creature, target)) targets
              <> fmap (\target -> (creature, target)) (filter (\target -> target /= AttackTarget.OfPlayer goader && isPlayer target) targets),
          [],
          Monad.guard (not (Set.null (Goad.goadedBy creature gs))) *> [creature],
          []
        )
      isPlayer target = case target of
        AttackTarget.OfPlayer _ -> True
        AttackTarget.OfPlaneswalker _ -> False
        AttackTarget.OfBattle _ -> False
      gathered =
        fmap (\source -> fromPermanent source <> fromGrant source) (Set.toList (GameState.battlefield gs))
          <> fmap fromStored (StoredEffects.attackRequirements (GameState.stored gs))
          <> fmap fromGoad candidates
   in gathered
