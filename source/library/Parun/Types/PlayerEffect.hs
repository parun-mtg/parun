{-# LANGUAGE Safe #-}

module Parun.Types.PlayerEffect where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.AlternativeKeywordCost as AlternativeKeywordCost
import qualified Parun.Types.AttackCost as AttackCost
import qualified Parun.Types.BearersTrigger as BearersTrigger
import qualified Parun.Types.BlockCost as BlockCost
import qualified Parun.Types.CantSearchLibraries as CantSearchLibraries
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.CastsCounted as CastsCounted
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CombatDeclaration as CombatDeclaration
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.CounterProhibition as CounterProhibition
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DrawReveal as DrawReveal
import qualified Parun.Types.EntriesTrigger as EntriesTrigger
import qualified Parun.Types.ExtraVotes as ExtraVotes
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForbiddenAct as ForbiddenAct
import qualified Parun.Types.FreeCast as FreeCast
import qualified Parun.Types.GameOutcome as GameOutcome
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
import qualified Parun.Types.TapForMana as TapForMana
import qualified Parun.Types.TargetRestriction as TargetRestriction
import qualified Parun.Types.TurnScope as TurnScope

-- | CR 611.1's third clause: a continuous effect affecting players or the rules
-- of the game rather than the characteristics of an object. The player analogue
-- of Parun.Types.Modification, and NOT a member of it: CR 613.1's layers compute
-- an OBJECT's characteristics, while CR 613.10 and 613.11 apply these AFTER that
-- machine has run. There is no Layer constructor here.
--
-- Open-half card data. Parun.Engine.PlayerEffect is the only module that may case
-- on it to ask what an effect MEANS, save one arm: Parun.Engine.Devotion reads
-- IncreaseDevotion, below every module that could import this one's reader, for
-- CR 700.5a's count. Parun.Engine.Children.playerEffectChildren
-- cases on it too and reads nothing -- the structural walks' traversal, which
-- reconstructs every arm, the same standing effectChildren has over
-- Parun.Types.Effect.
data PlayerEffect
  = -- | CR 601.3 / Silence: this player can't cast spells at all.
    CantCastSpells
  | -- | CR 602.5 / Sen Triplets: this player can't activate abilities at all.
    --
    -- The player-axis twin of CR 701.35a's detain, which stamps one OBJECT
    -- (Parun.Types.Object.detainedUntil), and of Parun.Types.ActivationProhibition,
    -- which is the printed sentence aimed at one: this names nobody's permanent
    -- and refuses every activation the player would make. A MANA ABILITY too,
    -- which is why detain is the twin rather than split second (CR 702.61b):
    -- the sentence carves nothing out, so
    -- Parun.Engine.Cost.manaActivationsGiven reads it beside detain for CR
    -- 605.3a's windows.
    --
    -- The Filter names the abilities' SOURCES, Grand Abolisher's "abilities of
    -- artifacts, creatures, or enchantments"; the empty And is every source.
    -- The criteria narrow it to some of their abilities: Kang the Conqueror's
    -- "power-up abilities" (grantedBy), Yuriko, Blade of the Mighty's "abilities
    -- that aren't mana abilities" (whichKind), The Immortal Sun's "loyalty
    -- abilities" (whichLoyalty, CR 606.2).
    CantActivateAbilities (Filter.Filter Keyword.Keyword) (ActivationCriteria.ActivationCriteria Keyword.Keyword)
  | -- | CR 601.3 / Rule of Law, Phyrexian Censor, Irencrag Feat: this player
    -- can't cast more than this many matching spells among the casts counted;
    -- the Filter names both the spells counted and those prohibited, the empty
    -- And every spell.
    CantCastMoreThan (Filter.Filter Keyword.Keyword) Natural.Natural CastsCounted.CastsCounted
  | -- | CR 613.11 / 601.2f / 602.2b / Thalia, Heartstone, Drought: matching
    -- spells or activated abilities cost more, less or an additional cost.
    ModifyCost CostModifier.CostModifier
  | -- | CR 118.9 / 602.2b / 118.12: this player may pay this cost rather than
    -- the cost a matching keyword ability states (Kíli the Resourceful,
    -- Thick-Skinned Goblin).
    AlternativeKeywordCost AlternativeKeywordCost.AlternativeKeywordCost
  | -- | CR 305.2 / Exploration, Naya: this player may play this many more
    -- lands each turn than the one CR 305.2 normally allows.
    --
    -- The "on each of YOUR TURNS" both cards print needs no turn restriction: CR
    -- 305.3 forbids playing a land on another player's turn for any reason, as
    -- Parun.GameSpec's "CR 305.3 flash does not let a land be played on another
    -- player's turn" proves.
    PlayAdditionalLands LandAllowance.LandAllowance
  | -- | CR 402.2 / Reliquary Tower: this player has no maximum hand size.
    NoMaximumHandSize
  | -- | CR 402.2 / 611.3a / The Ten Rings, Winter, Misanthropic Guide: this
    -- player's maximum hand size IS this number, read against the source.
    SetMaximumHandSize Quantity.Quantity
  | -- | CR 402.2 / 613.11 / Minamo Scrollkeeper: this player's maximum hand size
    -- is INCREASED by this number.
    IncreaseMaximumHandSize Natural.Natural
  | -- | CR 402.2 / 613.11 / Gnat Miser: this player's maximum hand size is REDUCED
    -- by this number, floored at zero by CR 107.1b.
    ReduceMaximumHandSize Natural.Natural
  | -- | CR 700.5a / Altar of the Pantheon: this player's devotion to each colour and
    -- each combination of colours is INCREASED by this number.
    IncreaseDevotion Natural.Natural
  | -- | CR 500.5 / 703.4q / Upwelling, Omnath Locus of Mana: this player does not
    -- lose the mana the filter names as a step or phase ends. With a type, CR
    -- 614.1a / Ozai, the Phoenix King: mana they would lose becomes it instead.
    DontLoseUnspentMana ManaFilter.ManaFilter (Maybe ManaType.ManaType)
  | -- | CR 500.5 / 119.3 / Yurlok of Scorch Thrash: as this player loses unspent
    -- mana, they lose that much life.
    LoseLifeForUnspentMana
  | -- | CR 116.2c / 605.3a / 119.4 / Channel: this player may pay this much life
    -- to add one mana of this type, wherever CR 605.3a offers a mana ability.
    MayPayLifeForMana Natural.Natural ManaType.ManaType
  | -- | CR 107.4f / 119.4 / 601.2h / K'rrik, Son of Yawgmoth: for each mana symbol of
    -- this color in a cost, this player may pay 2 life rather than that mana.
    MayPayLifeForSymbol Color.Color
  | -- | CR 609.4b / 613.11 / Celestial Dawn: this player may spend the mana the
    -- payload's filter names as though it were mana of the types it names.
    SpendManaAsThough SpendManaAsThough.SpendManaAsThough
  | -- | CR 702.18a / 702.11c / 702.11d / Ivory Mask, Leyline of Sanctity, Veil of
    -- Summer: this player can't be the target of spells or abilities controlled
    -- by the players the scope names and, given a quality, only those whose
    -- source has it; given a kind, only that kind (Peace Talks, CR 115.1).
    CantBeTargetedBy PlayerScope.PlayerScope (Maybe (Filter.Filter Keyword.Keyword)) (Maybe StackObjectKind.StackObjectKind)
  | -- | CR 702.16a / 702.16j / The Stasis Coffin, Runed Halo, Absolute Virtue:
    -- this player has protection from the quality the Filter states. Rule
    -- 702.16e's prevention
    -- reaches the player through Parun.Engine.PlayerEffect.protectionCarriers,
    -- proven by data/scenarios/cast-prohibition's "CR 702.16e" Runed Halo
    -- scenarios.
    HasProtectionFrom (Filter.Filter Keyword.Keyword)
  | -- | CR 601.3b / Vedalken Orrery: this player may cast a matching spell as
    -- though it had flash; given a scope, only the first matching spell they
    -- cast in a turn it admits, as Parun.Types.CostModifier.onlyNth reads
    -- (Radagast of Rhosgobel).
    CastAsThoughItHadFlash (Filter.Filter Keyword.Keyword) (Maybe TurnScope.TurnScope)
  | -- | CR 601.1a / 601.3b / Scout's Warning: this player may PLAY a matching card
    -- as though it had flash, which reaches a land where the arm above does not.
    MayPlayAsThoughItHadFlash (Filter.Filter Keyword.Keyword)
  | -- | CR 602.5 / Leonin Shikari, Birgi, God of Storytelling: this player may
    -- activate abilities under a rule-702 keyword past one clause of its rider.
    KeywordRiderGrant KeywordRiderGrant.KeywordRiderGrant
  | -- | CR 606.3 / The Wandering Emperor, The Chain Veil: this player may
    -- activate the loyalty abilities of a matching permanent past one clause of
    -- that rule.
    LoyaltyGrant LoyaltyGrant.LoyaltyGrant
  | -- | CR 602.2 / 106.12 / Piracy: this player may tap matching permanents
    -- they don't control for mana.
    MayTapForMana TapForMana.TapForMana
  | -- | CR 701.6a / 613.11 / Spider-Punk, Autumn's Veil: the matching spells and
    -- abilities on the stack controlled by the players this effect's scope names
    -- can't be countered by the matching counterers.
    CantBeCountered CounterProhibition.CounterProhibition
  | -- | CR 611.2a / 611.2f / Theorist's Proxy, Wand of the Worldsoul: the next
    -- matching spell this player casts uses it up, has these keywords from CR
    -- 601.2a on (Parun.Types.Object.castGrants), and becomes "that spell" to the
    -- rows its source installed beside it (Parun.Engine.Cast.bindUser).
    NextSpell (Filter.Filter Keyword.Keyword) [Keyword.Keyword]
  | -- | CR 701.46a / 609.4 / Biomancer's Familiar: a matching permanent adapts
    -- as though it had no +1\/+1 counters on it.
    AdaptIgnoringCounters (Filter.Filter Keyword.Keyword)
  | -- | CR 115 / 101.2 / 613.11 / Autumn's Veil: the matching permanents the
    -- players this effect's scope names control can't be the targets of the
    -- restriction's kind of spell or ability.
    RestrictTargeting (TargetRestriction.TargetRestriction (Filter.Filter Keyword.Keyword))
  | -- | CR 702.11e / Detection Tower: this player may target what the payload
    -- names as though it didn't have hexproof.
    TargetPastHexproof HexproofExemption.HexproofExemption
  | -- | CR 615.12 / 613.11 / Spider-Punk: damage matching the pattern can't be
    -- prevented. Parun.ReplacementSpec's questingBeastSpec proves the pattern's
    -- source and kind limbs against each other. Parun.CardSpec lints the pool
    -- for a narrowed PlayerScope, which is what makes
    -- Parun.Engine.PlayerEffect.unpreventable's board-wide fold exact.
    -- Whippoorwill's "that creature" aims the pattern at the recipient its own
    -- resolution chose, which data/scenarios/prevention's CR 615.12 Whippoorwill
    -- scenario proves is narrower than the board.
    DamageCantBePrevented DamagePattern.DamagePattern
  | -- | CR 614.17 / 613.11 / Lava Burst: damage matching the pattern can't be dealt
    -- instead to another permanent or player -- the redirection twin of the arm
    -- above.
    DamageCantBeRedirected DamagePattern.DamagePattern
  | -- | CR 120.3 / 613.11 / Phyrexian Unlife: damage matching the pattern is dealt
    -- as though its source had the keyword, asked as the damage is dealt
    -- (Parun.Engine.Event.Deal.resolveDamageBatch). Proved by the cr-120-3 scenarios.
    DamageAsThoughSourceHad DamagePattern.DamagePattern Keyword.Keyword
  | -- | CR 701.23 / 613.11 / Leonin Arbiter: this player can't search libraries.
    CantSearchLibraries CantSearchLibraries.CantSearchLibraries
  | -- | CR 614.1a / 701.23f / Aven Mindcensor: this player searches only that
    -- many of a library's top cards instead of the library.
    SearchesTopOfLibraries Natural.Natural
  | -- | CR 704.5i / 704.5j / Hall of Echoes, Sanctum Lurker, Spider-Verse: the
    -- state-based action doesn't apply to permanents this player controls
    -- matching the filter.
    StateBasedActionDoesntApply StateBasedAction.StateBasedAction (Filter.Filter Keyword.Keyword)
  | -- | CR 701.32 / 904.9 / All in Good Time: schemes can't be set in motion.
    CantSetSchemesInMotion
  | -- | CR 901.9b / Chaotic Aether: a blank roll of this player's planar die is
    -- a chaos roll as well.
    BlankPlanarDieRollsAreChaos
  | -- | CR 500.1 / Topsy Turvy: this player's turns take their phases in the
    -- reverse order, each phase's steps in their usual order.
    PhasesReversed
  | -- | CR 101.4 / Topsy Turvy: the turn order is reversed.
    TurnOrderReversed
  | -- | CR 504.1 / 613.11 / Teferi, Who Slows the Sunset's emblem: this player
    -- draws a card during the draw step of each player in this relation to them.
    DrawsDuringDrawSteps PlayerRelation.PlayerRelation
  | -- | CR 121.1 / 613.11 / River Song: this player draws the bottom card of
    -- their library rather than the top.
    DrawsFromBottom
  | -- | CR 603.6a / 603.2d / 700.4 / 508.3 / 601.2i / 121.1 / 708.8 / 510.2 / 120.3 / 613.11 / Hushwing
    -- Gryff, Yarok, the Desecrated, Hushbringer, Teysa Karlov, The Masamune,
    -- Windcrag Siege, Veyran, Voice of Duality, Krang, the All-Powerful, Panoptic
    -- Projektor, Felix Five-Boots, Wayta, Trainer Prodigy: how entries, deaths, attacks, casts, draws,
    -- turnings face up, combat damage to a player or damage to a permanent change the triggering of this player's abilities.
    EntriesTrigger EntriesTrigger.EntriesTrigger
  | -- | CR 603.2d / 613.11 / Sanctum of All, Nowhere to Run: how this player's
    -- triggered abilities of matching objects trigger, whatever their event.
    BearersTrigger BearersTrigger.BearersTrigger
  | -- | CR 724.2 / Opposition Agent: while this player searches their library,
    -- CR 109.5's "you" of the row controls them.
    ControlledWhileSearching
  | -- | CR 508.1a / 509.1a / 613.11 / Master Warcraft, Invasion Plans: CR
    -- 109.5's "you" of the row (Nothing), or the role's holder (CR 506.2's
    -- attacking player), chooses which of this player's creatures attack, or
    -- which block and how; announcements and payments stay theirs.
    YouChoose (Maybe PlayerRole.PlayerRole) CombatDeclaration.CombatDeclaration
  | -- | CR 509.1 / 700.3 / Camouflage: instead of declaring blockers, this player
    -- divides creatures they control into piles, one per creature attacking
    -- them, assigned to those attackers at random.
    BlocksFromPiles
  | -- | CR 701.23 / 601.3 / 609.4b / Opposition Agent: while this player
    -- searches their library, they exile each card they find instead, and the
    -- row's "you" may play those cards, spending mana as though it were mana of
    -- any color.
    ExilesFoundWhileSearching
  | -- | CR 508.1c / Angelic Arbiter, Teyo, Geometric Tactician: this player can't
    -- attack with creatures, except the neighbor given and planeswalkers they control.
    CantAttackWithCreatures (Maybe Neighbor.Neighbor)
  | -- | CR 508.1d / 508.1h / 611.2c / Forbidding Spirit, War Tax: creatures
    -- attacking this player, or what the cost's scope names beside them, cost
    -- this to attack; under EveryAttack, this player's attacking creatures do
    -- (Parun.Engine.AttackCost.costsOn).
    CostToAttack AttackCost.AttackCost
  | -- | CR 509.1b / 509.1d / 611.2a / War Cadence: this player's creatures cost
    -- this to block (Parun.Engine.BlockCost.costsOn).
    CostToBlock BlockCost.BlockCost
  | -- | CR 601.3a / Damping Engine: this player can't cast a spell matching the
    -- Filter, read against the proposal's projection; the Quantity, read with
    -- this player as CR 109.5's "you", is what its EnclosingAmount compares
    -- against (Lavinia, Azorius Renegade).
    CantCastMatching (Filter.Filter Keyword.Keyword) (Maybe Quantity.Quantity)
  | -- | CR 307.5 / Teferi, Mage of Zhalfir: this player can cast spells only at the
    -- moment CR 307.5 defines -- a main phase of their own turn with an empty
    -- stack, priority in hand.
    CastOnlyAtSorcerySpeed
  | -- | CR 116.2h / 702.143a / Cosmos Charger: this player may foretell on any
    -- player's turn.
    MayForetellDuringAnyTurn
  | -- | CR 305.1 / Damping Engine, City in a Bottle: this player can't play a land
    -- matching the Filter, which Damping Engine's unrestricted sentence writes as
    -- @And []@.
    CantPlayLands (Filter.Filter Keyword.Keyword)
  | -- | CR 601.3 / Yawgmoth's Will, Garruk's Horde, Sen Triplets: this player may
    -- cast a matching card from the zone the payload names.
    --
    -- ONE arm for every zone a CR 601.3 permission can open, the zone and its
    -- owner being the payload's (Parun.Types.CastFromZone). The graveyard and the
    -- top of a library had an arm each, and the second was the first with a
    -- different zone written into its name: the narrowing to the TOP card is
    -- Parun.Engine.Cast.pileCandidates' and never a Filter's, so nothing but the
    -- zone told the two apart.
    --
    -- Read as a DISJUNCTION (Parun.Engine.PlayerEffect.mayCastFrom): one
    -- applicable permission is enough, so CR 613.11's timestamp order has nothing
    -- to order.
    CastFrom CastFromZone.CastFromZone
  | -- | CR 305.1 / Crucible of Worlds: this player may play lands from the zone the
    -- reference names -- the play half of CastFrom above, since a land is played
    -- and never cast.
    --
    -- A library reference means its TOP CARD, the narrowing
    -- Parun.Engine.Cast.pileCandidates states for both halves of Future Sight's
    -- sentence; Parun.CastPermissionSpec's FutureSight group proves it.
    PlayLandsFrom InZone.InZone
  | -- | CR 305.1 / 707.2 / Dakkon Blackblade Avatar: this player may play a
    -- matching card from their hand as a copy of a reference card chosen at
    -- random. Proved by
    -- data/scenarios/vanguard/dakkon-blackblade-avatar-plays-a-colored-card-as-a-random-basic-land.json.
    PlayAsCopy PlayAsCopy.PlayAsCopy
  | -- | CR 702.170f / Fblthp, Lost on the Range: a matching card in the named
    -- zone may be plotted from there, for its own plot cost or its mana cost.
    PlotFrom PlotFromZone.PlotFromZone
  | -- | CR 118.9 / Omniscience, Dream Halls: this player may pay the stated cost,
    -- or nothing, rather than a matching spell's mana cost.
    PayRatherThanManaCost FreeCast.FreeCast
  | -- | CR 101.2 / 122.1 / Solemnity, Melira Sylvok Outcast: this player can't get
    -- counters -- of the kind the Maybe names, or of every kind where it is Nothing.
    CantGetCounters (Maybe PlayerCounterKind.PlayerCounterKind)
  | -- | CR 705.3 / Edgar, King of Figaro: an effect stating that a coin flip this
    -- player flips has a certain result and\/or that this player wins it.
    StateCoinFlip StatedFlip.StatedFlip
  | -- | CR 706.2 / Clam-I-Am, Wall of Fortune: a modifier this player's die rolls
    -- take from a source other than the instruction that ordered them.
    --
    -- StateCoinFlip's sibling one rule over: rule 705.3's statement and rule
    -- 706.2's other-source modifier both reach a piece of randomness a
    -- resolution is in the middle of, and neither names an object to hang on.
    ModifyDieRoll ModifiedRoll.ModifiedRoll
  | -- | CR 701.38d / Brago's Representative, Ballot Broker: votes this player
    -- gets beyond the one CR 701.38a gives every seat.
    AdditionalVotes ExtraVotes.ExtraVotes
  | -- | CR 701.25b / Enhanced Surveillance: this player may look at this many
    -- more cards each time they surveil.
    AdditionalSurveilCards Natural.Natural
  | -- | CR 702.85b / Averna, the Chaos Bloom: as this player cascades, they may
    -- put a matching card from among the exiled cards onto the battlefield
    -- tapped.
    PutTappedAsYouCascade (Filter.Filter Keyword.Keyword)
  | -- | CR 101.2 / 614.17: this player can't perform the act.
    Cant ForbiddenAct.ForbiddenAct
  | -- | CR 104.2b / 104.3 / 704.5a / Abyssal Persecutor, Platinum Angel, Lich: this
    -- player can't win, can't lose, or doesn't lose for having 0 or less life.
    Precluded GameOutcome.GameOutcome
  | -- | CR 401.5 / 400.2 / 708.5: cards of this player's that are shown, and to whom.
    Shows Shows.Shows
  | -- | CR 603.11 / 121.9 / Rowen, God-Eternal Kefnet, Booby Trap: this player
    -- reveals, or may reveal, the first card or each card they draw as they
    -- draw it.
    RevealsDraw DrawReveal.DrawReveal
  deriving (Eq, Ord, Show)
