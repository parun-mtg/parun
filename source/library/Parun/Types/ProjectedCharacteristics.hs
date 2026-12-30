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
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.CastingRestriction as CastingRestriction
import qualified Parun.Types.ChangeWord as ChangeWord
import qualified Parun.Types.CharacteristicColors as CharacteristicColors
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CombatDamageAmount as CombatDamageAmount
import qualified Parun.Types.CombatDamageObligation as CombatDamageObligation
import qualified Parun.Types.CombatDamageOption as CombatDamageOption
import qualified Parun.Types.ControllerGrant as ControllerGrant
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.Copyability as Copyability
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

-- | The characteristics of an object after the layer fold (design.md §2.5). Ord
-- derived so a copy snapshot can ride a Binding (CR 707.2).
--
-- CR 305.7's and CR 613.1f's removals leave the ability fields below empty, so
-- every reader sees the strip without having to know it happened. Two fields
-- are the exceptions: `lostAbilities` is for the intrinsic abilities the rules
-- mint from the type line, which have no list, and `lostRulesText` for the
-- lists the fold leaves full, whose readers gate them by CR 305.7
-- (Parun.Engine.Projection.liveAfterLayers).
data ProjectedCharacteristics = MkProjectedCharacteristics
  { -- | CR 201.1: the object's names after the layer fold. Copiable (CR 707.2),
    -- so CR 704.5j reaches a copy.
    --
    -- A set: a Room permanent has one name per unlocked door (CR 709.5), a
    -- split card off the stack both halves' (CR 709.4a), and a face-down object
    -- none (CR 708.2a), an empty set rather than an empty name. Layer 3 changes
    -- it (CR 612.7, 612.8, 123.6).
    names :: Set.Set CardName.CardName,
    -- | CR 205.4a: the object's supertypes after the layer fold. Copiable, so a
    -- Clone of a legend is itself legendary.
    supertypes :: Set.Set Supertype.Supertype,
    -- | CR 702: this object's keyword abilities after the layer fold, counted
    -- per keyword, since CR 702.164b sums the N values of every toxic ability a
    -- creature has. Redundancy (CR 702.9c) is the reader's: hasKeyword asks
    -- membership.
    keywords :: Map.Map Keyword.Keyword Natural.Natural,
    -- | CR 105.2 / 613.1e layer 5: the object's colours after the layer system.
    -- A Set, not a sum with a Colorless arm: CR 105.2c says a colourless object
    -- has NO colour, and CR 105.4 denies that colourless is a colour at all.
    colors :: Set.Set Color.Color,
    -- | CR 202.2 / 204.2: the copiable colours a colour-defining ability
    -- overrides, which an object that lost one before layer 5 is left with.
    underlyingColors :: Set.Set Color.Color,
    -- | CR 707.9d: the copiable colours left once the colour indicator and
    -- colour-defining ability go, which a copy exception setting colours
    -- starts from. Read only at layer 1.
    strippedColors :: Set.Set Color.Color,
    -- | The colours the object's damage is read as coming from, where an
    -- AsDamageSource colour change reaches it (Ghostly Flame); Nothing reads
    -- `colors`.
    damageColors :: Maybe (Set.Set Color.Color),
    -- | CR 202.1: the object's mana cost, copiable (CR 707.2). Read for a
    -- granted keyword's "[cost] equal to its mana cost"
    -- (Modification.GainKeywordAtManaCost), which data/scenarios/cast's "CR
    -- 707.2 a graveyard card that is a copy is priced at the copy's mana cost"
    -- proves, and by Parun.Engine.Stack.carryGrants.
    --
    -- Beside manaValue below because CR 202.3b/c's overrides rewrite the VALUE
    -- and leave the cost. No layer touches this after the seed. Nothing when
    -- the object has no card behind it or its face prints no cost (Ancestral
    -- Vision), an unpayable cost rather than a free one (CR 118.6).
    manaCost :: Maybe ManaCost.ManaCost,
    -- | CR 202.3 / 613.2a: the object's mana value, DERIVED at the seed from
    -- manaCost above, and copiable with it (CR 707.2). Not redundant: a copy of
    -- a back-face-up nonmodal double-faced permanent or of a melded one has
    -- mana value 0 whatever cost the snapshot carries (CR 202.3b/c,
    -- Parun.Engine.Event.Copy.copiedAlone).
    --
    -- No Modification writes a mana cost, so no layer touches this after the
    -- seed. Nothing means "no object to ask": an object with no mana cost has 0
    -- (CR 202.3a).
    manaValue :: Maybe Integer,
    power :: Maybe Integer,
    toughness :: Maybe Integer,
    -- | CR 208.4b: power as the fold left layer 7b, stamped by
    -- Parun.Engine.Projection's projectDecidingFrom.
    basePower :: Maybe Integer,
    -- | CR 208.4b: toughness, stamped beside basePower.
    baseToughness :: Maybe Integer,
    -- | CR 208.2: the copiable power, a star as layer 7a left it, stamped by
    -- Parun.Engine.Projection's projectDecidingFrom.
    printedPower :: Maybe Integer,
    -- | CR 208.2: the copiable toughness, stamped beside printedPower.
    printedToughness :: Maybe Integer,
    -- | CR 306.5 / 109.3: the object's printed loyalty, copiable (CR 707.2).
    --
    -- Touched by no layer. A permanent's actual loyalty is its
    -- CounterKind.Loyalty counters (CR 306.5c), so this field answers only CR
    -- 306.5a's question, read by CR 306.5b's intrinsic enters-with replacement
    -- and, off the battlefield, by Filter.View.printedLoyalty. On the stack a
    -- printed X is the spell's (CR 107.3i, Projection.View.withAnnouncedX).
    loyalty :: Maybe Loyalty.Loyalty,
    -- | CR 310.4 / 109.3: the object's printed defense, as `loyalty` above,
    -- though CR 707.2's list of copiable values names loyalty and not defense
    -- (see Parun.Types.Defense).
    --
    -- Touched by no layer. A permanent's actual defense is its
    -- CounterKind.Defense counters (CR 310.4c), so this field answers only CR
    -- 310.4a's question, for CR 310.4b's intrinsic enters-with replacement.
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
    -- | CR 604.1 / 613 layer 6: the object's static abilities, seeded from the
    -- card and written by no layer but CR 612.5's exchange and CR 612.6's full
    -- text (hasFullText): the fold reads this field, and CR 613.1f's removal
    -- and CR 305.7's strip are asked of the GATHER
    -- (Parun.Engine.Projection.gather) at CR 613.6's per-ability decision
    -- point.
    --
    -- Here because rules text is copiable (CR 707.2, 707.2a); a GRANTED
    -- instance is not, and lives in the gathered list. Read through
    -- Parun.Engine.Projection.View.staticAbilitiesOf, which answers without
    -- building the rest of the record.
    staticAbilities :: [StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Card)],
    -- | CR 613.10 / 613.11: the object's player-affecting static abilities --
    -- the axis Parun.Types.Face.playerAbilities carries, applied AFTER the seven
    -- layers by Parun.Engine.PlayerEffect. Seeded and untouched by any layer but
    -- CR 612.5's exchange and CR 612.6's full text, for staticAbilities' reason
    -- above, copiable for the same one, and read by
    -- Parun.Engine.PlayerEffect.playerAbilitiesOf.
    playerAbilities :: [PlayerStaticAbility.PlayerStaticAbility],
    -- | CR 613.1f / 613.10: the player abilities layer 6 granted the object, a
    -- lent activated ability's cost instruction among them (CR 602.1b), each
    -- with the granting effect's timestamp (CR 613.7a). Apart from
    -- playerAbilities because Parun.Engine.PlayerEffect gates that copiable
    -- list by CR 305.7, CR 612 and CR 604.2's removal itself, none of which a
    -- grant answers to here.
    grantedPlayerAbilities :: [(Timestamp.Timestamp, PlayerStaticAbility.PlayerStaticAbility)],
    -- | CR 613.1f / 113.3d: the object-affecting static abilities a static
    -- ability's layer-6 grant gave the object, each with the grant's timestamp
    -- (CR 613.7a), in the order the fold applied them, for
    -- Parun.Engine.Projection.withStaticGrants to read back. A resolution's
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
    -- | CR 702.5a / 613 layer 6: this object's enchant abilities after the
    -- layer system. Seeded from Face.enchant, added to by
    -- Modification.GainEnchant, emptied by LoseAllAbilities and by CR 305.7's
    -- strip.
    --
    -- A list and not a folded Maybe TargetSlot: Parun.Engine.Card.foldEnchant
    -- is the one place CR 702.5c's conjunction is taken, so a printed instance
    -- and a granted one cannot be conjoined by different rules.
    enchant :: [TargetSlot.TargetSlot],
    -- | CR 601.3 / 613.1f: the permissions this object has to be cast from where
    -- the rules would refuse. Seeded from Face.castingPermissions, added to by
    -- Modification.GainCastingPermission, emptied by LoseAllAbilities and by CR
    -- 305.7's strip.
    castingPermissions :: [CastingPermission.CastingPermission],
    -- | CR 613.11: the ability families that affect game rules rather than
    -- objects, one field for all (Parun.Types.RuleAbilities says why). Applied
    -- outside the layer system, so no layer but CR 612.5's exchange and CR
    -- 612.6's full text writes this, but copiable (CR 707.2, 707.2a), and CR
    -- 702.140e's union rides it
    -- (Parun.Engine.Projection.View.withMergedAbilities).
    --
    -- Read through Parun.Engine.Projection.ruleAbilitiesOf;
    -- data/scenarios/mutate/cr-702-140e-a-silent-arbiter-under-a-cubwarden-still-holds-alice-to-one-attacker.json
    -- proves the union reaches the gatherers.
    ruleAbilities :: RuleAbilities.RuleAbilities,
    -- | CR 613.1f: the kinds (CR 605.1) of ability a layer-6 "loses all
    -- abilities" effect has removed from this object; Blood Sun's removes
    -- NonManaAbility alone. Recorded because the intrinsic abilities (CR 305.6,
    -- 306.5b, 310.4b, 310.12b, 715.3) are minted from `cardTypes` and
    -- `subtypes` rather than stored in a list above, so emptying the lists says
    -- nothing about them.
    --
    -- One record is enough because layer 4 applies before layer 6. An ability
    -- GRANTED at layer 6 after the wipe still survives;
    -- Parun.Engine.Projection.applyModification empties the lists in timestamp
    -- order and sets this beside them.
    --
    -- Not copiable (CR 707.2), being written by the fold rather than by the
    -- seed.
    --
    -- data/scenarios/mana's "CR 613.1f Humility strips Dryad Arbor's CR 305.6
    -- mana ability" proves it reaches the mana routes, and the scenario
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
    -- | CR 612.1 layer 3: the word swaps applied to the text box this object
    -- carries, in the order they were applied (CR 613.7), since two swaps
    -- compose in order. Kept so CR 612.5's exchange carries the swaps with the
    -- text (Parun.Engine.Projection.textChangesAffecting). Not copiable (CR
    -- 707.2).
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
    -- | CR 510.1a: what effects say this creature assigns rather than its
    -- power's amount. Parun.Engine.Projection.combatDamageAmountOf says which
    -- holds.
    combatDamageAmounts :: Set.Set CombatDamageAmount.CombatDamageAmount,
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
    -- | CR 707.2 / 601.2f: the copiable face's own (Face.castingCosts), read by
    -- Game.castingFaceOf.
    castingCosts :: CastingCosts.CastingCosts,
    -- | CR 707.2 / 601.3: the printed restrictions on casting it
    -- (Face.castingRestrictions), read by Game.castingFaceOf.
    castingRestrictions :: [CastingRestriction.CastingRestriction],
    -- | CR 613.1f / 601.2f: the reductions of its own cost layer 6 GRANTED the
    -- object (Richlau, Headmaster's perpetual "This spell costs {1} less to
    -- cast"). Apart from castingCosts for grantedPlayerAbilities' reason: that
    -- record is copiable and read off Game.castingFaceOf, and a grant is neither.
    grantedCostReductions :: [CostReduction.CostReduction],
    -- | CR 613.1f / 118.9: the alternative costs layer 6 GRANTED the object
    -- (Mine Security's perpetual "You may pay {0} rather than pay this spell's
    -- mana cost"), apart from castingCosts for grantedCostReductions' reason.
    grantedAlternativeCosts :: [AlternativeCost.AlternativeCost],
    -- | CR 613.1f / 609.4b: the permissions about the mana spent to cast it that
    -- layer 6 GRANTED the object (Tome of the Infinite's perpetual "You may
    -- spend mana as though it were mana of any color to cast this spell"), read
    -- by Parun.Engine.PlayerEffect.spendManaAsThoughFor.
    grantedSpendManaAsThough :: [SpendManaAsThough.SpendManaAsThough],
    -- | CR 709.5: the card whose halves this object has, and Nothing for an
    -- object with no shared type line. Not a characteristic, but copiable by
    -- rule 709.5's last sentence and CR 709.5b, so a copy of a Room has the
    -- copied Room's doors.
    --
    -- The whole card, because Parun.Engine.Card.roomFace subtracts a locked
    -- half from its faces and Parun.Engine.Room.lockedHalves prices one off
    -- them (CR 709.5e).
    --
    -- The unlocked designations are not copiable (CR 709.5c), so a copy of a
    -- Room enters with its own doors shut (CR 709.5d).
    halves :: Maybe Card.Card,
    -- | CR 707.9a / 707.9b: the copy exceptions folded into these copiable
    -- values, in the order they applied, settled against the copy effect that
    -- made them (Parun.Engine.Replacement.applyCopyExceptions). Re-applied
    -- where `halves` above is rebuilt against an object's own designations
    -- (Parun.Engine.Projection.View.copiableCharacteristics); CR 702.165c's
    -- backup grant subtracts the abilities they added
    -- (Parun.Engine.Projection.View.withoutExceptedAbilities).
    exceptions :: [CopyException.CopyException Integer (GrantedAbility.GrantedAbility Card.Card)],
    -- | CR 702.140e: the records a merge took abilities from to graft onto these
    -- copiable values, in the order it grafted them
    -- (Parun.Engine.Projection.View.withMergedAbilities). Read only where `halves`
    -- is rebuilt, which re-grafts them.
    mergedDonors :: [ProjectedCharacteristics],
    -- | CR 723.2b: the prepare spell this object has, copiable, and Nothing for
    -- an object with no inset frame.
    --
    -- A whole face, because CR 723.3c mints a copy whose card is this face
    -- alone.
    --
    -- The prepared designation (CR 723.3a) is not copiable, so a permanent that
    -- copies a prepared one is not prepared.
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
    -- | CR 604.3: its colour-defining ability, devoid apart (`keywords`).
    -- Copiable rules text, applied at the start of layer 5 (CR 613.3), with the
    -- colour chosen before the game (The Prismatic Piper) read off the object
    -- itself (Parun.Engine.Commander.chosenColorOf), so a copy takes the ability
    -- but not the choice (CR 607.5a).
    characteristicColors :: Maybe CharacteristicColors.CharacteristicColors,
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
