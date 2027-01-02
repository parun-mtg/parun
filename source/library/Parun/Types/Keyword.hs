{-# LANGUAGE Safe #-}

module Parun.Types.Keyword where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Augment as Augment
import qualified Parun.Types.Backup as Backup
import qualified Parun.Types.BeamMeUp as BeamMeUp
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Casualty as Casualty
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.CompanionCondition as CompanionCondition
import qualified Parun.Types.CompanionUse as CompanionUse
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Craft as Craft
import qualified Parun.Types.Crew as Crew
import qualified Parun.Types.Cycling as Cycling
import qualified Parun.Types.Devour as Devour
import qualified Parun.Types.Echo as Echo
import qualified Parun.Types.Emerge as Emerge
import qualified Parun.Types.Equip as Equip
import qualified Parun.Types.Exert as Exert
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Gift as Gift
import qualified Parun.Types.Impending as Impending
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.KeywordCount as KeywordCount
import qualified Parun.Types.LevelUp as LevelUp
import qualified Parun.Types.Morph as Morph
import qualified Parun.Types.Ninjutsu as Ninjutsu
import qualified Parun.Types.PaidCopies as PaidCopies
import qualified Parun.Types.PartnerText as PartnerText
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.Prototype as Prototype
import qualified Parun.Types.Reinforce as Reinforce
import qualified Parun.Types.Specialize as Specialize
import qualified Parun.Types.Splice as Splice
import qualified Parun.Types.Suspend as Suspend
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Ward as Ward

-- | CR 702. A keyword is a CITATION, not an effect, so casing on this is NOT a
-- violation of the closed/open invariant, which forbids the rules core casing
-- on the IDENTITY OF AN EFFECT.
--
-- Exert is no rule 702 ability but rule 701.43's KEYWORD ACTION, which
-- CR 701.43d puts on a card as a static ability.
--
-- This type says only WHICH ability. How many instances an object has is
-- counted by Parun.Types.ProjectedCharacteristics.keywords and, for the printed
-- ones, Parun.Types.Face.keywords.
data Keyword
  = Deathtouch -- 702.2
  | Defender -- 702.3
  | DoubleStrike -- 702.4
  | -- | 702.6a: equip [cost], with CR 702.6c's quality and CR 702.6e's variant on the payload.
    Equip (Equip.Equip Keyword)
  | FirstStrike -- 702.7
  | -- | Unstable, no rule (CR 701.45a): it deals combat damage in a step after the regular one.
    LastStrike
  | -- | Unstable, no rule (CR 701.45a): it deals first-strike, regular and last-strike combat damage.
    TripleStrike
  | -- | Unfinity, no rule (CR 701.45a): first strike in combat with what comes after it alphabetically.
    AlphaStrike
  | -- | 702.8a: may be played any time you could cast an instant.
    Flash
  | Flying -- 702.9
  | Haste -- 702.10
  | -- | 702.11b with Nothing, 702.11d with Just: hexproof, optionally from a quality.
    Hexproof (Maybe (Filter.Filter Keyword))
  | Indestructible -- 702.12
  | Intimidate -- 702.13
  | -- | 702.14a: "[type]walk"; a Filter, since CR 702.14c reaches past a bare land type.
    Landwalk (Filter.Filter Keyword)
  | -- | 702.15b: damage dealt also gains life.
    Lifelink
  | -- | Earl of Squirrel, no rule: damage dealt also creates that many 1/1 green Squirrels.
    Squirrellink
  | -- | Phyrexian Seedling, no rule: damage dealt also proliferates that many times.
    Proliferatelink
  | -- | The Vegetable Car, no rule: damage becomes Food tokens for the source's controller.
    Onionfect
  | -- | 702.161a: an artifact creature on your turn, in layer 4 (CR 613.1d) but no CDA (CR 604.3).
    LivingMetal
  | -- | 702.162a: the cost to cast this card converted, read off the front face (CR 712.8d).
    MoreThanMeetsTheEye (Cost.Cost Keyword)
  | -- | 702.16a: four prohibitions under one key; none of the rule's variants has a constructor.
    --
    -- - 702.16h's "from each [characteristic]" is one instance per quality;
    --   Parun.CardSpec's "CR 702.16h" lint checks that each names its whole domain.
    -- - 702.16j's "from everything" is Filter.And [] (data/scenarios/target's
    --   CR 702.16j cases, data/scenarios/cast-prohibition's CR 702.16j cases).
    -- - 702.16k's "from [a player]" is Filter.OfChosenPlayer
    --   (data/scenarios/damage's CR 702.16k cases, combat and target;
    --   Parun.AuraSpec's CR 702.16k cases).
    -- - 702.16n's exception is the payload's second field
    --   (data/scenarios/aura's CR 702.16n cases, Parun.AuraSpec's CR 702.16n
    --   cases).
    Protection (Protection.Protection Keyword)
  | Reach -- 702.17
  | -- | 702.18a: can't be the target of spells or abilities.
    Shroud
  | Trample -- 702.19
  | -- | 702.19c: trample over planeswalkers, a second tier to CR 702.19b's gate.
    TrampleOverPlaneswalkers
  | -- | Tantrum (Toddler's Rage): trample's CR 702.19b division, for a blocking creature.
    Tantrum
  | -- | Deworded (Muraganda Eldrazi): this creature counts as having no abilities, everywhere.
    Deworded
  | -- | Nimble (Brigid, Who's Seen Some Stuff): can't be blocked by creatures with power 3 or greater.
    Nimble
  | -- | Thoughtweft (Brigid, Who's Seen Some Stuff): has each keyword ability printed on its controller's other creatures with thoughtweft.
    Thoughtweft
  | -- | Commander enchantment (Taught by Serra): an Aura that stays on a commander between face-up zones.
    CommanderEnchantment
  | Vigilance -- 702.20
  | -- | 702.21a: ward [cost]; CR 702.21b's X rides the payload's second field.
    Ward (Ward.Ward Keyword)
  | -- | Aggressive (Bear with Set's Mechanic): a second combat phase for such creatures alone (CR 500.8).
    Aggressive
  | Banding -- 702.22
  | -- | 702.22b: "bands with other [quality]" (CR 702.22c).
    BandsWithOther (Filter.Filter Keyword)
  | -- | 702.23a: rampage N, a bonus for each blocker beyond the first.
    Rampage Natural.Natural
  | -- | 702.24a: the cost per age counter; several instances count the one pile (CR 702.24b).
    CumulativeUpkeep (Cost.Cost Keyword)
  | -- | 702.25a: a penalty on a blocker without flanking.
    Flanking -- 702.25
  | -- | 702.26a: read by Parun.Engine.Phasing off the CR 502.1 turn-based action, not minted.
    Phasing
  | -- | 702.27a: an optional additional cost that returns the spell to hand as it resolves.
    Buyback (Cost.Cost Keyword)
  | -- | 702.28b: creatures with shadow and those without can't block one another.
    Shadow
  | -- | 702.29a: cycling [cost]; Just is CR 702.29e's typecycling, which is cycling (CR 702.29f).
    Cycling (Cycling.Cycling Keyword)
  | -- | 702.30a: echo [cost], always printed: CR 702.30b's errata is in the Oracle text.
    Echo (Echo.Echo Keyword)
  | -- | 702.31b: can't be blocked by creatures without horsemanship.
    Horsemanship
  | -- | 702.32a: fading N, entering with N fade counters.
    Fading Natural.Natural
  | -- | 702.33a: one kicker cost; CR 702.33b's two are two of these, kept apart by cost.
    Kicker (Cost.Cost Keyword)
  | -- | 702.33c: a kicker cost payable any number of times.
    Multikicker (Cost.Cost Keyword)
  | -- | 702.33h: a kicker cost that also gives {TK} and a sticker.
    StickerKicker (Cost.Cost Keyword)
  | -- | 702.34a: the cost to cast this card from its owner's graveyard.
    Flashback (Cost.Cost Keyword)
  | -- | The cost to cast this card from exile (Boltfire's rulings, 2024-08-02; no CR 702 rule).
    Flashforward (Cost.Cost Keyword)
  | Fear -- 702.36
  | -- | 702.37a: morph; the Cost is CR 702.37e's turn-up action, CR 702.37b's a MorphVariant.
    Morph (Morph.Morph Keyword)
  | -- | 702.38a: amplify N, N +1/+1 counters for each card revealed as it enters.
    Amplify Natural.Natural
  | -- | 702.39a: attacks, and may have a target creature block it if able.
    Provoke
  | -- | 702.40a: a cast trigger copying the spell for each spell cast before it this turn.
    Storm
  | -- | 702.41a: "affinity for [text]"; the Filter is the [text] alone, "you control" being minted.
    Affinity (Filter.Filter Keyword)
  | -- | 702.42a: the additional cost of choosing all modes (CR 700.2).
    Entwine (Cost.Cost Keyword)
  | -- | 702.43a: modular N; Nothing is CR 702.44c's Sunburst, N the colors of mana spent.
    Modular (Maybe Natural.Natural)
  | -- | 702.44a: counters for the colors of mana spent; CR 702.44c's other use is Modular Nothing.
    Sunburst
  | -- | 702.45a: bushido N, a bonus on blocking or becoming blocked.
    Bushido (KeywordCount.KeywordCount Keyword)
  | -- | 702.46a: soulshift N, a death trigger returning a Spirit card.
    Soulshift (KeywordCount.KeywordCount Keyword)
  | -- | 702.47a: splice onto [quality] [cost], functioning from a hand.
    Splice (Splice.Splice Keyword)
  | -- | 702.48a: [quality] offering, an optional sacrifice that reduces the total cost.
    Offering (Filter.Filter Keyword)
  | -- | 702.49a: ninjutsu [cost]; CR 702.49d's commander ninjutsu is its `variant`.
    --
    -- The minted "Reveal this card" component keeps the card in hand until it
    -- is paid (CR 118.3). It reveals nothing itself, CR 602.2a having done so.
    Ninjutsu (Ninjutsu.Ninjutsu Keyword)
  | -- | Ustujnin [cost] (Reverse Ninja): ninjutsu's mirror, a blocker swapped for a blocking creature.
    Ustujnin (Cost.Cost Keyword)
  | -- | 702.50a: two SPELL abilities, performed by Parun.Engine.Resolve.applyEpic. (Parun.CastSpec)
    Epic
  | -- | 702.192a: a free copy each precombat main phase (Parun.Engine.Resolve.applyParadigm).
    Paradigm
  | -- | 702.51a: convoke; no candidate cost, as it applies after the total is set (CR 702.51b).
    --
    -- (data/scenarios/cost's "the entry trigger grows the creatures that
    -- convoked")
    --
    -- Tapped taps the creatures; Untapped untaps them (Shadowmoor Draw Spell).
    Convoke TapState.TapState
  | -- | 702.52a: dredge N, replacing a draw, from a graveyard only.
    Dredge Natural.Natural
  | -- | 702.54a: bloodthirst N; Nothing is rule 702.54b's X, which states no condition.
    Bloodthirst (Maybe Natural.Natural)
  | -- | 702.55a: exiled haunting a creature, as it dies or, on a spell, as that resolves.
    Haunt
  | -- | 702.56a: replicate [cost], payable any number of times for a copy each.
    Replicate (Cost.Cost Keyword)
  | -- | 702.58a: graft N, +1\/+1 counters that may move onto entering creatures.
    Graft Natural.Natural
  | -- | 702.59a: recover [cost], a graveyard trigger as a creature dies.
    Recover (Cost.Cost Keyword)
  | -- | 702.60a: ripple N, a cast trigger revealing the top N cards.
    Ripple Natural.Natural
  | -- | 702.61a: nothing is minted: other players' gates ask about it.
    SplitSecond
  | -- | 702.62a: suspend N--[cost]; Nothing is what an effect gives, with no N and no cost (Delay).
    Suspend (Maybe (Suspend.Suspend Keyword))
  | -- | 702.63a: vanishing N; Nothing is CR 702.63b's, which enters with no time counters.
    Vanishing (Maybe Natural.Natural)
  | -- | 702.64a: absorb N, prevented from each damage event anew (CR 702.64b).
    Absorb Natural.Natural
  | -- | 702.65a: aura swap [cost], minted as Effect.ExchangeCardZones.
    AuraSwap (Cost.Cost Keyword)
  | -- | 702.66a: exiles graveyard cards for generic mana, once the total cost is set (CR 702.66b).
    Delve
  | -- | 702.67a: fortify [cost], attaching to a land.
    Fortify (Cost.Cost Keyword)
  | -- | 702.68a: frenzy N, a bonus on attacking unblocked.
    Frenzy Natural.Natural
  | -- | 702.69a: a cast trigger, a copy for each permanent put into a graveyard this turn.
    Gravestorm
  | -- | 702.70a: poisonous N; the Ns are not summed (CR 702.70b).
    Poisonous Natural.Natural
  | -- | 702.72a: champion an [object]; the Filter is the [object] alone, "another" being minted.
    Champion (Filter.Filter Keyword)
  | -- | 702.73a: every creature type, by a CDA (CR 604.3) in layer 4.
    Changeling
  | -- | 702.74a: evoke [cost], an alternative cost that sacrifices the permanent as it enters.
    Evoke (Cost.Cost Keyword)
  | -- | 702.75a: hideaway N, without the "enters tapped" of CR 702.75b's errata.
    Hideaway Natural.Natural
  | -- | 702.76a: prowl [cost], an alternative cost.
    Prowl (Cost.Cost Keyword)
  | -- | 702.77a: reinforce N-[cost], functioning only from a hand.
    --
    -- The ability exists in every other zone all the same (rule 702.77b)
    -- (Parun.UntapRestrictionSpec's "under Tsabo's Web the Rustic Clachan").
    Reinforce (Reinforce.Reinforce Keyword)
  | -- | 702.78a: an optional cost of tapping two creatures, for a copy.
    Conspire
  | -- | 702.79a: returns from death with a -1/-1 counter, if it had none.
    Persist
  | -- | 702.80a: damage to a creature becomes -1/-1 counters (CR 120.3d).
    Wither
  | -- | 702.82a \/ 702.82c: devour N, or devour [quality] N.
    Devour (Devour.Devour Keyword)
  | -- | 702.83a: a bonus to a creature attacking alone; two instances are two abilities.
    Exalted
  | -- | 702.84a: unearth [cost], functioning in a graveyard.
    Unearth (Cost.Cost Keyword)
  | -- | Fossilize [cost], functioning in a graveyard (Sue, Everlasting Dinosaur; no CR 702 rule).
    Fossilize (Cost.Cost Keyword)
  | -- | 702.85a: a cast trigger, a cheaper card off the library cast for free.
    Cascade
  | -- | 702.86a: annihilator N, sacrifices by the defending player (CR 508.5).
    Annihilator (KeywordCount.KeywordCount Keyword)
  | -- | 702.87a: level up [cost]; the level symbols are ordinary static abilities (CR 711.2a).
    LevelUp (LevelUp.LevelUp Keyword)
  | Infect -- 702.90
  | -- | 702.91a: a bonus to each other attacking creature.
    BattleCry
  | -- | 702.92a: creates a Germ as it enters, and attaches to it.
    LivingWeapon
  | -- | 702.93a: returns from death with a +1/+1 counter, if it had none.
    Undying
  | -- | 702.94a: miracle [cost], for the turn's first draw, revealed (CR 603.11).
    Miracle (KeywordCost.KeywordCost Keyword)
  | -- | 702.95a: two entry triggers that may pair this creature with another.
    Soulbond
  | -- | Azra Matchthrower's battlebond: soulbond with a battle (CR 702.95a).
    Battlebond
  | -- | 702.96a: overload [cost], an alternative cost turning "target" into "each" (CR 612.1).
    --
    -- A card states its "each" reading as a clause gated on Quantity.CastUsing,
    -- and CR 702.96b drops its slots (Parun.Engine.Keyword.castOverloaded).
    Overload (Cost.Cost Keyword)
  | -- | 702.98a: an optional +1/+1 counter; one from anywhere stops it blocking.
    Unleash
  | -- | 702.99a: exiled encoded on a creature, whose trigger casts a copy of the card.
    Cipher
  | -- | 702.100a: a +1/+1 counter as a creature with greater power or toughness enters.
    Evolve
  | -- | 702.101a: may pay {W\/B} for each spell cast, to drain each opponent.
    Extort
  | -- | 702.102a: both halves castable from hand as one fused spell (CR 702.102b-d).
    Fuse
  | -- | 702.104a: tribute N; CR 702.104b's "if tribute wasn't paid" reads Object.tributePaid.
    Tribute Natural.Natural
  | -- | 702.105a: a +1/+1 counter on attacking the player with the most life.
    Dethrone
  | -- | 702.106a: secretly names a card as it enters the command zone.
    HiddenAgenda
  | -- | 702.106f: hidden agenda naming two different cards.
    DoubleAgenda
  | -- | 702.107a: outlast [cost], tapping for a +1/+1 counter.
    Outlast (Cost.Cost Keyword)
  | -- | 702.108a: a bonus for each noncreature spell cast.
    Prowess
  | -- | 702.109a: dash [cost], an alternative cost giving haste and a return to hand.
    Dash (Cost.Cost Keyword)
  | -- | 702.110a: "When this creature enters, you may sacrifice a creature."
    Exploit
  | -- | 702.111b: can't be blocked except by two or more creatures.
    Menace
  | -- | 702.112a: renown N; renowned itself is a designation (CR 702.112b).
    Renown Natural.Natural
  | -- | 702.113a: awaken N--[cost], an alternative cost.
    --
    -- THE COST ALONE is the payload: the card states the spell ability as a
    -- clause gated on Quantity.CastUsing, with N written where the counters are
    -- put. Rule 702.113b's missing target is Parun.Engine.Cast.trimModal
    -- (data/scenarios/cast's CR 702.113b cases).
    Awaken (Cost.Cost Keyword)
  | Devoid -- 702.114
  | -- | 702.115a: combat damage to a player exiles their top card, face up (CR 406.3).
    Ingest
  | -- | 702.116a: attacks with a token copy for each other opponent.
    Myriad
  | -- | 702.117a: surge [cost], an alternative cost.
    Surge (Cost.Cost Keyword)
  | -- | 702.118b: can't be blocked by creatures with greater power.
    Skulk
  | -- | 702.119a: emerge [cost], with CR 702.119b's optional quality on the payload.
    --
    -- One candidate cost per sacrificeable permanent: the victim is a CR 601.2b
    -- choice (CR 702.119c), and CR 601.2f needs its mana value before CR 601.2h
    -- sacrifices it.
    Emerge (Emerge.Emerge Keyword)
  | -- | 702.120a: escalate [cost], paid for each mode beyond the first (CR 700.2).
    Escalate (Cost.Cost Keyword)
  | -- | 702.121a: a bonus for each opponent attacked this combat.
    Melee
  | -- | 702.122a: crew N.
    Crew Crew.Crew
  | -- | 702.123a: fabricate N, counters or Servo tokens.
    Fabricate Natural.Natural
  | -- | 702.124h: partner, a deck-construction ability (CR 702.124a).
    Partner
  | -- | 702.124i: partner—[text], pairing only with the same text.
    PartnerText PartnerText.PartnerText
  | -- | 702.124j: partner with [name], the OTHER card's name, for pairing and entry trigger.
    PartnerWith CardName.CardName
  | -- | 702.124k: pairs with a legendary Background enchantment card.
    ChooseABackground
  | -- | 702.124m: pairs with a legendary Time Lord Doctor of no other creature type.
    DoctorsCompanion
  | -- | 702.125a: this spell costs {1} less to cast for each opponent you have.
    Undaunted
  | -- | 702.126a: taps artifacts for generic mana, once the total cost is set (CR 702.126b).
    Improvise
  | -- | 702.127a: this half is cast from the graveyard alone, then exiled.
    Aftermath
  | -- | 702.128a: embalm [cost], a white Zombie token copy out of the graveyard.
    Embalm (Cost.Cost Keyword)
  | -- | 702.129a: embalm's sibling, whose token copy is black and 4/4.
    Eternalize (Cost.Cost Keyword)
  | -- | 702.130a: afflict N, life the defending player loses as this becomes blocked.
    Afflict Natural.Natural
  | -- | 702.131a \/ 702.131b: the city's blessing (Parun.Engine.PlayerDesignation).
    Ascend
  | -- | 702.132a: another player may pay any of the generic mana (CR 601.2g-h).
    Assist
  | -- | 702.133a: castable from your graveyard, discarding a card as an ADDITIONAL cost.
    JumpStart
  | -- | 702.134a: attacks, putting a +1/+1 counter on an attacker of lesser power.
    Mentor
  | -- | 702.135a: afterlife N, Spirit tokens as this dies.
    Afterlife Natural.Natural
  | -- | 702.136a: enters with a +1/+1 counter or haste (CR 614.1c).
    Riot
  | -- | 702.137a: spectacle [cost], an alternative cost.
    Spectacle (Cost.Cost Keyword)
  | -- | 702.138a: escape--[cost], an alternative cost from your graveyard.
    Escape (Cost.Cost Keyword)
  | -- | 702.139a: companion--[Condition], asked of the starting deck (CR 103.2b).
    Companion CompanionUse.CompanionUse (CompanionCondition.CompanionCondition Keyword)
  | -- | 702.143a: foretell [cost], the later CAST's cost and not the {2} to exile it (CR 116.2h).
    Foretell (KeywordCost.KeywordCost Keyword)
  | -- | 702.144a: a cast trigger, a copy for you and one for an opponent you choose.
    Demonstrate
  | -- | 702.145b: daybound, read by Parun.Engine.Daytime rather than minted.
    Daybound
  | -- | 702.145e: nightbound, daybound's back-face mirror.
    Nightbound
  | -- | 702.147a: can't block, and is sacrificed at end of combat once it attacks.
    Decayed
  | -- | 702.148a: cleave [cost], an alternative cost removing the bracketed words (CR 612.1).
    --
    -- A card states its two readings as clauses gated on Quantity.CastUsing,
    -- and a bracketed target as CR 601.2c's alternative target slot of each.
    Cleave (Cost.Cost Keyword)
  | -- | 702.149a: attacks beside greater power; Effect.CounterAndMark tells CR 702.149c's counter.
    Training
  | -- | 702.150a: two fewer loyalty counters for each Phyrexian symbol paid with life.
    --
    -- An EntryRewrite row, so it can be ordered against CR 614.16's multipliers
    -- (CR 616.1e).
    Compleated
  | -- | 702.151a / 702.151b: reconfigure [cost], or a printed choice of costs.
    Reconfigure (NonEmpty.NonEmpty (Cost.Cost Keyword))
  | -- | 702.152a: blitz [cost], an alternative cost.
    Blitz (Cost.Cost Keyword)
  | -- | 702.153a: casualty N, sacrificing a creature of power N or more for a copy.
    Casualty Casualty.Casualty
  | -- | 702.155a: read ahead; rule 715.3b REPLACES rule 715.3a's ability, not adding to it.
    ReadAhead
  | -- | Bedtime story: lacks CR 715.3a's ability, and CR 715.3c's counter comes at your end step.
    BedtimeStory
  | -- | Flip ahead: a coin is flipped in place of each lore counter you'd put on it (CR 705, 715).
    FlipAhead
  | -- | 702.156a: enters with X counters, X the spell's announced one (CR 107.3m).
    Ravenous
  | -- | 702.157a: squad [cost], payable any number of times for a token copy each.
    Squad (PaidCopies.PaidCopies Keyword)
  | -- | 702.158a: makes CR 704.5u sort creatures into CR 702.158b's sectors.
    SpaceSculptor
  | -- | 702.160a: the second mana cost, power and toughness the caster may choose (CR 719.3).
    Prototype Prototype.Prototype
  | -- | 702.163a: creates a Rebel as it enters, and attaches to it.
    ForMirrodin
  | -- | 702.164a: toxic N, SUMMED over every toxic ability the creature has (CR 702.164b).
    Toxic Natural.Natural
  | -- | 702.165a: backup N, lending the abilities printed below this one.
    Backup (Backup.Backup Keyword)
  | -- | 702.166a: an optional sacrifice; CR 702.166c's clauses are gated on Quantity.TimesPaid.
    Bargain
  | -- | 702.167a: craft with [materials] [cost], returning this card transformed.
    Craft (Craft.Craft Keyword)
  | -- | Alchemy's "Specialize [cost]", in no CR rule: this creature becomes another card for good.
    Specialize (Specialize.Specialize Keyword)
  | -- | Augment [cost], in no CR rule: from hand, this card combines with target host.
    Augment (Augment.Augment Keyword)
  | -- | Motivate [cost], in no CR rule: it can't attack or block until its controller has paid once.
    Motivate (Cost.Cost Keyword)
  | -- | Ransom--[cost], in no CR rule: what ends the effect UntilPaid offers to end for it.
    Ransom (Cost.Cost Keyword)
  | -- | Super haste, in no CR rule: from hand, this enters attacking, its mana cost owed next turn.
    SuperHaste
  | -- | Spark, in no CR rule: also written on the abilities it lets be activated, one each turn.
    Spark
  | -- | 702.168a: disguise; the Cost is what CR 702.168d charges to turn it face up.
    Disguise (Cost.Cost Keyword)
  | -- | 702.170a: plot [cost], CR 116.2k's special action, for a free later cast (CR 702.170d).
    Plot (Cost.Cost Keyword)
  | -- | 702.171a: saddle N, giving CR 702.171b's designation.
    --
    -- CR 702.171c's "saddles" relation is recorded as the cost is paid
    -- (data/scenarios/saddle/cr-702-171c-the-attacking-beaver-s-counter-goes-on-the-creature-that-saddled-it.json).
    Saddle Natural.Natural
  | -- | 702.172a: spree; the per-mode costs are the card's Parun.Types.Face.modeCosts (CR 700.2h).
    Spree
  | -- | 702.175a: offspring [cost], for a 1\/1 token copy.
    Offspring (PaidCopies.PaidCopies Keyword)
  | -- | 702.174a: "Gift a [something]"; the payload is the [something] alone.
    --
    -- On a permanent, the gift is CR 702.174b's enters trigger. On an instant
    -- or a sorcery it is a SPELL ability, minted nowhere:
    -- Parun.Engine.Resolve.giftOnSpellResolution performs it.
    Gift Gift.Gift
  | -- | 702.173a: freerunning [cost], an alternative cost.
    Freerunning (Cost.Cost Keyword)
  | -- | 702.176a: impending N--[cost], an alternative cost that holds off being a creature.
    Impending (Impending.Impending Keyword)
  | -- | 702.177a: exhaust, PRINTED on the activated ability it adds rules to rather than minted.
    Exhaust
  | -- | 702.142a: boast, printed on the activated ability it adds rules to.
    Boast
  | -- | 702.193a: power-up, printed on the activated ability it adds rules to.
    PowerUp
  | -- | 717.2: a class level bar, written on the activated ability it indicates.
    ClassLevel ClassLevel.ClassLevel
  | -- | 702.57a: forecast, printed on the activated ability it marks (CR 702.57b).
    Forecast
  | -- | 702.179a: CR 704.5aa's state-based action, read off the projection rather than minted.
    StartYourEngines
  | -- | 702.182a: creates a Hero as it enters, and attaches to it.
    JobSelect
  | -- | 702.183a: spree for exactly one mode.
    Tiered
  | -- | 701.43d: an optional cost to attack (CR 508.1g), one offer per paragraph.
    Exert (Exert.Exert Keyword)
  | -- | 702.154a: an optional cost to attack (CR 508.1g), with a linked trigger (CR 702.154b).
    Enlist
  | -- | 702.103a: bestow [cost]; CR 702.103b's Aura rewrite is minted rather than printed.
    Bestow (Cost.Cost Keyword)
  | -- | 702.184a: station; CR 702.184c's substitution is Quantity.StationMeasure's own arm.
    Station
  | -- | 702.140a: mutate [cost]; the target slot and CR 731's merge are minted, not printed.
    Mutate (Cost.Cost Keyword)
  | -- | 702.89a: a CR 614.1 destruction replacement minted onto the Aura; once "totem armor".
    UmbraArmor
  | -- | 702.81a: castable from your graveyard, discarding a land card as an ADDITIONAL cost.
    Retrace
  | -- | 702.187b: mayhem [cost]; Nothing is 702.187c's, which permits PLAYING it.
    Mayhem (Maybe (Cost.Cost Keyword))
  | -- | 702.35a: madness [cost], a cast offered as a discard is exiled instead.
    Madness (KeywordCost.KeywordCost Keyword)
  | -- | 702.88a: cast from hand, it is exiled and offered again at the next upkeep.
    Rebound
  | -- | 702.97a: scavenge [cost], its power in +1\/+1 counters out of the graveyard.
    Scavenge (Cost.Cost Keyword)
  | -- | 702.141a: encore [cost], a token copy for each opponent out of the graveyard.
    Encore (Cost.Cost Keyword)
  | -- | 702.194a: teamwork N; CR 702.194b's clauses are gated on Quantity.TimesPaid.
    Teamwork Natural.Natural
  | -- | 702.188a: web-slinging [cost], an alternative cost also returning a tapped creature.
    WebSlinging (Cost.Cost Keyword)
  | -- | 702.190a: sneak [cost], an alternative cost with a casting window of its own.
    --
    -- CR 702.190b's entry attacking is minted by
    -- Parun.Engine.Keyword.castUsingEntry
    -- (data/scenarios/cast/cr-702-190b-the-sneaked-splinter-arrives-tapped-and-attacking-bob.json).
    Sneak (Cost.Cost Keyword)
  | -- | 702.191a: a +1\/+1 counter for a spell of more mana than its power or toughness.
    Increment
  | -- | 702.195a: an enduring story (Parun.Engine.PlayerDesignation).
    Storied
  | -- | 702.181a: mobilize N, attacking Warrior tokens.
    Mobilize (KeywordCount.KeywordCount Keyword)
  | -- | 702.189a: firebending N, {R} kept until end of combat.
    Firebending (KeywordCount.KeywordCount Keyword)
  | -- | 702.53a: transmute [cost], from hand, for a card of the same mana value.
    Transmute (Cost.Cost Keyword)
  | -- | 702.71a: transfigure [cost], transmute's twin on the battlefield, for a CREATURE card.
    Transfigure (Cost.Cost Keyword)
  | -- | 702.185a: warp [cost], an alternative cost from the HAND alone.
    Warp (Cost.Cost Keyword)
  | -- | 702.146a: disturb [cost], on the FRONT face, casting the BACK (CR 712.6b, CR 712.8d).
    Disturb (Cost.Cost Keyword)
  | -- | 702.180a: harmonize [cost], from the graveyard, a tapped creature reducing the total.
    Harmonize (Cost.Cost Keyword)
  | -- | 702.196a: beam me up [cost], flashback also returning a creature you control to hand.
    BeamMeUp (BeamMeUp.BeamMeUp Keyword)
  | -- | Playtest (Sunimret): cast for [cost] from the bottom of a library its owner begins to search.
    ReverseMiracle (Cost.Cost Keyword)
  | -- | Playtest (Biting Remark): cast for [cost] from among the cards its owner scries.
    Scrycast (Cost.Cost Keyword)
  | -- | Playtest (Memory Bank): cast from hand, it is exiled until the end of the match (CR 100.6a).
    --
    -- Its owner may cast it from there in each later game (Parun.Engine.Bank).
    Bank
  deriving (Eq, Ord, Show)

-- Devoid takes TWO routes, decided by where the instance came from. A PRINTED
-- one is a characteristic-defining ability, folded at the start of layer 5
-- (Projection.applyColorDefining, CR 613.3). A GRANTED one is not (CR 604.3a),
-- so Projection.grantedDefiningParts makes it an ordinary layer 5 effect,
-- timestamped by its granting permanent (CR 613.7a) or by the resolution that
-- created it (CR 613.7b). (data/scenarios/color's "a granted devoid clears")
--
-- CR 702.73a's changeling takes the same routes one layer down, plus a third,
-- CR 604.3a's copy-effect clause: Projection.View.applyCopyException writes CR
-- 707.9a's gained keyword into the copiable snapshot, which the printed route
-- reads (Omni-Changeling).

-- | CR 122.1b: the keywords a keyword counter can be of, their variants aside.
counters :: [Keyword]
counters = [Flying, FirstStrike, DoubleStrike, Deathtouch, Decayed, Exalted, Haste, Hexproof Nothing, Indestructible, Lifelink, Menace, Reach, Shadow, Trample, Vigilance]

-- | Every keyword with no payload (Parun.Codec.Keyword writes its arms from these).
nullary :: [Keyword]
nullary =
  [ Deathtouch,
    Defender,
    DoubleStrike,
    FirstStrike,
    LastStrike,
    TripleStrike,
    AlphaStrike,
    Flash,
    Flying,
    Haste,
    Indestructible,
    Lifelink,
    Tantrum,
    Deworded,
    Nimble,
    Thoughtweft,
    CommanderEnchantment,
    LivingMetal,
    Reach,
    Shroud,
    Trample,
    TrampleOverPlaneswalkers,
    Vigilance,
    Aggressive,
    Banding,
    Flanking,
    Phasing,
    Shadow,
    Horsemanship,
    Aftermath,
    JumpStart,
    Fear,
    Intimidate,
    Sunburst,
    Haunt,
    SplitSecond,
    Cascade,
    Storm,
    Gravestorm,
    Conspire,
    Ravenous,
    Persist,
    Infect,
    Squirrellink,
    Proliferatelink,
    Onionfect,
    Wither,
    Exalted,
    Mentor,
    Provoke,
    BattleCry,
    LivingWeapon,
    Undying,
    Evolve,
    Dethrone,
    HiddenAgenda,
    DoubleAgenda,
    Extort,
    Fuse,
    Increment,
    Prowess,
    Exploit,
    Menace,
    Changeling,
    Devoid,
    Ingest,
    Myriad,
    Skulk,
    SpaceSculptor,
    Melee,
    Partner,
    ChooseABackground,
    DoctorsCompanion,
    Riot,
    Unleash,
    Daybound,
    Nightbound,
    Decayed,
    Training,
    Compleated,
    Soulbond,
    Battlebond,
    ReadAhead,
    BedtimeStory,
    FlipAhead,
    ForMirrodin,
    Demonstrate,
    Ascend,
    Assist,
    Storied,
    Exhaust,
    Spark,
    SuperHaste,
    Boast,
    Forecast,
    PowerUp,
    StartYourEngines,
    Bargain,
    Spree,
    JobSelect,
    Tiered,
    Enlist,
    Station,
    UmbraArmor,
    Epic,
    Paradigm,
    Cipher,
    Delve,
    Undaunted,
    Improvise,
    Retrace,
    Rebound,
    Bank
  ]
