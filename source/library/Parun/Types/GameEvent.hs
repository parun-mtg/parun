{-# LANGUAGE Safe #-}

module Parun.Types.GameEvent where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilityPutOntoStack as AbilityPutOntoStack
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.Announced as Announced
import qualified Parun.Types.AttackerBlocked as AttackerBlocked
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.AttackerUnblocked as AttackerUnblocked
import qualified Parun.Types.BecameAttached as BecameAttached
import qualified Parun.Types.BecameAttacked as BecameAttacked
import qualified Parun.Types.BecameBlocking as BecameBlocking
import qualified Parun.Types.BecameDesignated as BecameDesignated
import qualified Parun.Types.BecameTapped as BecameTapped
import qualified Parun.Types.BecameTarget as BecameTarget
import qualified Parun.Types.BecameUnattached as BecameUnattached
import qualified Parun.Types.BlocksDeclared as BlocksDeclared
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.ChoseSecretly as ChoseSecretly
import qualified Parun.Types.ClassLevelChange as ClassLevelChange
import qualified Parun.Types.CoinFlipped as CoinFlipped
import qualified Parun.Types.CommittedCrime as CommittedCrime
import qualified Parun.Types.ControlChanged as ControlChanged
import qualified Parun.Types.Convoking as Convoking
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.CounterChange as CounterChange
import qualified Parun.Types.Countering as Countering
import qualified Parun.Types.CountersPlaced as CountersPlaced
import qualified Parun.Types.Crewing as Crewing
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamagePrevented as DamagePrevented
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.Discarded as Discarded
import qualified Parun.Types.Drew as Drew
import qualified Parun.Types.Enlisted as Enlisted
import qualified Parun.Types.Expended as Expended
import qualified Parun.Types.Exploited as Exploited
import qualified Parun.Types.HalfUnlocked as HalfUnlocked
import qualified Parun.Types.Instructed as Instructed
import qualified Parun.Types.KeptDrawUnrevealed as KeptDrawUnrevealed
import qualified Parun.Types.LandPlayed as LandPlayed
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.Looked as Looked
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaAbilityResolved as ManaAbilityResolved
import qualified Parun.Types.ManaAdded as ManaAdded
import qualified Parun.Types.ManifestedDread as ManifestedDread
import qualified Parun.Types.Mentored as Mentored
import qualified Parun.Types.Milled as Milled
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.MulliganDeclared as MulliganDeclared
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentWasSacrificed as PermanentWasSacrificed
import qualified Parun.Types.PlanarDieRolled as PlanarDieRolled
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerCountersPlaced as PlayerCountersPlaced
import qualified Parun.Types.PlayerCountersRemoved as PlayerCountersRemoved
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Regenerated as Regenerated
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.Saddling as Saddling
import qualified Parun.Types.SecretChoice as SecretChoice
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.SpellWasCopied as SpellWasCopied
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StickerPut as StickerPut
import qualified Parun.Types.TappedForMana as TappedForMana
import qualified Parun.Types.TappedToPay as TappedToPay
import qualified Parun.Types.Transformed as Transformed
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnedFaceUp as TurnedFaceUp
import qualified Parun.Types.TurnedUpOffDeck as TurnedUpOffDeck
import qualified Parun.Types.VentureMarkerEntered as VentureMarkerEntered
import qualified Parun.Types.VoteFinished as VoteFinished
import qualified Parun.Types.Voted as Voted
import qualified Parun.Types.ZoneChange as ZoneChange

-- | CR 608.2i: one entry of the turn-scoped record of what happened. Effects
-- that look back in time read it, so entries are APPENDED by the
-- change-and-emit funnels and never removed by a reader. Each reader keeps its
-- own watermark into TurnRegisters.events; the log itself is cleared only at turn
-- handoff.
data GameEvent
  = -- | CR 400.7: an object moved between zones. The ZoneChange is the RESOLVED
    -- (post-replacement) event, carrying the RESULTING object's id, beside a
    -- strict snapshot of the moved object as it last existed in the zone it LEFT
    -- (CR 608.2h) rather than a re-derivation from the printed card.
    Moved Moved.Moved
  | -- | CR 713.8 / CR 731.3: one of the further OBJECTS a zone change put into
    -- a zone, other than the one the Moved event above already names: a
    -- melded permanent's second card, or any component of a merged one. The
    -- ZoneChange's `departed` is the object that left and `to` is where this
    -- one landed, which CR 903.9c can make a different zone from the Moved
    -- event's.
    --
    -- A separate event so that one permanent leaving is one Moved.
    CardArrived ZoneChange.ZoneChange
  | -- | CR 120 / 510: damage was dealt. The record the CR 704.5h deathtouch
    -- state-based action reads, watermarked rather than drained.
    DamageDealt DamageEvent.DamageEvent
  | -- | CR 615.13: a prevention effect was applied to one or more SIMULTANEOUS
    -- damage events and prevented some or all of that damage. One entry per
    -- prevention effect per batch, that rule's own arity, and never derivable
    -- from DamageDealt above -- CR 615.6 makes a fully prevented event never
    -- happen. Carries the applying instance's CR 614.5 identity, which is what a
    -- card saying "prevented this way" compares against.
    DamagePrevented DamagePrevented.DamagePrevented
  | -- | CR 701.19a / 701.19b: a regeneration replaced a permanent's
    -- destruction, carrying the resolution that created the shield, which
    -- "regenerates this way" compares.
    Regenerated Regenerated.Regenerated
  | -- | CR 603.2b: a phase or step began, on whose turn (the active player). What
    -- both an "at the beginning of each end step" step trigger and a CR 603.7
    -- delayed ability match against.
    StepBegan StepBegan.StepBegan
  | -- | CR 601.2i: a player cast a spell -- the caster, and the spell's STACK
    -- incarnation (CR 601.2a), beside a strict snapshot of that object as the
    -- spell became cast for a CR 608.2i look-back reader. The cast is
    -- the event, so a countered spell still counts, and it is not derivable from
    -- the Moved event the same cast records: CR 707.10's copy reaches the stack
    -- without being cast.
    SpellCast SpellWasCast.SpellWasCast
  | -- | CR 707.10: a copy of a spell was put onto the stack. Not a cast, so no
    -- reader of SpellCast above sees it.
    SpellCopied SpellWasCopied.SpellWasCopied
  | -- | CR 603.3 / 707.10: a triggered ability, or an ability's copy, was put onto the stack.
    AbilityPutOntoStack AbilityPutOntoStack.AbilityPutOntoStack
  | -- | CR 726.1: a player became the monarch, or the head chef. What Palace
    -- Jailer's exile duration and Custodi Lich's trigger key off.
    BecameMonarch (Crowned.Crowned Crown.Crown PlayerId.PlayerId)
  | -- | CR 727.1/727.5: a player took the initiative, recorded whether or not
    -- they already held it -- CR 727.5 re-triggers on a re-take, which is why
    -- this is not GameEvent.BecameMonarch's shape.
    TookInitiative PlayerId.PlayerId
  | -- | CR 701.9a: a card was DISCARDED, by the discarding player, naming the
    -- incarnation the card became (CR 400.7). Emitted by
    -- Parun.Engine.Event.Action.discard, the one funnel every discard goes through, and
    -- distinct from the Moved event the same discard records -- CR 701.9c leaves
    -- a redirected discard a discard all the same. The cause is a FIELD rather
    -- than a sibling constructor, CR 702.29a making a cycle one discard that CR
    -- 702.29d caps at one trigger.
    Discarded Discarded.Discarded
  | -- | CR 701.17a: a player MILLED cards -- one event per instruction per
    -- player, holding every card that player milled at once. Distinct from the
    -- Moved entries the same mill records, for the reason the Discarded arm above
    -- is distinct from its own: surveil (CR 701.25a) and explore (CR 701.44a) bin
    -- a card off a library without milling it.
    Milled Milled.Milled
  | -- | CR 121.1: a player DREW a card, and which of that player's draws this
    -- turn it was -- 1 for the first, counting up, which is what CR 702.94a's
    -- "the first card you've drawn this turn" asks. Recorded only for a draw that
    -- COMPLETED, CR 121.4's draw from an empty library drawing nothing, and
    -- distinct from the Moved event the same draw records (CR 121.5).
    Drew Drew.Drew
  | -- | CR 508.2b: an attacker was DECLARED -- one entry per creature.
    -- Appended by Parun.Engine.Combat.declareAttackers alone, which is what
    -- makes CR 508.3a's exclusion of a creature put onto the battlefield
    -- attacking hold.
    --
    -- The PlayerId is CR 508.5's defending player FOR THIS CREATURE, stamped
    -- at declaration time because Parun.Engine.Event.Binding.eventBindings has
    -- no board. The AttackTarget is CR 508.1b's announcement, which that
    -- player does not answer for a battle (CR 310.9d). The Natural is how many
    -- creatures the same declaration named (CR 506.5), carried because CR
    -- 702.83b scopes "alone" to a combat phase where this log is cleared per
    -- turn.
    AttackerDeclared AttackerDeclared.AttackerDeclared
  | -- | CR 508.3b / 508.3e: a player, planeswalker or battle WAS ATTACKED, and
    -- by whom -- one event per DISTINCT (attacking player, target) pair of
    -- the CR 508.1 declaration, all in one event group. CR 508.3e's per-pair
    -- arity is the event's; CR 508.3b's per-target one is the group's
    -- (Parun.Engine.Event.Trigger.batchScoped).
    BecameAttacked BecameAttacked.BecameAttacked
  | -- | CR 508.3d: a player DECLARED ATTACKERS -- ONE event per CR 508.1
    -- declaration, naming the attacking player, appended by
    -- Parun.Engine.Combat.declareAttackers alone. The third arity a declaration
    -- records, AttackerDeclared (CR 508.3a) and BecameAttacked (CR 508.3b) being
    -- the others, and recorded only where the declaration named at least one
    -- creature.
    AttackersDeclared PlayerId.PlayerId
  | -- | CR 509.1g: a creature BECAME A BLOCKING CREATURE, naming it and one
    -- attacking creature it is blocking -- one event per PAIR, CR 509.3b's
    -- arity.
    --
    -- The payload's producer matters because CR 509.4 makes CR 509.3b's
    -- "blocks a creature" and CR 509.3d's "becomes blocked by a creature"
    -- disagree about a creature put onto the battlefield blocking. Its
    -- blockersBefore is the only record of what was blocking the attacker
    -- before this arrival.
    BecameBlocking BecameBlocking.BecameBlocking
  | -- | CR 509.1h: an attacking creature BECAME a blocked creature -- one
    -- event per attacker, CR 509.3c's arity. Recorded for a creature put
    -- onto the battlefield blocking only where CR 509.3c's "was an unblocked
    -- creature at that time" holds.
    --
    -- Carries how many blockers there were at this becoming (CR 509.3e), since
    -- Combat.blockers would be a stale read when the condition is scanned (CR
    -- 603.3). The PlayerId is CR 508.5's defending player for this attacker,
    -- stamped for AttackerDeclared's reason.
    AttackerBlocked AttackerBlocked.AttackerBlocked
  | -- | CR 509.1h's other half: an attacking creature became an UNBLOCKED
    -- creature -- one event per attacker the CR 509.1 declaration gave no
    -- blockers, recorded once as the turn-based action finishes. An emptied
    -- Combat.blockers entry is not this event: a creature stays blocked when
    -- every blocker leaves combat.
    --
    -- An effect making a creature become unblocked
    -- (Parun.Engine.Combat.removeUnblocking) records nothing: Balduvian
    -- Warlord's 2006-07-15 ruling, CR 509.3g. Carries CR 508.5's defending
    -- player.
    AttackerUnblocked AttackerUnblocked.AttackerUnblocked
  | -- | CR 509.1i / 509.3a: a creature BLOCKED -- one event per blocking
    -- creature. The Natural is how many attacking creatures it blocks (CR
    -- 509.3e).
    --
    -- By CR 509.3a, neither Combat.putOntoBattlefieldBlocking nor
    -- Combat.switchBlockers, whose creatures were already blocking, records
    -- it.
    -- data/scenarios/combat-cost/cr-509-3a-the-pride-guardian-moved-onto-the-other-attacker-does-not-block-again.json
    -- proves it.
    BlocksDeclared BlocksDeclared.BlocksDeclared
  | -- | CR 701.20a: a player revealed a card. Carries the CARD's
    -- characteristics beside the id CR 702.94a's linked miracle trigger (CR
    -- 603.11) needs. Strict, for Moved's reason. The RevealCause is CR
    -- 702.94a's "this way".
    --
    -- The moment of the reveal only; how long the card stays revealed is its
    -- Parun.Types.Object.revealed windows.
    Revealed Revealed.Revealed
  | -- | CR 121.8: a card drawn face down left its hand before the cast was
    -- done, so a draw-time reveal never showed it; never a reveal (CR 701.20a).
    KeptDrawUnrevealed KeptDrawUnrevealed.KeptDrawUnrevealed
  | -- | CR 701.20e: a card was looked at, shown to its audience alone; never a
    -- reveal (CR 701.20a).
    Looked Looked.Looked
  | -- | CR 701.38a: a ballot was cast, shown to its audience alone; never a
    -- reveal (CR 701.20a).
    Voted Voted.Voted
  | -- | CR 701.38a: a vote finished, which reveals a secret one's ballots at once
    -- (secret council's card text).
    VoteFinished VoteFinished.VoteFinished
  | -- | A secret choice was made, shown to its audience alone: A Killer Among
    -- Us's ruling (2024-02-02).
    ChoseSecretly ChoseSecretly.ChoseSecretly
  | -- | A secret choice was revealed (CostComponent.RevealSecretChoice,
    -- GuessSubject.SecretNumber, ChoosePermanents.secret): A Killer Among Us's
    -- ruling (2024-02-02).
    ChoiceRevealed SecretChoice.SecretChoice
  | -- | CR 608.2d: a player announced a choice made in the open.
    Announced Announced.Announced
  | -- | CR 701.6a: a spell was COUNTERED. Emitted by Parun.Engine.Event.Counterspell.counter,
    -- the one funnel every countering goes through, and distinct from the Moved
    -- event the same removal records: CR 608.2n sends a resolved spell to the
    -- same place. Emitted only where a countering actually happened, both of that
    -- funnel's "can't be countered" gates (CR 113.6g, CR 613.11) returning first.
    SpellCountered Countering.Countering
  | -- | CR 701.6a's other subject: an ABILITY was countered. Emitted by the same
    -- funnel and carrying the same Countering, and a sibling arm rather than a
    -- widening of the one above: rule 701.6a removes a countered ability from the
    -- stack rather than moving it, so there is no Moved event beside this one, and
    -- Baral, Chief of Compliance's "counters A SPELL" must not see it.
    AbilityCountered Countering.Countering
  | -- | CR 119.3: a player LOST LIFE, how much and by what cause -- greater
    -- than 0, every producer guarding its own zero so that no trigger fires
    -- on nothing. Recorded at all three places life leaves a player: CR
    -- 119.3's instructed loss, CR 119.2's damage and CR 119.4's payment.
    LifeLost LifeChange.LifeChange
  | -- | CR 119.3's other direction: a player GAINED life, and how much,
    -- greater than 0 (CR 119.9). Recorded for CR 119.3's instructed gain and
    -- CR 120.3f's lifelink damage. A starting life total (CR 119.1) and
    -- prevented damage (CR 615.6) are not gains.
    LifeGained LifeChange.LifeChange
  | -- | CR 602.2b / 601.2i: an ability BECAME ACTIVATED, its costs paid. CR
    -- 606.3's once-per-permanent-per-turn limit is read out of these records, a
    -- look-back read of the log rather than a stamp on the object, so a skipped
    -- untap step (CR 500.11) cannot strand it; the source is the PERMANENT's id,
    -- so CR 400.7's flickered planeswalker may activate again. Recorded for
    -- an ability that never reaches the stack too: a CR 605.3b mana ability,
    -- or one activated inside a die roll's window (Goblin Bookie).
    AbilityActivated AbilityWasActivated.AbilityWasActivated
  | -- | CR 122.6: one or more counters were PUT onto an object -- who put them
    -- (CR 122.6a), the object, the kind, and the counts of that kind on it
    -- BEFORE and AFTER, since CR 715.2b's chapter ability asks about
    -- crossing a threshold. Before is strictly less than after, a placement
    -- that landed nothing recording no event; removal is CountersRemoved
    -- below.
    CountersPut CountersPlaced.CountersPlaced
  | -- | CR 122.1: one or more counters were put on a PLAYER, CountersPut's player
    -- half. Recorded by Parun.Engine.Event.Propose.putPlayerCounters, for the player the
    -- placement named and not for each CR 810.10 sharer.
    PlayerCountersPut PlayerCountersPlaced.PlayerCountersPlaced
  | -- | CR 122.1 / 107.14: a player lost one or more counters, paid or not.
    PlayerCountersRemoved PlayerCountersRemoved.PlayerCountersRemoved
  | -- | Counters were REMOVED from an object -- CountersPut's mirror, shaped the
    -- same way because CR 310.12b's Siege ability asks whether the LAST counter
    -- came off. Recorded by three paths: CR 120.3h's and CR 120.3c's damage to a
    -- battle or a planeswalker, CR 704.5q's annihilation of paired counters, and
    -- Parun.Engine.Event.Counters.removeCounters. CR 122.2's zone change is not among them
    -- -- those counters "simply cease to exist".
    CountersRemoved CounterChange.CounterChange
  | -- | CR 709.5c: a permanent was given an UNLOCKED DESIGNATION -- the
    -- permanent, who unlocked it (CR 709.5h), and the half by name. Recorded
    -- only where the permanent did not already have it, and never for a LOCK
    -- (CR 709.5g).
    --
    -- The Bool is CR 709.5i's "fully unlocks", computed at the write rather
    -- than when a trigger is matched, and marking the WRITE and not the half
    -- so that rule's second branch fires once.
    HalfUnlocked HalfUnlocked.HalfUnlocked
  | -- | CR 708.7: a face-down permanent was turned face up, which CR 708.8 makes
    -- a change to copiable values rather than a zone change, so no Moved event
    -- describes it.
    TurnedFaceUp TurnedFaceUp.TurnedFaceUp
  | -- | CR 701.27a: a double-faced permanent TRANSFORMED, a different game
    -- action from TurnedFaceUp above (CR 701.27b). Only for a permanent that
    -- ACTUALLY turned -- never for daybound's "enters transformed" (CR
    -- 702.145b).
    --
    -- CR 701.28a: a convert records this event and no second one;
    -- data/scenarios/transform/cr-701-27f-701-28a-a-convert-records-the-transform-event-not-one-of-its-own.json
    -- proves it.
    Transformed Transformed.Transformed
  | -- | A permanent GAINED THIS DESIGNATION -- CR 702.112b's renowned, CR
    -- 701.37b's monstrous or CR 701.60b's suspected. Emitted by
    -- Parun.Engine.Resolve.Arms.Objects.designate, the one place any of them is
    -- written, and only on a TRANSITION. One direction only: the rules let only
    -- suspected end (CR 701.60a), and no printed card triggers on that.
    BecameDesignated BecameDesignated.BecameDesignated
  | -- | CR 702.134c: a creature MENTORED another. TWO ids, in the rule's own
    -- order, the second not being derivable from the first since CR 603.3d
    -- chooses rule 702.134a's target. Emitted on the ability RESOLVING and gated
    -- on nothing else, unlike PermanentAction.Evolve: a CR 122.6 replacement that reduces
    -- the placement to nothing still mentors.
    Mentored Mentored.Mentored
  | -- | CR 702.110b: a creature EXPLOITED another -- its controller sacrificed a
    -- creature as rule 702.110a's ability resolved. TWO ids, in the rule's own
    -- order, Mentored's shape and reasoning: the exploited creature is chosen as
    -- the ability resolves and is not derivable from the exploiter. Recorded on
    -- the sacrifice itself, so declining rule 702.110a's "may" records nothing.
    Exploited Exploited.Exploited
  | -- | CR 702.51c: creatures CONVOKED a spell, as they were tapped to pay for
    -- mana in its total cost. Crewed below is the same relation one keyword
    -- over; the end this one names is a spell, which CR 400.7 leaves behind the
    -- moment it resolves -- CR 400.7d is what lets the permanent it became
    -- reference it, and Parun.Engine.Count.convokedThisTurn is what
    -- makes the hop.
    Convoked Convoking.Convoking
  | -- | CR 702.122b: creatures CREWED a Vehicle, as they were tapped to pay its
    -- crew ability's cost.
    Crewed Crewing.Crewing
  | -- | CR 702.122e: a Vehicle BECAME CREWED, a crew ability of it resolving.
    BecameCrewed Crewing.Crewing
  | -- | CR 702.171c: creatures SADDLED a Mount, as they were tapped to pay its
    -- saddle ability's cost. Crewed's relation one keyword over, kept apart so
    -- that neither reads as the other.
    Saddled Saddling.Saddling
  | -- | CR 702.154c: a creature ENLISTED another, tapping it to pay its enlist
    -- cost (CR 508.1g). Mentored's two ids, enlister first.
    Enlisted Enlisted.Enlisted
  | -- | CR 701.21a: a permanent was SACRIFICED, and by whom. Distinct from the
    -- Moved event the same sacrifice records, which a destruction writes
    -- too. Written BEFORE the move, naming the pre-move id (CR 603.10a), so
    -- Parun.Engine.Event.Binding.eventBindings is handed the batch's arrival
    -- table to bind CR 400.7e's new object.
    PermanentSacrificed PermanentWasSacrificed.PermanentWasSacrificed
  | -- | CR 603.3b: an ABILITY TRIGGERED -- what it hangs on (CR 113.7), the
    -- ability's controller as it triggered (CR 603.3a), and the ability itself.
    -- Appended by Parun.Engine.Engine.placePendingTriggers before the batch is put
    -- onto the stack, which is what lets the abilities reacting to it join the
    -- SAME batch in rule 603.3b's second pass, a CR 603.7 delayed ability's
    -- included.
    AbilityTriggered AbilityTriggered.AbilityTriggered
  | -- | A permanent's CONTROLLER CHANGED: the permanent, the player who
    -- controlled it when the game last looked, and the player who controls
    -- it now.
    --
    -- SAMPLED by Parun.Engine.Event.Record.sampleControl rather than emitted
    -- by an action, control being derived in CR 613.1b's layer 2 with no
    -- resolution to announce the change. Battlefield-scoped, since that is
    -- where the sample is taken.
    ControlChanged ControlChanged.ControlChanged
  | -- | CR 309.4c \/ 701.49a\/b: a player moved their venture marker into a room
    -- -- the player, the dungeon card it is on, and which room. Minted by
    -- Parun.Engine.Dungeon.venture on ENTERING a dungeon as well as on advancing
    -- within one, CR 701.49a putting the marker on the topmost room. The dungeon
    -- rides beside the room because the index alone names nothing.
    VentureMarkerEntered VentureMarkerEntered.VentureMarkerEntered
  | -- | CR 601.2c: an object or player BECAME A TARGET of a spell or ability, the
    -- payload's `targeted` being a Recipient since CR 115.1 makes a player a
    -- target in its own right. One event per targeted recipient, as the targets
    -- are announced, plus CR 707.10c's copy, which reaches the stack with targets
    -- that were never announced. Nothing fires for an object merely CHOSEN at
    -- resolution (CR 115.10a).
    BecameTarget BecameTarget.BecameTarget
  | -- | CR 701.3a: an Aura, Equipment or Fortification BECAME ATTACHED to an
    -- object or player (CR 702.5a). Emitted for CR 701.3's move and for a
    -- permanent that ARRIVES attached (CR 608.3c, CR 303.4f).
    --
    -- Not emitted by Parun.Engine.Phasing (CR 702.26j): a permanent phasing in
    -- keeps the Object.attachedTo it phased out with. Parun.PhasingSpec holds
    -- that fence.
    BecameAttached BecameAttached.BecameAttached
  | -- | CR 701.3d: an Aura, Equipment or Fortification BECAME UNATTACHED from
    -- the object or player it was attached to. BecameAttached's mirror, emitted
    -- by every route rule 701.3d lists -- Parun.Types.BecameUnattached enumerates
    -- them and names the recorders.
    --
    -- Not emitted by Parun.Engine.Phasing, which is CR 702.26j, the same fence
    -- BecameAttached carries.
    BecameUnattached BecameUnattached.BecameUnattached
  | -- | An object left the GAME rather than moving between zones, by CR
    -- 800.4a's road (its owner having left) or CR 730.4a's (a subgame having
    -- brought the card in). Not a Moved event: an invented destination would
    -- answer CR 700.4's "dies" with a fiction.
    --
    -- Emitted for a PHASED-IN BATTLEFIELD permanent by both roads (CR 603.6c,
    -- CR 702.26b), and for an object in any other zone too: by CR 730.4a's
    -- road a zone-change trigger event (Parun.OutsideTheGameSpec's Spirit
    -- Mascot case proves the graveyard leg), and by CR 800.4a's not one
    -- (Game.leftItsZone).
    LeftTheGame LeftTheGame.LeftTheGame
  | -- | CR 702.26n: a phased-out permanent's card arrived in exile unseen (CR
    -- 702.26b), read by CR 903.9a alone.
    ArrivedUnseen ObjectId.ObjectId
  | -- | CR 104.3 / 603.9: a player lost the game, or left it other than by a
    -- draw. Recorded by Parun.Engine.Departure.leaveTogether.
    LostTheGame PlayerId.PlayerId
  | -- | CR 305.1: a player played a land, recorded by Parun.Engine.Cast.playLand
    -- beside the Moved event the land's arrival records.
    LandPlayed LandPlayed.LandPlayed
  | -- | CR 701.62b: a player manifested dread, once per CR 701.62a process and
    -- whether or not any of it was possible.
    ManifestedDread ManifestedDread.ManifestedDread
  | -- | CR 700.17 / 700.3: a spell or ability had a player do a
    -- Parun.Types.InstructedAct.
    Instructed Instructed.Instructed
  | -- | CR 700.13: a player committed a crime, once per spell or ability
    -- whose initial targets made it one.
    CommittedCrime CommittedCrime.CommittedCrime
  | -- | CR 700.14: a player spent mana paying a cost to cast a spell.
    Expended Expended.Expended
  | -- | CR 706.2: one die's result, after every modifier, recorded per die the
    -- instruction left unignored (CR 706.6), and each reroll's at the face it
    -- came up -- what "whenever you roll a 6" reads, where
    -- PlayerAction.RollDice is one entry per instruction -- and beside it,
    -- read as RollReading.NaturalResult, the natural result of each roll that
    -- die took, its rerolls included.
    DieResultSettled (DieResult.DieResult PlayerId.PlayerId)
  | -- | CR 701.52a: a player rolled to visit their Attractions, with the result
    -- the Visit triggers read (CR 702.159a).
    RolledToVisit (DieResult.DieResult PlayerId.PlayerId)
  | -- | CR 901.9: a player rolled the planar die. PlayerAction.RollDice is recorded
    -- beside it (CR 901.9d); DieResultSettled is not, since the planar die has
    -- no numerical result.
    PlanarDieRolled PlanarDieRolled.PlanarDieRolled
  | -- | CR 701.32b / 312.5 / 701.31b: a player moved the top card of a side deck
    -- off it and turned it face up.
    TurnedUpOffDeck TurnedUpOffDeck.TurnedUpOffDeck
  | -- | CR 311.7: chaos ensued, by the planar die's chaos symbol (CR 901.9b) or a
    -- resolving spell or ability saying so; for the one plane card named, where
    -- it ensued for a particular object.
    ChaosEnsued (Maybe ObjectId.ObjectId)
  | -- | CR 732.1a: day became night or night became day, naming the designation
    -- gained. Recorded by Parun.Engine.Daytime.becomes, never for CR 732.1's
    -- first designation.
    DaytimeChanged Daytime.Daytime
  | -- | A game began: recorded once its opening hands are kept, CR 103.6's
    -- actions taken and CR 103.7's starting plane set, before CR 103.8's first
    -- turn (Parun.Engine.Setup.beginGame).
    GameBegan
  | -- | CR 717.2a: a permanent's class level BECAME something -- the level BEFORE
    -- and the level AFTER, CountersPut's shape and for CR 715.2b's reason, since
    -- "becomes level N" is a threshold crossing. Recorded by
    -- Parun.Engine.Resolve.Arms.Objects.setClassLevel, the only opcode that
    -- writes Object.classLevel, and only on a TRANSITION. No cause tag: CR
    -- 717.2b makes the level a designation of the permanent rather than of the
    -- effect.
    ClassLevelSet ClassLevelChange.ClassLevelChange
  | -- | CR 702.170a: a card became a plotted card. The ObjectId is the card AS IT
    -- SITS IN EXILE, CR 400.7's new object being the one bearing the "when this
    -- card becomes plotted" ability, and the event is distinct from the Moved
    -- entry the same exile records. Both routes record it through
    -- Parun.Engine.Plot.becomePlotted: CR 116.2k's special action and CR 702.170c's
    -- spells and abilities.
    Plotted ObjectId.ObjectId
  | -- | CR 701.26a: this permanent BECAME TAPPED. Appended by
    -- Parun.Engine.Event.Core.tap alone, the funnel every tapping route goes through,
    -- and only for a permanent that was untapped -- that rule's second sentence.
    -- CR 603.2e is the other exclusion: a permanent that ENTERS tapped never
    -- transitioned. Carries who tapped it (Hylda of the Icy Crown's "whenever
    -- you tap"); TappedToPay below is the one cause a card asks about.
    BecameTapped BecameTapped.BecameTapped
  | -- | CR 601.2h / 602.2b / 701.26a: this permanent became tapped to pay a
    -- keyword ability's cost or an activated ability's, recorded beside its
    -- BecameTapped by Parun.Engine.Cost.recordTapsToPay, which
    -- Parun.Engine.Cast and Parun.Engine.Activate call.
    TappedToPay TappedToPay.TappedToPay
  | -- | CR 701.26b: this permanent BECAME UNTAPPED. Appended by
    -- Parun.Engine.Event.Propose.untap and by CR 502.3's batch in
    -- Parun.Engine.Engine.untapAll, the two roads that untap, and only for a
    -- permanent that was tapped -- that rule's second sentence. CR 603.2e is the
    -- other exclusion: a permanent that ENTERS untapped never transitioned. The
    -- id alone: no card asks who untapped it.
    BecameUntapped ObjectId.ObjectId
  | -- | CR 106.12a: this permanent WAS TAPPED FOR MANA -- a mana ability of it
    -- whose activation cost includes {T} resolved and produced mana.
    -- Appended by Parun.Engine.Cost.tapForManaWith alone, after CR 405.6c's
    -- non-mana effects have run. BecameTapped above is written by every
    -- tapping route.
    --
    -- Carries the produced mana as well as the id, for CR 106.12a's "of a
    -- specified type" narrowing (Gauntlet of Power).
    TappedForMana TappedForMana.TappedForMana
  | -- | CR 605.1b: an ability made a player add mana, recorded per player by
    -- both roads -- Parun.Engine.Cost.tapForManaWith beside the arm above,
    -- whether or not {T} was in the cost, and Parun.Engine.Resolve.Effect's
    -- AddMana arm as a spell or ability resolves. Which of the two is the
    -- payload's Parun.Types.ManaAddedCause, CR 605.5a being the rule that asks.
    ManaAdded ManaAdded.ManaAdded
  | -- | CR 605.3b / 605.4a: a mana ability RESOLVED -- which permanent's, and
    -- how much mana it produced. Appended after CR 405.6c's non-mana effects
    -- have run. Written whatever the cost was, where TappedForMana above
    -- needs {T} (CR 106.12a).
    ManaAbilityResolved ManaAbilityResolved.ManaAbilityResolved
  | -- | CR 705.1: a player flipped a coin, and CR 705.2 decided whether they won
    -- it -- or left it winnerless. Recorded in Parun.Engine.Event.Core as the
    -- coins settle, for every road that flips:
    -- Parun.Engine.Resolve.Arms.Damage.flipCoinArm, Parun.Engine.Cost's
    -- CostComponent.FlipCoin arm, and Parun.Engine.Event.Core's
    -- EntryRewrite.ChoiceByCoinFlip arm, whose only outcome is CR 705.3's.
    -- Parun.Types.CoinFlipped says why the outcome is an optional field rather
    -- than a second constructor.
    CoinFlipped CoinFlipped.CoinFlipped
  | -- | CR 608.2n: an ACTIVATED ability RESOLVED, the source object and the
    -- ability (CR 707.10b's third sentence). Appended by
    -- Parun.Engine.Resolve.resolveModesWith.
    --
    -- Filed as the resolution BEGINS, after CR 608.2b's fizzle: the clause that
    -- asks "if this is the third time this ability has resolved this turn" is
    -- part of the resolution it counts. A countered or fizzled ability writes
    -- none. A copy keeps the original's Source, so the two are one key here.
    --
    -- A mana ability never reaches that loop (CR 605.3b); ManaAbilityResolved
    -- above is its event.
    ActivatedAbilityResolved ActivatedAbilitySource.ActivatedAbilitySource
  | -- | CR 608.2n: a TRIGGERED ability resolved, keyed as the activated twin
    -- above is. Two firings of one CR 603.7 delayed ability share the entry's
    -- createdAt, so they are one key too.
    TriggeredAbilityResolved TriggeredAbilitySource.TriggeredAbilitySource
  | -- | CR 608.2n: an object-borne triggered ability FINISHED resolving and left
    -- the stack, the moment Tom Bombadil's ruling of 2023-06-16 triggers at.
    -- Not TriggeredAbilityResolved, which is filed before the clauses run so
    -- Quantity.TimesHappened counts the resolution asking.
    TriggeredAbilityFinished AbilityTriggered.AbilityTriggered
  | -- | CR 603.2: a permanent performed a Parun.Types.PermanentAction, with the
    -- reveal it made: CR 701.44a's explore, where the library had a card.
    PermanentActed (PermanentActed.PermanentActed (Maybe Revealed.Revealed) (Maybe Mana.Mana) [PlayerId.PlayerId] (Maybe AbilityName.AbilityName) ObjectId.ObjectId)
  | -- | CR 603.2: a player performed a Parun.Types.PlayerAction.
    PlayerActed (PlayerActed.PlayerActed (Maybe Cause.Cause) PlayerId.PlayerId)
  | -- | CR 603.2: a player performed a Parun.Types.PlayerAction for a number,
    -- which Parun.Types.TriggerCondition's PlayerActs matches as that action.
    CountedAct CountedAct.CountedAct
  | -- | CR 123.3.
    StickerPut StickerPut.StickerPut
  | -- | CR 103.5: a player declared whether they will take a mulligan.
    MulliganDeclared MulliganDeclared.MulliganDeclared
  | -- | CR 103.1: the player picked at random to choose the starting player.
    PickedToChooseStarter PlayerId.PlayerId
  | -- | CR 103.1: the starting player, as setup settles it (Parun.Engine.Setup.newGame).
    StartingPlayerDetermined PlayerId.PlayerId
  deriving (Eq, Ord, Show)
