{-# LANGUAGE Safe #-}

module Parun.Types.ProjectedCharacteristics where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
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
import qualified Parun.Types.LoyaltyMeasure as LoyaltyMeasure
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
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
-- every reader sees the strip. Two fields are the exceptions: `lostAbilities`
-- is for the intrinsic abilities the rules mint from the type line, which have
-- no list, and `lostRulesText` for the lists the fold leaves full, whose
-- readers gate them by CR 305.7 (Parun.Engine.Projection.liveAfterLayers).
data ProjectedCharacteristics = MkProjectedCharacteristics
  { -- | CR 201.1: the object's names after the layer fold, copiable (CR 707.2).
    --
    -- A set: a Room permanent has one name per unlocked door (CR 709.5), a
    -- split card off the stack both halves' (CR 709.4a), and a face-down object
    -- none (CR 708.2a), an empty set rather than an empty name.
    names :: Set.Set CardName.CardName,
    -- | CR 205.4a: the object's supertypes after the layer fold, copiable.
    supertypes :: Set.Set Supertype.Supertype,
    -- | CR 702: this object's keyword abilities after the layer fold, counted per keyword.
    --
    -- Counted since CR 702.164b sums every toxic ability's N; redundancy
    -- (CR 702.9c) is the reader's.
    keywords :: Map.Map Keyword.Keyword Natural.Natural,
    -- | CR 105.2 / 613.1e: the object's colours after layer 5; colourless is none (CR 105.2c).
    colors :: Set.Set Color.Color,
    -- | CR 202.2 / 204.2: the copiable colours a colour-defining ability overrides, if it is lost.
    underlyingColors :: Set.Set Color.Color,
    -- | CR 707.9d: the colours less indicator and defining ability, for a copy exception's base.
    --
    -- Read only at layer 1.
    strippedColors :: Set.Set Color.Color,
    -- | The colours its damage is read as coming from (Ghostly Flame); Nothing reads `colors`.
    damageColors :: Maybe (Set.Set Color.Color),
    -- | CR 202.1: the object's mana cost, copiable (CR 707.2).
    -- (data/scenarios/cast's "a graveyard card that is a copy is priced")
    --
    -- Nothing when the object has no card behind it or its face prints no cost,
    -- an unpayable cost rather than a free one (CR 118.6). CR 202.3b/c's
    -- overrides rewrite manaValue and leave this. After the seed only
    -- CR 612.6's full text writes it.
    manaCost :: Maybe ManaCost.ManaCost,
    -- | CR 202.3 / 613.2a: the object's mana value, seeded from manaCost and copiable with it.
    --
    -- Not redundant: a copy of a back-face-up nonmodal double-faced permanent
    -- or of a melded one has mana value 0 whatever cost the snapshot carries
    -- (CR 202.3b/c, Parun.Engine.Event.Copy.copiedAlone).
    --
    -- Nothing means "no object to ask": an object with no mana cost has 0
    -- (CR 202.3a).
    manaValue :: Maybe Integer,
    power :: Maybe Integer,
    toughness :: Maybe Integer,
    -- | CR 208.4b: power as the fold left layer 7b.
    basePower :: Maybe Integer,
    -- | CR 208.4b: toughness as the fold left layer 7b.
    baseToughness :: Maybe Integer,
    -- | CR 208.2: the copiable power, a star as layer 7a left it.
    printedPower :: Maybe Integer,
    -- | CR 208.2: the copiable toughness, likewise.
    printedToughness :: Maybe Integer,
    -- | CR 306.5 / 109.3: the object's printed loyalty, copiable (CR 707.2).
    --
    -- A permanent's actual loyalty is its CounterKind.Loyalty counters
    -- (CR 306.5c), so this answers only CR 306.5a's question. On the stack a
    -- printed X is the spell's (CR 107.3i).
    loyalty :: Maybe Loyalty.Loyalty,
    -- | CR 310.4 / 109.3: the object's printed defense, copied though CR 707.2 does not name it.
    --
    -- A permanent's actual defense is its CounterKind.Defense counters
    -- (CR 310.4c), so this answers only CR 310.4a's question.
    defense :: Maybe Defense.Defense,
    -- | Alchemy's intensity, which no CR rule names: the face's plus every Modification.Intensify.
    --
    -- Nothing for an object that has neither.
    intensity :: Maybe Integer,
    -- | CR 613.4a: the characteristic-defining P/T, UNEVALUATED, its printed star substituted.
    --
    -- Copiable, so a Clone acquires the ability rather than the number
    -- (CR 707.2a). LoseAllAbilities empties it at layer 6, CR 305.7's strip at
    -- layer 4, both BEFORE 7a.
    characteristicPT :: Maybe CharacteristicPT.CharacteristicPT,
    cardTypes :: Set.Set CardType.CardType,
    subtypes :: Set.Set Subtype.Subtype,
    -- | CR 205.3a / 707.2: the subtypes the copiable type line prints, in printed order.
    printedSubtypes :: [Subtype.Subtype],
    -- | CR 604.1 / 613: the object's static abilities, seeded and copiable (CR 707.2, 707.2a).
    --
    -- Written by no layer but CR 612.5's exchange and CR 612.6's full text: the
    -- fold reads this field, so CR 613.1f's removal and CR 305.7's strip are
    -- asked of the GATHER (Parun.Engine.Projection.gather) at CR 613.6's
    -- per-ability decision point. A GRANTED instance is not here but in the
    -- gathered list.
    staticAbilities :: [StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Card)],
    -- | CR 613.10 / 613.11: the object's player-affecting static abilities, applied after layers.
    --
    -- Untouched by any layer but CR 612.5's exchange and CR 612.6's full text;
    -- copiable.
    playerAbilities :: [PlayerStaticAbility.PlayerStaticAbility],
    -- | CR 613.1f / 613.10: the player abilities layer 6 granted, each with the grant's timestamp.
    --
    -- Apart from playerAbilities because Parun.Engine.PlayerEffect gates that
    -- copiable list by CR 305.7, CR 612 and CR 604.2's removal, none of which a
    -- grant answers to. The timestamp is the granting effect's (CR 613.7a).
    grantedPlayerAbilities :: [(Timestamp.Timestamp, PlayerStaticAbility.PlayerStaticAbility)],
    -- | CR 613.1f / 113.3d: the object-affecting static abilities a static ability's grant gave it.
    --
    -- Each with the grant's timestamp (CR 613.7a), in the order the fold
    -- applied them. A resolution's stored grant is not recorded here: its set
    -- is fixed (CR 611.2c) and
    -- Parun.Engine.Projection.View.grantedStaticAbilitiesOf reads it without a
    -- projection.
    grantedStaticAbilities :: [(Timestamp.Timestamp, StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Card))],
    -- | CR 613.1f / 613.11: the rule abilities a STATIC ability's layer-6 grant gave the object.
    --
    -- A resolution's stored grant is not recorded here.
    grantedRuleAbilities :: RuleAbilities.RuleAbilities,
    -- | CR 113.12 / 613.1f / 123.7: static abilities a grant to a fixed set or a sticker gave.
    --
    -- Kept only so that the object is known to have them; their effects are
    -- gathered off the grant itself, never off this list.
    storedStaticAbilities :: [StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Card)],
    -- | storedStaticAbilities for rule abilities.
    storedRuleAbilities :: RuleAbilities.RuleAbilities,
    -- | CR 116.2: the special actions this object's rules text grants, copiable (CR 707.2, 707.2a).
    --
    -- Touched by no layer but CR 612.5's exchange and CR 612.6's full text.
    specialActions :: [SpecialAction.SpecialAction (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card))],
    -- | CR 602: the object's activated abilities after layer 6.
    --
    -- Added to by CR 613.1f's grant; emptied by LoseAllAbilities and by
    -- CR 305.7's strip at layer 4, as are the two fields below. A NAMED removal
    -- (Modification.LoseNamedAbility) reaches all three.
    activatedAbilities :: [ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)],
    -- | CR 614: the object's replacement effects after layer 6.
    replacementEffects :: [PrintedReplacement.PrintedReplacement Card.Card (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card))],
    -- | CR 603: the object's triggered abilities after layer 6, a granted one included.
    triggeredAbilities :: [TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)],
    -- | CR 603.7 / 707.2: the delayed triggered abilities this object's text declares, by name.
    --
    -- Copiable, so a Clone arms the text it copied. No layer 6 removal writes
    -- it: a delayed ability is not ON the object (CR 603.2d), so only an
    -- ability that arms one decides whether it is created.
    delayedAbilities :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    -- | CR 702.5a: this object's enchant abilities after layer 6.
    --
    -- A list and not a folded TargetSlot: Parun.Engine.Card.foldEnchant is the
    -- one place CR 702.5c's conjunction is taken, printed instances and granted
    -- ones alike.
    enchant :: [TargetSlot.TargetSlot],
    -- | CR 601.3 / 613.1f: the permissions to cast this object from where the rules would refuse.
    castingPermissions :: [CastingPermission.CastingPermission],
    -- | CR 613.11: the ability families that affect game rules rather than objects, copiable.
    --
    -- No layer but CR 612.5's exchange and CR 612.6's full text writes this;
    -- CR 702.140e's union rides it (CR 707.2, 707.2a;
    -- data/scenarios/mutate/cr-702-140e-a-silent-arbiter-under-a-cubwarden-still-holds-alice-to-one-attacker.json).
    ruleAbilities :: RuleAbilities.RuleAbilities,
    -- | CR 613.1f: the kinds (CR 605.1) of ability a layer-6 "loses all abilities" has removed.
    --
    -- Recorded because the intrinsic abilities (CR 305.6, 306.5b, 310.4b,
    -- 310.12b, 715.3) are minted from `cardTypes` and `subtypes` rather than
    -- stored in a list above, so emptying the lists says nothing about them.
    --
    -- One record is enough because layer 4 applies before layer 6. An ability
    -- GRANTED at layer 6 after the wipe still survives;
    -- Parun.Engine.Projection.applyModification empties the lists in timestamp
    -- order and sets this beside them.
    --
    -- Not copiable (CR 707.2), being written by the fold rather than by the
    -- seed.
    --
    -- (data/scenarios/mana's "Humility strips Dryad Arbor's",
    -- data/scenarios/gideon-blackblade/cr-613-1f-cast-under-humility-on-his-turn-enters-with-no-loyalty.json)
    lostAbilities :: Set.Set AbilityKind.AbilityKind,
    -- | CR 305.7: did an effect set this land's subtype, taking its rules text's abilities?
    --
    -- Not copiable, being written by the fold.
    lostRulesText :: Bool,
    -- | CR 113.11: the keywords this object can't have, not copiable (CR 707.2).
    barredKeywords :: Set.Set (KeywordDesignator.KeywordDesignator Keyword.Keyword),
    -- | CR 113.11: the kinds of ability this object can't have, not copiable (CR 707.2).
    barredAbilities :: Set.Set AbilityKind.AbilityKind,
    -- | CR 702.1d: the keywords it has through a lending card's abilities, not in `keywords`.
    --
    -- Those Face.lentKeywords seeds are copiable (CR 707.2); those layer 6 adds
    -- are not.
    lentKeywords :: [LentKeyword.LentKeyword],
    -- | CR 612.6: did a full-text effect replace this object's text at layer 3? Not copiable.
    --
    -- When it did, the lists no layer otherwise writes (staticAbilities,
    -- playerAbilities, specialActions, ruleAbilities) are the card's it read,
    -- and the readers take them off the projection rather than off the copiable
    -- values (Parun.Engine.Projection.fullTextOf).
    hasFullText :: Bool,
    -- | CR 612.1: the layer-3 word swaps applied to its text box, not copiable (CR 707.2).
    --
    -- In the order applied (CR 613.7), since two swaps compose in order. Kept
    -- so CR 612.5's exchange carries the swaps with the text.
    wordChanges :: [ChangeWord.ChangeWord],
    -- | CR 612.3: `keywords` as the LAST layer-3 text change left them, before CR 613.1f's grants.
    --
    -- CR 702.161a's full text mints its static abilities from this. Counts,
    -- because each instance functions independently (CR 113.2c). Not copiable.
    textChangedKeywords :: Map.Map Keyword.Keyword Natural.Natural,
    -- | CR 612.1: for each keyword a text change reworded, how many were printed with which words.
    --
    -- Not copiable.
    rewordedKeywords :: Map.Map Keyword.Keyword (Map.Map Keyword.Keyword Natural.Natural),
    -- | CR 510.1a: what effects say this creature assigns rather than its power's amount.
    combatDamageAmounts :: Set.Set CombatDamageAmount.CombatDamageAmount,
    -- | CR 510.1b-c: where this creature may assign combat damage instead, and whether it must.
    combatDamageOptions :: Map.Map CombatDamageOption.CombatDamageOption CombatDamageObligation.CombatDamageObligation,
    -- | CR 702.184c / 702.179d: what this object gives its controller.
    controllerGrants :: Set.Set ControllerGrant.ControllerGrant,
    -- | CR 701.15b: the players a continuous effect makes this creature goaded by, not copiable.
    --
    -- Beside the one-shot Object.goadedBy.
    goadedBy :: Set.Set PlayerId.PlayerId,
    -- | CR 613.11: how it counts toward each keyword that taps it, on a matching permanent.
    --
    -- In timestamp order.
    tapCounts :: Map.Map TapKeyword.TapKeyword [(Filter.Filter Keyword.Keyword, TapCount.TapCount)],
    -- | What its loyalty is in place of its loyalty counters (Modification.LoyaltyIs), if anything.
    loyaltyMeasure :: Maybe LoyaltyMeasure.LoyaltyMeasure,
    -- | How many permanents a LoyaltyMeasure.Permanents counts, which is its loyalty counters.
    loyaltyCount :: Maybe Natural.Natural,
    -- | Do its +1\/+1 and -1\/-1 counters give what the other kind does, not copiable (CR 707.2)?
    countersExchanged :: Bool,
    -- | CR 120.6 / 704.5g: how lethal damage to this creature is read, not copiable (CR 707.2).
    lethalDamage :: Set.Set LethalDamage.LethalDamage,
    -- | CR 607.2e: does this permanent note each card put into exile? Not copiable (CR 707.2).
    notesExiled :: Bool,
    -- | CR 101.2 / 701.15a: can nothing goad this creature? Not copiable (CR 707.2).
    cantBeGoaded :: Bool,
    -- | CR 707.2 / 601.2f: the copiable face's own (Face.castingCosts).
    castingCosts :: CastingCosts.CastingCosts,
    -- | CR 707.2 / 601.3: the printed restrictions on casting it (Face.castingRestrictions).
    castingRestrictions :: [CastingRestriction.CastingRestriction],
    -- | CR 113.6 / 707.2: does its text grant an action before the game (Card.actsBeforeGame)?
    actsBeforeGame :: Bool,
    -- | CR 613.1f / 601.2f: the reductions of its own cost layer 6 GRANTED the object.
    --
    -- Apart from castingCosts, which is copiable and read off
    -- Game.castingFaceOf; a grant is neither.
    grantedCostReductions :: [CostReduction.CostReduction],
    -- | CR 601.2f / 113.12: each Modification.IncreaseCost on the object, which is no ability.
    costIncreases :: [ManaCost.ManaCost],
    -- | The mana cost a Modification.SetManaCost left, which View.statedCost gives each face.
    setManaCost :: Maybe ManaCost.ManaCost,
    -- | CR 613.1f / 118.9: the alternative costs layer 6 GRANTED the object.
    grantedAlternativeCosts :: [AlternativeCost.AlternativeCost],
    -- | CR 613.1f / 609.4b: the permissions about the mana spent to cast it layer 6 GRANTED.
    grantedSpendManaAsThough :: [SpendManaAsThough.SpendManaAsThough],
    -- | CR 709.5 / 709.5b: the card whose halves this object has, copiable; Nothing for none.
    --
    -- The whole card, because Parun.Engine.Card.roomFace subtracts a locked
    -- half from its faces and Parun.Engine.Room.lockedHalves prices one off
    -- them (CR 709.5e).
    --
    -- The unlocked designations are not copiable (CR 709.5c), so a copy of a
    -- Room enters with its own doors shut (CR 709.5d).
    halves :: Maybe Card.Card,
    -- | CR 707.9a / 707.9b: the copy exceptions folded into these copiable values, in order.
    --
    -- Settled against the copy effect that made them. Re-applied where `halves`
    -- above is rebuilt against an object's own designations; CR 702.165c's
    -- backup grant subtracts the abilities they added.
    exceptions :: [CopyException.CopyException Integer (GrantedAbility.GrantedAbility Card.Card)],
    -- | CR 702.140e: the records a merge grafted abilities from, in the order it grafted them.
    --
    -- Read only where `halves` is rebuilt, which re-grafts them.
    mergedDonors :: [ProjectedCharacteristics],
    -- | CR 723.2b: the prepare spell this object has, copiable; Nothing with no inset frame.
    --
    -- A whole face, because CR 723.3c mints a copy whose card is this face
    -- alone. The prepared designation (CR 723.3a) is not copiable.
    prepare :: Maybe (Face.Face Card.Card),
    -- | CR 716.2b / 721.2b: the Adventure or Omen half this object has, copiable.
    alternativeSpell :: Maybe (Face.Face Card.Card),
    -- | CR 719.2a / 719.3d: these values are a prototyped spell's or permanent's, or its copy's.
    prototyped :: Bool,
    -- | CR 113.3a / 707.2: the spell abilities of the face this object shows, copiable.
    spell :: Modal.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card),
    -- | CR 113.6g / 707.2: the spell's own "can't be countered"; a layer-6 wipe empties it.
    counterability :: Counterability.Counterability,
    -- | CR 113.6g / 707.2: the spell's own "can't be copied", emptied likewise.
    copyability :: Copyability.Copyability,
    -- | CR 207.5 / 613.1: the colours circled on Cryptic Spires, copiable rules text (CR 707.2).
    circled :: Set.Set Color.Color,
    -- | CR 107.4 / 207.1: the mana symbols printed in its text box, copiable (CR 707.2).
    textSymbols :: Set.Set ManaSymbol.ManaSymbol,
    -- | CR 207.1: the digits printed in its text box, copiable (CR 707.2).
    textNumerals :: Set.Set Natural.Natural,
    -- | CR 208.1: the digits printed in its power and toughness boxes, copiable (CR 707.2).
    boxNumerals :: Set.Set Natural.Natural,
    -- | CR 604.3 / 613.3: its colour-defining ability, copiable; devoid is in `keywords` instead.
    --
    -- A colour chosen before the game is read off the object itself
    -- (Parun.Engine.Commander.chosenColorOf), so a copy takes the ability but
    -- not the choice (CR 607.5a).
    characteristicColors :: Maybe CharacteristicColors.CharacteristicColors,
    -- | CR 113.6b: Face.countsAsNamedFor, copiable (CR 707.2); a layer-6 wipe empties it.
    countsAsNamedFor :: Set.Set CardName.CardName,
    -- | CR 113.3d: Face.countsAsCreatures, copiable (CR 707.2); a layer-6 wipe empties it.
    countsAsCreatures :: Maybe Natural.Natural,
    -- | CR 207.1 / 707.2: the text its text box holds, as Oracle writes it, copiable.
    --
    -- A layer-6 wipe leaves it: the abilities are lost and the words are not.
    oracleText :: Text.Text,
    -- | CR 707.3 / 710.1b: a copy snapshot's reading once the copy is flipped; Nothing if no half.
    --
    -- A printed flip card's alternative half is its card's
    -- (Parun.Engine.Card.flippedFace).
    flipped :: Maybe ProjectedCharacteristics
  }
  deriving (Eq, Ord, Show)
