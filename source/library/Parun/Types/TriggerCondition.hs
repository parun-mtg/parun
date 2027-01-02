{-# LANGUAGE Safe #-}

module Parun.Types.TriggerCondition where

import qualified Parun.Types.AbilityAddsMana as AbilityAddsMana
import qualified Parun.Types.AbilityWatch as AbilityWatch
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.AttachmentTrigger as AttachmentTrigger
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.BecomesTapState as BecomesTapState
import qualified Parun.Types.BecomesTargetedTrigger as BecomesTargetedTrigger
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.CoinFlipTrigger as CoinFlipTrigger
import qualified Parun.Types.ControlTrigger as ControlTrigger
import qualified Parun.Types.CostAnsweredTrigger as CostAnsweredTrigger
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.CounteringTrigger as CounteringTrigger
import qualified Parun.Types.CrewRole as CrewRole
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.ExploitTrigger as ExploitTrigger
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.MillTrigger as MillTrigger
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PermanentBecomesDesignated as PermanentBecomesDesignated
import qualified Parun.Types.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Types.PermanentsDealDamageToPlayer as PermanentsDealDamageToPlayer
import qualified Parun.Types.PlacesSticker as PlacesSticker
import qualified Parun.Types.PlanarDieTrigger as PlanarDieTrigger
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.PlayerDrawsNthCard as PlayerDrawsNthCard
import qualified Parun.Types.PlayerExpends as PlayerExpends
import qualified Parun.Types.PlayerIsDealtDamage as PlayerIsDealtDamage
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlaysLand as PlaysLand
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.RevealedThisWay as RevealedThisWay
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RoomIndex as RoomIndex
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StateTrigger as StateTrigger
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.TappedForManaTrigger as TappedForManaTrigger
import qualified Parun.Types.TrackerTrigger as TrackerTrigger
import qualified Parun.Types.TransformTrigger as TransformTrigger
import qualified Parun.Types.TurnedFaceUpTrigger as TurnedFaceUpTrigger

-- | CR 603.2: the pattern that fires a triggered ability.
--
-- A Self- condition compares ids and needs no last known information
-- (CR 608.2h); a filtered one reads the subject's characteristics, and so does.
data TriggerCondition
  = -- | CR 603.6a: a permanent enters the battlefield.
    Enters EntersTrigger.EntersTrigger
  | -- | CR 603.2b: a step or phase begins, on a turn the TurnScope admits.
    StepBegins StepBegins.StepBegins
  | -- | CR 603.8: a state trigger, armed again only once the ability has left the stack.
    StateIs StateTrigger.StateTrigger
  | -- | CR 603.2 / 120.1: a permanent or spell dealt damage.
    DealsDamage DamageTrigger.DamageTrigger
  | -- | CR 120.3 / 603.2c: a permanent was dealt damage of the kind, once per batch or per source.
    IsDealtDamage PermanentIsDealtDamage.PermanentIsDealtDamage
  | -- | CR 120.3 / 603.2c: a player or their planeswalker was dealt damage, per batch or each.
    PlayerIsDealtDamage PlayerIsDealtDamage.PlayerIsDealtDamage
  | -- | CR 603.2c: permanents dealt damage to a player, once per batch, controller and player.
    PermanentsDealDamageToPlayer PermanentsDealDamageToPlayer.PermanentsDealDamageToPlayer
  | -- | CR 726.2: a creature dealt combat damage to this crown's holder. Borne by no card.
    CreatureDealtCombatDamageToMonarch Crown.Crown
  | -- | CR 727.2: a player's creatures dealt combat damage to the initiative's holder. On no card.
    CreaturesDealtCombatDamageToInitiative
  | -- | CR 727.2: "you" took the initiative. Borne by no card.
    PlayerTookInitiative
  | -- | CR 702.94a: the bearer was revealed for miracle.
    SelfRevealedForMiracle
  | -- | CR 603.11 / 607.2h: a card was revealed by the bearer's linked draw-time reveal.
    RevealedThisWay RevealedThisWay.RevealedThisWay
  | -- | CR 701.9a / 702.29c / 702.35a: a card was discarded.
    Discards DiscardTrigger.DiscardTrigger
  | -- | CR 701.17a: a player milled matching cards, which not every library-to-graveyard move is.
    Mills MillTrigger.MillTrigger
  | -- | CR 121.1: a player drew a card or, by equality on the event's ordinal, their Nth each turn.
    PlayerDrawsNthCard PlayerDrawsNthCard.PlayerDrawsNthCard
  | -- | CR 508.3: attackers were declared.
    Attacks AttackTrigger.AttackTrigger
  | -- | CR 509.3: a creature blocked or became blocked, without a declaration too (CR 509.4).
    --
    -- (data/scenarios/combat-cost, data/scenarios/false-orders,
    -- data/scenarios/keyword-trigger)
    Blocks BlockTrigger.BlockTrigger
  | -- | CR 603.6c: a permanent leaves the battlefield, a CR 603.10a look-back.
    Leaves LeavesTrigger.LeavesTrigger
  | -- | CR 400.7: a card leaves a zone other than the battlefield.
    LeavesZone LeavesZoneTrigger.LeavesZoneTrigger
  | -- | CR 603.6: a card is put into a zone other than the battlefield.
    PutIntoZone PutIntoZoneTrigger.PutIntoZoneTrigger
  | -- | CR 701.26a / 701.26b / 603.2c: a permanent became tapped or untapped, each or per tapping.
    BecomesTapState BecomesTapState.BecomesTapState
  | -- | CR 106.12a: a permanent was tapped for mana.
    TappedForMana TappedForManaTrigger.TappedForManaTrigger
  | -- | CR 605.1b: an ability's mana was added to a player's mana pool.
    AbilityAddsMana AbilityAddsMana.AbilityAddsMana
  | -- | CR 605.1b: a mana ability of the bearer resolved, its mana bound under Binding.eventAmount.
    SelfManaAbilityResolves
  | -- | CR 701.6a: a spell or ability was countered, by one a related player controlled.
    Countered CounteringTrigger.CounteringTrigger
  | -- | CR 615.13: damage that would be dealt to a player was prevented, by whatever effect.
    DamageToPlayerPrevented PlayerRelation.PlayerRelation
  | -- | CR 615.13: the bearer's own effect prevented damage from a matching source (CR 120.1).
    SelfPreventsDamage (Filter.Filter Keyword.Keyword)
  | -- | CR 701.19a / 603.7: a regeneration by the shield this ability's own resolution created.
    --
    -- Unprinted: one on an ability no resolution armed, which matches nothing;
    -- Parun.AbilitySlotLintSpec's selfRegeneratesUndelayed keeps it out.
    SelfRegenerates
  | -- | CR 119.3 / 119.9: a player gained or lost life.
    LifeChanges LifeTrigger.LifeTrigger
  | -- | CR 603.2 / 122.6: counters of a kind were put on or removed from a permanent.
    CountersChange CounterTrigger.CounterTrigger
  | -- | CR 717.2a: the bearer became level N, a crossing rather than an equality.
    SelfBecomesClassLevel ClassLevel.ClassLevel
  | -- | CR 603.2: a place on the bearer's printed tracker came to hold another number.
    TrackerChanges TrackerTrigger.TrackerTrigger
  | -- | CR 601.2i: a spell became cast, the bearer itself or one a Filter admits.
    SpellCast SpellCast.SpellCast
  | -- | CR 602.2b / 601.2i: an ability the Filter admits was activated, by its "thatPlayer".
    AbilityActivated (Filter.Filter Keyword.Keyword)
  | -- | CR 601.2i / 602.2b / 603.3 / 707.10: a matching spell or ability was put onto the stack.
    PutOntoStack (Filter.Filter Keyword.Keyword)
  | -- | CR 601.2c / 603.2c: a permanent or a player became the target of a spell or ability.
    BecomesTargeted BecomesTargetedTrigger.BecomesTargetedTrigger
  | -- | CR 709.5h: the bearer's named half was unlocked, however it was.
    SelfHalfUnlocked CardName.CardName
  | -- | CR 709.5i: a permanent became fully unlocked, by a player in the relation.
    --
    -- (data/scenarios/room's "is the player who unlocked")
    RoomFullyUnlocked PlayerRelation.PlayerRelation
  | -- | CR 603.1b: any of these fires it; Parun.CardSpec forbids a StateIs or AnyOf inside.
    AnyOf [TriggerCondition]
  | -- | CR 609.1: the condition, narrowed to an event a spell or ability's effect caused.
    CausedBy (CausedBy.CausedBy TriggerCondition)
  | -- | CR 708.7: a face-down permanent was turned face up, by a player in the relation.
    TurnedFaceUp TurnedFaceUpTrigger.TurnedFaceUpTrigger
  | -- | CR 701.27f: a permanent transformed, into a face of a name or any.
    Transforms TransformTrigger.TransformTrigger
  | -- | CR 708.9: a face-down permanent was revealed as it left the battlefield.
    FaceDownPermanentLeavesRevealed
  | -- | CR 702.112b / CR 701.37b: a permanent the Filter admits gained this designation.
    PermanentBecomesDesignated PermanentBecomesDesignated.PermanentBecomesDesignated
  | -- | CR 702.134c: the creature the bearer is attached to mentored another.
    AttachedCreatureMentors
  | -- | CR 702.110b: a creature exploited a creature (Parun.CardTriggerSpec).
    Exploits ExploitTrigger.ExploitTrigger
  | -- | CR 702.122b / 702.122e / 702.171c / 702.184a: a creature crewed, saddled or stationed, or the bearer became crewed.
    --
    -- An intervening "if" counts Parun.Engine.Binding.crewers, only the
    -- creatures that paid for this activation (data/scenarios/crew's "a second
    -- crewing this turn").
    Crews CrewRole.CrewRole
  | -- | CR 603.10a: permanents were sacrificed, the CR 701.21a action and not the zone change.
    PermanentSacrificed SacrificeTrigger.SacrificeTrigger
  | -- | CR 603.3b: a triggered ability triggered, or finished resolving (CR 608.2n).
    AbilityWatch AbilityWatch.AbilityWatch
  | -- | CR 726.1: a player became the monarch, however the crown was won.
    PlayerBecomesMonarch PlayerRelation.PlayerRelation
  | -- | CR 603.10d / CR 603.10: "you" lost control of the bearer or a bound object, or gained it.
    ControlChanges ControlTrigger.ControlTrigger
  | -- | CR 309.4c: the venture marker moved into this room, minted by Parun.Engine.Dungeon.
    RoomEntered RoomIndex.RoomIndex
  | -- | CR 603.9: the player named lost the game.
    PlayerLosesGame PlayerRef.PlayerRef
  | -- | CR 305.1: a player played a land, from a named zone or any.
    PlayerPlaysLand PlaysLand.PlaysLand
  | -- | CR 701.62b: a player manifested dread.
    PlayerManifestsDread PlayerRelation.PlayerRelation
  | -- | CR 700.17: a player faced a dilemma.
    PlayerFacesDilemma PlayerRelation.PlayerRelation
  | -- | CR 700.13: a player committed a crime.
    PlayerCommitsCrime PlayerRelation.PlayerRelation
  | -- | CR 700.14: a player expended N.
    PlayerExpends PlayerExpends.PlayerExpends
  | -- | CR 118.12 / 508.1h / 601.2f: a player paid, or did not pay, a cost an effect asked.
    CostAnswered CostAnsweredTrigger.CostAnsweredTrigger
  | -- | CR 311.7: chaos ensued.
    ChaosEnsues
  | -- | CR 732.1a: day became night or night became day, or only the one that ends thus.
    DaytimeChanges (Maybe Daytime.Daytime)
  | -- | CR 701.38a: players finished voting.
    PlayersFinishVoting
  | -- | The game began (Seshiro the Anointed Avatar).
    GameBegins
  | -- | CR 901.8 / 901.9: a player rolled the planar die, or a stated face on it.
    PlayerRollsPlanarDie PlanarDieTrigger.PlanarDieTrigger
  | -- | CR 904.9 / 312.5 / 701.31d / CR 701.32b: a card was turned up off its side deck.
    TurnedUpOffDeck ActingPermanent.ActingPermanent
  | -- | CR 701.31d / 603.10g: the bearer was planeswalked away from, a look-back.
    SelfPlaneswalkedAwayFrom
  | -- | CR 706.2 / 701.52a: a die's final result compares so, or its natural one is its highest.
    PlayerRollsResult RollTrigger.RollTrigger
  | -- | CR 702.159a: its controller rolled to visit, and the result is lit up on this Attraction.
    Visit
  | -- | CR 705.2: a player won or lost a coin flip; one nobody wins or loses matches neither.
    --
    -- (data/scenarios/card-trigger's "a winnerless flip fires neither")
    FlipsCoin CoinFlipTrigger.CoinFlipTrigger
  | -- | CR 702.170a / 702.170c: the bearer became plotted, watched for from exile.
    SelfBecomesPlotted
  | -- | CR 701.3a / 701.3d: an attachment link with the bearer at one end was made or broken.
    AttachmentChanges AttachmentTrigger.AttachmentTrigger
  | -- | CR 603.12: "when you do": matches no event, and fires once at the next gather.
    --
    -- One arm per occurrence (CR 603.12a).
    --
    -- (data/scenarios/etched-slith-under-doubling-season-removes-a-counter-for-each-counter-placed.json)
    Reflexive
  | -- | CR 603.2: a permanent acts, the bearer or one admitted, each or per batch (CR 603.2c).
    PermanentActs PermanentActsTrigger.PermanentActsTrigger
  | -- | CR 603.2: a player acts, read against CR 109.5's "you", every time or the turn's first.
    PlayerActs PlayerActsTrigger.PlayerActsTrigger
  | -- | CR 123.3: a player placed a sticker.
    PlacesSticker PlacesSticker.PlacesSticker
  deriving (Eq, Ord, Show)
