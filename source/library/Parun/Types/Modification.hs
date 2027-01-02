{-# LANGUAGE Safe #-}

module Parun.Types.Modification where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.CardAbilities as CardAbilities
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.ChangeWord as ChangeWord
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorScope as ColorScope
import qualified Parun.Types.CombatDamageAmount as CombatDamageAmount
import qualified Parun.Types.CombatDamageObligation as CombatDamageObligation
import qualified Parun.Types.CombatDamageOption as CombatDamageOption
import qualified Parun.Types.ControllerGrant as ControllerGrant
import qualified Parun.Types.CostKeyword as CostKeyword
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FullText as FullText
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KeywordHolders as KeywordHolders
import qualified Parun.Types.LentKeyword as LentKeyword
import qualified Parun.Types.LethalDamage as LethalDamage
import qualified Parun.Types.LoyaltyMeasure as LoyaltyMeasure
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.NameInsertion as NameInsertion
import qualified Parun.Types.NameSource as NameSource
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.SourceAbilities as SourceAbilities
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapCount as TapCount
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TextBoxMove as TextBoxMove

-- | Continuous-effect specifications, classified by layer. `ability` is always
-- Parun.Types.GrantedAbility: naming it here would be a module cycle.
data Modification ability
  = GainKeyword Keyword.Keyword -- layer 6
  | -- | Layer 6, CR 613.1f / CR 202.1a: gains the keyword, priced at its own mana cost or value.
    GainKeywordAtManaCost CostKeyword.CostKeyword
  | -- | Layer 6, CR 613.1f / CR 702.5a: gains an enchant ability beside any it has (CR 702.5c).
    --
    -- With no announcement to bind, ControllerRelatesToBound widens its filter;
    -- Parun.CardSpec's Framing keeps that out.
    GainEnchant TargetSlot.TargetSlot
  | -- | Layer 6, CR 613.1f / CR 702.5a: loses every enchant instance equal to this one.
    LoseEnchant TargetSlot.TargetSlot
  | -- | Layer 6, CR 613.1f / 601.3: gains a permission to be cast.
    GainCastingPermission CastingPermission.CastingPermission
  | -- | Layer 6, CR 613.1f: gains a whole quoted ability, the gaining object its source (CR 113.7).
    GainAbility ability
  | -- | Layer 6, CR 613.1f / 702.165a: gains the non-backup abilities a backup ability shares.
    --
    -- Expanded as the ability resolves into one GainKeyword or GainAbility per
    -- copiable ability (CR 702.165d), so this arm never reaches
    -- Parun.Engine.Projection (data/scenarios/keyword-trigger's CR 702.165a
    -- scenarios).
    GainAbilitiesOfSource SourceAbilities.SourceAbilities
  | -- | Layer 6, CR 613.1f: gains the triggered or activated ability this effect is written inside.
    --
    -- Expanded as the ability resolves, as GainAbilitiesOfSource is, into a
    -- GainAbility of the whole ability, this grant included, so the gainer can
    -- hand it on (the snarlfang-vermin scenarios).
    GainThisAbility
  | -- | Layer 6, CR 613.1f / 607.2d: gains the keyword last chosen for the source (ObjectChoices.keyword).
    --
    -- Unprinted: a resolving grant of it, which nothing expands;
    -- Parun.AbilitySlotLintSpec's "CR 607.2d no card writes a resolving grant of
    -- a chosen keyword" keeps it out of card data.
    GainChosenKeyword
  | -- | Layer 6, CR 613.1f / 607.2d: has every ability of the card last chosen for the source (ObjectChoices.card).
    --
    -- Unprinted: a resolving grant of it, which the same lint keeps out.
    GainAbilitiesOfChosenCard
  | -- | Layer 6, CR 613.1f / 702.1c: gains each designated keyword one of the named objects has.
    GainKeywordsAmong (KeywordDesignator.KeywordDesignator Keyword.Keyword) KeywordHolders.KeywordHolders (Filter.Filter Keyword.Keyword)
  | -- | Layer 6, CR 613.1f: has the activated (and maybe triggered) abilities of each card named.
    GainCardAbilities CardAbilities.CardAbilities
  | -- | Layer 6, CR 613.1f / 702.1d: has a keyword's activated abilities, as a lend took them.
    GainLentKeyword LentKeyword.LentKeyword
  | -- | Layer 6, CR 613.1f / 123.7a: has the abilities on each matched object's ability stickers.
    GainAbilitiesOfStickers (Filter.Filter Keyword.Keyword)
  | -- | Layer 6, CR 613.1f: loses its abilities of this kind (CR 605.1), every one under Nothing.
    --
    -- Unprinted: losing only the mana abilities; Parun.FilterPositionLintSpec's
    -- "CR 613.1f no card loses only its mana abilities" keeps it out of card
    -- data.
    LoseAllAbilities (Maybe AbilityKind.AbilityKind)
  | -- | Layer 6, CR 613.1f: loses every ability of this name, rule and player abilities included.
    LoseNamedAbility AbilityName.AbilityName
  | -- | Layer 6, CR 613.1f: loses this keyword, payload and all; protection, by its quality.
    LoseKeyword Keyword.Keyword
  | -- | Layer 6, CR 613.1f / 702.14a: loses every keyword of one family.
    --
    -- Unprinted: a removal scoped to every keyword an object has at once, which
    -- names no family. Modular Monstrosity's "loses all keyword abilities" is
    -- the one printing, an Unstable card out of scope.
    LoseKeywordFamily KeywordFamily.KeywordFamily
  | -- | Layer 6, CR 613.1f / 113.11: loses this keyword, or family (CR 702.11d), and can't have it.
    CantHaveKeyword (KeywordDesignator.KeywordDesignator Keyword.Keyword)
  | -- | Layer 6, CR 613.1f / 113.11: loses its abilities of this kind, as LoseAllAbilities, and can't have any.
    --
    -- Unprinted: naming a kind; Parun.FilterPositionLintSpec's "CR 113.11 no
    -- card bars only one kind of ability" keeps it out of card data.
    CantHaveAbilities (Maybe AbilityKind.AbilityKind)
  | SetBasePowerToughness SetBasePowerToughness.SetBasePowerToughness -- layer 7b
  | ModifyPowerToughness ModifyPowerToughness.ModifyPowerToughness -- layer 7c
  | -- | Layer 4, CR 305.7: its land subtype becomes this one, stripping abilities, or it gains it.
    LandSubtype ChangeMode.ChangeMode Subtype.Subtype
  | -- | Layer 4, CR 613.1d / 205.1a / 205.1b: sets or adds the source's chosen subtype.
    ChosenSubtype ChoiceOrdinal.ChoiceOrdinal ChangeMode.ChangeMode SubtypeFamily.SubtypeFamily
  | -- | Layer 4, CR 205.1a / 205.1b: its creature types become this one, or it gains it.
    --
    -- An effect setting two lists a Replace, then an InAddition.
    CreatureSubtype ChangeMode.ChangeMode Subtype.Subtype
  | -- | Layer 4, CR 205.1b: gains every subtype of the family, as a granted changeling (CR 604.3a).
    AddEverySubtype SubtypeFamily.SubtypeFamily
  | -- | Layer 4, CR 613.1d / CR 205.1a: loses every subtype of this card type (CR 205.3d).
    --
    -- (data/scenarios/projection/cr-205-1a-nameless-inversion-strips-the-wall-type-and-the-wall.json)
    LoseEverySubtype CardType.CardType
  | -- | Layer 4, CR 205.1a: takes the creature types of the last match its source exiled, if any.
    SetCreatureSubtypesOfLastCardExiledWith (Filter.Filter Keyword.Keyword)
  | -- | Layer 4, CR 613.1d / 205.1a / 205.1b: sets or adds another card type's subtype.
    --
    -- Never a land or creature type (Parun.EffectLintSpec):
    -- Parun.Engine.Projection.Rewrite.rewriteModification leaves this alone, no
    -- printed text changer reaching these families (Scryfall o:"replacing all
    -- instances of one", 2026-08-22).
    Subtype ChangeMode.ChangeMode Subtype.Subtype
  | -- | Layer 4, CR 613.1d / 205.1a: loses this subtype, of Subtype's families only.
    RemoveSubtype Subtype.Subtype
  | -- | Layer 4, CR 613.1d / 205.1a / 205.1b: its card types become this one, or it gains it.
    CardType ChangeMode.ChangeMode CardType.CardType
  | -- | Layer 4, CR 613.1d / 205.1a: loses this card type, and each subtype that is its alone.
    LoseCardType CardType.CardType
  | -- | Layer 4, CR 613.1d / 205.4b: gains a supertype, keeping any others.
    AddSupertype Supertype.Supertype
  | -- | Layer 4, CR 613.1d / 205.4b: loses a supertype, keeping any others.
    RemoveSupertype Supertype.Supertype
  | ChangeWord ChangeWord.ChangeWord -- layer 3, CR 612
  | -- | Layer 3, CR 612.2: every colour word becomes the one chosen for this effect's source.
    ChosenColorWord
  | -- | Layer 3, CR 613.1c / 612.5: the objects affected exchange their text boxes, or lose them.
    --
    -- One effect makes every rewrite, CR 611.2c having frozen the set;
    -- ContinuousEffect.textBoxes holds what each object receives, taken as it
    -- began.
    MoveTextBoxes TextBoxMove.TextBoxMove
  | -- | Layer 3, CR 613.1c: has the text box of each card exiled with the source beside its own.
    HasExiledTextBoxes
  | -- | Layer 3, CR 613.1c / 612.7: also has the name of every card whose face matches the filter.
    AddNamesMatching (Filter.Filter Keyword.Keyword)
  | -- | Layer 3, CR 613.1c / 612.6: has the full text of the top card of a graveyard.
    HasFullText (FullText.FullText ability)
  | -- | Layer 3, CR 613.1c / 612.8: has only this name, or has it beside its others.
    SetName ChangeMode.ChangeMode NameSource.NameSource
  | -- | Layer 3, CR 123.6 / 612.9: a name sticker's word in its names; no card authors it.
    InsertNameWords NameInsertion.NameInsertion
  | -- | Layer 3, CR 612.1: each of its names loses its first letter (NameWords.deleteInitial).
    DeleteNameInitial
  | -- | Layer 2, CR 613.1b: sets its controller, baked at effect creation (CR 608.2h).
    --
    -- Runtime-only: card JSON could author one, so Parun.CardSpec lints the
    -- pool against it.
    SetController PlayerId.PlayerId
  | -- | Layer 2, CR 613.1b: given to the effect's source's controller, or CR 726.5's holder, live.
    SetControllerToSource (Maybe SoleDesignation.SoleDesignation)
  | -- | Layer 5, CR 613.1e / 105.3: sets or adds these colours; Replace with none is colourless.
    Colors ColorScope.ColorScope ChangeMode.ChangeMode (Set.Set Color.Color)
  | -- | Layer 5, CR 613.1e / 105.3: sets or adds the colour chosen for this effect's source.
    ChosenColor ChangeMode.ChangeMode
  | -- | Layer 7d, CR 613.4d: switches the power and toughness that 7a, 7b and 7c left.
    SwitchPowerToughness
  | -- | Its power and toughness are these whatever else applies, past CR 613.4's sublayers.
    FixPowerToughness Integer Integer
  | -- | CR 510.1a: assigns this amount of combat damage rather than its power's.
    AssignCombatDamage CombatDamageAmount.CombatDamageAmount
  | -- | CR 510.1b-c: assigns its combat damage where the option says, by choice or regardless.
    AssignCombatDamageAs CombatDamageObligation.CombatDamageObligation CombatDamageOption.CombatDamageOption
  | -- | CR 701.15b: goaded by this player; card data writes Nothing, for the source's controller.
    Goaded (Maybe PlayerId.PlayerId)
  | -- | CR 101.2 / 701.15a: can't be goaded; a goad already on it stays (Parun.Engine.Goad).
    CantBeGoaded
  | -- | CR 611.3a: gains what the matching attachments of this effect's source confer on their host.
    --
    -- What is conferred is a static ability's effect on "equipped creature"
    -- (docs/decisions/which-bonuses-the-kami-knight-shares.md). The host is not
    -- this ability's to name: Parun.Engine.Projection widens the attachment's
    -- own affected set (Affected.SharedByHost).
    SharesBonuses (Filter.Filter Keyword.Keyword)
  | -- | CR 702.184c / 702.179d: while its controller controls it, that player has the grant.
    GrantsController ControllerGrant.ControllerGrant
  | -- | CR 613.11: counts toward each named keyword that taps it, on a match, as the TapCount says.
    TapsCounting (Map.Map TapKeyword.TapKeyword (Filter.Filter Keyword.Keyword)) TapCount.TapCount
  | -- | Adds N to the object's intensity, which no CR rule names (Static Discharge).
    Intensify Quantity.Quantity
  | -- | CR 601.2f / 113.12: costs this much more to cast, by no ability of its own.
    IncreaseCost ManaCost.ManaCost
  | -- | Its mana cost becomes this, its mana value and its cost's colours following (CR 202.2, 202.3).
    --
    -- Unprinted: a cost with an {X}; Parun.FilterPositionLintSpec's "CR 107.3 no
    -- card sets a mana cost with an X" keeps it out of card data.
    SetManaCost ManaCost.ManaCost
  | -- | Its mana value is treated as this, whatever its mana cost (Irrefutable Evidence).
    SetManaValue Natural.Natural
  | -- | Its loyalty is this in place of the loyalty counters put on it, in no CR rule.
    LoyaltyIs LoyaltyMeasure.LoyaltyMeasure
  | -- | CR 122.1a / 613.4c: each +1\/+1 counter on it gives -1\/-1, and each -1\/-1 counter +1\/+1.
    ExchangeCounterBonuses
  | -- | CR 120.6 / 704.5g: lethal damage to it is read as the LethalDamage says.
    LethalDamage LethalDamage.LethalDamage
  | -- | CR 607.2e: notes the mana value of each card put into exile.
    NotesExiled
  | -- | Its artist or expansion symbol becomes this, in no layer (CR 109.3); card data writes Nothing, for the one chosen for the source (ObjectChoices.printed).
    --
    -- Unprinted: a watermark, border or rarity, which Parun.Codec.Modification refuses, and any
    -- writer but a resolution naming its objects, which
    -- Parun.AbilitySlotLintSpec's "CR 109.3 no card sets an artist or an
    -- expansion symbol but on named objects as it resolves" keeps out of card
    -- data.
    SetPrinted PrintedQuality.PrintedQuality (Maybe Text.Text)
  deriving (Eq, Ord, Show)
