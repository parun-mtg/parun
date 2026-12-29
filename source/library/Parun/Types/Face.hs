{-# LANGUAGE Safe #-}

-- | CR 709.1 / 712.6 / 716.2: one set of printed characteristics. A card has
-- one or more of these; which of them are live is Parun.Engine.Card's
-- question.
--
-- Parametric in `card` so Parun.Types.Card can close the loop at itself without
-- an hs-boot cycle. The fields that carry card-shaped payloads name a whole
-- card, not a face, because CR 707.8a's double-faced tokens carry two faces of
-- their own.
module Parun.Types.Face where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationProhibition as ActivationProhibition
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AttachRestriction as AttachRestriction
import qualified Parun.Types.AttackCost as AttackCost
import qualified Parun.Types.AttackRequirement as AttackRequirement
import qualified Parun.Types.BlockCost as BlockCost
import qualified Parun.Types.BlockPermission as BlockPermission
import qualified Parun.Types.BlockRequirement as BlockRequirement
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.CastingRestriction as CastingRestriction
import qualified Parun.Types.CharacteristicColors as CharacteristicColors
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CounterLimit as CounterLimit
import qualified Parun.Types.CounterRestriction as CounterRestriction
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.DeckLimit as DeckLimit
import qualified Parun.Types.DeckRule as DeckRule
import qualified Parun.Types.Defense as Defense
import qualified Parun.Types.DraftAbility as DraftAbility
import qualified Parun.Types.DungeonRoom as DungeonRoom
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRestriction as EntryRestriction
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HandAction as HandAction
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCostRestriction as KeywordCostRestriction
import qualified Parun.Types.LentKeyword as LentKeyword
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.ObjectRestriction as ObjectRestriction
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSlot as PlayerSlot
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Power as Power
import qualified Parun.Types.PregameExile as PregameExile
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.RulePermission as RulePermission
import qualified Parun.Types.SpecialAction as SpecialAction
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TargetRestriction as TargetRestriction
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.UntapRestriction as UntapRestriction
import qualified Parun.Types.Vanguard as Vanguard

data Face card = MkFace
  { name :: CardName.CardName,
    -- | The face's Oracle text as MTGJSON gives it, for reference; nothing in
    -- the engine reads it.
    oracleText :: Maybe Text.Text,
    -- | Nothing, not a zero cost: CR 202.1, a land has no mana cost at all.
    manaCost :: Maybe ManaCost.ManaCost,
    typeLine :: TypeLine.TypeLine,
    -- | Only creatures have these.
    power :: Maybe Power.Power,
    toughness :: Maybe Toughness.Toughness,
    -- | CR 306.5 / 306.5a: Nothing for every card that is not a planeswalker;
    -- the CardSpec lint family holds that biconditional in both directions,
    -- but for the two back faces that print none (Garruk, the Veil-Cursed).
    --
    -- Read through Parun.Engine.Projection, never directly: loyalty is copiable
    -- (CR 707.2), and CR 306.5b's intrinsic enters-with replacement needs the
    -- loyalty of the permanent as it would exist on the battlefield (CR
    -- 614.12).
    loyalty :: Maybe Loyalty.Loyalty,
    -- | CR 210.1 / 310.4a: the number in the card's lower right corner. Nothing
    -- for every card that is not a battle, which the CardSpec lint family
    -- holds in both directions.
    --
    -- Read through Parun.Engine.Projection, never directly (see
    -- Parun.Types.Defense): CR 310.4b's intrinsic enters-with replacement needs
    -- the defense of the permanent as it would exist on the battlefield (CR
    -- 614.12).
    defense :: Maybe Defense.Defense,
    -- | Alchemy's printed "Starting intensity N" (Static Discharge), which no CR
    -- rule names. Read through Parun.Engine.Projection's PC.intensity, never
    -- directly, since an intensify effect adds to it.
    startingIntensity :: Maybe Natural.Natural,
    -- | CR 313.6 \/ 313.7: the two numbers in a vanguard card's lower corners.
    -- Nothing for every card that is not a vanguard, which the CardSpec lint
    -- family holds in both directions.
    --
    -- Read straight off the face: CR 313.2 keeps a vanguard card in the command
    -- zone, where nothing in the pool copies it.
    vanguard :: Maybe Vanguard.Vanguard,
    -- | CR 903.3a: whether this card prints "this card can be your commander".
    -- False for every card that does not print it.
    --
    -- A printed flag rather than a static ability, because CR 113.6n functions
    -- it before the game begins, where there is no object for a continuous
    -- effect to touch. Not a Parun.Types.Keyword: CR 903.3a names none.
    canBeYourCommander :: Bool,
    -- | CR 103.1c: whether this card prints "you are the starting player".
    -- False for every card that does not print it. A printed flag for
    -- canBeYourCommander's reason, read off the face of a card in its owner's
    -- command zone (CR 315.3).
    claimsStartingPlayer :: Bool,
    -- | CR 315.5a: how many cards this card's additional opening hand holds,
    -- where it prints "draw an additional hand", or Nothing. A printed field
    -- for claimsStartingPlayer's reason; its reader is
    -- Parun.Engine.Mulligan.additionalHandSizes.
    additionalHand :: Maybe Natural.Natural,
    -- | CR 103.5 / 315.5a: the starting hand size this card gives its owner,
    -- where it prints "your starting hand size is", or Nothing. A printed field
    -- for claimsStartingPlayer's reason; its reader is
    -- Parun.Engine.Mulligan.startingHandSize.
    startingHandSize :: Maybe Natural.Natural,
    -- | CR 407.3: whether this card prints "Remove this card from your deck
    -- before playing if you're not playing for ante". A printed flag for
    -- claimsStartingPlayer's reason: its reader (Parun.Engine.Ante.barred) runs
    -- on a card outside the game, where no object exists.
    anteOnly :: Bool,
    -- | CR 207.5: whether this card instructs a player to circle two of its
    -- colours as they create their deck. A printed flag for anteOnly's reason:
    -- its reader (Parun.Legality) checks a deck before any game.
    circlesTwo :: Bool,
    -- | CR 100.2a: how many cards of this name a deck may hold, where the card
    -- prints "A deck can have ...", or Nothing. A printed field for anteOnly's
    -- reason: its reader (Parun.Legality) checks a deck before any game.
    deckLimit :: Maybe DeckLimit.DeckLimit,
    -- | CR 903.5e / 315.5a: the deck-construction rules this card changes for
    -- the deck it is the commander or a conspiracy of. A printed field for
    -- anteOnly's reason: its reader (Parun.Legality) checks a deck before any
    -- game.
    deckRules :: Set.Set DeckRule.DeckRule,
    -- | CR 607.2n: the exile this card allows before its owner shuffles to
    -- start the game, where it prints one. A printed field for anteOnly's
    -- reason: its reader (Parun.Legality) checks a deck before any game.
    pregameExile :: Maybe PregameExile.PregameExile,
    -- | CR 905.2: the abilities this card has as it is drafted, in printed
    -- order. A printed field for anteOnly's reason: its reader
    -- (Parun.Play.Draft) runs before any game.
    draftAbilities :: [DraftAbility.DraftAbility],
    -- | CR 113.6b: each name N for which, while this card is in a
    -- graveyard, effects from spells named N count it as a card named N
    -- (Diligent Farmhand). Seeded into
    -- Parun.Types.ProjectedCharacteristics.countsAsNamedFor, which a layer-6
    -- wipe empties (Yixlid Jailer), and read by Filter.HasName.
    countsAsNamedFor :: Set.Set CardName.CardName,
    -- | CR 702, counted: a card can print the same keyword twice (Apex
    -- Devastator's "Cascade, cascade, cascade, cascade"), and each instance
    -- triggers separately (CR 702.85c). An absent keyword is an absent key,
    -- never zero.
    --
    -- The closed half must read this through
    -- Parun.Engine.Projection.keywordsOf, never directly, since layer 6 grants
    -- and removes abilities, in a graveyard and a hand too.
    -- Parun.Engine.Cast.castFacings reads rule 702.37a's morph and rule
    -- 702.168a's disguise printed, less a layer-6 wipe.
    keywords :: Map.Map Keyword.Keyword Natural.Natural,
    -- | CR 204.1/204.2: the colour indicator printed left of the type line. An
    -- object is each colour it denotes, IN ADDITION to the colours of its mana
    -- cost (CR 202.2/202.2e). Empty for a card whose colours come from its cost
    -- alone. Also where a TOKEN's colour lives, since CR 111.3 makes the creating
    -- effect's stated characteristics stand in for printed ones and a token has no
    -- mana cost. Read through Parun.Engine.Projection.colorsOf, never directly.
    colorIndicator :: Set.Set Color.Color,
    -- | CR 604.3 / 208.2a: this face's characteristic-defining P/T ability,
    -- what a printed star (Quantity.Star) in its power/toughness box stands
    -- for. The projection seeds it unevaluated so a copy acquires the ability
    -- (CR 707.2a) and layer 7a recomputes it every time. Read through
    -- Parun.Engine.Projection, never directly.
    --
    -- One slot per box for CR 709.4c: a combined view
    -- (Parun.Engine.Card.merge2) can hold one half's ability in one slot and
    -- the other half's in the other. A printed face writes its one quantity
    -- into both (Parun.Codec.Face), where a box that prints no star is
    -- unaffected.
    characteristicPT :: Maybe CharacteristicPT.CharacteristicPT,
    -- | CR 604.3 / 105.2: what this face's colour-defining ability says it is
    -- (Transguild Courier's "is all colors", The Prismatic Piper's "is the
    -- chosen color"), overriding its mana cost and colour indicator, or Nothing.
    -- Read through Parun.Engine.Projection.colorsOf, never directly, except by
    -- CR 903.4's printed colour identity (Parun.Engine.Commander.colorIdentity).
    characteristicColors :: Maybe CharacteristicColors.CharacteristicColors,
    -- | CR 604.1/604.2: this face's static continuous abilities (Humility), which
    -- the projection gathers live.
    staticAbilities :: [StaticAbility.StaticAbility (GrantedAbility.GrantedAbility card)],
    -- | This face's spell payload as data: what casting it does when it
    -- resolves, as one or more modes (CR 700.2). A non-modal card is a single mode
    -- with ChooseExactly 1 (forced, unprompted); a land or vanilla creature is a
    -- single EMPTY mode. Parun.Types.Card ties Modal's `card` knot at `Modal Card`.
    spell :: Modal.Modal card (GrantedAbility.GrantedAbility card),
    -- | CR 602: this face's printed activated abilities. The closed half reads
    -- these through Parun.Engine.Projection.abilitiesOf, never directly: layer 6
    -- (Humility) removes abilities.
    activatedAbilities :: [ActivatedAbility.ActivatedAbility card (GrantedAbility.GrantedAbility card)],
    -- | CR 614: this face's replacement effects, active in the zone CR 113.6
    -- leaves each functioning in: the battlefield unless the row states
    -- otherwise (PrintedReplacement.functionsFrom). A battlefield row is read
    -- through Parun.Engine.Projection.replacementsOf (never directly) so
    -- layer 6 LoseAllAbilities strips it, and so its "as long as" clause (CR
    -- 611.3a) is asked against the board of the moment
    -- (Parun.Engine.Projection.boardAsEntering inside an entry loop). A row
    -- functioning from another zone is read off this list directly.
    replacementEffects :: [PrintedReplacement.PrintedReplacement card (GrantedAbility.GrantedAbility card) (Effect.Effect card (GrantedAbility.GrantedAbility card))],
    -- | CR 603: this face's triggered abilities, read through
    -- Parun.Engine.Projection.triggeredAbilitiesOf.
    triggeredAbilities :: [TriggeredAbility.TriggeredAbility card (GrantedAbility.GrantedAbility card)],
    -- | CR 603.7: this face's delayed triggered abilities, keyed by the name an
    -- Effect.ArmDelayedTrigger in this face's own text arms. An arm inside a
    -- quoted ability carries its payload instead
    -- (Parun.Types.ArmDelayedTrigger's `ability`), since the object using a
    -- quotation is not the card that printed it.
    --
    -- Read through the projection's copiable values (PC.delayedAbilities), so a
    -- copy arms the text it copied (CR 707.2), but never stripped by layer 6: a
    -- delayed ability is not on the source object (CR 603.7, 603.2d).
    delayedAbilities :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility card (GrantedAbility.GrantedAbility card)),
    -- | CR 702.1d: the keywords this face has only through the triggered
    -- abilities of them it was given (Parun.Types.LentKeyword), which the
    -- projection mints. Never printed: The Book of Vile Darkness writes them
    -- into Vecna's text (Parun.Engine.Resolve.Arms.Objects.withLentTriggers).
    lentKeywords :: [LentKeyword.LentKeyword],
    -- | CR 309.4: this face's rooms, topmost first: the room graph of a dungeon
    -- card, and empty for every card that is not a dungeon, which the
    -- CardSpec lint family holds in both directions.
    --
    -- Order is meaningful: CR 309.4a starts the venture marker on the topmost
    -- room and CR 309.6 ends the dungeon on the bottommost
    -- (Parun.Types.RoomIndex).
    rooms :: Seq.Seq (DungeonRoom.DungeonRoom card),
    -- | CR 309.2a \/ 701.49d: the quality a venture must indicate before this
    -- dungeon card may be brought into the game (Undercity). Nothing for a
    -- dungeon printing no such line, which any venture may enter, and for
    -- every card that is not a dungeon.
    --
    -- Read off the printed card: CR 309.2 keeps a dungeon card outside the
    -- game, which is not a zone (CR 400.11), so there is no object for a CR
    -- 604.2 static to be an ability of.
    --
    -- The quality and not a flag, because a dungeon may name a quality it does
    -- not itself carry.
    dungeonEntryQuality :: Maybe Subtype.Subtype,
    -- | CR 601.3: this face's printed casting permissions, zone or condition
    -- exceptions to normal timing (Panglacial Wurm). Seeds
    -- Parun.Types.ProjectedCharacteristics.castingPermissions, which a
    -- layer-6 grant adds to; Parun.Engine.Cast reads the projection.
    --
    -- Not the whole list: a keyword's permission (CR 702.34a's flashback) is
    -- minted by Parun.Engine.Keyword.castingPermissionsOf, and a reader that
    -- wants every permission a card has must join the two as Parun.Engine.Cast
    -- does.
    castingPermissions :: [CastingPermission.CastingPermission],
    -- | CR 601.3: this face's PRINTED casting restrictions, ALL of which must
    -- hold for a cast to be legal, where one of castingPermissions above
    -- suffices. Rally the Troops is `[DuringPhase (Combat DeclareAttackers),
    -- AttackedThisStep]`.
    --
    -- Read off the card less a layer-6 wipe reaching the spell (CR 113.6e,
    -- Parun.Engine.Projection.View.wipedFace). Each restricts only this card: a
    -- prohibition aimed at a PLAYER (Rule of Law, Silence) is a continuous
    -- effect on the CR 613.11 axis.
    castingRestrictions :: [CastingRestriction.CastingRestriction],
    -- | CR 702.5a: this face's `enchant` abilities, restricting what an Aura
    -- spell can target and what an Aura can enchant. The CardSpec lint family
    -- holds that exactly the Auras have one.
    --
    -- TargetSlots, not Filters, because CR 702.5d's enchant-player Auras need
    -- the Pool axis. A LIST, because every instance applies (CR 702.5c),
    -- through Parun.Engine.Card.foldEnchant.
    --
    -- PRINTED: an effect can GRANT an enchant ability
    -- (Modification.GainEnchant; CR 702.103b's bestow, a SPELL included), so
    -- everything but Parun.Engine.Card.enchantSlotMap folds the PROJECTED list.
    enchant :: [TargetSlot.TargetSlot],
    -- | CR 113.6g: a can't-be-countered ability functions on the stack (Rending
    -- Volley). Seeds the copiable ProjectedCharacteristics.counterability,
    -- which Event.counterOne reads.
    --
    -- The self-referential clause only. A static ability about other objects
    -- being uncounterable (Spider-Punk) rides playerAbilities below; see
    -- Parun.Types.Counterability.
    counterability :: Counterability.Counterability,
    -- | CR 113.6g: a can't-be-copied ability functions on the stack (Choreographed
    -- Sparks). Seeds ProjectedCharacteristics.copyability, as counterability
    -- above does.
    copyability :: Copyability.Copyability,
    -- | CR 118.8 / 118.9 / 601.2f: what its text says about its own cost to cast.
    castingCosts :: CastingCosts.CastingCosts,
    -- | CR 700.2h: the additional cost printed before a mode's effect, keyed by
    -- that mode's index into 'spell' (CR 702.172a's spree, CR 702.183a's
    -- tiered). Absent for a mode that lists none.
    --
    -- On the face and not on Parun.Types.Mode, because CR 700.2h scopes itself
    -- to modal spells. Paid at CR 601.2f-h, a mode chosen twice charged twice
    -- (CR 700.2d; Parun.Engine.Cast.modeCostTotal).
    --
    -- Keys outside 'spell''s mode range are rejected by Parun.Codec.Face.
    modeCosts :: Map.Map ModeIndex.ModeIndex (Cost.Cost Keyword.Keyword),
    -- | CR 700.2e: who chooses 'spell''s modes, relative to its controller:
    -- @You@ but for Fatal Lore's "an opponent chooses one". Bound under
    -- Parun.Engine.Binding.modeChooser, which its "that player" reads.
    --
    -- On the face because no ability prints it (MTGJSON's AtomicCards,
    -- 2026-10-23, "chooses one" after a chooser other than "you").
    modeChooser :: PlayerRelation.PlayerRelation,
    -- | CR 101.1: the ceilings this face's own words put on the value of X its
    -- controller announces at CR 601.2b -- Soul Immolation's "X can't be
    -- greater than the greatest toughness among creatures you control".
    --
    -- A LIST because every such sentence binds (CR 101.2):
    -- Parun.Engine.Card.merge2 concatenates a split card's halves (CR 702.102b,
    -- 709.4c), and Parun.Engine.Cost.maximumX makes the one bound.
    --
    -- ON THE FACE rather than on Parun.Types.CostComponent, since the ceiling
    -- binds ONE announced value (CR 107.3a), which may sit in the mana cost, in
    -- an additional cost, or in both.
    --
    -- Read ONCE, at the announcement, so a creature that leaves in response
    -- does not shrink an X already announced. A SPELL's X alone: an ACTIVATED
    -- ability's is Parun.Types.ActivatedAbility.maximumX.
    maximumX :: [Quantity.Quantity],
    -- | CR 101.1: the floor this face's own words put on that X -- Mind Grind's
    -- "X can't be 0". 0 for a face that states none. A SPELL's X alone, as
    -- above; an ability's, or one alternative cost's, rides that cost
    -- (Parun.Types.CostComponent's VariableAtLeast).
    minimumX :: Natural.Natural,
    -- | CR 107.3c: the value of X this face's own text defines (Spoils of War),
    -- so its caster announces none (CR 107.3a), or Nothing for an X the
    -- caster chooses. Read once at CR 601.2b's position and stamped as the
    -- announced X, which is what "as you cast" fixes.
    -- Parun.Types.ActivatedAbility.definedX less its card choice: Scryfall
    -- `o:/^X is / (t:instant or t:sorcery)`, 2026-12-19, finds Spoils of War
    -- alone. Also the unprinted X of a computed additional cost (Tectonic
    -- Split's "sacrifice half the lands you control, rounded up").
    definedX :: Maybe Quantity.Quantity,
    -- | CR 601.2b: the player the caster chooses as the spell is announced,
    -- before its X, bound under the slot for `definedX` to read: Spoils of
    -- War's "an opponent's graveyard", not a target. Nothing for every other
    -- face.
    --
    -- Unprinted: a spell whose targets or effects read the chosen player;
    -- Parun.CardSpec's "no dangling or unused slots" refuses the slot there.
    chosenPlayer :: Maybe PlayerSlot.PlayerSlot,
    -- | CR 604.1/604.2 / 611.1: this face's printed PLAYER and RULES-modifying
    -- static abilities (Rule of Law, Thalia, Sapphire Medallion, Reliquary Tower).
    -- The sibling of staticAbilities on the axis CR 613.10/613.11 put OUTSIDE the
    -- layer system, so these are read by Parun.Engine.PlayerEffect and rewritten
    -- by no layer -- carried on Parun.Types.ProjectedCharacteristics all the same,
    -- for the reason blockRequirements below gives.
    playerAbilities :: [PlayerStaticAbility.PlayerStaticAbility],
    -- | CR 604.1/604.2 / 509.1c: this face's printed blocking requirements
    -- (Lure). See Parun.Types.BlockRequirement for why neither
    -- staticAbilities nor playerAbilities can hold one. Rewritten by no
    -- layer: CR 613.11 applies these after the layer system.
    --
    -- Carried through the projection all the same, as
    -- Parun.Types.RuleAbilities: CR 707.2 names rules text among the copiable
    -- values, so a copy answers with the copied face's list and a merged
    -- permanent with every component's (CR 702.140e). Read through
    -- Parun.Engine.Projection.ruleAbilitiesOf rather than off a face.
    blockRequirements :: [BlockRequirement.BlockRequirement],
    -- | CR 604.1/604.2 / 509.1a: this face's printed blocking permissions,
    -- "this creature can block an additional creature each combat" (Foriysian
    -- Brigade); rewritten by no layer (CR 613.11). Not an arm of
    -- combatRestrictions below, because these add where a restriction binds:
    -- see Parun.Types.BlockPermission.
    blockPermissions :: [BlockPermission.BlockPermission],
    -- | CR 604.1/604.2 / 508.1d: this face's printed ATTACKING REQUIREMENTS --
    -- "creatures enchanted player controls attack each combat if able" (Curse of
    -- the Nightly Hunt). The twin of blockRequirements on the other side of the
    -- combat phase; read by Parun.Engine.AttackRequirement, rewritten by no
    -- layer, for that field's CR 613.11 reason.
    attackRequirements :: [AttackRequirement.AttackRequirement],
    -- | CR 604.1/604.2 / 508.1c / 509.1b: this face's printed COMBAT RESTRICTIONS
    -- -- "enchanted creature can't attack or block" (Pacifism); read by
    -- Parun.Engine.CombatRestriction, rewritten by no layer, for
    -- blockRequirements' CR 613.11 reason. ONE list for both of Pacifism's halves,
    -- where the requirements take two fields: Parun.Types.CombatRestriction argues
    -- why the axis that split those is absent here.
    combatRestrictions :: [CombatRestriction.CombatRestriction],
    -- | CR 604.1/604.2 / 101.2: this face's printed object prohibitions, "can't
    -- be sacrificed" (Garland, Royal Kidnapper, CR 701.21a), "it can't be
    -- turned face up" (Unable to Scream, CR 708); rewritten by no layer (CR
    -- 613.11). Read wherever its action is reached from, where a combat
    -- restriction is read only by the declarations CR 508.1 and CR 509.1
    -- describe.
    objectRestrictions :: [ObjectRestriction.ObjectRestriction],
    -- | CR 604.1/604.2 / 502.3 / 101.2: this face's printed untap prohibitions
    -- (Tsabo's Web), and the untaps its controller may decline (Amber
    -- Prison); rewritten by no layer (CR 613.11). Read only at CR 502.3's
    -- turn-based action.
    --
    -- The static prohibition only. The one-shots, "doesn't untap during its
    -- controller's next untap step" and CR 701.43a's exert, ride the victim as
    -- Object.doesNotUntapFor and Object.exertedBy.
    untapRestrictions :: [UntapRestriction.UntapRestriction],
    -- | CR 604.1/604.2 / 702.122d / 702.196b / 101.2: this face's printed
    -- keyword cost prohibitions, "can't ... crew Vehicles" (Revoke
    -- Privileges), "can't be beamed up" (Marooned); rewritten by no layer (CR
    -- 613.11). Not an arm of combatRestrictions above: CR 702.122d forbids
    -- paying a cost, not a combat declaration.
    keywordCostRestrictions :: [KeywordCostRestriction.KeywordCostRestriction],
    -- | CR 604.1/604.2 / 115 / 101.2: this face's printed TARGETING
    -- PROHIBITIONS that are not keywords -- "creatures can't be the targets of
    -- spells" (Dense Foliage); read by Parun.Engine.TargetRestriction, rewritten
    -- by no layer, for blockRequirements' CR 613.11 reason.
    targetRestrictions :: [TargetRestriction.TargetRestriction Affected.Affected],
    -- | CR 604.1/604.2 / 702.3b / 302.6 / 514.2: this face's printed RULE
    -- PERMISSIONS -- "can attack as though it didn't have defender", "you may
    -- activate abilities of creatures you control as though those creatures
    -- had haste", "damage isn't removed from this creature during cleanup
    -- steps"; read by
    -- Parun.Engine.RulePermission, rewritten by no layer, for
    -- blockRequirements' CR 613.11 reason.
    rulePermissions :: [RulePermission.RulePermission],
    -- | CR 604.1/604.2 / 303.4 / 301.5 / 101.2: this face's printed attachment
    -- prohibitions, "can't be enchanted by other Auras" (Consecrate Land),
    -- "can't be equipped" (Goblin Brawler); rewritten by no layer (CR
    -- 613.11). Read wherever CR 701.3a's attach is judged.
    attachRestrictions :: [AttachRestriction.AttachRestriction],
    -- | CR 604.1/604.2 / 400.4a / 101.2: this face's printed entry
    -- prohibitions, "creature cards in graveyards and libraries can't enter
    -- the battlefield" (Grafdigger's Cage); rewritten by no layer (CR
    -- 613.11).
    entryRestrictions :: [EntryRestriction.EntryRestriction],
    -- | CR 604.1\/604.2 \/ 122.6 \/ 101.2: this face's printed counter
    -- prohibitions, "counters can't be put on ..." (Solemnity), "stun
    -- counters can't be removed from ..." (Fear of Sleep Paralysis);
    -- rewritten by no layer (CR 613.11).
    --
    -- "Players can't get counters" reaches a disjoint kind domain, so it is a
    -- playerAbilities row carrying PlayerEffect.CantGetCounters.
    counterRestrictions :: [CounterRestriction.CounterRestriction],
    -- | CR 604.1\/604.2 \/ 602.5 \/ 101.2: this face's printed activation
    -- prohibitions, "its activated abilities can't be activated" (Arrest);
    -- rewritten by no layer (CR 613.11). Read at the two windows an activated
    -- ability is offered through (CR 117.1b, 605.3a).
    --
    -- Sen Triplets' "your opponents can't ... activate abilities" is scoped to
    -- a player, so it is a playerAbilities row carrying
    -- PlayerEffect.CantActivateAbilities.
    activationProhibitions :: [ActivationProhibition.ActivationProhibition],
    -- | CR 604.1/604.2 / 508.1c / 508.1h: this face's printed costs to attack
    -- (Ghostly Prison); rewritten by no layer (CR 613.11). Not an arm of
    -- combatRestrictions above: a creature under one of these can attack, so
    -- it must stay on CR 508.1a's candidate list.
    attackCosts :: [AttackCost.AttackCost],
    -- | CR 604.1/604.2 / 509.1b / 509.1d: this face's printed costs to block
    -- (Hipparion); rewritten by no layer (CR 613.11). Separate from
    -- attackCosts because a sentence can tax one action without the other;
    -- Oppressive Rays fills both.
    blockCosts :: [BlockCost.BlockCost],
    -- | CR 122.4: this face's printed COUNTER LIMITS -- "can't have more than
    -- seven dream counters on it" (Rasputin Dreamweaver); read by
    -- Parun.Engine.CounterLimit, rewritten by no layer.
    counterLimits :: [CounterLimit.CounterLimit],
    -- | CR 103.5b: this face's "any time you could mulligan" actions, in
    -- printed order, each one a Parun.Types.HandAction (Serum Powder). Read
    -- directly from the card: the ability functions in the hand (CR 113.6).
    --
    -- Unprinted: an effect taking abilities away from cards in a hand, which
    -- this printed read would miss. Parun.CardSpec's "CR 113.6 no card writes
    -- an ability removal reaching a hand" keeps it out of card data.
    --
    -- A list of actions and not one action's effects: two are two separate
    -- offers a player picks between (Parun.Types.HandActionIndex).
    mulliganActions :: [HandAction.HandAction card],
    -- | CR 103.6 / 103.6a / 103.6b: this face's opening-hand actions, shaped
    -- and read as mulliganActions above are -- Leyline of Sanctity, Chancellor
    -- of the Forge. Not a reuse: CR 103.5b's window sits AT a declaration, and
    -- this one opens once the whole mulligan process is complete.
    --
    -- This window reveals each card at most once (CR 103.6b,
    -- Parun.Types.HandWindowCap), proved on a card granting one of each by
    -- MulliganSpec's "CR 103.6: a card revealed first may still begin the game
    -- on the battlefield".
    openingHandActions :: [HandAction.HandAction card],
    -- | A vanguard's "you begin the game with" or a conspiracy's "before
    -- drawing your opening hand", taken from the command zone (CR 902.7,
    -- 315.5a) beside the starting life totals (CR 103.4), by
    -- Parun.Engine.Setup.takeGameStartActions: Elvish Champion Avatar's
    -- token. Taken without being offered, since the card says "you begin",
    -- not "you may".
    --
    -- Not implemented: such an action on a card that is neither a vanguard nor
    -- a conspiracy, which takeGameStartActions does not look for (Buried Ogre,
    -- printed and not in the pool, #9918), or one carrying a HandAction
    -- condition, which it does not read. Parun.EffectLintSpec's "only a
    -- vanguard or a conspiracy acts as the game begins, unconditionally" keeps
    -- both out of card data.
    gameStartActions :: [HandAction.HandAction card],
    -- | CR 116.2: the special actions this face's printed text grants, such as
    -- CR 116.2e's "you may discard this card any time you could cast an
    -- instant" (Circling Vultures). Every row is read through
    -- Parun.Engine.Projection.specialActionsOf: the copiable snapshot, since
    -- a permanent that is a copy grants what it copied (CR 707.2a), and
    -- nothing once a layer-6 wipe has removed the object's abilities (CR
    -- 613.1f). CR 116.2e's functions in the hand (CR 113.6), CR 307.5's on a
    -- face-up plane (CR 311.4).
    specialActions :: [SpecialAction.SpecialAction (Effect.Effect card (GrantedAbility.GrantedAbility card))]
  }
  deriving (Eq, Ord, Show)

