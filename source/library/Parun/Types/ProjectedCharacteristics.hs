{-# LANGUAGE Safe #-}

module Parun.Types.ProjectedCharacteristics where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.AlternativeCost as AlternativeCost
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.CastingRestriction as CastingRestriction
import qualified Parun.Types.ChangeWord as ChangeWord
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CombatDamageAmount as CombatDamageAmount
import qualified Parun.Types.CombatDamageObligation as CombatDamageObligation
import qualified Parun.Types.CombatDamageOption as CombatDamageOption
import qualified Parun.Types.ControllerGrant as ControllerGrant
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.Defense as Defense
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.LentKeyword as LentKeyword
import qualified Parun.Types.LethalDamage as LethalDamage
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.OptionalCost as OptionalCost
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.SpecialAction as SpecialAction
import qualified Parun.Types.SpendManaAsThough as SpendManaAsThough
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapCount as TapCount
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TriggeredAbility as TriggeredAbility

-- | The characteristics of an object after the layer fold (design.md §2.5). Maybe
-- P/T because a land has none. cardTypes/subtypes are the projected type line
-- (CR 613 layer 4). Ord derived so a copy snapshot can ride a Binding (CR 707.2).
--
-- Wherever there is a list to empty, that list is the whole record of a strip:
-- CR 305.7's and CR 613.1f's removals leave the ability fields below EMPTY, and
-- every reader sees the strip without having to know it happened. Two fields
-- are the exceptions. `lostAbilities` is for the abilities with no list: the
-- intrinsic ones the rules mint from the type line rather than store -- CR
-- 305.6's mana ability, CR 306.5b's loyalty, CR 310.4b's defense, CR 310.12b's
-- Siege trigger and CR 715.3's lore counter. `lostRulesText` is for the lists
-- the fold leaves full, whose readers gate them by CR 305.7
-- (Parun.Engine.Projection.liveAfterLayers).
data ProjectedCharacteristics = MkProjectedCharacteristics
  { -- | CR 201.1: the object's names after the layer fold. Copiable (CR 707.2),
    -- which is what earns them a place here rather than a read of the printed
    -- card: a Clone's name is the name it copied, which is what makes CR 704.5j
    -- reach a copy.
    --
    -- A SET, because an object does not have one name. CR 709.4a: "Each split
    -- card has two names ... An object has the chosen name if one of its names
    -- is the chosen name". A Room permanent has one name per unlocked door (CR
    -- 709.5), a split card off the stack has both halves' (CR 709.4), a spell on
    -- the stack has the cast half's alone (CR 709.3b), and a face-down object
    -- has NONE (CR 708.2a) -- an empty set rather than an empty name.
    --
    -- Layer 3 changes it: CR 612.7's Spy Kit unions in every name of the game's
    -- reference that its filter matches (Modification.AddNamesMatching), CR
    -- 612.8 sets one name (Modification.SetName), and
    -- CR 123.6's name stickers insert into it (Modification.InsertNameWords).
    names :: Set.Set CardName.CardName,
    -- | CR 205.4a: the object's supertypes after the layer fold -- the third part
    -- of the layer-4 type line. Copiable for name's reason: a Clone of a legend
    -- is itself legendary, without which the legend rule would spare every copy.
    --
    -- Its own Set rather than more CardType constructors, because CR 205.4a makes
    -- supertypes a separate part of the type line: a permanent can be Legendary
    -- and a Creature at once, and "is it legendary" must not be answerable by the
    -- same question as "is it a creature".
    supertypes :: Set.Set Supertype.Supertype,
    -- | CR 702: this object's keyword abilities after the layer fold, COUNTED PER
    -- KEYWORD. An object can have the same keyword ability more than once, so
    -- counts are the honest model: CR 702.164b sums the N values of every toxic
    -- ability a creature has, which a Set could not say.
    --
    -- Redundancy (CR 702.3c defender, CR 702.9c flying) is a fact about the
    -- QUESTION the reader asks and not about what is stored: hasKeyword asks
    -- membership, so a doubled flying is still just flying.
    keywords :: Map.Map Keyword.Keyword Natural.Natural,
    -- | CR 105.2 / 613.1e layer 5: the object's colours after the layer system.
    -- A Set, not a sum with a Colorless arm: CR 105.2c says a colourless object
    -- has NO colour, and CR 105.4 denies that colourless is a colour at all.
    colors :: Set.Set Color.Color,
    -- | CR 707.9d: the copiable colours left once the colour indicator and
    -- colour-defining ability go, which a copy exception setting colours
    -- starts from. Read only at layer 1.
    strippedColors :: Set.Set Color.Color,
    -- | The colours the object's damage is read as coming from, where an
    -- AsDamageSource colour change reaches it (Ghostly Flame); Nothing reads
    -- `colors`.
    damageColors :: Maybe (Set.Set Color.Color),
    -- | CR 202.1: the object's mana cost, copiable (CR 707.2 names it outright)
    -- -- so a card that is a copy of something else is priced off what it
    -- copies. Read for a granted keyword's "[cost] equal to its mana cost"
    -- (Parun.Engine.Projection.applyModification's
    -- Modification.GainKeywordAtManaCost), which Parun.CastSpec's "CR 707.2 a
    -- graveyard card that is a copy is priced at the copy's mana cost" proves,
    -- and by Parun.Engine.Stack.carryGrants, which stores such a grant priced at
    -- the resolving spell's.
    --
    -- Beside manaValue below rather than replacing it: every other reader wants
    -- the derived number, and CR 202.3b/c's back-face and melded overrides
    -- (Parun.Engine.Event.Copy.copiedSnapshot) rewrite the VALUE while leaving the cost
    -- the face gives.
    --
    -- Carried, not folded: no Modification writes a mana cost, so no layer
    -- touches this after the seed. Nothing when the object has no card behind it
    -- and when the card's face prints no cost (Ancestral Vision), which CR 118.6
    -- makes an unpayable cost rather than a free one.
    manaCost :: Maybe ManaCost.ManaCost,
    -- | CR 202.3 / 613.2a: the object's mana value, DERIVED at the seed rather
    -- than computed by each reader off manaCost above -- colors takes the same
    -- posture towards the cost, and for the same reason: almost every reader
    -- wants the number.
    --
    -- Not redundant beside manaCost, and CR 202.3b/c is why: a copy of a
    -- back-face-up nonmodal double-faced permanent or of a melded one has mana
    -- value 0 whatever cost the snapshot carries, which
    -- Parun.Engine.Event.Copy.copiedSnapshot writes here and nowhere else.
    --
    -- Copiable (CR 707.2 names mana cost in its list), which is what earns it a
    -- place here rather than a read of the printed card: a Clone entering as a
    -- copy of Darksteel Myr has mana value 3, not the 4 its own {3}{U} would
    -- give.
    --
    -- Carried, not folded: no Modification writes a mana cost, so no layer
    -- touches this after the seed. Nothing means "no object to ask": every object
    -- has an answer, an ability on the stack included, since CR 202.3a gives one
    -- with no mana cost a mana value of 0.
    manaValue :: Maybe Integer,
    power :: Maybe Integer,
    toughness :: Maybe Integer,
    -- | CR 208.4b: power as the fold left layer 7b, stamped by
    -- Parun.Engine.Projection's projectDecidingFrom.
    basePower :: Maybe Integer,
    -- | CR 208.4b: toughness, stamped beside basePower.
    baseToughness :: Maybe Integer,
    -- | CR 306.5 / 109.3: the object's PRINTED loyalty, copiable (CR 707.2) -- so
    -- a Clone entering as a copy of a planeswalker has the copy's loyalty here.
    --
    -- Seeded from the card and touched by NO layer, unlike power/toughness above:
    -- the CR 613 layer system has no sublayer for loyalty. What a permanent's
    -- loyalty actually is comes from CR 306.5c -- its CounterKind.Loyalty
    -- counters -- so this field answers only CR 306.5a's question, read by CR
    -- 306.5b's intrinsic enters-with replacement and, off the battlefield, by
    -- Filter.View.printedLoyalty. On the stack a printed X is the spell's (CR
    -- 107.3i, Projection.View.withAnnouncedX).
    loyalty :: Maybe Loyalty.Loyalty,
    -- | CR 310.4 / 109.3: the object's PRINTED defense -- so a Clone entering as a
    -- copy of a battle has the copy's defense here. The loyalty field above in
    -- every respect except its authority: CR 707.2's list of copiable values names
    -- loyalty and not defense (see Parun.Types.Defense).
    --
    -- Seeded from the card and touched by NO layer: the CR 613 layer system has
    -- no sublayer for defense either. What a permanent's defense actually is comes
    -- from CR 310.4c -- its CounterKind.Defense counters -- so this field answers
    -- only CR 310.4a's question, and the one reader is CR 310.4b's intrinsic
    -- enters-with replacement.
    defense :: Maybe Defense.Defense,
    -- | Alchemy's intensity, which no CR rule names: the face's starting
    -- intensity plus every Modification.Intensify applied to the object.
    -- Nothing for an object that has neither.
    intensity :: Maybe Integer,
    -- | CR 613.4a layer 7a: the object's characteristic-defining P/T, as the pair
    -- of UNEVALUATED quantities with the printed star already substituted. Seeded
    -- from the card, so it rides copiableCharacteristics and a Clone acquires the
    -- ability rather than the number (CR 707.2a); emptied by LoseAllAbilities at
    -- layer 6 and by CR 305.7's strip at layer 4, both of which are BEFORE 7a.
    characteristicPT :: Maybe CharacteristicPT.CharacteristicPT,
    cardTypes :: Set.Set CardType.CardType,
    subtypes :: Set.Set Subtype.Subtype,
    -- | CR 205.3a / 707.2: the subtypes the copiable type line prints, in printed order (Parun.Engine.Subtype.inPrintedOrder).
    printedSubtypes :: [Subtype.Subtype],
    -- | CR 604.1 / 613 layer 6: the object's static abilities. Seeded from the
    -- card and touched by no layer but CR 612.5's exchange and CR 612.6's full
    -- text (hasFullText), unlike the three
    -- ability lists below: a static ability's continuous effect is what the
    -- layers apply, so the fold reads this field rather than writing it, and CR
    -- 613.1f's removal and CR 305.7's strip are asked of the GATHER
    -- (Parun.Engine.Projection.gather) at CR 613.6's per-ability decision point
    -- instead of by emptying a list here.
    --
    -- Here at all because CR 707.2 names rules text among the copiable values:
    -- without it Parun.Engine.Projection.View.copiableCharacteristics has nowhere to
    -- put the copied object's static abilities, and a copy reads the COPIER's
    -- printed face (CR 707.2a). A GRANTED instance is not copiable, which falls
    -- out of where each is written -- the seed here, the grant in the gathered
    -- list -- exactly as `enchant` below argues.
    --
    -- Parun.Engine.Projection.View.staticAbilitiesOf is the reader, and it answers
    -- this field without building the rest of the record.
    staticAbilities :: [StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Card)],
    -- | CR 613.10 / 613.11: the object's player-affecting static abilities --
    -- the axis Parun.Types.Face.playerAbilities carries, applied AFTER the seven
    -- layers by Parun.Engine.PlayerEffect. Seeded and untouched by any layer but
    -- CR 612.5's exchange and CR 612.6's full text, for staticAbilities' reason
    -- above, copiable for the same one, and read by
    -- Parun.Engine.PlayerEffect.playerAbilitiesOf.
    playerAbilities :: [PlayerStaticAbility.PlayerStaticAbility],
    -- | CR 613.1f / 613.10: the player abilities layer 6 GRANTED the object, a
    -- lent activated ability's cost instruction among them (CR 602.1b), each
    -- with the timestamp of the effect that granted it (CR 613.7a). Apart
    -- from playerAbilities because that list is the copiable text
    -- Parun.Engine.PlayerEffect gates by CR 305.7, CR 612 and CR 604.2's removal
    -- itself, none of which a grant answers to here: layer 6's own removal
    -- empties this list, and neither CR 305.7 nor CR 612.3 reaches a granted
    -- ability.
    grantedPlayerAbilities :: [(Timestamp.Timestamp, PlayerStaticAbility.PlayerStaticAbility)],
    -- | CR 613.1f / 113.3d: the object-affecting static abilities a STATIC
    -- ability's layer-6 grant gave the object, each with the grant's timestamp
    -- (CR 613.7a), in the order the fold applied them. Only this fold knows who
    -- such a grant reaches, so Parun.Engine.Projection.withStaticGrants reads it back
    -- off a projection to gather the abilities' own effects. A resolution's
    -- stored grant is not recorded here: its set is fixed (CR 611.2c) and
    -- Parun.Engine.Projection.View.grantedStaticAbilitiesOf reads it without a
    -- projection.
    grantedStaticAbilities :: [(Timestamp.Timestamp, StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Card))],
    -- | CR 613.1f / 613.11: the rule abilities a STATIC ability's layer-6 grant
    -- gave the object, read back by Parun.Engine.Projection.grantedRuleAbilities.
    -- A resolution's stored grant is not recorded here, for
    -- grantedStaticAbilities' reason.
    grantedRuleAbilities :: RuleAbilities.RuleAbilities,
    -- | CR 113.12 / 613.1f: the static abilities a grant to a fixed set gave the
    -- object -- a resolution's, or an ability sticker's (CR 123.7) -- kept only so
    -- that the object is known to have them (Parun.Engine.Count.characteristicsHaveAnyAbility).
    -- Their effects are gathered off the grant itself, never off this list.
    storedStaticAbilities :: [StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Card)],
    -- | storedStaticAbilities for rule abilities.
    storedRuleAbilities :: RuleAbilities.RuleAbilities,
    -- | CR 116.2: the special actions this object's rules text grants -- the
    -- axis Parun.Types.Face.specialActions carries. Copiable because CR 707.2
    -- names rules text among the copiable values and CR 707.2a copies the
    -- abilities derived from it, so a copy of Leonin Arbiter offers the {2} its
    -- own printed face never mentions. Seeded and touched by no layer but CR
    -- 612.5's exchange and CR 612.6's full text, exactly as playerAbilities
    -- above is, and read by Parun.Engine.Projection.specialActionsOf.
    specialActions :: [SpecialAction.SpecialAction (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card))],
    -- | CR 602 / 613 layer 6: the object's activated abilities after the layer
    -- system. Seeded from the card and added to by CR 613.1f's grant (Presence of
    -- Gond); emptied by LoseAllAbilities (Humility) and by CR 305.7's strip at
    -- layer 4 (Blood Moon), as are the two fields below. A NAMED removal reaches
    -- it too (Modification.LoseNamedAbility, Gliding Licid), as it does the
    -- replacementEffects and triggeredAbilities below.
    activatedAbilities :: [ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)],
    -- | CR 614 layer 6: the object's replacement effects after the layer system,
    -- the same projection posture as activatedAbilities, emptied by the same two
    -- and singled out by the same named removal (Glittering Lion).
    replacementEffects :: [PrintedReplacement.PrintedReplacement Card.Card (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card))],
    -- | CR 603 layer 6: the object's triggered abilities after the layer system,
    -- the same projection posture as activatedAbilities: seeded from the card,
    -- added to by CR 613.1f's grant (Sixth Sense), emptied by the same two. CR
    -- 603.2's scan reads this field, so a granted trigger fires without
    -- Parun.Engine.Event.Core learning that it was granted.
    triggeredAbilities :: [TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)],
    -- | CR 603.7 / 707.2: the delayed triggered abilities this object's rules
    -- text declares by name (Face.delayedAbilities), seeded with that text and
    -- so copiable with it -- a Clone arms the text it copied, not its printed
    -- card's. No layer 6 removal writes it: a delayed ability is not ON the
    -- object (CR 603.7, 603.2d), so only an ability that arms one decides
    -- whether it is created.
    delayedAbilities :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    -- | CR 702.5a / 613 layer 6: this object's enchant abilities after the layer
    -- system -- what restricts an Aura spell's target and what the Aura can
    -- enchant. Seeded from Face.enchant and added to by CR 613.1f's grant
    -- (Modification.GainEnchant, the Licid clause), emptied by LoseAllAbilities
    -- and by CR 305.7's strip, exactly as the three ability lists above are.
    --
    -- A LIST and not a folded Maybe TargetSlot, because CR 702.5c's conjunction
    -- is a question a reader asks rather than a value the fold maintains: the
    -- printed field Parun.Types.Face.enchant is a list for that reason, and
    -- Parun.Engine.Card.foldEnchant is the one place both are folded, so a printed
    -- instance and a granted one cannot be conjoined by different rules.
    --
    -- The seed's instances are copiable (CR 707.2 names rules text) and a
    -- GRANTED one is not, which falls out of where each is written rather than
    -- being enforced here -- the posture activatedAbilities takes.
    enchant :: [TargetSlot.TargetSlot],
    -- | CR 601.3 / 613.1f: the permissions this object has to be cast from where
    -- the rules would refuse. Seeded from Face.castingPermissions, added to by
    -- Modification.GainCastingPermission, emptied by LoseAllAbilities and by CR
    -- 305.7's strip.
    castingPermissions :: [CastingPermission.CastingPermission],
    -- | CR 613.11: the ability families that affect game rules rather than
    -- objects -- combat, attack, block, untap, entry, sacrifice, counter,
    -- crew, attach and activation restrictions, requirements, costs and
    -- permissions.
    -- Parun.Types.RuleAbilities says why the sixteen ride one field.
    --
    -- Here for playerAbilities' reason exactly: CR 613.11 applies them outside
    -- the layer system, so no layer but CR 612.5's exchange and CR 612.6's full
    -- text writes this, but CR
    -- 707.2 names rules text among the copiable values and CR 707.2a copies the
    -- abilities derived from it -- so a permanent that became a copy of Silent Arbiter limits attackers
    -- and its own printed face is never consulted. CR 702.140e's union rides the
    -- same field (Parun.Engine.Projection.View.withMergedAbilities), which is
    -- what gives a mutated permanent every component's.
    --
    -- Read through Parun.Engine.Projection.ruleAbilitiesOf, which the sixteen
    -- gatherer modules share; data/scenarios/mutate/cr-702-140e-a-silent-arbiter-under-a-cubwarden-still-holds-alice-to-one-attacker.json
    -- is what proves the union reaches them.
    ruleAbilities :: RuleAbilities.RuleAbilities,
    -- | CR 613.1f: the kinds (CR 605.1) of ability a layer-6 "loses all
    -- abilities" effect has removed from this object, empty where none applied;
    -- Blood Sun's removes NonManaAbility alone, so CR 305.6's mana ability
    -- stays. Recorded rather than left implicit because the intrinsic
    -- abilities -- CR 305.6's "{T}: Add [mana symbol]", CR 306.5b's, CR
    -- 310.4b's, CR 310.12b's and CR 715.3's -- are minted from `cardTypes` and
    -- `subtypes` instead of being stored in a list above, so emptying the lists
    -- says nothing about them.
    --
    -- Layer order and not timestamp order is what makes one record enough: rule
    -- 613.1 applies layer 4 before layer 6, so the type that mints the ability
    -- is always in place before a wipe can reach it. An ability
    -- GRANTED at layer 6 after the wipe still survives, which this field says
    -- nothing about -- Parun.Engine.Projection.applyModification empties the
    -- lists in timestamp order and sets this beside them.
    --
    -- Not copiable, for wordChanges' reason and by the same construction:
    -- CR 707.2's list of copiable values holds no layer-6 effect, and this is
    -- written by the fold rather than by the seed, so
    -- Parun.Engine.Projection.View.copiableCharacteristics never carries it.
    --
    -- Parun.ManaSpec's "CR 613.1f Humility strips Dryad Arbor's CR 305.6 mana
    -- ability" proves it reaches the mana routes, and the scenario
    -- gideon-blackblade/cr-613-1f-cast-under-humility-on-his-turn-enters-with-no-loyalty
    -- the entry rows.
    lostAbilities :: Set.Set AbilityKind.AbilityKind,
    -- | CR 305.7: did an effect set this land's subtype, taking the abilities of its rules text? Not copiable, for lostAbilities' reason.
    lostRulesText :: Bool,
    -- | CR 113.11: the keywords this object can't have. Written by the layer-6
    -- fold, so not copiable (CR 707.2).
    barredKeywords :: Set.Set (KeywordDesignator.KeywordDesignator Keyword.Keyword),
    -- | CR 702.1d: the keywords this object has through a lending card's
    -- abilities and not in `keywords`. Seeded from Face.lentKeywords, which is
    -- copiable (CR 707.2), and added to by the layer-6 fold, which is not.
    lentKeywords :: [LentKeyword.LentKeyword],
    -- | CR 612.6 layer 3: did a full-text effect replace this object's text? When
    -- it did, the four lists no layer otherwise writes (staticAbilities,
    -- playerAbilities, specialActions, ruleAbilities) are the card's it read,
    -- and the readers take them off the projection rather than off the copiable
    -- values (Parun.Engine.Projection.fullTextOf). Not copiable, for
    -- wordChanges' reason.
    hasFullText :: Bool,
    -- | CR 612.1 layer 3: the word swaps applied to the text box this
    -- object carries, in the order they were applied -- CR 612.5's exchange
    -- moves them with the text. A RECORD of what layer 3 did, where every field
    -- above is the RESULT of it -- kept so an exchange carries the swaps with the
    -- text (Parun.Engine.Projection.textChangesAffecting).
    --
    -- A list rather than a set or a map: two swaps compose in order (Faerie ->
    -- Elf then Elf -> Goblin is not the same pair of effects as the reverse),
    -- which is CR 613.7's timestamp order the fold already walks in.
    --
    -- Not copiable, and structurally so: CR 707.2's list of copiable values holds
    -- no text change, and this is written by the layer fold rather than by the
    -- seed, so copiableCharacteristics never carries one.
    wordChanges :: [ChangeWord.ChangeWord],
    -- | CR 612.3: the `keywords` counts as the LAST layer-3 text change left
    -- them, before CR 613.1f grants any: what CR 702.161a's full text mints its
    -- static abilities from. Counts and not a Set, because CR 113.2c has
    -- each instance function independently.
    --
    -- Not copiable, for wordChanges' reason and by the same construction.
    textChangedKeywords :: Map.Map Keyword.Keyword Natural.Natural,
    -- | CR 612.1: for each of `keywords` a layer-3 text change gave its present
    -- words, the words its instances were printed with, and how many of each.
    --
    -- Not copiable, for wordChanges' reason and by the same construction.
    rewordedKeywords :: Map.Map Keyword.Keyword (Map.Map Keyword.Keyword Natural.Natural),
    -- | CR 510.1a: the amount this creature assigns rather than its power's.
    combatDamageAmount :: Maybe CombatDamageAmount.CombatDamageAmount,
    -- | CR 510.1b-c: where this creature assigns its combat damage instead,
    -- and whether its controller may decline.
    combatDamageOptions :: Map.Map CombatDamageOption.CombatDamageOption CombatDamageObligation.CombatDamageObligation,
    -- | CR 702.184c / 702.179d: what this object gives its controller;
    -- Modification.GrantsController is the only writer. Read by
    -- Parun.Engine.Quantity's grantedToController off every battlefield
    -- permanent, so the fact is per-object here and folded to a per-player
    -- question at the sites that ask it.
    controllerGrants :: Set.Set ControllerGrant.ControllerGrant,
    -- | CR 701.15b: the players a continuous effect makes this creature goaded
    -- by (Modification.Goaded), beside the one-shot Object.goadedBy. Not
    -- copiable (CR 701.15b).
    goadedBy :: Set.Set PlayerId.PlayerId,
    -- | CR 613.11: how this creature counts toward each keyword that taps it,
    -- on a permanent matching the paired filter (Modification.TapsCounting),
    -- in timestamp order, read by Parun.Engine.Keyword.tapsCounted.
    tapCounts :: Map.Map TapKeyword.TapKeyword [(Filter.Filter Keyword.Keyword, TapCount.TapCount)],
    -- | Is this object's loyalty its toughness (Modification.LoyaltyIsToughness)?
    loyaltyIsToughness :: Bool,
    -- | CR 120.6 / 704.5g: how lethal damage to this creature is read
    -- (Modification.LethalDamage). Not copiable (CR 707.2).
    lethalDamage :: Set.Set LethalDamage.LethalDamage,
    -- | CR 607.2e: does this permanent note each card put into exile
    -- (Modification.NotesExiled)? Not copiable (CR 707.2): the static ability
    -- writing it is.
    notesExiled :: Bool,
    -- | CR 707.2 / 601.2b: the printed additional costs the copiable face
    -- carries (Face.additionalCosts), read by Game.castingFaceOf.
    additionalCosts :: [CostComponent.CostComponent Keyword.Keyword],
    -- | CR 707.2 / 601.2b: the additional costs offering a choice
    -- (Face.additionalCostChoices), read by Game.castingFaceOf.
    additionalCostChoices :: [CostChoice.CostChoice],
    -- | CR 707.2 / 118.8b: the printed optional costs (Face.optionalCosts), read
    -- by Game.castingFaceOf.
    optionalCosts :: [OptionalCost.OptionalCost],
    -- | CR 707.2 / 118.9: the printed alternative costs (Face.alternativeCosts),
    -- read by Game.castingFaceOf.
    alternativeCosts :: [AlternativeCost.AlternativeCost],
    -- | CR 707.2 / 601.2f: the printed reductions of its own cost
    -- (Face.costReductions), read by Game.castingFaceOf.
    costReductions :: [CostReduction.CostReduction],
    -- | CR 707.2 / 601.3: the printed restrictions on casting it
    -- (Face.castingRestrictions), read by Game.castingFaceOf.
    castingRestrictions :: [CastingRestriction.CastingRestriction],
    -- | CR 613.1f / 601.2f: the reductions of its own cost layer 6 GRANTED the
    -- object (Richlau, Headmaster's perpetual "This spell costs {1} less to
    -- cast"). Apart from costReductions for grantedPlayerAbilities' reason: that
    -- list is copiable and read off Game.castingFaceOf, and a grant is neither.
    grantedCostReductions :: [CostReduction.CostReduction],
    -- | CR 613.1f / 118.9: the alternative costs layer 6 GRANTED the object
    -- (Mine Security's perpetual "You may pay {0} rather than pay this spell's
    -- mana cost"), apart from alternativeCosts for grantedCostReductions' reason.
    grantedAlternativeCosts :: [AlternativeCost.AlternativeCost],
    -- | CR 613.1f / 609.4b: the permissions about the mana spent to cast it that
    -- layer 6 GRANTED the object (Tome of the Infinite's perpetual "You may
    -- spend mana as though it were mana of any color to cast this spell"), read
    -- by Parun.Engine.PlayerEffect.spendManaAsThoughFor.
    grantedSpendManaAsThough :: [SpendManaAsThough.SpendManaAsThough],
    -- | CR 709.5: the card whose HALVES this object has, and Nothing for an
    -- object with no shared type line. The one field here that is not a
    -- characteristic: rule 709.5's last sentence makes the shared type line's
    -- two static abilities "as well as which half of that permanent a
    -- characteristic is in" copiable, and CR 709.5b copies the halves'
    -- existence "even if that object is a spell on the stack", so a copy of a
    -- Room has the copied Room's doors and this is where it carries them.
    --
    -- The whole CARD rather than a name or a printing id, because the readers
    -- need the faces: Parun.Engine.Card.roomFace subtracts a locked half from
    -- them and Parun.Engine.Room.lockedHalves prices one off them (CR 709.5e).
    --
    -- The unlocked DESIGNATIONS are not here, and that is CR 709.5's own list
    -- rather than an omission: it names the abilities and the halves as
    -- copiable and says nothing about CR 709.5c's designations, so a copy of a
    -- Room enters with its own doors shut (CR 709.5d) and this field says which
    -- doors those are.
    halves :: Maybe Card.Card,
    -- | CR 707.9a / 707.9b: the copy exceptions folded into these copiable
    -- values, in the order they applied, settled against the copy effect that
    -- made them (Parun.Engine.Replacement.applyCopyExceptions). Empty for values
    -- no exception touched. Read where `halves` above is rebuilt against an
    -- object's own designations, which re-applies them
    -- (Parun.Engine.Projection.View.copiableCharacteristics), and by CR
    -- 702.165c's backup grant, which subtracts the abilities they added
    -- (Parun.Engine.Projection.View.withoutExceptedAbilities).
    exceptions :: [CopyException.CopyException (GrantedAbility.GrantedAbility Card.Card)],
    -- | CR 702.140e: the records a merge took abilities from to graft onto these
    -- copiable values, in the order it grafted them
    -- (Parun.Engine.Projection.View.withMergedAbilities). Read only where `halves`
    -- is rebuilt, which re-grafts them.
    mergedDonors :: [ProjectedCharacteristics],
    -- | CR 723.2b: the PREPARE SPELL this object has -- "the existence and values
    -- of these alternative characteristics are part of the object's copiable
    -- values" -- and Nothing for an object with no inset frame. `halves` above's
    -- shape and for its reason: rule 723.2b puts the alternative characteristics
    -- among the copiable values in as many words, so a permanent that COPIED a
    -- preparation card has a prepare spell and one that copied something else has
    -- none, whatever card is printed underneath either.
    --
    -- A whole FACE rather than a name, because the readers need the
    -- characteristics: CR 723.3c mints a copy whose card is this face alone, and
    -- CR 723.3a's gate asks only whether one exists.
    --
    -- The prepared DESIGNATION is not here, and that is no omission: CR 723.3a
    -- makes it a designation, no part of the printed text CR 707.2 derives copiable
    -- values from (Parun.Types.Designation's argument), so a permanent that copies
    -- a prepared one is not prepared and mints nothing.
    prepare :: Maybe (Face.Face Card.Card),
    -- | CR 716.2b / 721.2b: the Adventure or Omen half this object has, copiable
    -- like `prepare`, and read by Game.castableFacesOf.
    alternativeSpell :: Maybe (Face.Face Card.Card),
    -- | CR 719.2a / 719.3d: these copiable values are a prototyped spell's or
    -- permanent's, or a copy's of one. Set where
    -- Parun.Engine.Projection.View.withPrototype swaps the inset frame in, and
    -- by Parun.Engine.Event.Copy.copiedReading off the copied object's own record.
    prototyped :: Bool,
    -- | CR 707.2: the spell abilities of the face this object shows (CR 113.3a),
    -- copiable rules text, so a spell that becomes a copy resolves the copied
    -- text (Parun.Engine.Projection.View.spellFaceOf).
    spell :: Modal.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card),
    -- | CR 113.6g / 707.2: the spell's own "can't be countered", copiable rules
    -- text, emptied by a layer-6 wipe (CR 613.1f). Read by Event.counterOne.
    counterability :: Counterability.Counterability,
    -- | CR 113.6g / 707.2: the spell's own "can't be copied", as counterability
    -- above. Read by Resolve.Arms.Objects.cantBeCopied.
    copyability :: Copyability.Copyability,
    -- | CR 207.5: the colours circled on Cryptic Spires, printed rules text
    -- (CR 613.1), so copiable (CR 707.2). ManaProduction.Circled reads it.
    circled :: Set.Set Color.Color,
    -- | CR 604.3 / 607.2p: it has a colour-defining ability saying it is the
    -- colour chosen before the game (The Prismatic Piper). Copiable rules text,
    -- applied at the start of layer 5 (CR 613.3) with the choice read off the
    -- object itself (Parun.Engine.Commander.chosenColorOf), so a copy takes the
    -- ability but not the choice (CR 607.5a).
    definesChosenColor :: Bool,
    -- | CR 113.6b: Parun.Types.Face.countsAsNamedFor, copiable rules
    -- text (CR 707.2) that a layer-6 wipe empties (CR 613.1f; Yixlid Jailer).
    countsAsNamedFor :: Set.Set CardName.CardName,
    -- | CR 707.3 / 710.1b: a copy snapshot's reading once the copy is flipped,
    -- and Nothing for copiable values with no flip card's alternative half.
    -- Stamped by Parun.Engine.Event.Copy.copiedSnapshot; a printed flip card's
    -- alternative half is its card's (Parun.Engine.Card.flippedFace).
    flipped :: Maybe ProjectedCharacteristics
  }
  deriving (Eq, Ord, Show)
