{-# LANGUAGE Safe #-}

module Parun.Types.PlayerEffect where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.AlternativeKeywordCost as AlternativeKeywordCost
import qualified Parun.Types.AttackCost as AttackCost
import qualified Parun.Types.BearersTrigger as BearersTrigger
import qualified Parun.Types.BlockCost as BlockCost
import qualified Parun.Types.CantSearchLibraries as CantSearchLibraries
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.CastsCounted as CastsCounted
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.CounterProhibition as CounterProhibition
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DrawPlace as DrawPlace
import qualified Parun.Types.DrawReveal as DrawReveal
import qualified Parun.Types.EntriesTrigger as EntriesTrigger
import qualified Parun.Types.ExtraVotes as ExtraVotes
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForbiddenAct as ForbiddenAct
import qualified Parun.Types.FreeCast as FreeCast
import qualified Parun.Types.GameOutcome as GameOutcome
import qualified Parun.Types.HandedChoice as HandedChoice
import qualified Parun.Types.HexproofExemption as HexproofExemption
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordRiderGrant as KeywordRiderGrant
import qualified Parun.Types.LandAllowance as LandAllowance
import qualified Parun.Types.LoyaltyGrant as LoyaltyGrant
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ModifiedRoll as ModifiedRoll
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.PlayAsCopy as PlayAsCopy
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlotFromZone as PlotFromZone
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Shows as Shows
import qualified Parun.Types.SpendManaAsThough as SpendManaAsThough
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StateBasedAction as StateBasedAction
import qualified Parun.Types.StatedFlip as StatedFlip
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapForMana as TapForMana
import qualified Parun.Types.TargetRestriction as TargetRestriction
import qualified Parun.Types.TurnScope as TurnScope

-- | CR 611.1's third clause: a continuous effect affecting players or the rules
-- of the game rather than the characteristics of an object, applied after
-- CR 613.1's layers (CR 613.10, 613.11).
--
-- Open-half card data. Only Parun.Engine.PlayerEffect may case on it to ask
-- what an effect means, save one arm: Parun.Engine.Devotion reads
-- IncreaseDevotion, below every module that could import this one's reader, for
-- CR 700.5a's count.
data PlayerEffect
  = -- | CR 601.3: this player can't cast spells at all.
    CantCastSpells
  | -- | CR 602.5: this player can't activate the matching abilities, mana abilities included.
    --
    -- The Filter names the abilities' sources, the empty And every source; the
    -- criteria narrow it to some of their abilities.
    CantActivateAbilities (Filter.Filter Keyword.Keyword) (ActivationCriteria.ActivationCriteria Keyword.Keyword)
  | -- | CR 601.3: this player can't cast more than this many matching spells among those counted.
    --
    -- The Filter names both the spells counted and those prohibited, the empty
    -- And every spell.
    CantCastMoreThan (Filter.Filter Keyword.Keyword) Natural.Natural CastsCounted.CastsCounted
  | -- | CR 613.11 / 601.2f / 602.2b: matching spells or abilities cost more, less or a cost beside.
    ModifyCost CostModifier.CostModifier
  | -- | CR 118.9 / 602.2b / 118.12: may pay this rather than a matching keyword's stated cost.
    AlternativeKeywordCost AlternativeKeywordCost.AlternativeKeywordCost
  | -- | CR 305.2: this player may play this many more lands each turn.
    --
    -- A printed "on each of your turns" needs no restriction (CR 305.3;
    -- data/scenarios/game's "flash does not let a land be played").
    PlayAdditionalLands LandAllowance.LandAllowance
  | -- | CR 402.2: this player has no maximum hand size.
    NoMaximumHandSize
  | -- | CR 402.2 / 611.3a: this player's maximum hand size IS this number, read against the source.
    SetMaximumHandSize Quantity.Quantity
  | -- | CR 402.2 / 613.11: this player's maximum hand size is INCREASED by this number.
    IncreaseMaximumHandSize Natural.Natural
  | -- | CR 402.2 / 613.11: this player's maximum hand size is REDUCED by this, floored at zero.
    ReduceMaximumHandSize Natural.Natural
  | -- | CR 700.5a: this player's devotion to each colour and combination of colours is INCREASED.
    IncreaseDevotion Natural.Natural
  | -- | CR 704.5c / 704.6b: that many more poison counters before this player loses for them.
    PoisonTolerance Natural.Natural
  | -- | CR 903.10a: combat damage a commander deals this player counts this many times over.
    --
    -- The count alone: the damage dealt and the life lost are unchanged.
    MultiplyCommanderDamage Natural.Natural
  | -- | CR 408.1 / 704: keeps one commander in the command zone, the rest going to the graveyard.
    OneCommanderInCommandZone
  | -- | CR 702.166a: this player may sacrifice any permanent to bargain.
    BargainsAnyPermanent
  | -- | CR 702.133a / 613.11: a spell this player cast using jump-start isn't exiled by it.
    --
    -- Asked as the spell would leave the stack.
    KeepsJumpStartSpells
  | -- | CR 700.2 / 613.11: may choose one or more different modes rather than the number printed.
    MayChooseOneOrMoreModes
  | -- | CR 701.21a: a sacrifice asking for one of these card types takes any of them (Slobad).
    SacrificesInterchangeably (Set.Set CardType.CardType)
  | -- | CR 119.3: this player's life total can't go above this number by a gain (You Compleat Me).
    MaximumLifeTotal Natural.Natural
  | -- | CR 500.5 / 703.4q: this player keeps matching unspent mana as a step or phase ends.
    --
    -- With a type, mana they would lose becomes it instead (CR 614.1a).
    DontLoseUnspentMana ManaFilter.ManaFilter (Maybe ManaType.ManaType)
  | -- | CR 500.5 / 119.3: as this player loses unspent mana, they lose that much life.
    LoseLifeForUnspentMana
  | -- | CR 116.2c / 605.3a / 119.4: may pay this much life to add one mana, as with a mana ability.
    MayPayLifeForMana Natural.Natural ManaType.ManaType
  | -- | CR 107.4f / 119.4 / 601.2h: may pay 2 life for each mana symbol of this color in a cost.
    MayPayLifeForSymbol Color.Color
  | -- | CR 609.4b / 613.11: may spend the mana the payload names as though of the types it names.
    SpendManaAsThough SpendManaAsThough.SpendManaAsThough
  | -- | CR 702.18a / 702.11c / 702.11d: can't be targeted by what the scope's players control.
    --
    -- Given a quality, only of those whose source has it; given a kind, only of
    -- that kind (CR 115.1).
    CantBeTargetedBy PlayerScope.PlayerScope (Maybe (Filter.Filter Keyword.Keyword)) (Maybe StackObjectKind.StackObjectKind)
  | -- | CR 702.16a / 702.16j: this player has protection from the quality the Filter states.
    --
    -- CR 702.16e's prevention reaches the player through
    -- Parun.Engine.PlayerEffect.protectionCarriers
    -- (data/scenarios/cast-prohibition's CR 702.16e scenarios).
    HasProtectionFrom (Filter.Filter Keyword.Keyword)
  | -- | CR 601.3b: this player may cast a matching spell as though it had flash.
    --
    -- Given a scope, only the first matching spell they cast in a turn it
    -- admits.
    CastAsThoughItHadFlash (Filter.Filter Keyword.Keyword) (Maybe TurnScope.TurnScope)
  | -- | CR 601.1a / 601.3b: may PLAY a matching card, a land included, as though it had flash.
    MayPlayAsThoughItHadFlash (Filter.Filter Keyword.Keyword)
  | -- | CR 602.5: may activate a keyword's abilities past one clause of its rider.
    KeywordRiderGrant KeywordRiderGrant.KeywordRiderGrant
  | -- | CR 606.3: may activate a matching permanent's loyalty abilities past one of its clauses.
    LoyaltyGrant LoyaltyGrant.LoyaltyGrant
  | -- | CR 602.2 / 106.12: may tap matching permanents they don't control for mana.
    MayTapForMana TapForMana.TapForMana
  | -- | CR 602.2 / 609.4: may activate matching permanents' abilities as though they controlled them.
    MayActivateAsController (Filter.Filter Keyword.Keyword)
  | -- | CR 701.6a / 613.11: matching spells or abilities of the scope's players can't be countered.
    --
    -- Only by the matching counterers.
    CantBeCountered CounterProhibition.CounterProhibition
  | -- | CR 611.2a / 611.2f: a matching spell they cast has these keywords, from CR 601.2a on.
    --
    -- Under Duration.UntilUsed, the next one alone, which uses the row up.
    SpellsYouCast (Filter.Filter Keyword.Keyword) [Keyword.Keyword]
  | -- | CR 701.46a / 609.4: a matching permanent adapts as though it had no +1\/+1 counters on it.
    AdaptIgnoringCounters (Filter.Filter Keyword.Keyword)
  | -- | CR 115 / 101.2 / 613.11: matching permanents of the scope's players can't be targeted.
    --
    -- By the restriction's kind of spell or ability only.
    RestrictTargeting (TargetRestriction.TargetRestriction (Filter.Filter Keyword.Keyword))
  | -- | CR 702.11e: may target what the payload names as though it didn't have hexproof.
    TargetPastHexproof HexproofExemption.HexproofExemption
  | -- | CR 615.12 / 613.11: damage matching the pattern can't be prevented.
    --
    -- Parun.CardSpec lints the pool for a narrowed PlayerScope, which is what
    -- makes Parun.Engine.PlayerEffect.unpreventable's board-wide fold exact.
    -- (data/scenarios/damage-replacement/cr-615-7-combat-damage-from-a-creature-the-beast-s-controller-does-not-control-is-prevented.json,
    -- data/scenarios/prevention's "the clause reaches
    -- the creature the resolution named")
    DamageCantBePrevented DamagePattern.DamagePattern
  | -- | CR 614.17 / 613.11: damage matching the pattern can't be redirected.
    DamageCantBeRedirected DamagePattern.DamagePattern
  | -- | CR 120.3 / 613.11: damage matching the pattern is dealt as if its source had the keyword.
    --
    -- Asked as the damage is dealt
    -- (Parun.Engine.Event.Deal.resolveDamageBatch).
    -- (data/scenarios/cr-120-3-phyrexian-unlife-turns-damage-to-you-at-0-or-less-life-into-poison.json)
    DamageAsThoughSourceHad DamagePattern.DamagePattern Keyword.Keyword
  | -- | CR 701.23 / 613.11: this player can't search libraries.
    CantSearchLibraries CantSearchLibraries.CantSearchLibraries
  | -- | CR 614.1a / 701.23f: searches only that many of a library's top cards instead of it all.
    SearchesTopOfLibraries Natural.Natural
  | -- | CR 704: the state-based action doesn't apply to their matching permanents.
    StateBasedActionDoesntApply StateBasedAction.StateBasedAction (Filter.Filter Keyword.Keyword)
  | -- | CR 701.32 / 904.9: schemes can't be set in motion.
    CantSetSchemesInMotion
  | -- | CR 901.9b: a blank roll of this player's planar die is a chaos roll as well.
    BlankPlanarDieRollsAreChaos
  | -- | CR 500.1: this player's turns take their phases in reverse, each phase's steps as usual.
    PhasesReversed
  | -- | CR 514.2: "until end of turn" and "this turn" effects don't end at the cleanup step.
    TurnEffectsDontEnd
  | -- | CR 405.5: the bottom object of the stack resolves, not the top one, as all players pass.
    StackReversed
  | -- | CR 101.4: the turn order is reversed.
    TurnOrderReversed
  | -- | CR 401.2: this player's library is turned over, its bottom card now its top.
    LibraryTurnedOver
  | -- | CR 504.1 / 613.11: draws a card in the draw step of each player in this relation to them.
    DrawsDuringDrawSteps PlayerRelation.PlayerRelation
  | -- | CR 121.1 / 613.11: where this player draws from, rather than the top of their library.
    DrawsFrom DrawPlace.DrawPlace
  | -- | CR 603.6a / 603.2d / 613.11: how an event changes the triggering of their abilities.
    EntriesTrigger EntriesTrigger.EntriesTrigger
  | -- | CR 603.2d / 613.11: how triggered abilities of this player's matching objects trigger.
    BearersTrigger BearersTrigger.BearersTrigger
  | -- | CR 724.2: while they search their library, CR 109.5's "you" of the row controls them.
    ControlledWhileSearching
  | -- | CR 508.1a / 509.1a / 601.2c / 701.38a / 613.11: someone else makes this choice for them.
    --
    -- CR 109.5's "you" of the row (Nothing), or the role's holder. This player
    -- still attacks, blocks, pays, votes or aims.
    YouChoose (Maybe PlayerRole.PlayerRole) HandedChoice.HandedChoice
  | -- | CR 509.1 / 700.3: divides creatures into piles instead of blocking (Camouflage).
    --
    -- One pile per creature attacking this player, assigned to those attackers
    -- at random.
    BlocksFromPiles
  | -- | CR 601.2c / 603.3d: each target this player announces is drawn at random (High Troller).
    --
    -- They still announce how many.
    TargetsAtRandom
  | -- | CR 205.3: this player has this subtype, though no object ("You are a Flagbearer").
    --
    -- Read by Parun.Engine.TargetRestriction.demands alone: such a player is no
    -- creature, and no other rule asks a player's subtype.
    HasSubtype Subtype.Subtype
  | -- | This player's name loses its first letter, as Modification.DeleteNameInitial's do.
    DeletesNameInitial
  | -- | CR 701.23 / 601.3 / 609.4b: exiles each card found while searching their own library.
    --
    -- The row's "you" may play those cards, spending mana as though it were
    -- mana of any color.
    ExilesFoundWhileSearching
  | -- | CR 508.1c: can't attack with creatures but at this neighbor and planeswalkers they control.
    CantAttackWithCreatures (Maybe Neighbor.Neighbor)
  | -- | CR 508.1d / 508.1h / 611.2c: attacking this player costs this.
    --
    -- Attacking what the cost's scope names beside them does too; under
    -- EveryAttack, this player's attacking creatures cost it instead.
    CostToAttack AttackCost.AttackCost
  | -- | CR 509.1b / 509.1d / 611.2a: this player's creatures cost this to block.
    CostToBlock BlockCost.BlockCost
  | -- | CR 601.3a: this player can't cast a matching spell, read against the proposal's projection.
    --
    -- The Quantity, read with this player as CR 109.5's "you", is what the
    -- Filter's EnclosingAmount compares against.
    CantCastMatching (Filter.Filter Keyword.Keyword) (Maybe Quantity.Quantity)
  | -- | CR 307.5: this player can cast spells only when they could cast a sorcery.
    CastOnlyAtSorcerySpeed
  | -- | CR 116.2h / 702.143a: this player may foretell on any player's turn.
    MayForetellDuringAnyTurn
  | -- | CR 305.1: this player can't play a matching land.
    CantPlayLands (Filter.Filter Keyword.Keyword)
  | -- | CR 601.3: may cast a matching card from the zone the payload names; one permission will do.
    --
    -- The narrowing to a library's top card is
    -- Parun.Engine.Cast.pileCandidates' and never a Filter's.
    CastFrom CastFromZone.CastFromZone
  | -- | CR 305.1: this player may play lands from the zone the reference names.
    --
    -- A library reference means its TOP CARD (Parun.Engine.Cast.pileCandidates;
    -- Parun.CastPermissionSpec's FutureSight group).
    PlayLandsFrom InZone.InZone
  | -- | CR 305.1 / 601.3 / 707.2: may play a matching card as a copy of a reference card.
    --
    -- (data/scenarios/vanguard/dakkon-blackblade-avatar-plays-a-colored-card-as-a-random-basic-land.json,
    -- form-of-the-mulldrifter-casts-a-creature-card-as-mulldrifter.json)
    PlayAsCopy PlayAsCopy.PlayAsCopy
  | -- | CR 702.170f: a matching card in the named zone may be plotted for its plot or mana cost.
    PlotFrom PlotFromZone.PlotFromZone
  | -- | CR 118.9: may pay the stated cost, or nothing, rather than a matching spell's mana cost.
    PayRatherThanManaCost FreeCast.FreeCast
  | -- | CR 101.2 / 122.1: can't get counters of the kind the Maybe names, or of any for Nothing.
    CantGetCounters (Maybe PlayerCounterKind.PlayerCounterKind)
  | -- | CR 705.3: a coin flip this player flips has a certain result and\/or this player wins it.
    StateCoinFlip StatedFlip.StatedFlip
  | -- | CR 706.2: a modifier their die rolls take from a source other than the instruction.
    ModifyDieRoll ModifiedRoll.ModifiedRoll
  | -- | CR 701.38d: votes this player gets beyond the one CR 701.38a gives every seat.
    AdditionalVotes ExtraVotes.ExtraVotes
  | -- | CR 701.25b: this player may look at this many more cards each time they surveil.
    AdditionalSurveilCards Natural.Natural
  | -- | CR 702.85b: may put a matching card exiled by their cascade onto the battlefield tapped.
    PutTappedAsYouCascade (Filter.Filter Keyword.Keyword)
  | -- | CR 101.2 / 614.17: this player can't perform the act.
    Cant ForbiddenAct.ForbiddenAct
  | -- | CR 104.2b / 104.3 / 704.5a: can't win, can't lose, or doesn't lose for one reason.
    Precluded GameOutcome.GameOutcome
  | -- | CR 104.2b: this player wins the game once every player named has left it.
    --
    -- Each reference is read with this player as CR 109.5's "you", and fixed as
    -- the effect begins (data/scenarios/planechase/team-up-*.json).
    WinsOnceGone (NonEmpty.NonEmpty PlayerRef.PlayerRef)
  | -- | CR 401.5 / 400.2 / 708.5: cards of this player's that are shown, and to whom.
    Shows Shows.Shows
  | -- | CR 603.11 / 121.9: reveals, or may reveal, the first or each card they draw, as drawn.
    RevealsDraw DrawReveal.DrawReveal
  deriving (Eq, Ord, Show)
