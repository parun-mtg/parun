{-# LANGUAGE Safe #-}

-- CR 508.1d / 613.11: the continuous effects that REQUIRE an attack. The twin
-- of Parun.Engine.BlockRequirement on the other side of the combat phase, and
-- one of the modules on the axis CR 613.11 reaches past the layer system. None
-- is a layer, and no layer of Parun.Engine.Projection rewrites them.
--
-- The only reader of Parun.Types.AttackRequirement, of
-- Parun.Types.ActiveAttackRequirement and of Object.goadedBy -- the printed
-- carrier, the stored one and CR 701.15b's designation, where
-- Parun.Engine.BlockRequirement has only the first two. Parun.Engine.Combat asks
-- for requirement INSTANCES -- bare (attacker, target) pairs -- and never learns
-- which card produced one, nor which carrier.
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

-- CR 508.1d: every requirement in force right now, INSTANTIATED against the
-- (creature, target) pairs the active player may declare -- as a weight on one
-- pair where the sentence states a requirement per creature, and as a SET of
-- pairs where it states one over them all.
--
-- Keyed by the pair, because CR 508.1d counts requirements being OBEYED by a
-- particular declaration, and a declaration obeys an instance exactly when it
-- attacks with that creature and announces that target for it (CR 508.1b) -- so
-- each one must stay identifiable against the declaration it is checked against.
-- Per CREATURE, not per ability: CR 508.1d checks each creature the active
-- player controls, so one Curse over three able creatures is three requirements.
--
-- A MULTISET and not a set, because the rule counts requirements rather than
-- creatures: a Berserkers of Blood Ridge ("this creature attacks each combat if
-- able") under a Curse of the Nightly Hunt is two requirements on that creature
-- and one on each other creature the cursed player controls, so under a Silent
-- Arbiter's bound of one only the Berserkers attains the maximum. Proved by
-- boundedDeclarationSpec's "two requirements on ONE creature count twice".
-- BlockRequirement.instances is the twin, on its own pairs.
--
-- The multiplicity counts DISTINCT REQUIREMENTS, not gathering events: the
-- battlefield walk is over a Set, `candidates` and `targets` are duplicate-free
-- (Combat filters the first from that same Set and derives the second from
-- Combat.attackTargets), and fromRequirement filters `candidates` once per
-- requirement -- so a pair is emitted exactly once per requirement naming it,
-- and two Curses are two sources and therefore two emissions.
--
-- `candidates` is CR 508.1a's chosen-from set, and it carries the "if able" of
-- "attacks each combat if able". `targets` is CR 508.1b's announcement list.
-- Both are passed IN rather than computed here, as BlockRequirement
-- takes its `able` predicate and its `attackers`, so this module never learns
-- the restrictions.
--
-- A requirement that does NOT name its object mints one pair per target, which
-- is Curse of the Nightly Hunt's "attack each combat if able" and the posture
-- BlockRequirement.instances takes for an absent axis. CR 508.1b caps how many
-- of those one creature can obey at one -- a creature attacks a single target --
-- so attacking anything attains that requirement's maximum.
--
-- What the instance multiset is NOT is CR 508.1d's maximum. Its total is an
-- upper bound on it, and Combat.attackCeilingGiven is what turns the bound into the
-- number: a creature restricted by its declaration's SIZE (Bonded Construct) is
-- a candidate and mints an instance, yet the declaration obeying every instance
-- at once can be one no player may make. The bound and the maximum coincide on a
-- board with no such card, which is the case attackCeiling's search reduces to
-- when no restriction binds.
--
-- The GROUP half is Parun.Types.RequirementArity.AnySubject -- "each opponent
-- must attack with at least one creature each combat if able", one requirement
-- per opponent, obeyed by any single announcement in that player's set. Its
-- atoms are announcements and not creatures because CR 508.1d is obeyed by an
-- ANNOUNCEMENT rather than by attacking as such -- the object axis narrows
-- which announcements count, so a group narrowed on that axis is a set of pairs
-- and not a set of creatures.
-- Trove of Temptation is the printing that is both at once, and
-- data/scenarios/combat-cost/cr-508-1d-trove-of-temptation-is-obeyed-by-attacking-its-controller-s-planeswalker-not-carol.json proves it.
--
-- A FENCE on both halves, because nothing else is one: attackCeiling's flow is
-- over the pairs, and exact only while a pair requirement is a weight on
-- ONE (creature, target) pair, so that the pair half of a declaration's
-- obedience is a sum of independent non-negative terms. The group half is exact
-- only because the search pins a WITNESS announcement per group and scans the
-- rest, which costs a factor per DISTINCT group. A third arity -- one obeyed by
-- some number of subjects between one and all -- is neither, and -Werror would
-- say nothing. Re-derive the argument at Combat.attackCeilingGiven before adding
-- one.
--
-- No `able` predicate BESIDE the candidate list, where the blocking twin has
-- one: there, CR 509.1b's restrictions are pairwise (flying, fear) and cannot
-- be decided per blocker. Every attacking restriction parun models is either per
-- creature -- already inside Combat.canAttack -- or about the whole declaration,
-- which no per-creature predicate could carry either.
instances :: [ObjectId.ObjectId] -> [AttackTarget.AttackTarget] -> GameState.GameState -> Requirement.Instances (ObjectId.ObjectId, AttackTarget.AttackTarget)
instances candidates targets gs =
  let gathered = gathering candidates targets gs
   in Requirement.gather
        (Foldable.concatMap (\(atoms, _, _, _) -> atoms) gathered)
        (Foldable.concatMap (\(_, sets, _, _) -> sets) gathered)
        []
        (Foldable.concatMap (\(_, _, _, conditionals) -> fmap (\(triggers, subjects, announcements) -> (Set.fromList triggers, List.genericLength subjects, announcements)) conditionals) gathered)

-- CR 506.7: the candidates some per-creature requirement in force names, read
-- off its SUBJECT axis alone. Not the creatures of `instances`' pairs: a
-- requirement naming a defender not among `targets` mints no pair (Alluring
-- Siren's ruling) yet still requires the creature to attack. A requirement on
-- the player (RequirementArity.AnySubject, Trove of Temptation) requires no
-- creature. Proved by the Firkraag, Cunning Instigator scenario whose Alluring
-- Siren names a player the creature cannot attack (CR 803.1a). A requirement
-- conditioned on the declaration (War's Toll) requires its creatures only when
-- `declared` holds one of its trigger creatures, proved by the War's Toll
-- scenario marking every creature as having had to attack. The untriggered
-- half is a fence: an entry's triggers are every creature of its side, so an
-- untriggered entry's creatures all stay home, and
-- Filter.HadToAttackThisCombat's one reader (Firkraag, Cunning Instigator) asks
-- it of a creature dealing combat damage.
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
      -- word swap (CR 612.3) -- CombatRestriction.gathered's reading.
      grantedRules = Projection.grantedRuleAbilities gs
      fromGrant source = mconcat (fmap (fromRequirement source []) (RuleAbilities.attackRequirements (grantedRules source)))
      fromPermanent source = case RuleAbilities.attackRequirements (Projection.ruleAbilitiesOf source gs) of
        -- Every permanent in almost every game.
        [] -> ([], [], [], [])
        requirements ->
          -- The same two ability losses BlockRequirement.instances asks
          -- about: CR 305.7's basic-land subtype set, and CR 604.2 against a
          -- CR 613.1f layer-6 removal. Why CR 613.6 cannot rescue a
          -- requirement that has started to apply is argued there. Why CR
          -- 613.11 also lets the CR 305.7 gate, liveAfterLayers, read the
          -- finished projection is argued there too.
          if Projection.liveAfterLayers anySetter source gs
            && not (removed source)
            then
              -- CR 612.1's word swap over the source's own text, computed HERE
              -- rather than hoisted beside anySetter, the placement
              -- CombatRestriction.restricted argues for: readerTextChanges
              -- folds the whole continuous-effect list, and the empty case above
              -- already turned away every permanent that prints no requirement.
              --
              -- The SOURCE's changes and not the required creature's: CR 612.1
              -- changes the words printed on THAT object, and the subject clause
              -- below is printed on the card stating the requirement.
              mconcat (fmap (fromRequirement source (Projection.readerTextChanges source gs)) requirements)
            else ([], [], [], [])
      -- One whole-board projection and one grant walk for the whole walk, both
      -- unforced until some permanent actually reaches `named`.
      pcs = Projection.projectAll gs
      grants = Projection.controlGrants gs
      -- CR 613.11 puts these effects after every layer, so the affected set is
      -- read against the FULL projection -- the opposite of
      -- Projection.affects's callers inside the layer fold, which read
      -- characteristics as of their own layer.
      named source subject creature =
        Projection.affectsOn
          pcs
          grants
          source
          creature
          subject
          gs
      controllerOf creature = Projection.controllerOfGiven grants creature gs
      -- CR 612.1: a hacked "Swamps attack each combat if able" requires Islands.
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
                  -- creature, triggered only by that controller's own: War's
                  -- Toll's "all creatures that opponent controls" binds the
                  -- subject to the trigger's controller, and CR 805.10b's
                  -- combined attack does not merge the active team's players.
                  -- Proved by the War's Toll shared-team-turns scenario.
                  -- EveryCandidate is one entry over the whole combined attack:
                  -- Magnetic Web's subject names no player, so one teammate's
                  -- magnetised attacker obliges the other's. Proved by the
                  -- Magnetic Web shared-team-turns scenario.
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
                -- on Two-Headed Giant). Proved by the Trove of Temptation
                -- shared-team-turns scenario. The object axis narrows WHOM to
                -- attack, so splits no group: any one of that player's
                -- announcements against it obeys the requirement.
                RequirementArity.AnySubject ->
                  ([], Map.elems (Map.fromListWith Set.union (fmap (\announcement -> (controllerOf (fst announcement), Set.singleton announcement)) announcements)), [], [])
      -- CR 508.1d's OBJECT axis. An unnarrowed requirement mints a pair per
      -- announcement CR 508.1b admits, so any announcement obeys it; a narrowed
      -- one mints only the announcements against the player it names, and
      -- NOTHING at all when that player is not among `targets`. Alluring Siren's
      -- ruling is the same reading fromStored gets from membership: a
      -- requirement to attack a player who cannot be attacked this combat is
      -- obeyed by no declaration and so raises CR 508.1d's maximum by nothing.
      --
      -- No CR 612.1 rewrite, unlike the subject and the gate: RequiredDefender
      -- names its player structurally rather than by any word the source prints,
      -- so Projection.rewriteAffected has nothing to act on.
      admissible source requirement = case AttackRequirement.object requirement of
        Nothing -> targets
        Just RequiredDefender.ControllerOfAttached ->
          -- Read LIVE off the source's attachment and the host's controller (CR
          -- 613.1b's layer 2), for the reason every other field here is: the
          -- Aura can be moved and the host's controller can change, and CR
          -- 613.11 puts this effect after every layer.
          case Game.hostOf source gs >>= \host -> Projection.controllerOf host gs of
            Nothing -> []
            Just pid -> filter (== AttackTarget.OfPlayer pid) targets
        Just RequiredDefender.OpponentWithMostLife ->
          -- CR 109.5 fixes the "your" as the source's controller, and CR 102.3
          -- its opponents; Game.opponentsOf drops a departed seat (CR 102.1), so
          -- a player who has lost is not counted into the maximum they used to
          -- lead. EVERY opponent tied for the lead, not one of them: CR 508.1d
          -- asks whether a declaration attacks a player the requirement names,
          -- and "an opponent with the most life" names each of them.
          --
          -- Only those in its controller's range: CR 801.11 lets an ability read
          -- no life total beyond it (docs/decisions/whether-a-neighbor-out-of-range-is-passed-over.md
          -- counts a seat, which is a position and not information).
          --
          -- Life is read live off the board, as this module reads everything
          -- else: CR 613.11 puts the effect after every layer, so a life total
          -- changing between the beginning of combat and the declaration moves
          -- the requirement with it.
          --
          -- The intersection with `targets` and not a bare seat list, so a
          -- leader who is not a defending player this combat contributes no pair
          -- at all -- the same pruning ControllerOfAttached gets, and Alluring
          -- Siren's ruling read off membership.
          case Projection.controllerOf source gs of
            Nothing -> []
            Just you -> case fmap (\pid -> (pid, lifeOf pid gs)) (filter (\pid -> Game.inRangeOf you pid gs) (Game.opponentsOf you gs)) of
              [] -> []
              lives ->
                let best = Foldable.maximum (fmap snd lives)
                    leaders = fmap fst (filter (\(_, life) -> life == best) lives)
                 in filter (\target -> Foldable.any (\pid -> target == AttackTarget.OfPlayer pid) leaders) targets
        Just RequiredDefender.ControllerOrTheirPlaneswalkers ->
          -- CR 109.5 fixes the "you" as the source's controller, and CR 306.6
          -- makes "a planeswalker you control" an announcement CR 508.1b admits
          -- at that same seat -- so this arm keeps TWO of CR 506.3's three kinds
          -- rather than one, and the requirement is obeyed by either.
          --
          -- Read live off the projection, as every other field here is (CR
          -- 613.11 puts the effect after every layer): a planeswalker changing
          -- controller between the beginning of combat and the declaration moves
          -- with it, and one whose controller is the source's controller enters
          -- the set.
          --
          -- A battle is never kept. CR 310.5 makes it its own kind of
          -- announcement and CR 310.9d hands it a PROTECTOR rather than a
          -- controller, so it is not "a planeswalker you control" whoever
          -- protects it.
          --
          -- Pruned by membership like the two arms above: an announcement CR
          -- 508.1b does not admit this combat is not among `targets`, so it
          -- contributes no pair.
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
          -- CR 109.5 fixes the "you" as the source's controller, whose notes
          -- (CR 905.2b) are read; a noted player who has left the game or is
          -- not a defending player this combat is pruned by membership like
          -- the arms above, so the requirement is obeyed by no declaration.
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
      -- CR 508.1d's second shape -- "or that it attacks if some condition is
      -- met" -- read as an "as long as" clause (CR 611.3a) and asked exactly as
      -- BlockPermission.instances asks its own `while`: a gate that does not
      -- hold mints nothing. The opposite polarity to
      -- CombatRestriction.inForce's "unless", where a gate that holds lifts the
      -- restriction.
      --
      -- Projection.fullView and not a bounded one, because CR 613.11 puts this
      -- effect after every layer, so there is no layer to bound against -- the
      -- answer Projection.abilitiesGiven gives CR 702.178a's gate for the same
      -- reason, and the reason CR 604.7's ban on last known information costs
      -- nothing here.
      --
      -- Asked once per REQUIREMENT rather than per candidate: CR 109.5 fixes the
      -- "you" inside it as the source's controller, so no candidate could change
      -- the answer. The CR 612.1 rewrite is the same one the subject gets, since
      -- both clauses are printed on the source.
      inForce source changes requirement = case AttackRequirement.while requirement of
        Nothing -> True
        Just condition ->
          Condition.holds
            (Projection.fullView gs)
            (Projection.sourceContext gs (Projection.controllerOf source gs) source)
            gs
            source
            (if Foldable.null changes then condition else Projection.rewriteCondition changes condition)
      -- CR 508.1d again, off the STORED carrier. No CR 305.7 or CR 604.2 gate and
      -- no CR 612.1 rewrite, which is the posture BlockRequirement.instances takes
      -- for its stored rows: those three ask what a permanent's TEXT still says,
      -- and a resolution-created requirement has outlived its source's text (CR
      -- 611.2).
      --
      -- Pruned by membership exactly as the printed pairs are: a creature that has
      -- since left the battlefield, or that can no longer attack, is not among
      -- `candidates`, and a player who is not being attacked this combat is not
      -- among `targets` (Combat.declarableTargets walks
      -- Defender.defendingPlayers). So is a planeswalker that has left the
      -- battlefield, stopped being one, or come under the attacking player's
      -- control: Gideon Jura's ruling that such a creature may attack anything
      -- or nothing. Liveness is not re-asked here and must not be:
      -- Combat.attackableOpponents applied it once when CR 703.4h settled
      -- the designation, and a player who leaves AFTER that stays a defending
      -- player -- CR 800.4e drops the damage, not the attack.
      --
      -- A row whose window has not begun (Expiry.begun) requires nothing yet:
      -- Taunt's "during target player's next turn" is stored as the spell
      -- resolves. A Matching class is read against the live board, CR 611.2c,
      -- as Parun.Engine.CombatRestriction.storedSubjects reads a prohibition's.
      --
      -- A row naming no defender mints a pair per target, the posture a printed
      -- requirement naming no object takes above (Courtly Provocateur).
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
      -- CR 701.15b, off the THIRD carrier (Object.goadedBy): a goaded creature
      -- "attacks each combat if able and attacks a player other than the
      -- controller of the permanent, spell, or ability that caused it to be
      -- goaded if able". TWO requirements per goader and not one, which is what
      -- CR 701.15c counts ("doing so creates additional combat requirements"),
      -- and neither of them is a CR 508.1c restriction: both say "if able", so
      -- CR 508.1's maximization is what decides them, and a board admitting no
      -- announcement that obeys the second leaves it unmet rather than making
      -- the declaration illegal.
      --
      -- The first mints a pair per target, the posture a requirement naming no
      -- object takes above. The second mints one per target that IS another
      -- player: attacking a planeswalker or a battle is not attacking a player
      -- (CR 508.1b lists the three separately), so it obeys the first
      -- requirement and not the second. CR 802.2's several defending players are
      -- the other thing that makes the second observable: a goaded creature that
      -- must attack a player other than its goader now has another player to
      -- attack.
      --
      -- Per GOADER, since CR 701.15b names "the controller of the permanent,
      -- spell, or ability that caused it to be goaded" and two goaders exclude
      -- two different seats. Deduplication is Object.goadedBy's, by CR 701.15d.
      --
      -- No CR 305.7 or CR 604.2 gate and no CR 612.1 rewrite, fromStored's
      -- reasons: goad is a designation the game remembers rather than text a
      -- permanent still prints, and a static ability's goad (Koloth, Tribble
      -- Hunter) arrives through the projection, which gated it already. Walks `candidates` rather than the battlefield
      -- because that is the pruning fromStored gets from membership -- only a
      -- creature that can attack can obey either requirement.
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
