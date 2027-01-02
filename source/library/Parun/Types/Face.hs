{-# LANGUAGE Safe #-}

-- | CR 709.1 / 712.6 / 716.2: one set of printed characteristics. A card has
-- one or more of these; which of them are live is Parun.Engine.Card's question.
--
-- Card-shaped payloads name a whole card, not a face, because CR 707.8a's
-- double-faced tokens carry two faces of their own.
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
import qualified Parun.Types.CommanderLife as CommanderLife
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CounterLimit as CounterLimit
import qualified Parun.Types.CounterRestriction as CounterRestriction
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.DeckLimit as DeckLimit
import qualified Parun.Types.DeckOptions as DeckOptions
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
import qualified Parun.Types.ModeListing as ModeListing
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
import qualified Parun.Types.StartingHandSize as StartingHandSize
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
    -- | CR 207.1: the face's Oracle text as MTGJSON gives it, which the engine reads for its words alone.
    oracleText :: Maybe Text.Text,
    -- | Nothing, not a zero cost, for a card printing none, as most lands do (CR 202.1b).
    manaCost :: Maybe ManaCost.ManaCost,
    typeLine :: TypeLine.TypeLine,
    -- | CR 208.1: Nothing where the card prints no power and toughness.
    power :: Maybe Power.Power,
    toughness :: Maybe Toughness.Toughness,
    -- | CR 306.5 / 306.5a: Nothing on a card that is not a planeswalker.
    --
    -- Read through Parun.Engine.Projection, never directly: loyalty is copiable
    -- (CR 707.2), and CR 306.5b reads it as it would exist on the battlefield
    -- (CR 614.12).
    loyalty :: Maybe Loyalty.Loyalty,
    -- | CR 210.1 / 310.4a: the number in the card's lower right corner; Nothing but on a battle.
    --
    -- Read through Parun.Engine.Projection, never directly: CR 310.4b reads it
    -- as it would exist on the battlefield (CR 614.12).
    defense :: Maybe Defense.Defense,
    -- | Alchemy's printed "Starting intensity N", which no CR rule names.
    --
    -- Read through Parun.Engine.Projection's PC.intensity, never directly: an
    -- intensify effect adds to it.
    startingIntensity :: Maybe Natural.Natural,
    -- | CR 313.6 / 313.7: the two numbers in a vanguard card's lower corners; Nothing elsewhere.
    vanguard :: Maybe Vanguard.Vanguard,
    -- | CR 903.3a: whether this card prints "this card can be your commander".
    canBeYourCommander :: Bool,
    -- | CR 103.4: what it does to your starting life total as your commander (CommanderLife).
    commanderLife :: Maybe CommanderLife.CommanderLife,
    -- | CR 103.1c: whether this card prints "you are the starting player".
    claimsStartingPlayer :: Bool,
    -- | CR 101.1 / 903.6: whether each player's commanders start face down and secret (Command From the Shadows).
    hidesCommanders :: Bool,
    -- | CR 315.5a: how many cards the "additional hand" this card has its owner draw holds.
    additionalHand :: Maybe Natural.Natural,
    -- | CR 103.5 / 315.5a: the starting hand size this card gives its owner.
    startingHandSize :: Maybe StartingHandSize.StartingHandSize,
    -- | CR 407.3: whether this card is removed from its deck when not playing for ante.
    anteOnly :: Bool,
    -- | CR 207.5: how many colours its player circles on it as they create their deck.
    circles :: Natural.Natural,
    -- | The options its player chooses among as they build their deck (Parun.Engine.DeckOption).
    deckOptions :: Maybe (DeckOptions.DeckOptions card),
    -- | CR 100.2a: how many cards of this name a deck may hold, where the card says.
    deckLimit :: Maybe DeckLimit.DeckLimit,
    -- | CR 113.6n: whether this card prints "This card is banned."
    banned :: Bool,
    -- | CR 903.5e / 315.5a: the deck-construction rules this commander or conspiracy changes.
    deckRules :: Set.Set DeckRule.DeckRule,
    -- | CR 607.2n: the exile this card allows before its owner shuffles to start the game.
    pregameExile :: Maybe PregameExile.PregameExile,
    -- | CR 905.2: the abilities this card has as it is drafted, in printed order.
    draftAbilities :: [DraftAbility.DraftAbility],
    -- | CR 113.6b: names whose spells' effects count this card, in a graveyard, as also so named.
    --
    -- Read off the projection, since a layer-6 wipe empties it.
    countsAsNamedFor :: Set.Set CardName.CardName,
    -- | CR 113.3d: how many creatures it is to what counts creatures (Five Kids in a Trenchcoat); Nothing is one.
    --
    -- Read off the projection, as countsAsNamedFor is.
    countsAsCreatures :: Maybe Natural.Natural,
    -- | CR 702: each keyword with its number of instances, which trigger separately (CR 702.85c).
    --
    -- An absent keyword is an absent key, never zero. The closed half must read
    -- this through Parun.Engine.Projection.keywordsOf, never directly: layer 6
    -- grants and removes abilities, in a graveyard and a hand too.
    keywords :: Map.Map Keyword.Keyword Natural.Natural,
    -- | CR 204.1/204.2: the colour indicator, in addition to the mana cost's colours (CR 202.2e).
    --
    -- Also where a token's colour lives (CR 111.3). Read through
    -- Parun.Engine.Projection.colorsOf, never directly.
    colorIndicator :: Set.Set Color.Color,
    -- | CR 604.3 / 208.2a: what a printed star (Quantity.Star) in each P/T box stands for.
    --
    -- Read through Parun.Engine.Projection, never directly: it is seeded
    -- unevaluated, so that a copy acquires the ability (CR 707.2a) and layer 7a
    -- recomputes it every time. One slot per box, since a combined view can
    -- hold each half's ability in its own (CR 709.4c).
    characteristicPT :: Maybe CharacteristicPT.CharacteristicPT,
    -- | CR 604.3 / 105.2: what this face's colour-defining ability says it is, overriding the rest.
    --
    -- Read through Parun.Engine.Projection.colorsOf, never directly, except by
    -- CR 903.4's printed colour identity.
    characteristicColors :: Maybe CharacteristicColors.CharacteristicColors,
    -- | CR 604.1/604.2: this face's static continuous abilities, gathered live by the projection.
    staticAbilities :: [StaticAbility.StaticAbility (GrantedAbility.GrantedAbility card)],
    -- | What casting this face does when it resolves, as one or more modes (CR 700.2).
    --
    -- A non-modal card is a single mode with ChooseExactly 1, and a land or
    -- vanilla creature a single empty mode.
    spell :: Modal.Modal card (GrantedAbility.GrantedAbility card),
    -- | CR 602: this face's printed activated abilities.
    --
    -- Read through Parun.Engine.Projection.abilitiesOf, never directly: layer 6
    -- removes abilities.
    activatedAbilities :: [ActivatedAbility.ActivatedAbility card (GrantedAbility.GrantedAbility card)],
    -- | CR 614: this face's replacement effects, each active in the zone CR 113.6 leaves it.
    --
    -- A battlefield row is read through Parun.Engine.Projection.replacementsOf,
    -- never directly, so that layer 6 strips it and its "as long as" clause
    -- (CR 611.3a) is asked against the board of the moment. A row functioning
    -- from another zone (PrintedReplacement.functionsFrom) is read off this
    -- list.
    replacementEffects :: [PrintedReplacement.PrintedReplacement card (GrantedAbility.GrantedAbility card) (Effect.Effect card (GrantedAbility.GrantedAbility card))],
    -- | CR 603: triggered abilities, read through Parun.Engine.Projection.triggeredAbilitiesOf.
    triggeredAbilities :: [TriggeredAbility.TriggeredAbility card (GrantedAbility.GrantedAbility card)],
    -- | CR 603.7: delayed triggered abilities, by the name an Effect.ArmDelayedTrigger here arms.
    --
    -- Read through the projection's copiable values (PC.delayedAbilities), so a
    -- copy arms the text it copied (CR 707.2), but never stripped by layer 6: a
    -- delayed ability is not on the source object (CR 603.7, 603.2d).
    delayedAbilities :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility card (GrantedAbility.GrantedAbility card)),
    -- | CR 702.1d: the keywords it has only through their triggered abilities. Never printed.
    lentKeywords :: [LentKeyword.LentKeyword],
    -- | CR 309.4: a dungeon card's rooms, topmost first, the order CR 309.4a and CR 309.6 read.
    rooms :: Seq.Seq (DungeonRoom.DungeonRoom card),
    -- | CR 309.2a / 701.49d: the quality a venture must indicate to bring this dungeon in, if any.
    dungeonEntryQuality :: Maybe Subtype.Subtype,
    -- | CR 601.3: this face's printed casting permissions.
    --
    -- Read off the projection, which a layer-6 grant adds to. Not the whole
    -- list: a keyword's permission (CR 702.34a) is minted by
    -- Parun.Engine.Keyword.castingPermissionsOf, and a reader that wants every
    -- one must join the two.
    castingPermissions :: [CastingPermission.CastingPermission],
    -- | CR 601.3: printed casting restrictions, all of which must hold for a cast to be legal.
    --
    -- Read less a layer-6 wipe reaching the spell (CR 113.6e,
    -- Parun.Engine.Projection.View.wipedFace).
    castingRestrictions :: [CastingRestriction.CastingRestriction],
    -- | CR 702.5a: this face's `enchant` abilities, every one of which applies (CR 702.5c).
    --
    -- TargetSlots, not Filters, because CR 702.5d's enchant-player Auras need
    -- the Pool axis. An effect can grant one too, so everything but
    -- Parun.Engine.Card.enchantSlotMap folds the projected list.
    enchant :: [TargetSlot.TargetSlot],
    -- | CR 113.6g: the face's own can't-be-countered clause; one about others is playerAbilities'.
    counterability :: Counterability.Counterability,
    -- | CR 113.6g: the face's own can't-be-copied clause.
    copyability :: Copyability.Copyability,
    -- | CR 118.8 / 118.9 / 601.2f: what its text says about its own cost to cast.
    castingCosts :: CastingCosts.CastingCosts,
    -- | CR 700.2h: the additional cost printed before a mode, by that mode's index into 'spell'.
    --
    -- A mode chosen twice is charged twice (CR 700.2d). Keys outside 'spell''s
    -- mode range are rejected by Parun.Codec.Face.
    modeCosts :: Map.Map ModeIndex.ModeIndex (Cost.Cost Keyword.Keyword),
    -- | CR 700.2e: who chooses 'spell''s modes, relative to its controller.
    modeChooser :: PlayerRelation.PlayerRelation,
    -- | CR 101.1: the printed ceilings on the announced X, every one of them binding (CR 101.2).
    --
    -- Read once, at the announcement (CR 601.2b). A spell's X alone: an
    -- activated ability's is Parun.Types.ActivatedAbility.maximumX.
    maximumX :: [Quantity.Quantity],
    -- | CR 101.1: the printed floor on that X, 0 for a face that states none. A spell's X alone.
    minimumX :: Natural.Natural,
    -- | CR 107.3c: the value of X this face's own text defines, so its caster announces none.
    --
    -- Read once at CR 601.2b's position and stamped as the announced X. Also
    -- the unprinted X of a computed additional cost ("sacrifice half the lands
    -- you control, rounded up").
    definedX :: Maybe Quantity.Quantity,
    -- | CR 601.2b: the player the caster chooses before its X, bound for `definedX`; not a target.
    --
    -- Unprinted: a spell whose targets or effects read the chosen player;
    -- Parun.CardSpec's "no dangling or unused slots" refuses the slot there.
    chosenPlayer :: Maybe PlayerSlot.PlayerSlot,
    -- | CR 604.1/604.2 / 611.1: printed player- and rules-modifying static abilities.
    --
    -- Outside the layer system (CR 613.10, CR 613.11), so rewritten by no
    -- layer, but carried on Parun.Types.ProjectedCharacteristics all the same.
    playerAbilities :: [PlayerStaticAbility.PlayerStaticAbility],
    -- | CR 509.1c: this face's printed blocking requirements.
    --
    -- The static abilities (CR 604.1, 604.2) 'ruleAbilities' gathers are
    -- rewritten by no layer (CR 613.11) but are copiable (CR 707.2), and a
    -- merged permanent has every component's (CR 702.140e): read them through
    -- Parun.Engine.Projection.ruleAbilitiesOf, never off a face.
    blockRequirements :: [BlockRequirement.BlockRequirement],
    -- | CR 509.1a: this face's printed blocking permissions, "can block an additional creature".
    blockPermissions :: [BlockPermission.BlockPermission],
    -- | CR 508.1d: this face's printed attacking requirements.
    attackRequirements :: [AttackRequirement.AttackRequirement],
    -- | CR 508.1c / 509.1b: this face's printed combat restrictions.
    combatRestrictions :: [CombatRestriction.CombatRestriction],
    -- | CR 101.2: printed object prohibitions, "can't be sacrificed", "can't be turned face up".
    objectRestrictions :: [ObjectRestriction.ObjectRestriction],
    -- | CR 502.3 / 101.2: printed untap prohibitions, and the untaps its controller may decline.
    --
    -- The static prohibition only: the one-shots and CR 701.43a's exert ride
    -- the victim, as Object.doesNotUntapFor and Object.exertedBy.
    untapRestrictions :: [UntapRestriction.UntapRestriction],
    -- | CR 702.122d / 702.196b / 101.2: printed prohibitions on paying a keyword's cost.
    keywordCostRestrictions :: [KeywordCostRestriction.KeywordCostRestriction],
    -- | CR 115 / 101.2: printed targeting prohibitions that are not keywords.
    targetRestrictions :: [TargetRestriction.TargetRestriction Affected.Affected],
    -- | CR 702.3b / 302.6 / 514.2: printed rule permissions, "as though it didn't have defender".
    rulePermissions :: [RulePermission.RulePermission],
    -- | CR 303.4 / 301.5 / 101.2: this face's printed attachment prohibitions.
    attachRestrictions :: [AttachRestriction.AttachRestriction],
    -- | CR 400.4a / 101.2: this face's printed entry prohibitions.
    entryRestrictions :: [EntryRestriction.EntryRestriction],
    -- | CR 122.6 / 101.2: this face's printed counter prohibitions.
    --
    -- "Players can't get counters" is a playerAbilities row carrying
    -- PlayerEffect.CantGetCounters.
    counterRestrictions :: [CounterRestriction.CounterRestriction],
    -- | CR 602.5 / 101.2: this face's printed activation prohibitions.
    --
    -- One scoped to a player is a playerAbilities row carrying
    -- PlayerEffect.CantActivateAbilities.
    activationProhibitions :: [ActivationProhibition.ActivationProhibition],
    -- | CR 508.1c / 508.1h: costs to attack; the creature stays on CR 508.1a's candidate list.
    attackCosts :: [AttackCost.AttackCost],
    -- | CR 509.1b / 509.1d: this face's printed costs to block.
    blockCosts :: [BlockCost.BlockCost],
    -- | CR 122.4: this face's printed counter limits.
    counterLimits :: [CounterLimit.CounterLimit],
    -- | CR 103.5b: "any time you could mulligan" actions, each its own offer, read off the card.
    --
    -- Unprinted: an effect taking abilities away from cards in a hand, which
    -- this printed read would miss. Parun.CardSpec's "CR 113.6 no card writes
    -- an ability removal reaching a hand" keeps it out of card data.
    mulliganActions :: [HandAction.HandAction card],
    -- | CR 103.6 / 103.6a: opening-hand actions, taken once the whole mulligan process is complete.
    --
    -- This window reveals each card at most once (CR 103.6b;
    -- Parun.MulliganSpec's "a card revealed first may still begin").
    openingHandActions :: [HandAction.HandAction card],
    -- | CR 902.7 / 315.5a / 103.3: a vanguard's, conspiracy's or commander's are taken unasked, a deck card's offered.
    --
    -- The offer is Parun.Engine.Mulligan.deckActions' (Buried Ogre, Rift); a
    -- commander's states "if this creature is your commander" as its condition.
    --
    -- Unprinted: a HandAction condition on a vanguard's or conspiracy's, which
    -- takeGameStartActions does not read, or a deck card's that leaves it in
    -- the deck. Parun.EffectLintSpec's "only a vanguard, a conspiracy or a
    -- commander acts as the game begins without leaving the deck" keeps both
    -- out of card data.
    gameStartActions :: [HandAction.HandAction card],
    -- | CR 116.2: the special actions this face's printed text grants.
    --
    -- Read through Parun.Engine.Projection.specialActionsOf: a permanent that
    -- is a copy grants what it copied (CR 707.2a), and one a layer-6 wipe
    -- reached grants nothing (CR 613.1f).
    specialActions :: [SpecialAction.SpecialAction (Effect.Effect card (GrantedAbility.GrantedAbility card))]
  }
  deriving (Eq, Ord, Show)

-- | What a face that says nothing about its spell means: one mode with no
-- effects and no targets, chosen.
--
-- Its selection must agree with Parun.Codec.Modal.defaultSelection, or the
-- "selection" key would be written out for every vanilla card.
defaultSpell :: Modal.Modal card (GrantedAbility.GrantedAbility card)
defaultSpell =
  Modal.MkModal
    (Seq.singleton (Mode.MkMode Seq.empty Map.empty))
    (ModeSelection.ChooseExactly 1)
    ModeMemory.NoMemory
    ModeListing.Bulleted
    Seq.empty

-- | The keywords a face prints, for a membership question. The count matters to
-- a rule that says each instance acts separately (CR 702.85c).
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
