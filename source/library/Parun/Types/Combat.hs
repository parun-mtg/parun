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
data Combat = MkCombat
  { attackers :: Map.Map ObjectId.ObjectId AttackTarget.AttackTarget,
    -- | Each attacker's blockers, unordered: there is no damage assignment order (CR 510.1c).
    blockers :: Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId),
    -- | CR 510.4: who had first or double strike as the first damage step began; Nothing before it.
    --
    -- Stored, since the CR 510.3 window between the two steps can change a
    -- keyword. Damage.dealCombatDamage reads it for the exclusion and double
    -- strike live.
    struckFirst :: Maybe (Set.Set ObjectId.ObjectId),
    -- | Whether the regular combat damage step has been, so that the next is last strike's (Unstable).
    struckRegular :: Bool,
    -- | CR 506.4: who controlled each attacker and blocker as it joined combat, by creature.
    --
    -- Stored: control is derived (layer 2), and nothing else remembers the
    -- earlier value.
    joinedUnder :: Map.Map ObjectId.ObjectId PlayerId.PlayerId,
    -- | CR 802.2a: by attacker, the defending player its CR 508.1b target named when chosen.
    --
    -- Stored, since CR 506.4 removes a planeswalker whose controller changes
    -- and CR 802.2a names the earlier seat. For a battle that seat is its
    -- protector (CR 310.9d).
    --
    -- Keyed by the attacker, since another creature may join attacking the same
    -- permanent under its new controller (CR 508.4). Written beside every aim
    -- in `attackers`.
    attackedUnder :: Map.Map ObjectId.ObjectId PlayerId.PlayerId,
    -- | CR 506.4: by attacker, who controlled the attacked battle when it was chosen.
    --
    -- Not attackedUnder, which for a battle holds its protector (CR 310.9d,
    -- 310.9f). A planeswalker gets an entry only when it is a battle too, which
    -- tells CR 506.4e's second sentence it was one.
    --
    -- Written beside attackedUnder; Parun.Engine.Combat.noteAttackingNothing
    -- also writes the late planeswalker entry.
    attackedControlledBy :: Map.Map ObjectId.ObjectId PlayerId.PlayerId,
    -- | CR 506.4: by attacker, the first protector of a battle attacked as a planeswalker.
    --
    -- Not attackedUnder, whose seat for a planeswalker announcement is the
    -- controller (CR 508.5). Written at the first CR 117.5 moment the permanent
    -- is a battle with a protector
    -- (docs/synthetic-readings/whether-an-attacked-battles-first-protector-is-a-changed-one.md).
    attackedProtectedBy :: Map.Map ObjectId.ObjectId PlayerId.PlayerId,
    -- | CR 508.8: the CR 508.1b targets of creatures declared or put in attacking this phase.
    --
    -- Monotone within the phase, unlike `attackers`: CR 506.4's removal leaves
    -- it untouched.
    attacked :: Set.Set AttackTarget.AttackTarget,
    -- | CR 508.3b / 508.4: the targets a creature was declared attacking this phase.
    --
    -- A creature put onto the battlefield attacking never "attacked"
    -- (CR 508.4), so anything asking whether a player or permanent was attacked
    -- this combat phase reads this and not `attacked`.
    declaredAttacked :: Set.Set AttackTarget.AttackTarget,
    -- | CR 508.1b / 805.10a: `declaredAttacked` split by the attacking player, for "you attacked".
    --
    -- Written beside `declaredAttacked`, the union of its values, which under
    -- shared team turns cannot answer for one player (CR 805.10c).
    declaredAttackedBy :: Map.Map PlayerId.PlayerId (Set.Set AttackTarget.AttackTarget),
    -- | CR 508.6: the targets a creature was declared attacking this step.
    --
    -- Cleared as every step ends (Parun.Engine.Engine.endStep), not by
    -- clearCombat: any step can be skipped (CR 500.11), and with it a reset
    -- sitting there.
    declaredAttackedThisStep :: Set.Set AttackTarget.AttackTarget,
    -- | CR 508.1a: the creatures declared as attackers this combat phase, removed ones included.
    --
    -- Written before CR 508.1j's payment, for a toll to read;
    -- GameEvent.AttackerDeclared comes only after it (CR 508.1k). An unpayable
    -- toll rewinds it, and a creature the toll took off the battlefield is
    -- dropped.
    --
    -- Not written by putOntoBattlefieldAttacking: such a creature was never
    -- declared (CR 508.4).
    declaredAttackers :: Set.Set ObjectId.ObjectId,
    -- | CR 509.1a: the creatures declared as blockers this combat phase.
    --
    -- Written before CR 509.1f's payment, since a fellow chosen blocker is not
    -- blocking until after it (CR 509.1g). An unpayable toll rewinds it, and a
    -- creature the toll took off the battlefield is dropped.
    --
    -- Not written by putOntoBattlefieldBlocking (CR 509.4).
    declaredBlockers :: Set.Set ObjectId.ObjectId,
    -- | CR 506.7: creatures able and required to attack (CR 508.1d) as attackers were declared.
    --
    -- Per creature: a requirement on a player adds nothing (Firkraag, Cunning
    -- Instigator's ruling), nor does a later goad or a creature put onto the
    -- battlefield attacking (CR 508.4c).
    hadToAttack :: Set.Set ObjectId.ObjectId,
    -- | CR 506.8b: whether this combat phase's declare blockers step has declared blockers.
    --
    -- Written ahead of declareBlockers' "nothing is attacking" short-circuit,
    -- since the window opens either way. Stored, since a skipped step never
    -- opens it (CR 506.8f).
    blockersDeclared :: Bool,
    -- | CR 506.4c: the attacking creatures whose CR 508.1b target was removed from combat.
    --
    -- Stored, since CR 506.4 lists events: a control change undone later leaves
    -- the permanent removed. Readers also derive it live, for the time between
    -- samples.
    attackingNothing :: Set.Set ObjectId.ObjectId,
    -- | CR 509.1g: creatures blocking no attacker still in combat, dealing no damage (CR 510.1d).
    blockingNothing :: Set.Set ObjectId.ObjectId,
    -- | CR 508.5: for each creature removed from combat, the defending player it was attacking.
    --
    -- Written wherever a creature leaves combat:
    -- Parun.Engine.Game.removeFromCombat and ceaseCombat, and
    -- Parun.Engine.Departure.objectsLeaveWith (CR 800.4a).
    --
    -- (data/scenarios/remove-counter/cr-508-5-bounced-with-its-trigger-on-the-stack-its-target-is-still-the-defending.json)
    removedDefending :: Map.Map ObjectId.ObjectId PlayerId.PlayerId,
    -- | The players who may be attacked this combat, in APNAP order (CR 101.4, CR 802.4, CR 802.5).
    --
    -- Settled at each beginning of combat step (CR 507.1, CR 802.2), so a
    -- second combat phase settles it again. Empty means no attack is possible.
    -- Read through Parun.Engine.Defender.defendingPlayers.
    --
    -- A turn whose active player has left still fills it (CR 800.4h;
    -- data/scenarios/departed-active-player-choice-passes-on.json).
    defenders :: [PlayerId.PlayerId],
    -- | CR 802.2 / 811.4: the defending players no creature may attack, in APNAP order.
    --
    -- Read through Parun.Engine.Defender.designatedPlayers.
    barred :: [PlayerId.PlayerId],
    -- | CR 702.22c: the attacking bands announced at CR 508.1e, each of two or more attackers.
    --
    -- Never narrowed here: a band outlasts its members' banding (CR 702.22e),
    -- and CR 702.22f's removal is read through Parun.Engine.Game.bandmatesOf.
    bands :: [Set.Set ObjectId.ObjectId],
    -- | CR 509.1 / 700.3: while blocks are made from piles, each piled creature's attackers.
    --
    -- Nothing outside Parun.Engine.Combat.declareBlockers, which writes and
    -- clears it.
    pileBlocks :: Maybe (Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)),
    -- | CR 509.1h: every creature that has blocked each attacker this combat, by the attacker.
    --
    -- Keeps what `blockers` loses as blockers leave combat.
    blockedBy :: Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)
  }
  deriving (Eq, Ord, Show)
