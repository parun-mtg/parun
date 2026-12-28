{-# LANGUAGE Safe #-}

module Parun.Types.Modification where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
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
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.NameInsertion as NameInsertion
import qualified Parun.Types.NameSource as NameSource
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapCount as TapCount
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.TargetSlot as TargetSlot

-- | The open-half continuous-effect vocabulary: continuous-effect
-- specifications, classified by layer, distinct from Effect. Within the RULES
-- CORE, Parun.Engine.Projection is the sole module that may case on a
-- constructor -- the same standing Parun.Engine.Resolve has over Effect.
-- Parun.CardSpec's lints also case on it, legitimately: a test-suite lint that
-- walks the card pool is not rules core. GainKeyword and LoseKeyword carry a
-- Keyword, LoseKeywordFamily a KeywordFamily, CantHaveKeyword a designator of
-- either and GainKeywordAtManaCost a CostKeyword, closed-half CITATIONS, so
-- casing on them is not an invariant violation; and GainAbility carries a whole open-half ability that nothing cases on beyond CR
-- 113.3's ability KIND -- the projection appends it to one of two lists, and
-- every reader downstream treats it as any other ability. The P/T arms carry
-- records of signed Quantity. The layer-4 arms below reach card types, subtypes
-- and supertypes, which CR 205.4b keeps independent of one another.
--
-- Parametric in `ability` for GainAbility's sake alone, and parametric rather
-- than concrete because this module cannot NAME an ability: an ActivatedAbility
-- carries Effects and Parun.Types.Effect carries a Parun.Types.ModifyTarget, which
-- carries one of these. Parun.Types.StaticAbility and Parun.Types.ContinuousEffect
-- instantiate the variable at `GrantedAbility card`, and so does the
-- Parun.Types.ModifyTarget an Effect carries, which is threaded the whole way
-- down: a modification a RESOLUTION creates reaches exactly the positions a
-- printed grant does. Parun.Types.GrantedAbility ties the knot.
data Modification ability
  = GainKeyword Keyword.Keyword -- layer 6 (Serpent's Gift)
  | -- | layer 6, CR 613.1f / CR 202.1a: this object gains the keyword, priced at
    -- its own mana cost (Varolz, the Scar-Striped's scavenge), or at its mana
    -- value where the payload says so.
    GainKeywordAtManaCost CostKeyword.CostKeyword
  | -- | Layer 6, CR 613.1f / CR 702.5a: this object gains an enchant ability --
    -- "becomes an Aura enchantment WITH ENCHANT CREATURE".
    --
    -- A whole TargetSlot, Parun.Types.Face.enchant's shape, since CR 702.5d's
    -- enchant-player Auras need the Pool axis. APPENDED to the printed
    -- instances (CR 702.5c, Parun.Engine.Card.foldEnchant), which keeps a
    -- granted one off the copiable values (CR 707.2).
    --
    -- Its Filter is judged against the same context a printed enchant's is
    -- (Parun.Engine.Target.admittedGiven): IsBound and Shares Name Bound answer
    -- False where the announcement bound nothing, but ControllerRelatesToBound
    -- widens instead, so Parun.CardSpec's Framing keeps that one out of both
    -- slots.
    GainEnchant TargetSlot.TargetSlot
  | -- | layer 6, CR 613.1f / CR 702.5a: this object loses every enchant instance
    -- equal to this one (Animate Dead's "loses 'enchant creature card in a
    -- graveyard'").
    LoseEnchant TargetSlot.TargetSlot
  | -- | layer 6, CR 613.1f / 601.3: this object gains a permission to be cast
    -- (a granted Panglacial Wurm clause).
    GainCastingPermission CastingPermission.CastingPermission
  | -- | Layer 6, CR 613.1f: this object gains a whole quoted ability, authored
    -- on the granting card (Presence of Gond) or stored by a resolution through
    -- Parun.Types.ModifyTarget (Retraction Helix).
    --
    -- It becomes an ability OF THE RECEIVING OBJECT: that object is its source
    -- (CR 113.7), and that object's controller activates it (CR 303.4e, 602.2)
    -- or controls the trigger (CR 603.3a). The granting permanent supplies only
    -- the text, the timestamp (CR 613.7a), and its id to a cost, an effect or a
    -- condition naming it (Binding.grantingPermanent).
    --
    -- One arm rather than one per ability kind, which would need a type
    -- variable apiece at every position; the sum is Parun.Types.GrantedAbility.
    GainAbility ability
  | -- | Layer 6, CR 613.1f / 702.165a: this object gains the non-backup
    -- abilities of THIS effect's SOURCE, the grant backup's minted trigger
    -- makes. The payload is the keywords the card prints ABOVE the backup line
    -- (Parun.Types.Backup's printedAbove), which "printed below this one" keeps
    -- out.
    --
    -- EXPANDED AS THE ABILITY RESOLVES, by Parun.Engine.Resolve.Effect's
    -- ModifyTarget arm, into one GainKeyword or GainAbility per ability the
    -- source's COPIABLE characteristics (CR 707.2) carried as the ability was
    -- put on the stack (CR 702.165d, Parun.Engine.Engine's placeBorne). So this
    -- arm never reaches Parun.Engine.Projection, and the grant outlives the
    -- source.
    --
    -- The copiable values are CR 702.165b and 702.165c together: a copy of a
    -- card with backup grants what it copied, and an ability an effect gave the
    -- creature is not granted. Parun.KeywordTriggerSpec's Backup group proves
    -- both halves.
    GainAbilitiesOfSource (Set.Set Keyword.Keyword)
  | -- | layer 6, CR 613.1f / 702.1c: this object gains every keyword the
    -- designator names that one of the objects named, and matched by the
    -- Filter, has (Concerted Effort's "the same is true for landwalk, protection").
    GainKeywordsAmong (KeywordDesignator.KeywordDesignator Keyword.Keyword) KeywordHolders.KeywordHolders (Filter.Filter Keyword.Keyword)
  | -- | layer 6, CR 613.1f: this object has each activated ability of each
    -- card the payload names, in exile (Locus of Enlightenment, Mairsil, the
    -- Pretender) or atop a library (Conspicuous Snoop), each carrying the
    -- payload's extra restrictions, and each triggered ability where the
    -- payload says so (Koh, the Face Stealer).
    GainCardAbilities CardAbilities.CardAbilities
  | -- | layer 6, CR 613.1f / 702.1d: this object has a keyword's activated
    -- abilities, recorded as the keyword, that a resolving lend took.
    GainLentKeyword LentKeyword.LentKeyword
  | -- | layer 6, CR 613.1f / 123.7a: this object has the abilities printed on
    -- the ability stickers on each object the Filter matches, read off the
    -- stickers (Pin Collection, Clandestine Chameleon).
    GainAbilitiesOfStickers (Filter.Filter Keyword.Keyword)
  | -- | layer 6, CR 613.1f: this object loses its abilities of the kind named
    -- (CR 605.1), every one where none is (Humility; Blood Sun:
    -- NonManaAbility).
    --
    -- Unprinted: losing only the mana abilities; Parun.FilterPositionLintSpec's
    -- "CR 613.1f no card loses only its mana abilities" keeps it out of card
    -- data.
    LoseAllAbilities (Maybe AbilityKind.AbilityKind)
  | -- | Layer 6, CR 613.1f: this object loses the abilities carrying this name
    -- -- a Licid's "this creature loses this ability". A NAME and not an index,
    -- so the removal survives a card whose list of abilities is reordered.
    --
    -- It reaches every carrier of a name: an activated, a triggered or a static
    -- ability, a PrintedReplacement, and the rule and player abilities CR
    -- 116.2d's ignore names (AffectedUnless.name, PlayerStaticAbility.name,
    -- ActivationProhibition.name; Projection.namedAbilityRemoval).
    LoseNamedAbility AbilityName.AbilityName
  | -- | layer 6, CR 613.1f: this object loses this rule-702 keyword -- Sky
    -- Tether's "loses flying".
    --
    -- A WRITTEN Keyword rather than a KeywordFamily, every printing that
    -- removes a single keyword naming the instance, payload and all; the arm
    -- below reaches every written instance of a family at once. Protection is
    -- matched by its quality, not its whole payload
    -- (Parun.Engine.Keyword.leftAfterLosing).
    LoseKeyword Keyword.Keyword
  | -- | layer 6, CR 613.1f / 702.14a: this object loses every keyword of one
    -- FAMILY, Hammerheim's "target creature loses all landwalk abilities".
    --
    -- Beside LoseKeyword above rather than in place of it. CR 702.14a's "landwalk
    -- is a generic term" is the clause this arm writes and the written removals
    -- cannot: naming forestwalk leaves swampwalk standing, and a card that names
    -- the family has no list of instances to enumerate.
    -- Parun.Engine.Projection.applyModification deletes every projected keyword
    -- whose Parun.Engine.Keyword.familyOf matches, which is why the payload is a
    -- KeywordFamily and not a representative Keyword.
    --
    -- A closed-half CITATION exactly as LoseKeyword's Keyword is: KeywordFamily
    -- names rule 702's abilities with their payloads dropped.
    --
    -- Unprinted: a removal scoped to every keyword an object has at once, which
    -- names no family. Modular Monstrosity's "loses all keyword abilities" is
    -- the one printing, an Unstable card out of scope.
    LoseKeywordFamily KeywordFamily.KeywordFamily
  | -- | layer 6, CR 613.1f / 113.11: this object loses this keyword and can't
    -- have it (Archetype of Courage); a family where CR 702.11d makes the
    -- variants the ability too (Arcane Lighthouse).
    CantHaveKeyword (KeywordDesignator.KeywordDesignator Keyword.Keyword)
  | SetBasePowerToughness SetBasePowerToughness.SetBasePowerToughness -- layer 7b (Humility 1/1; Opalescence mana value)
  | ModifyPowerToughness ModifyPowerToughness.ModifyPowerToughness -- layer 7c (Giant Growth +3/+3)
  | -- | layer 4, CR 305.7: this object's land subtype becomes this one, or gains
    -- it in addition to its others, as the mode says (Blood Moon -> Mountain,
    -- Urborg -> Swamp). CR 305.7's ability strip is the Replace mode's alone.
    LandSubtype ChangeMode.ChangeMode Subtype.Subtype
  | -- | layer 4, CR 613.1d / 205.1a / 205.1b: LandSubtype, CreatureSubtype or
    -- (a planeswalker type) Subtype, as the family says, with the
    -- subtype chosen for THIS effect's SOURCE (ObjectChoices.subtype), the
    -- ordinal saying which of its choices, as it entered or by
    -- Effect.ChooseQuality.
    -- Convincing Mirage's "enchanted land is the chosen type"; Mystic Compass's,
    -- which a resolution bakes; Adaptive Automaton's "is the chosen type in
    -- addition to its other types".
    --
    -- A constructor rather than a value LandSubtype could carry, for ChosenColor's
    -- reason: a static ability's modification is card data and cannot name a type
    -- a player will choose. The family is written rather than read off the
    -- choice so that Parun.Engine.Projection.setsLandSubtype, CR 305.7's strip,
    -- classifies by constructor as it does LandSubtype's.
    ChosenSubtype ChoiceOrdinal.ChoiceOrdinal ChangeMode.ChangeMode SubtypeFamily.SubtypeFamily
  | -- | layer 4, CR 205.1a / 205.1b: this object's creature types become this
    -- one, or it gains it in addition to them, as the mode says (Turn to Frog ->
    -- Frog, Life and Limb -> Saproling). Strips no ability and touches no card
    -- type. A card setting two (Otherworldly Escort's "It's a Spirit Detective")
    -- lists a Replace, then an InAddition, in one effect.
    CreatureSubtype ChangeMode.ChangeMode Subtype.Subtype
  | -- | layer 4, CR 205.1b: this object gains every subtype of the family, as
    -- the CR lists it: every creature type (Maskwood Nexus), land type (Omo,
    -- Queen of Vesuva) or nonbasic land type (Planar Nexus). A changeling
    -- GRANTED (CR 604.3a) becomes this in
    -- Parun.Engine.Projection.grantedDefiningParts.
    AddEverySubtype SubtypeFamily.SubtypeFamily
  | -- | layer 4, CR 613.1d / CR 205.1a: this object loses every subtype that
    -- corresponds to the card type (CR 205.3d): "loses all creature types"
    -- (Nameless Inversion), "lose all land types" (Alpine Moon).
    --
    -- A CARD TYPE and not a list, for AddEverySubtype's reason: the
    -- family's list grows with the CR and no card enumerates it.
    --
    -- A REMOVAL rather than a CreatureSubtype Replace over an empty set, which is
    -- LoseAllAbilities' shape: CR 205.1a's last sentence -- "removing an
    -- object's subtype doesn't affect its card types at all" -- is a statement
    -- about removal, and it is what keeps a stripped artifact creature an
    -- artifact. data/scenarios/projection's "CR 205.1a Nameless Inversion strips the
    -- Wall type, and the Wall blocks what no Wall may block" proves that.
    LoseEverySubtype CardType.CardType
  | -- | layer 4, CR 613.1d / 205.1a set: this object's creature types become
    -- those of the card its source exiled LAST among those the filter matches
    -- (CR 607.2a, 613.7d) -- Duplicant. No such card leaves them alone.
    SetCreatureSubtypesOfLastCardExiledWith (Filter.Filter Keyword.Keyword)
  | -- | layer 4, CR 613.1d / 205.1a / 205.1b: LandSubtype and CreatureSubtype
    -- over the subtype families those two cannot reach, the mode replacing the
    -- subtypes of this one's own set or keeping them: CR 205.3g's artifact types
    -- (Ygra, Eater of All's "other creatures are Food artifacts in addition to
    -- their other types"), CR 205.3h's enchantment types (a permanent that
    -- becomes an Aura) and CR 205.3j's planeswalker types (ChosenSubtype's).
    -- CR 205.3d still refuses a type that corresponds to no card type the
    -- object has, so a card granting one authors the card type first.
    --
    -- Left unrewritten by Parun.Engine.Projection.Rewrite.rewriteModification: no
    -- printed text changer reaches these families (Scryfall o:"replacing all
    -- instances of one", 2026-08-22). Parun.EffectLintSpec holds that no Subtype
    -- or RemoveSubtype carries a land or creature type, which have their own
    -- arms.
    Subtype ChangeMode.ChangeMode Subtype.Subtype
  | -- | layer 4, CR 613.1d / 205.1a: this object loses this subtype, Subtype's
    -- families only (Haunted Plate Mail's "no longer an Equipment").
    RemoveSubtype Subtype.Subtype
  | -- | layer 4, CR 613.1d / 205.1a / 205.1b: this object's card types become
    -- this one, or it gains it in addition to them, as the mode says (Song of the
    -- Dryads -> Land, Opalescence -> Creature).
    --
    -- The Replace mode alone carries CR 205.1a's consequences: instant and
    -- sorcery survive it, and a subtype whose family correlates only with a card
    -- type just removed goes with it (Parun.Engine.Subtype's
    -- correlatedCardTypes), which is why
    -- Parun.Engine.Projection.modificationWrites gives that mode Subtypes as well
    -- as Types.
    --
    -- Carries one CardType. A card that adds two ("becomes an artifact
    -- creature") is CR 205.1b's retaining phrase, so InAddition twice over --
    -- rule 702.122a's crew is written that way in Parun.Engine.Keyword. Gliding
    -- Licid stops being a Creature by becoming an Enchantment, which is the
    -- Replace mode and not the removal below.
    CardType ChangeMode.ChangeMode CardType.CardType
  | -- | layer 4, CR 613.1d / 205.1a removal: this card type is taken away and
    -- no other put in its place (CR 702.151b's reconfigure).
    --
    -- A subtype correlated only with the removed card type goes with it (an
    -- attached Rabbit Battery is no longer a Rabbit), and one correlated with a
    -- card type the object still has stays.
    -- Parun.Engine.Projection.cardTypesAfter answers for this arm and
    -- CardType's Replace mode alike.
    LoseCardType CardType.CardType
  | -- | layer 4, CR 613.1d / 205.4b: this object gains a supertype (Leyline of
    -- Singularity's "All nonland permanents are legendary"). An ADD and never a
    -- set, because CR 205.4b says so outright -- "when an object gains or loses a
    -- supertype, it retains any other supertypes it had" -- so no supertype arm
    -- has the ChangeMode the subtypes need.
    --
    -- Carries one Supertype rather than a set, the narrowing LandSubtype and
    -- CreatureSubtype already take: no printing grants two at once, and a card
    -- that did would author two modifications.
    AddSupertype Supertype.Supertype
  | -- | layer 4, CR 613.1d / 205.4b: this object loses a supertype (Arcum's
    -- Weathervane's "Target snow land is no longer snow"). The removal beside the
    -- grant above, and the same rule governs it: the object's OTHER supertypes
    -- survive, and neither its card types nor its subtypes move.
    RemoveSupertype Supertype.Supertype
  | ChangeWord ChangeWord.ChangeWord -- layer 3, CR 612 (Magical Hack, Sleight of Mind: from -> to)
  | -- | layer 3, CR 612.2: every colour word becomes the one chosen for this effect's source (Swirl the Mists).
    ChosenColorWord
  | -- | layer 3, CR 613.1c / 612.5: the two objects in this effect's affected
    -- set exchange their text boxes (Exchange of Words, Deadpool, Trading
    -- Card).
    --
    -- NULLARY and MUTUAL: CR 611.2c froze the affected set to exactly two ids,
    -- so one continuous effect with one timestamp produces both rewrites. What
    -- each side receives is in ContinuousEffect.textBoxes, taken as it began
    -- (Parun.Engine.Projection.exchangedTextBoxes).
    --
    -- Layer 3 and not layer 1: CR 612.5 replaces the RULES TEXT alone, and
    -- leaves the copiable values untouched (CR 707.2). The receiver is the
    -- source of every ability that arrives (CR 113.7), as for GainAbility.
    ExchangeTextBoxes
  | -- | layer 3, CR 613.1c / 612.7: this object also has the name of every card
    -- whose face matches the Filter (Spy Kit).
    AddNamesMatching (Filter.Filter Keyword.Keyword)
  | -- | layer 3, CR 613.1c / 612.6: this object has the full text of the top
    -- card of a graveyard (Volrath's Shapeshifter).
    HasFullText (FullText.FullText ability)
  | -- | layer 3, CR 612.8: this object has only this name (Witness Protection, Psychic Paper).
    SetName NameSource.NameSource
  | -- | layer 3, CR 123.6 / 612.9: a name sticker's word in this object's
    -- names. Engine-minted (Parun.Engine.Projection.stickerGathered); no card
    -- authors it.
    InsertNameWords NameInsertion.NameInsertion
  | -- | layer 2, CR 613.1b: set this object's controller. The PlayerId is BAKED at
    -- effect creation (CR 608.2h) by Resolve.applyEffect, never chosen: the
    -- effect's source's controller for GainControl, the OTHER permanent's
    -- controller for CR 701.12b's ExchangeControl. Applied only by
    -- Projection.controllerOf.
    --
    -- Meant to be runtime-only, and nothing ENFORCES that in the type: the
    -- codec round-trips the PlayerId, so card JSON could author one into an
    -- Effect.ModifyTarget. Baking a PlayerId into static card text is
    -- meaningless, so Parun.CardSpec lints the pool against it (#199).
    SetController PlayerId.PlayerId
  | -- | layer 2, CR 613.1b: this object's controller becomes the controller of
    -- THIS effect's SOURCE (Control Magic). Payload-free because the player is
    -- DERIVED at projection time, the contrast with SetController above, whose
    -- PlayerId CR 608.2h fixes at resolution. A static ability's modification is
    -- CARD DATA and cannot name a PlayerId, so this is the only shape in which a
    -- printed card can grant control.
    --
    -- CR 303.4e: an Aura's controller and the enchanted object's controller are
    -- separate. Deriving from the SOURCE's controller is what keeps them so --
    -- gaining control of the creature does not gain control of the Aura, and
    -- gaining control of the Aura DOES move the creature.
    --
    -- CR 726.5: naming a designation, the controller becomes whoever has it
    -- instead, and nobody's changes while no one does (Fealty to the Realm).
    SetControllerToSource (Maybe SoleDesignation.SoleDesignation)
  | -- | layer 5, CR 613.1e / 105.3: this object becomes these colours, replacing
    -- its colours or in addition to them as the mode says, within the scope. An
    -- empty set under Replace is "becomes colourless" (CR 105.2c).
    Colors ColorScope.ColorScope ChangeMode.ChangeMode (Set.Set Color.Color)
  | -- | layer 5, CR 613.1e / 105.3: this object becomes the colour chosen for
    -- THIS effect's SOURCE (ObjectChoices.colors), replacing its colours or in
    -- addition to them as the mode says. Shifting Sky's and Painter's Servant's
    -- "the chosen color"; Distorting Lens's, which a resolution bakes.
    --
    -- The colour is DERIVED at projection time from the source rather than
    -- baked into card data: a static ability's modification cannot name a
    -- colour a player will choose, which is why this is a constructor beside
    -- Colors rather than a value it could carry.
    ChosenColor ChangeMode.ChangeMode
  | -- | layer 7d, CR 613.4d: switch this object's power and toughness. It acts
    -- on whatever 7a, 7b and 7c already produced, not on the printed box.
    -- Carries no payload: two applications return the object to normal for free.
    SwitchPowerToughness
  | -- | CR 510.1a: this creature assigns this amount of combat damage rather
    -- than its power's.
    AssignCombatDamage CombatDamageAmount.CombatDamageAmount
  | -- | CR 510.1b-c: this creature assigns its combat damage where the
    -- option says instead, at its controller's choice or regardless.
    AssignCombatDamageAs CombatDamageObligation.CombatDamageObligation CombatDamageOption.CombatDamageOption
  | -- | CR 701.15b: this creature is goaded by this player, baked at resolution
    -- (CR 608.2h), or by the controller of this effect's source when Nothing.
    -- Card data writes Nothing; Parun.EffectLintSpec fences the baked seat.
    Goaded (Maybe PlayerId.PlayerId)
  | -- | CR 702.184c / 702.179d: while this object's controller controls it, that
    -- player has the grant (Tapestry Warden, Gomif, Fast Racer). Self-only, like
    -- DestructionR: a fact about the controller, not a set of affected permanents.
    GrantsController ControllerGrant.ControllerGrant
  | -- | CR 613.11: this creature counts toward each named keyword that taps it
    -- (CR 702.122a, 702.171a, 702.184a), on a permanent matching that keyword's
    -- filter, as the TapCount says.
    TapsCounting (Map.Map TapKeyword.TapKeyword (Filter.Filter Keyword.Keyword)) TapCount.TapCount
  | -- | Alchemy's "intensifies by N" (Static Discharge): add N to the object's
    -- intensity, which no CR rule names.
    Intensify Quantity.Quantity
  | -- | Planeswalkerificate's "its toughness becomes its loyalty", in no CR rule
    -- (docs/decisions/what-a-toughness-that-is-loyalty-does.md).
    LoyaltyIsToughness
  | -- | CR 120.6 / 704.5g: lethal damage to this creature is read as the
    -- LethalDamage says.
    LethalDamage LethalDamage.LethalDamage
  | -- | CR 607.2e: this permanent notes the mana value of each card put into
    -- exile (Bell Borca, Spectral Sergeant), read by
    -- Parun.Engine.Event.Record.noteCards.
    NotesExiled
  deriving (Eq, Ord, Show)
