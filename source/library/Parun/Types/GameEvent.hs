{-# LANGUAGE Safe #-}

module Parun.Types.GameEvent where

import qualified Data.Set as Set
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
import qualified Parun.Types.BecameUntapped as BecameUntapped
import qualified Parun.Types.BlocksDeclared as BlocksDeclared
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.ChaosCause as ChaosCause
import qualified Parun.Types.ChoseSecretly as ChoseSecretly
import qualified Parun.Types.ClassLevelChange as ClassLevelChange
import qualified Parun.Types.CoinFlipped as CoinFlipped
import qualified Parun.Types.CommittedCrime as CommittedCrime
import qualified Parun.Types.ControlChanged as ControlChanged
import qualified Parun.Types.Convoking as Convoking
import qualified Parun.Types.CostAnswered as CostAnswered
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
import qualified Parun.Types.Resolving as Resolving
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.SecretChoice as SecretChoice
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.SpellWasCopied as SpellWasCopied
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StickerPut as StickerPut
import qualified Parun.Types.TappedForKeyword as TappedForKeyword
import qualified Parun.Types.TappedForMana as TappedForMana
import qualified Parun.Types.TappedToPay as TappedToPay
import qualified Parun.Types.TrackerChange as TrackerChange
import qualified Parun.Types.Transformed as Transformed
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnedFaceUp as TurnedFaceUp
import qualified Parun.Types.TurnedUpOffDeck as TurnedUpOffDeck
import qualified Parun.Types.VentureMarkerEntered as VentureMarkerEntered
import qualified Parun.Types.VisitRoll as VisitRoll
import qualified Parun.Types.VoteFinished as VoteFinished
import qualified Parun.Types.Voted as Voted
import qualified Parun.Types.ZoneChange as ZoneChange

-- | CR 608.2i: one entry of the turn-scoped record of what happened, APPENDED
-- by the change-and-emit funnels. A reader never removes one: it keeps its own
-- watermark into TurnRegisters.events, which is cleared only at turn handoff.
data GameEvent
  = -- | CR 400.7: an object moved between zones, with the RESULTING object's id.
    Moved Moved.Moved
  | -- | CR 713.8 / CR 731.3: a further object one zone change put into a zone, after the first.
    --
    -- Its `to` is where this one landed, which CR 903.9c can make a different
    -- zone.
    CardArrived ZoneChange.ZoneChange
  | -- | CR 120 / 510: damage was dealt.
    DamageDealt DamageEvent.DamageEvent
  | -- | CR 615.13: one prevention effect stopped damage of one batch of SIMULTANEOUS damage events.
    DamagePrevented DamagePrevented.DamagePrevented
  | -- | CR 701.19a / 701.19b: a regeneration replaced a permanent's destruction.
    Regenerated Regenerated.Regenerated
  | -- | CR 603.2b: a phase or step began, on whose turn (the active player).
    StepBegan StepBegan.StepBegan
  | -- | CR 601.2i: a player cast a spell, one later countered included, but no copy (CR 707.10).
    SpellCast SpellWasCast.SpellWasCast
  | -- | CR 707.10: a copy of a spell was put onto the stack, which is not a cast.
    SpellCopied SpellWasCopied.SpellWasCopied
  | -- | CR 603.3 / 707.10: a triggered ability, or an ability's copy, was put onto the stack.
    AbilityPutOntoStack AbilityPutOntoStack.AbilityPutOntoStack
  | -- | CR 726.1: a player became the monarch, or the head chef.
    BecameMonarch (Crowned.Crowned Crown.Crown PlayerId.PlayerId)
  | -- | CR 727.1 / CR 727.5: a player took the initiative, whether or not they already held it.
    TookInitiative PlayerId.PlayerId
  | -- | CR 701.9a: a card was discarded, naming the incarnation it became (CR 400.7).
    --
    -- A cycle is one discard (CR 702.29a) told apart by its cause: a second
    -- event would trigger CR 702.29d twice.
    Discarded Discarded.Discarded
  | -- | CR 701.17a: a player milled these cards at once, one event per instruction per player.
    Milled Milled.Milled
  | -- | CR 121.1: a player drew a card, their Nth this turn from 1; an empty library records none.
    Drew Drew.Drew
  | -- | CR 508.2b: a creature was DECLARED as an attacker, not put in attacking (CR 508.3a).
    AttackerDeclared AttackerDeclared.AttackerDeclared
  | -- | CR 508.3b / 508.3e: one (attacking player, target) pair, grouped by declaration.
    BecameAttacked BecameAttacked.BecameAttacked
  | -- | CR 508.3d: a player declared attackers, one event per declaration that named any.
    AttackersDeclared PlayerId.PlayerId
  | -- | CR 702.22c: these creatures attacked as a band, one event per band declared.
    BandDeclared (Set.Set ObjectId.ObjectId)
  | -- | CR 509.1g: a creature became a blocking creature, one event per attacker (CR 509.3b).
    BecameBlocking BecameBlocking.BecameBlocking
  | -- | CR 509.1h: an attacking creature that was unblocked became blocked (CR 509.3c).
    AttackerBlocked AttackerBlocked.AttackerBlocked
  | -- | CR 509.1h: the CR 509.1 declaration gave an attacking creature no blockers.
    --
    -- Blockers leaving combat, or an effect making it unblocked (CR 509.3g),
    -- record nothing.
    AttackerUnblocked AttackerUnblocked.AttackerUnblocked
  | -- | CR 509.1i / 509.3a: a creature blocked, one event per blocking creature.
    --
    -- Combat.putOntoBattlefieldBlocking and Combat.switchBlockers don't record
    -- it
    -- (data/scenarios/combat-cost/cr-509-3a-the-pride-guardian-moved-onto-the-other-attacker-does-not-block-again.json).
    BlocksDeclared BlocksDeclared.BlocksDeclared
  | -- | CR 701.20a: a player revealed a card, with its characteristics as shown.
    Revealed Revealed.Revealed
  | -- | CR 121.8: a card drawn face down left its hand before a draw-time reveal could show it.
    KeptDrawUnrevealed KeptDrawUnrevealed.KeptDrawUnrevealed
  | -- | CR 701.20e: a card was looked at, shown to its audience alone; never a reveal.
    Looked Looked.Looked
  | -- | CR 701.38a: a ballot was cast, shown to its audience alone; never a reveal.
    Voted Voted.Voted
  | -- | CR 701.38a: a vote finished, which reveals a secret one's ballots at once.
    VoteFinished VoteFinished.VoteFinished
  | -- | A secret choice was made, shown to its audience alone (A Killer Among Us).
    ChoseSecretly ChoseSecretly.ChoseSecretly
  | -- | A secret choice was revealed (A Killer Among Us).
    ChoiceRevealed SecretChoice.SecretChoice
  | -- | CR 608.2d: a player announced a choice made in the open.
    Announced Announced.Announced
  | -- | CR 701.6a: a spell was countered; one that can't be records none (CR 113.6g, CR 613.11).
    SpellCountered Countering.Countering
  | -- | CR 701.6a: an ability was countered, which "counters a spell" must not see.
    AbilityCountered Countering.Countering
  | -- | CR 119.3: a player lost life, CR 119.2's damage and CR 119.4's payment included; never 0.
    LifeLost LifeChange.LifeChange
  | -- | CR 119.3: a player gained life, CR 120.3f's lifelink damage included; never 0 (CR 119.9).
    LifeGained LifeChange.LifeChange
  | -- | CR 602.2b / 601.2i: an ability became activated, a mana ability included (CR 605.3b).
    --
    -- CR 606.3's limit is counted out of these by the PERMANENT's id, so a
    -- flickered planeswalker (CR 400.7) may activate again.
    AbilityActivated AbilityWasActivated.AbilityWasActivated
  | -- | CR 122.6: counters of one kind were put onto an object, with the counts before and after.
    CountersPut CountersPlaced.CountersPlaced
  | -- | CR 122.1: counters were put on the player named, not on each CR 810.10 sharer.
    PlayerCountersPut PlayerCountersPlaced.PlayerCountersPlaced
  | -- | CR 122.1 / 107.14: a player lost one or more counters, paid or not.
    PlayerCountersRemoved PlayerCountersRemoved.PlayerCountersRemoved
  | -- | Counters were removed from an object; those lost to a zone change (CR 122.2) were not.
    CountersRemoved CounterChange.CounterChange
  | -- | CR 709.5c: a permanent gained an unlocked designation it lacked; never a lock (CR 709.5g).
    HalfUnlocked HalfUnlocked.HalfUnlocked
  | -- | CR 708.7: a face-down permanent was turned face up, which is no zone change (CR 708.8).
    TurnedFaceUp TurnedFaceUp.TurnedFaceUp
  | -- | CR 701.27a: a double-faced permanent transformed; never one that enters transformed.
    --
    -- A convert (CR 701.28a) records this event and no second one
    -- (data/scenarios/transform/cr-701-27f-701-28a-a-convert-records-the-transform-event-not-one-of-its-own.json).
    Transformed Transformed.Transformed
  | -- | A permanent gained a designation it lacked: CR 702.112b, CR 701.37b or CR 701.60b.
    BecameDesignated BecameDesignated.BecameDesignated
  | -- | CR 702.134c: a creature mentored another, even where a replacement left no counter.
    Mentored Mentored.Mentored
  | -- | CR 702.110b: a creature exploited another; declining the sacrifice records nothing.
    Exploited Exploited.Exploited
  | -- | CR 702.51c: creatures convoked a spell, as they were tapped to pay for its mana.
    Convoked Convoking.Convoking
  | -- | CR 702.122b / 702.171c / 702.184a: a creature was tapped to pay a crew, saddle or station cost.
    TappedForKeyword TappedForKeyword.TappedForKeyword
  | -- | CR 702.122e: a Vehicle BECAME CREWED, a crew ability of it resolving.
    BecameCrewed Crewing.Crewing
  | -- | CR 702.154c: a creature enlisted another, tapping it to pay its enlist cost (CR 508.1g).
    Enlisted Enlisted.Enlisted
  | -- | CR 701.21a: a permanent was sacrificed, written BEFORE the move with its pre-move id.
    PermanentSacrificed PermanentWasSacrificed.PermanentWasSacrificed
  | -- | CR 603.3b: an ability triggered, written before its batch goes onto the stack.
    --
    -- That order lets the abilities reacting to it join the SAME batch, in rule
    -- 603.3b's second pass.
    AbilityTriggered AbilityTriggered.AbilityTriggered
  | -- | CR 613.1b: a permanent's controller changed since the game last looked.
    --
    -- SAMPLED by Parun.Engine.Event.Record.sampleControl on the battlefield
    -- alone, no action announcing the change.
    ControlChanged ControlChanged.ControlChanged
  | -- | CR 309.4c \/ 701.49a\/b: a player's venture marker entered a room, the first included.
    VentureMarkerEntered VentureMarkerEntered.VentureMarkerEntered
  | -- | CR 601.2c: an object or player became a target, a copy's (CR 707.10c) included.
    BecameTarget BecameTarget.BecameTarget
  | -- | CR 701.3a: an attachment became attached, or arrived so (CR 608.3c, CR 303.4f).
    --
    -- Not emitted by Parun.Engine.Phasing (CR 702.26j) (Parun.PhasingSpec).
    BecameAttached BecameAttached.BecameAttached
  | -- | CR 701.3d: an attachment became unattached; never by phasing (CR 702.26j).
    BecameUnattached BecameUnattached.BecameUnattached
  | -- | CR 800.4a / 730.4a / 731.2b: an object left the GAME or merged, which no Moved event says.
    --
    -- Outside the battlefield, CR 730.4a's departure is a zone-change trigger
    -- event (Parun.OutsideTheGameSpec's Spirit Mascot case) and CR 800.4a's is
    -- not (Game.leftItsZone).
    LeftTheGame LeftTheGame.LeftTheGame
  | -- | CR 702.26n: a phased-out permanent's card arrived in exile unseen, for CR 903.9a alone.
    ArrivedUnseen ObjectId.ObjectId
  | -- | CR 104.3 / 603.9: a player lost the game, or left it other than by a draw.
    LostTheGame PlayerId.PlayerId
  | -- | CR 305.1: a player played a land, recorded beside its arrival's Moved.
    LandPlayed LandPlayed.LandPlayed
  | -- | CR 701.62b: a player manifested dread, whether or not any of it was possible.
    ManifestedDread ManifestedDread.ManifestedDread
  | -- | CR 700.17 / 700.3: a spell or ability had a player do a Parun.Types.InstructedAct.
    Instructed Instructed.Instructed
  | -- | CR 700.13: a player committed a crime, once per spell or ability.
    CommittedCrime CommittedCrime.CommittedCrime
  | -- | CR 700.14: a player spent mana paying a cost to cast a spell.
    Expended Expended.Expended
  | -- | CR 118.12 / 508.1h / 601.2f: a player answered a cost an effect asked of them.
    CostAnswered CostAnswered.CostAnswered
  | -- | CR 706.2: one unignored die's result (CR 706.6), or the natural result of one of its rolls.
    DieResultSettled (DieResult.DieResult PlayerId.PlayerId)
  | -- | CR 701.52a: a player rolled to visit their Attractions, with the result (CR 702.159a).
    RolledToVisit VisitRoll.VisitRoll
  | -- | CR 901.9: a player rolled the planar die, which records no DieResultSettled.
    PlanarDieRolled PlanarDieRolled.PlanarDieRolled
  | -- | CR 701.32b / 312.5 / 701.31b: a player turned the top card of a side deck face up off it.
    TurnedUpOffDeck TurnedUpOffDeck.TurnedUpOffDeck
  | -- | CR 311.7: chaos ensued, for this plane card where it ensued for a particular object.
    ChaosEnsued ChaosCause.ChaosCause
  | -- | CR 732.1a: day became night or night became day, naming the one gained; never the first.
    DaytimeChanged Daytime.Daytime
  | -- | A game began: after CR 103.7's starting plane is set, before CR 103.8's first turn.
    GameBegan
  | -- | CR 717.2a: a permanent's class level changed, with the levels before and after.
    ClassLevelSet ClassLevelChange.ClassLevelChange
  | -- | A place on a permanent's printed tracker holds another number (Baron Von Count).
    TrackerChanged TrackerChange.TrackerChange
  | -- | CR 702.170a: a card became plotted; the id is the card AS IT SITS IN EXILE (CR 400.7).
    Plotted ObjectId.ObjectId
  | -- | CR 701.26a: this permanent became tapped; never one that enters tapped (CR 603.2e).
    BecameTapped BecameTapped.BecameTapped
  | -- | CR 601.2h / 602.2b / 701.26a: it became tapped to pay a cost, beside its BecameTapped.
    TappedToPay TappedToPay.TappedToPay
  | -- | CR 701.26b: this permanent became untapped; never one that enters untapped (CR 603.2e).
    BecameUntapped BecameUntapped.BecameUntapped
  | -- | CR 106.12a: this permanent was tapped for mana, after CR 405.6c's non-mana effects.
    TappedForMana TappedForMana.TappedForMana
  | -- | CR 605.1b: an ability made a player add mana, whether or not {T} was in its cost.
    ManaAdded ManaAdded.ManaAdded
  | -- | CR 605.3b / 605.4a: a mana ability resolved, whatever its cost, with the mana produced.
    ManaAbilityResolved ManaAbilityResolved.ManaAbilityResolved
  | -- | CR 705.1: a player flipped a coin, won, lost or left winnerless (CR 705.2).
    CoinFlipped CoinFlipped.CoinFlipped
  | -- | CR 608.2n: an activated ability resolved, written as that BEGINS so it counts itself.
    --
    -- A countered or fizzled one writes none, and a copy shares its original's
    -- key (CR 707.10b). A mana ability writes ManaAbilityResolved instead
    -- (CR 605.3b).
    ActivatedAbilityResolved ActivatedAbilitySource.ActivatedAbilitySource
  | -- | CR 608.2n: a triggered ability resolved; a CR 603.7 one's firings share a key.
    TriggeredAbilityResolved TriggeredAbilitySource.TriggeredAbilitySource
  | -- | CR 608.2n: an object-borne triggered ability FINISHED resolving and left the stack.
    --
    -- TriggeredAbilityResolved is filed before the clauses run instead, so they
    -- count this resolution.
    TriggeredAbilityFinished AbilityTriggered.AbilityTriggered
  | -- | CR 608: a moment of a spell's or ability's resolution, which no trigger or count reads.
    Resolving Resolving.Resolving
  | -- | CR 603.2: a permanent performed a Parun.Types.PermanentAction, with any reveal it made.
    PermanentActed (PermanentActed.PermanentActed (Maybe Revealed.Revealed) (Maybe Mana.Mana) [PlayerId.PlayerId] (Maybe AbilityName.AbilityName) ObjectId.ObjectId)
  | -- | CR 603.2: a player performed a Parun.Types.PlayerAction.
    PlayerActed (PlayerActed.PlayerActed (Maybe Cause.Cause) PlayerId.PlayerId)
  | -- | CR 603.2: a player performed a Parun.Types.PlayerAction for a number.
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
