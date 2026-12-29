{-# LANGUAGE Safe #-}

module Parun.Types.Combat where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | The current combat (CR 508/509). Cleared as the end of combat step ENDS
-- (CR 511.3), not as it begins, so every field here reads live for the whole of
-- that step.
--
-- A record rather than flat GameState fields because combat state has a
-- LIFETIME the other fields do not -- one combat phase -- and something has to
-- reset it as a unit.
data Combat = MkCombat
  { attackers :: Map.Map ObjectId.ObjectId AttackTarget.AttackTarget,
    -- | A Set per attacker, and never a single blocker: multi-blocking is legal
    -- from day one, and fixed arity is the recurring root cause (design doc
    -- §2.11).
    --
    -- UNORDERED, deliberately. Damage assignment order was REMOVED from the
    -- game -- the rules glossary lists it as Obsolete, and CR 510.1c divides
    -- damage among blockers as its controller chooses, with no ordering.
    -- Storing an order would model a rule that does not exist. Lethal-in-order
    -- survives only inside trample (CR 702.19b), where it belongs to that
    -- keyword.
    blockers :: Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId),
    -- | CR 510.4: which attackers and blockers had first strike or double strike
    -- as the FIRST combat damage step began. Nothing while that step has not
    -- happened; Just once it has, so the second combat damage step knows who is
    -- excluded and the step router knows a second step already ran. Reset at
    -- CR 511 (end of combat).
    --
    -- Stored, not re-derived: layer 6 means "had it then" and "has it now" come
    -- apart, and the CR 510.3 window between the two steps can change a keyword.
    -- Damage.dealCombatDamage reads this snapshot for the exclusion and reads
    -- DOUBLE strike live, which is what CR 510.4 says verbatim.
    struckFirst :: Maybe (Set.Set ObjectId.ObjectId),
    -- | CR 506.4: who controlled each combatant AS IT JOINED combat -- the
    -- comparand for "if its controller changes". Keyed by the creature,
    -- attackers and blockers alike.
    --
    -- Stored, not re-derived: control is DERIVED (layer 2), and nothing else in
    -- the game state remembers the earlier value. The ACTIVE PLAYER and
    -- Combat.defenders do not answer it, CR 802.2 making several players
    -- defenders at once.
    joinedUnder :: Map.Map ObjectId.ObjectId PlayerId.PlayerId,
    -- | CR 802.2a: the defending player each attacking creature's CR 508.1b
    -- target named AS IT JOINED combat. Stored for joinedUnder's reason: CR
    -- 506.4 removes the attacked planeswalker from combat the moment its
    -- controller changes, and rule 802.2a names the seat it had BEFORE that.
    --
    -- Keyed by the ATTACKER, since another creature may be put onto the
    -- battlefield attacking the same permanent under its new controller (CR
    -- 508.4).
    --
    -- Written by the two writers of `attackers` and pruned by
    -- Parun.Engine.Game.removeFromCombat. Read by
    -- Parun.Engine.Defender.playerOfAttacker, and by
    -- Parun.Engine.Combat.noteAttackingNothing and
    -- Parun.Engine.Projection.View.viewOfCharacteristics as CR 506.4's
    -- comparand for a changed controller or, for a battle, a changed protector
    -- (CR 310.9d).
    attackedUnder :: Map.Map ObjectId.ObjectId PlayerId.PlayerId,
    -- | CR 506.4 for an attacked BATTLE: who controlled it as the attacking
    -- creature joined combat -- the comparand for "if its controller ...
    -- changes".
    --
    -- SEPARATE from attackedUnder, which for a battle holds its PROTECTOR (CR
    -- 310.9d, 310.9f). A planeswalker gets an entry only when it is a battle
    -- too, as its attacker joins combat or any time after, the entry being what
    -- tells CR 506.4e's second sentence it was one.
    --
    -- Keyed by the ATTACKER, and written, pruned and read as attackedUnder is;
    -- noteAttackingNothing also writes the late planeswalker entry.
    attackedControlledBy :: Map.Map ObjectId.ObjectId PlayerId.PlayerId,
    -- | CR 506.4 for a battle attacked AS A PLANESWALKER: who protected it
    -- when it was first seen attacked as a battle -- the comparand for "if its
    -- ... protector changes".
    --
    -- SEPARATE from attackedUnder for attackedControlledBy's reason, mirrored:
    -- a battle announcement's seat already IS the protector (CR 310.9d), while
    -- a planeswalker announcement's is the controller (CR 508.5), which a
    -- protector change leaves where it was (CR 310.9f). Holds an entry only for
    -- a planeswalker announcement whose permanent is a battle with a protector,
    -- from the first CR 117.5 moment it is one
    -- (docs/synthetic-readings/whether-an-attacked-battles-first-protector-is-a-changed-one.md).
    --
    -- Keyed by the ATTACKER for attackedControlledBy's reason. Written and
    -- read by Parun.Engine.Combat.noteAttackingNothing, pruned by
    -- Parun.Engine.Game.removeFromCombat, and read live by
    -- Parun.Engine.Projection.View.attackedProtectorHeld.
    attackedProtectedBy :: Map.Map ObjectId.ObjectId PlayerId.PlayerId,
    -- | CR 508.8: WHAT has been attacked this combat phase -- the CR 508.1b
    -- target of each creature declared as an attacker or put onto the
    -- battlefield attacking. Written by Parun.Engine.Combat.declareAttackers
    -- and Parun.Engine.Combat.putOntoBattlefieldAttacking, and by nothing else.
    --
    -- Monotone within the phase, unlike `attackers`: CR 506.4's removal leaves
    -- a creature's having been declared untouched.
    --
    -- Read as EMPTINESS by CR 508.8's skip of the declare blockers and combat
    -- damage steps (Parun.Engine.Combat.skipEmptyCombat), every joining
    -- creature having exactly one target.
    attacked :: Set.Set AttackTarget.AttackTarget,
    -- | CR 508.3b / 508.4: the targets a creature was DECLARED attacking.
    -- declareAttackers adds to this and to `attacked`;
    -- putOntoBattlefieldAttacking adds only to `attacked`.
    --
    -- CR 508.8 counts both, but CR 508.4 says a creature put onto the
    -- battlefield attacking never "attacked", for trigger events AND EFFECTS.
    -- So anything asking whether a PLAYER OR PERMANENT was attacked THIS COMBAT
    -- PHASE (CR 702.121a, Filter.DeclaredAttackedThisCombat) reads this one or
    -- its per-player split below.
    --
    -- Never cleared within the phase, as `attacked` is not. A reader wanting
    -- one STEP wants the field below.
    declaredAttacked :: Set.Set AttackTarget.AttackTarget,
    -- | CR 508.1b / 805.10a: `declaredAttacked` split by the attacking player
    -- whose creatures were declared at each target -- "you attacked", which
    -- Parun.Engine.Quantity's OpponentsAttacked arm (AttackWindow.ThisCombat) and a slotted
    -- Filter.DeclaredAttackedThisCombat ask. Under the shared team
    -- turns option each player on the active team is an attacking player, so the
    -- whole record cannot answer for one of them (CR 805.10c).
    --
    -- Written beside `declaredAttacked`, with its lifetime; the union of its
    -- values is that field.
    declaredAttackedBy :: Map.Map PlayerId.PlayerId (Set.Set AttackTarget.AttackTarget),
    -- | CR 508.6: the targets a creature was declared attacking THIS STEP --
    -- "you've been attacked this step" (Rally the Troops on the casting side,
    -- Kongming's Contraptions on the activation side), read by
    -- Parun.Engine.Turn.attackedThisStep.
    --
    -- Written by declareAttackers in the same update as `declaredAttacked`, so
    -- CR 508.4's exclusion of a creature put onto the battlefield attacking
    -- carries over verbatim; what differs is only the lifetime.
    --
    -- CLEARED AS EVERY STEP ENDS, in Parun.Engine.Engine.endStep, and
    -- not by clearCombat: CR 500.1's step is the span the clause names, and CR
    -- 511.3's is a phase. Every step and not just combat's, because CR 500.11
    -- lets any step be skipped, and a reset sitting on one step's path outlives
    -- the turn in which that step never happens.
    declaredAttackedThisStep :: Set.Set AttackTarget.AttackTarget,
    -- | CR 508.1a: the creatures DECLARED as attackers this combat phase
    -- (Hollow Warrior), keyed by the CREATURE. Monotone, unlike `attackers`: CR
    -- 506.4's removal does not undo having been declared.
    --
    -- Written by Parun.Engine.Combat.attemptAttackDeclaration BEFORE CR
    -- 508.1j's payment, which Hollow Warrior needs and which is why this is not
    -- a fold over GameEvent.AttackerDeclared: CR 508.1k records the attack
    -- after the toll is paid. An unpayable toll rewinds the write, and a
    -- creature the paid toll took off the battlefield is dropped from it.
    --
    -- NOT written by putOntoBattlefieldAttacking: such a creature was never
    -- declared (CR 508.4).
    declaredAttackers :: Set.Set ObjectId.ObjectId,
    -- | CR 509.1a: the creatures DECLARED as blockers this combat phase, keyed
    -- by the BLOCKER.
    --
    -- Written by Parun.Engine.Combat.attemptBlockDeclaration before CR 509.1f's
    -- payment: CR 509.1g makes the chosen creatures blocking only after it, so
    -- a fellow chosen blocker looks unblocking to a toll being paid for
    -- another. Rewound if the toll cannot be paid, and a creature the paid toll
    -- took off the battlefield is dropped from it.
    --
    -- NOT written by putOntoBattlefieldBlocking (CR 509.4).
    declaredBlockers :: Set.Set ObjectId.ObjectId,
    -- | CR 506.7: the creatures able to attack that some effect required to
    -- attack (CR 508.1d) as this combat's attackers were declared, whether or
    -- not they then attacked.
    -- Per creature, so a requirement on a player (Trove of Temptation, a
    -- RequirementArity.AnySubject group) adds nothing, per Firkraag, Cunning
    -- Instigator's ruling. Written by Parun.Engine.Combat.attemptAttackDeclaration
    -- beside `declaredAttackers`, so a goad applied later and a creature put
    -- onto the battlefield attacking (CR 508.4c) never enter it. Read through
    -- Filter.HadToAttackThisCombat.
    hadToAttack :: Set.Set ObjectId.ObjectId,
    -- | CR 506.8b: has this combat phase's declare blockers step declared
    -- blockers? Written at the TOP of Parun.Engine.Combat.declareBlockers, ahead
    -- of its "nothing is attacking" short-circuit, since the window opens whether
    -- or not any blocker is declared. Stored rather than derived: a phase whose
    -- step was skipped never opens it (CR 506.8f), which the current phase cannot
    -- say.
    blockersDeclared :: Bool,
    -- | CR 506.4c: the attacking creatures that are "not attacking any player,
    -- planeswalker, or battle", their CR 508.1b target having been removed from
    -- combat. Keyed by the ATTACKER, since another creature may be put onto the
    -- battlefield attacking the same permanent (CR 508.4).
    --
    -- Stored, not re-derived: CR 506.4 lists EVENTS, so a control change undone
    -- later in the same combat leaves the permanent removed, where asking
    -- whether it is attackable NOW would put it back.
    --
    -- Written by Parun.Engine.Combat.noteAttackingNothing and pruned by
    -- Parun.Engine.Game.removeFromCombat. Readers
    -- (Parun.Engine.Damage.combatRecipient,
    -- Parun.Engine.Projection.View.viewOfCharacteristics) also derive it live:
    -- the record makes the answer stick between samples, the derivation answers
    -- within one.
    attackingNothing :: Set.Set ObjectId.ObjectId,
    -- | CR 509.1g: the blocking creatures no longer blocking any attacker still
    -- in combat, because every attacker they blocked was removed from combat --
    -- still blocking creatures, since only their own removal ends that. Keyed by
    -- the BLOCKER, for `blockers` is keyed by the attacker whose removal drops
    -- the key. Written and pruned by Parun.Engine.Game.removeFromCombat, pruned
    -- by Parun.Engine.Game.ceaseCombat, read by
    -- Parun.Engine.Game.isBlocking and Parun.Engine.Combat.combatants. Nothing
    -- here deals combat damage (CR 510.1d).
    blockingNothing :: Set.Set ObjectId.ObjectId,
    -- | CR 508.5's second sentence: for each creature removed from combat this
    -- combat, the defending player it was attacking before it was removed.
    -- Written by Parun.Engine.Game.removeFromCombat and ceaseCombat (and CR
    -- 800.4a's Parun.Engine.Departure.objectsLeaveWith), read by
    -- Parun.Engine.Defender.defendingPlayerOf and Parun.Engine.Count.lastKnownView.
    -- Parun.RemoveCounterSpec's bounced Sensational Spider-Man proves it.
    removedDefending :: Map.Map ObjectId.ObjectId PlayerId.PlayerId,
    -- | Who is defending the combat phase in progress, in APNAP order (CR
    -- 101.4) -- the order CR 802.4 has them declare blockers in and CR 802.5
    -- has them assign combat damage in.
    --
    -- A LIST: the beginning of combat step settles one player under CR 507.1
    -- (chosen, CR 703.4h) and every opponent under CR 802.2. CR 802.2a's "a
    -- defending player" is resolved per attacking creature by
    -- Parun.Engine.Defender.playerOf.
    --
    -- Settled per beginning of combat step and cleared with the rest of the
    -- record, so a turn with a second combat phase (CR 500.8) settles it again.
    --
    -- Empty also means NO ATTACK IS POSSIBLE, what CR 507.1 leaves with no
    -- candidate to choose. A turn whose active player has left still fills the
    -- field, CR 800.4h giving that choice to the next player in turn order --
    -- proved by data/scenarios' "CR 800.4h a turn whose active player has left
    -- puts the choice to the next player in turn order".
    --
    -- Read through Parun.Engine.Defender.defendingPlayers rather than directly.
    --
    -- Only the defending players who MAY BE ATTACKED: CR 811.4's opponents not
    -- seated next to the attacker are `barred` below instead.
    defenders :: [PlayerId.PlayerId],
    -- | CR 802.2 / 811.4: the defending players no creature may attack, in APNAP
    -- order. Empty outside Alternating Teams. Read through
    -- Parun.Engine.Defender.designatedPlayers, for a reference to "defending
    -- player" with no attacking creature to resolve it (CR 802.2a, Yare).
    barred :: [PlayerId.PlayerId],
    -- | CR 702.22c: the attacking bands announced at CR 508.1e, each a set of
    -- two or more attackers, no creature in two. CR 702.22e keeps a band
    -- whatever later happens to its members' banding; CR 702.22f's removal is
    -- read rather than written, Parun.Engine.Game.bandmatesOf narrowing each
    -- band to the creatures still in `attackers`. Written by
    -- Parun.Engine.Combat.attemptAttackDeclaration alone.
    bands :: [Set.Set ObjectId.ObjectId],
    -- | CR 509.1 / 700.3 / Camouflage: while a defending player's blockers are
    -- made from piles, each creature put in a pile mapped to the attackers its
    -- piles were assigned. Nothing while blockers are declared as usual. Written
    -- and cleared by Parun.Engine.Combat.declareBlockers around the defending
    -- players' declarations, and read by Parun.Engine.Combat.blockScopeGiven.
    pileBlocks :: Maybe (Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)),
    -- | CR 509.1h: every creature that has blocked each attacker this combat,
    -- keyed by the attacker. The history `blockers` loses as blockers leave
    -- combat, monotone within the combat, and read by
    -- Parun.Engine.Combat.removeUnblocking for "had become blocked by only that
    -- creature this combat" (Balduvian Warlord's 2006-07-15 ruling).
    blockedBy :: Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)
  }
  deriving (Eq, Ord, Show)