-- | What a face that says nothing about its spell means: one mode with no
-- effects and no targets, chosen. Every land and vanilla creature has exactly
-- this, which is why Parun.Codec.Face makes it the default rather than a required
-- key.
--
-- Its selection must agree with Parun.Codec.Modal.defaultSelection, or the
-- "selection" key would be written out for every vanilla card in the corpus.
defaultSpell :: Modal.Modal card (GrantedAbility.GrantedAbility card)
defaultSpell =
  Modal.MkModal
    (Seq.singleton (Mode.MkMode Seq.empty Map.empty))
    (ModeSelection.ChooseExactly 1)
    ModeMemory.NoMemory
    Seq.empty

-- | The keywords a face prints, with the multiplicity dropped. What a
-- membership question wants -- "does this card print flash" -- where the count
-- matters only to a rule that says each instance acts separately (CR 702.85c).
keywordSet :: Face card -> Set.Set Keyword.Keyword
keywordSet = Map.keysSet . keywords

-- | The lists of CR 613.11 rules a printed face declares.
ruleAbilities :: Face card -> RuleAbilities.RuleAbilities
ruleAbilities face =
  RuleAbilities.MkRuleAbilities
    { RuleAbilities.activationProhibitions = activationProhibitions face,
      RuleAbilities.attachRestrictions = attachRestrictions face,
      RuleAbilities.attackCosts = attackCosts face,
      RuleAbilities.rulePermissions = rulePermissions face,
      RuleAbilities.attackRequirements = attackRequirements face,
      RuleAbilities.blockCosts = blockCosts face,
      RuleAbilities.blockPermissions = blockPermissions face,
      RuleAbilities.blockRequirements = blockRequirements face,
      RuleAbilities.combatRestrictions = combatRestrictions face,
      RuleAbilities.counterRestrictions = counterRestrictions face,
      RuleAbilities.keywordCostRestrictions = keywordCostRestrictions face,
      RuleAbilities.entryRestrictions = entryRestrictions face,
      RuleAbilities.objectRestrictions = objectRestrictions face,
      RuleAbilities.targetRestrictions = targetRestrictions face,
      RuleAbilities.untapRestrictions = untapRestrictions face,
      RuleAbilities.counterLimits = counterLimits face
    }

-- | 'ruleAbilities''s inverse: the face with those lists replaced by these.
-- Matched positionally, so a new family fails to compile here.
withRuleAbilities :: RuleAbilities.RuleAbilities -> Face card -> Face card
withRuleAbilities (RuleAbilities.MkRuleAbilities prohibitions attach attacking permissions attacks blocking extra blocks combat counters keywordCosts entries objects targets untaps limits) face =
  face
    { activationProhibitions = prohibitions,
      attachRestrictions = attach,
      attackCosts = attacking,
      rulePermissions = permissions,
      attackRequirements = attacks,
      blockCosts = blocking,
      blockPermissions = extra,
      blockRequirements = blocks,
      combatRestrictions = combat,
      counterRestrictions = counters,
      keywordCostRestrictions = keywordCosts,
      entryRestrictions = entries,
      objectRestrictions = objects,
      targetRestrictions = targets,
      untapRestrictions = untaps,
      counterLimits = limits
    }
