{-# LANGUAGE Safe #-}

module Parun.Types.Filter where

import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityTrait as AbilityTrait
import qualified Parun.Types.ActedOn as ActedOn
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlockStatus as BlockStatus
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSide as CardSide
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChoiceReading as ChoiceReading
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ControlMargin as ControlMargin
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterLinked as CounterLinked
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DealtDamageTo as DealtDamageTo
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.ExileMark as ExileMark
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Expansion as Expansion
import qualified Parun.Types.FilterPerspective as FilterPerspective
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HoldsBound as HoldsBound
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.KeywordCostPart as KeywordCostPart
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LetterPlace as LetterPlace
import qualified Parun.Types.LibraryDeparture as LibraryDeparture
import qualified Parun.Types.Lookback as Lookback
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.NameChooser as NameChooser
import qualified Parun.Types.NamePlace as NamePlace
import qualified Parun.Types.NoteList as NoteList
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.ParityOperand as ParityOperand
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PrintedFact as PrintedFact
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.ProducedType as ProducedType
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourceLink as SourceLink
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.Zone as Zone

-- | A first-order predicate over one candidate, an object or (CR 115.1) a
-- player, evaluated by one generic matcher (Parun.Engine.Filter.matches) that
-- never learns which effect produced it. `And []` is the trivial predicate.
-- "It" below is the candidate.
data Filter keyword
  = HasCardType CardType.CardType -- CR 205 / 300: the object's card types include this one.
  | HasSupertype Supertype.Supertype -- CR 205.4: the object's supertypes include this one.
  | HasColor Color.Color -- CR 105.2: the object's colours include this one.
  | -- | CR 105.2 / 205.3i / 205.3m / 709.4a: it shares this trait with the anchored object.
    --
    -- Unprinted: a pair the Context carries no anchored values for (Owner,
    -- Controller or Sector at Bound, anything but CreatureType at a Bound
    -- narrowed to the candidate's controller, anything at one narrowed to its
    -- owner, Owner, Sector or a card type, land type or mana value at
    -- Evaluated, Controller at Source, Attacked at any but Source, Owner or
    -- Sector at AnyObject, EachMember at any AnyObject pool but BoundAt,
    -- MostCommon or CommonToEach at any but Permanents, LatestMember at any but
    -- SpellsCastThisTurn, anything but Controller at Host), which answers False
    -- and Parun.FilterPositionLintSpec keeps out of card data.
    Shares Trait.Trait (Anchor.Anchor (Filter keyword))
  | HasSubtype Subtype.Subtype -- CR 205.3: the object's subtypes include this one.
  | -- | CR 305.6: a basic land type of its makes mana of a colour of the object bound at this slot.
    ProducesColorOf SlotName.SlotName
  | -- | CR 106.7: the candidate could produce mana of this type.
    CouldProduceTypeOf ProducedType.ProducedType
  | -- | CR 201.2: one of its names is this one, never a chosen one (CR 709.4a, CR 113.6b).
    HasName CardName.CardName
  | -- | CR 206.3: one of its names was originally printed in this expansion.
    HasNameOriginallyPrintedIn Expansion.Expansion
  | -- | CR 201.1: one of its names contains this text at this place, in either case.
    NameContains NamePlace.NamePlace Text.Text
  | -- | CR 201.1: in one of its names, two capitalized words begin with one letter.
    NameAlliterates
  | -- | CR 607.2d: one of its names has a letter the source chose at this place.
    NameHasChosenLetter LetterPlace.LetterPlace
  | -- | CR 201.1: one of its names begins with one of these letters (NameWords.initial).
    NameBeginsWithAny Text.Text
  | -- | CR 207.1: its rules text, reminder text aside, has this whole word, in either case.
    TextHasWord Text.Text
  | -- | CR 702.1: it has this keyword as written, so `HasKeyword (Toxic 2)` is not toxic 1.
    --
    -- Read through the CR 613 projection, in every zone (Parun.FilterSpec).
    HasKeyword keyword
  | -- | CR 702.1: it has some keyword ability of this family, whatever its payload.
    HasKeywordFamily KeywordFamily.KeywordFamily
  | -- | CR 207.2c / 702: it has this keyword ability or ability word, by its letters in lower case (RulesText.everyNamed).
    HasNamedAbility Text.Text
  | -- | CR 702.5a: it has an enchant ability written "Enchant [card type]" and
    -- nothing more
    -- (docs/decisions/an-aura-with-enchant-creature-names-no-qualifier.md).
    HasEnchant CardType.CardType
  | -- | CR 702.16a: it has protection from this colour.
    HasProtectionFrom Color.Color
  | -- | CR 208.1 / 202.3: its measure relates thus to the operand.
    Measures Measures.Measures
  | -- | CR 202.3 / 208.1: its measure has this parity.
    MeasureParity Measure.Measure ParityOperand.ParityOperand
  | -- | CR 107.4 / 202.1: some mana symbol appears more than once in its mana cost.
    ManaCostRepeatsSymbol
  | -- | CR 107.3 / 107.4g: this symbol is in its mana cost or an activation cost (CR 602.2b).
    ManaCostHasSymbol ManaSymbolKind.ManaSymbolKind
  | -- | This digit is written in its mana cost, text box, power or toughness (Baron Von Count).
    HasNumeral Natural.Natural
  | -- | CR 202.1: its mana cost is this, in any symbol order; False where it has none (CR 202.1b).
    HasManaCost ManaCost.ManaCost
  | -- | CR 108.3 / 108.4: its holder relates thus to the perspective; False where it has none.
    HeldBy Holder.Holder ControllerRelation.ControllerRelation
  | -- | CR 109.4: its controller is also this holder of it.
    ControllerIs Holder.Holder
  | -- | CR 102.1 / 508.5: its controller holds this role; False where no player does.
    ControlledByRole PlayerRole.PlayerRole
  | -- | CR 603.2 / 115.1: its holder is the player bound at this slot; False where not one is.
    HeldByBound Holder.Holder SlotName.SlotName
  | -- | The atom above with its player resolved. Runtime-only, never authored (Parun.CardSpec).
    HeldByPlayer Holder.Holder PlayerId.PlayerId
  | -- | Its holder is the player the effect is currently being applied to, not CR 109.5's "you".
    --
    -- Vacuously False outside a per-recipient effect's quantity, a per-member
    -- quantity of a fold over players, where it is that member, and a damage
    -- pattern's whatSource, where it is the player dealt the damage or
    -- controlling the permanent dealt it.
    HeldByRecipient Holder.Holder
  | -- | CR 108.3 / 108.4: its holder is a player the nest admits; False where it has none.
    HeldByMatching Holder.Holder (Filter keyword)
  | -- | It is the evaluation's source object; @Not IsSource@ is a printed "another".
    IsSource
  | -- | CR 400.7 / 201.5: it is what the source was before the move this turn that made it.
    BecameSource
  | -- | It is this object. Runtime-only, never authored (Parun.FilterPositionLintSpec).
    IsObject ObjectId.ObjectId
  | -- | CR 115.1: it is a stack object with the source among its targets.
    TargetsSource
  | -- | CR 115.1 / 601.2c: it targets exactly one thing, whose own view this Filter matches.
    TargetsOnlyOne (Filter keyword)
  | -- | CR 115.9b: it is a stack object targeting at least one thing this Filter matches.
    TargetsMatching (Filter keyword)
  | -- | CR 115.1 / 608.2h: it is a target of a stack object this Filter matches, as last known.
    TargetedBy (Filter keyword)
  | -- | CR 115.1 / 115.10a: a player relating thus to the perspective is among its targets.
    TargetsPlayer PlayerRelation.PlayerRelation
  | -- | CR 701.8a: it would destroy a permanent this matches if it resolved now, no choice made.
    --
    -- Answered only in a clause's if (Parun.FilterPositionLintSpec).
    WouldDestroy (Filter keyword)
  | -- | CR 115.10a: it is among the objects or players bound in this slot; False where none are.
    IsBound SlotName.SlotName
  | -- | CR 115.1 / 601.2c: it is a target of the spell or ability whose cost is being paid.
    --
    -- In a damage recipient's qualifier, a target of the damage's source as it
    -- dealt it.
    IsTarget
  | -- | CR 601.2b: the number bound at this slot is one or more, whatever the candidate.
    AmountBound SlotName.SlotName
  | -- | CR 115.1 / 707.10e: the slot's spell or ability could have it as its every target.
    CouldBeTargetedBy SlotName.SlotName
  | -- | CR 110.2: its controller relates thus to the slot's player, or its object's controller.
    --
    -- Under Hop.Host, to that of the permanent the object is attached to
    -- (CR 303.4b).
    --
    -- Where the slot names no object, Itself is vacuously true, alone among
    -- these atoms: CR 601.2c's offer is made before either target is chosen, so
    -- Parun.Engine.Target.legalSetsGiven widens and selectionLegal's joint
    -- check narrows. Host is vacuously false, no joint check standing behind an
    -- attach destination.
    --
    -- Parun.FilterPositionLintSpec's "no card asks ControllerRelatesToBound"
    -- keeps each to the positions that fill it.
    ControllerRelatesToBound PlayerRelation.PlayerRelation Hop.Hop SlotName.SlotName
  | -- | CR 201.4: it has a name this chooser chose for the source this resolution (CR 608.2c).
    HasChosenName NameChooser.NameChooser
  | -- | CR 905.2b: its name, colour or creature type is on this list of the perspective's notes.
    Noted NoteList.NoteList
  | -- | CR 105.2 / 607.2d: it has the colour the source chose, or one Shares reads off the anchor.
    HasChosenColor (Maybe (Anchor.Anchor (Filter keyword)))
  | -- | CR 205.3: it has a subtype the source chose, as the reading says; False where none is.
    HasChosenSubtype ChoiceReading.ChoiceReading
  | -- | CR 205.2a: it has the card type the source chose at this ordinal; False where none is.
    HasChosenCardType ChoiceOrdinal.ChoiceOrdinal
  | -- | CR 607.2d: its printing has the watermark, set or artist the source chose (ObjectChoices.printed); False where none is.
    HasChosenPrinted PrintedQuality.PrintedQuality
  | -- | CR 607.2a / 607.2b: it is a card in exile in one of the source's linked piles.
    IsExiledWithSource ExiledPile.ExiledPile
  | -- | CR 607.2a: it is the last card exiled with the source, as baked onto a mana unit.
    IsLastExiledWithSource
  | -- | CR 607.2d: it is an object the source last chose (ObjectChoices.objects).
    IsChosenObject
  | -- | CR 702.16k / 607.2d: it is the chosen player's, by OfSpecificPlayer's three readings.
    --
    -- Baked to it as a grant applies or is stored; vacuously False unbaked.
    OfChosenPlayer
  | -- | CR 702.16a / 123.6: a name of its starts with a letter a name sticker on the carrier does.
    NameStartsLikeCarrierSticker
  | -- | CR 702.16i / 702.16k: a player relating thus controls it, owns it unheld, or aims from it.
    OfRelatedPlayer PlayerRelation.PlayerRelation
  | -- | CR 702.16k: it is this player's, by the atom above's three readings. Runtime-only.
    OfSpecificPlayer PlayerId.PlayerId
  | -- | CR 702.16k / 608.2h: it is the slot's player's, by OfSpecificPlayer's three readings.
    --
    -- Baked to it as a resolution stores it; vacuously False unbaked.
    OfBoundPlayer SlotName.SlotName
  | -- | CR 115.1: it is a player who relates thus to the perspective, or whom the source names.
    IsPlayer ControllerRelation.ControllerRelation
  | -- | CR 102.1 / 115.1: it is a player holding this role.
    IsPlayerInRole PlayerRole.PlayerRole
  | -- | It is the player controlling the slot's object; baked like Controls.
    IsControllerOfBound SlotName.SlotName
  | -- | CR 110.2: it is a player controlling matching permanents by the margin (CR 109.5).
    --
    -- Answered by rewriting at Parun.Engine.Count.bakePerspective, and
    -- vacuously False where no player filter is baked.
    Controls ControlMargin.ControlMargin (Filter keyword)
  | -- | CR 400.1: its own such zone holds matching cards by the margin; baked like Controls.
    CardsInZone Zone.Zone ControlMargin.ControlMargin (Filter keyword)
  | -- | CR 119.1: its life total compares by the margin; baked like Controls.
    HasLife ControlMargin.ControlMargin
  | -- | CR 122.1: its count of counters of this kind compares by the margin; baked like Controls.
    HasPlayerCounters PlayerCounterKind.PlayerCounterKind ControlMargin.ControlMargin
  | -- | CR 109.5: it matches the filter with this perspective's player as "you"; False for none.
    FromPerspective FilterPerspective.FilterPerspective (Filter keyword)
  | -- | CR 108.3 / 108.4: it holds this many of the slot's admitted objects; baked like Controls.
    HoldsBoundAtLeast (HoldsBound.HoldsBound (Filter keyword))
  | -- | CR 106.12: it tapped a permanent the nest admits for mana this turn; baked like Controls.
    TappedForManaThisTurn (Filter keyword)
  | -- | CR 508.6: a creature the nest admits is attacking this player; baked like Controls.
    IsAttackedBy (Filter keyword)
  | -- | CR 508.1k: it is an attacking creature, with Just attacking alone (CR 506.5, CR 506.6).
    IsAttacking (Maybe AloneAmong.AloneAmong)
  | -- | CR 508.1b: it is attacking a player the relation names, never a planeswalker of theirs.
    --
    -- Present tense, so CR 506.4's removal from combat makes it False, except
    -- of an EventShape.AttackerDeclared member, seen as it was declared
    -- (CR 608.2i).
    IsAttackingPlayer ControllerRelation.ControllerRelation
  | -- | CR 508.1b: it is attacking a planeswalker whose controller relates thus (CR 109.5).
    --
    -- (data/scenarios/planeswalker-combat/cr-508-1b-whole-card-soul-snare-reaches-a-creature-attacking-a-planeswalker-you-control.json)
    IsAttackingPlaneswalker PlayerRelation.PlayerRelation
  | -- | CR 508.1b: it is attacking a battle whose such holder relates thus (CR 109.5, CR 310.9d).
    --
    -- (data/scenarios/battle/cr-310-9d-whole-card-synthetic-bulwark-snare-reaches-a-creature-attacking-a-battle.json)
    IsAttackingBattle Holder.Holder PlayerRelation.PlayerRelation
  | -- | CR 508.3b: it was declared attacked this combat phase, with a slot by its player.
    --
    -- A creature put onto the battlefield attacking (CR 508.4) never makes it
    -- True, and CR 506.4's removal never makes it False.
    DeclaredAttackedThisCombat (Maybe SlotName.SlotName)
  | -- | CR 509.1g: it is a blocking creature, or with Just, blocking an attacker the nest admits.
    IsBlocking (Maybe (Filter keyword))
  | -- | CR 509.1h: it is an attacking creature with this status.
    --
    -- "Unblocked" is not @Not@ "blocked": before blockers are declared an
    -- attacker has neither.
    HasBlockStatus BlockStatus.BlockStatus
  | -- | CR 508.1a: it was declared an attacker this combat phase, removed since or not (CR 506.4a).
    --
    -- IsAttacking is still False until CR 508.1j's payment is made (CR 508.1k).
    DeclaredAttackerThisCombat
  | -- | CR 509.1a: it was declared a blocker this combat phase, removed since or not.
    --
    -- IsBlocking is still False while CR 509.1f's costs are being paid
    -- (CR 509.1g).
    DeclaredBlockerThisCombat
  | -- | CR 506.7: it "had to attack" this combat phase.
    --
    -- (data/scenarios/firkraag-cunning-instigator-rewards-a-creature-required-to-attack-a-player-it-cannot-attack.json)
    HadToAttackThisCombat
  | -- | CR 701.15b: the candidate is goaded, by any player.
    IsGoaded
  | -- | CR 608.2i: it attacked, enlisted, blocked or was blocked earlier this turn, as declared.
    --
    -- An attack's announced kind is read off the declaration (CR 508.1b), so
    -- CR 506.4's removal leaves it standing; a block partner is asked as it was
    -- at the block (CR 509.3f).
    DeclaredThisTurn AttackWindow.AttackWindow (DeclaredRole.DeclaredRole PlayerRelation.PlayerRelation (Filter keyword))
  | -- | CR 508.1a: it was declared an attacker during its controller's most recent turn.
    AttackedInControllersLastTurn
  | -- | CR 508.1a-d: it could have been declared in one of this turn's declare attackers steps.
    CouldAttackThisTurn
  | -- | CR 400.7: this very object left a library this way this turn (CR 121.1, 701.17a, 701.25a).
    --
    -- (data/scenarios/cost/cr-701-17a-a-card-milled-to-pay-a-cost-was-milled-this-turn.json,
    -- data/scenarios/jandors-ring-reads-only-this-turns-draws.json,
    -- data/scenarios/eye-of-duskmantle-casts-no-card-surveilled-on-an-earlier-turn.json)
    LeftLibraryThisTurn LibraryDeparture.LibraryDeparture
  | -- | CR 702.122d / 702.196b: an effect says it can't pay this part of a keyword's cost.
    --
    -- Minted only by the keywords' cost builders, never by a card
    -- (Parun.FilterPositionLintSpec's "no card asks CantPayKeywordCost").
    -- Vacuously False where no caller supplies the set.
    CantPayKeywordCost KeywordCostPart.KeywordCostPart
  | -- | CR 702.122c / 702.110b: the actor crewed or exploited the other end earlier this turn.
    ActedOnThisTurn ActedOn.ActedOn
  | -- | CR 702.51c: it convoked the source this turn, or the spell the source was (CR 400.7d).
    ConvokedSourceThisTurn
  | -- | CR 602.2b / 601.2h: it was tapped this turn to pay for the source's ability, or keyword's.
    --
    -- With a slot, for the object it holds, a spell among them.
    TappedToPaySourceThisTurn (Maybe KeywordFamily.KeywordFamily) (Maybe SlotName.SlotName)
  | -- | CR 120.1 / 608.2i: it was dealt damage this turn, read off the log.
    --
    -- Object.damage would miss a wither or infect source (CR 120.3d). Just a
    -- kind admits only that damage, Just a filter only damage from a source it
    -- matched as it dealt it, True only damage with a CR 120.10 excess, and the
    -- count is how many distinct sources dealt it at least. AsThisObject is the
    -- whole game for a player.
    --
    -- Unprinted: a ThisCombat window, which the codec refuses.
    DealtDamageThisTurn (Maybe DamageKind.DamageKind) (Maybe (Filter keyword)) Bool Natural.Natural Lookback.Lookback
  | -- | CR 119.3 / 608.2i: this player lost life earlier this turn.
    LostLifeThisTurn
  | -- | CR 700.10: it was the source of an ability activated this turn.
    ActivatedThisTurn
  | -- | CR 603.2 / 400.7: as the object it is now, it performed this action earlier this turn.
    ActedThisTurn PermanentAction.PermanentAction
  | -- | CR 120.1 / 608.2i: it, or the source, dealt damage to this party this turn, or ever as is.
    DealtDamageTo DealtDamageTo.DealtDamageTo
  | -- | CR 400.7 / 608.2i: it entered this zone, from one of these, in this window, as this object.
    --
    -- Read off the log's zone changes, so phasing in (CR 702.26d) and turning
    -- face up (CR 708.8) never count.
    EnteredThisTurn EnteredZone.EnteredZone
  | -- | CR 122 / 400.7: counters of this kind, or any for Nothing, moved this way on it this turn.
    CountersMovedThisTurn CounterMotion.CounterMotion (Maybe (CounterKind.CounterKind keyword))
  | -- | CR 302.6: its controller has controlled it since their most recent turn began.
    ControlledSinceTurnBegan
  | -- | CR 303.4b / 701.3a: it is attached to something the nest admits; False for a player host.
    --
    -- The nest is asked against the outer context, so @AttachedTo (HeldBy
    -- Controller You)@ is "attached to something you control".
    AttachedTo (Filter keyword)
  | -- | CR 400.7 / 608.2h: the nest admits what it was before the move this turn that made it.
    BeforeMove (Filter keyword)
  | -- | CR 303.4b / 301.5a: something the nest admits is attached to it on the battlefield.
    --
    -- A player candidate is baked like Controls, and vacuously False unbaked.
    HasAttached (Filter keyword)
  | -- | CR 701.3a / 301.5a: it is attached to the anchor, or at Bound its player (CR 303.4b).
    --
    -- Vacuously False where nothing fills the anchor, but for Bound's
    -- unanswered slot (Parun.Engine.Filter.attachedAnchored).
    IsAttachedTo (Anchor.Anchor (Filter keyword))
  | -- | CR 613.4c: it is the object the surrounding quantity is evaluated against.
    IsEvaluated
  | -- | CR 303.4b: it is what the source is attached to; False for a player host or none.
    --
    -- Parun.FilterPositionLintSpec's "no card asks IsHostOfSource" keeps a card
    -- to the positions that fill the field.
    IsHostOfSource
  | -- | It is linked to the source thus.
    LinkedToSource SourceLink.SourceLink
  | -- | CR 607.1 / 400.7: an effect of the source moved counters this way on it, as this object.
    CounterLinkedToSource (CounterLinked.CounterLinked keyword)
  | -- | CR 702.16p / 613.7e: it was attached to the source's host as the source's effect began.
    --
    -- Baked by Parun.Engine.Keyword.grantedBy; vacuously False anywhere else.
    AttachedNoLaterThanSource
  | -- | CR 701.3a: the subject of the surrounding attach could legally be attached to it.
    --
    -- Rejected outside an attach's destination by Parun.CardSpec
    -- (data/scenarios/aura/cr-303-4-701-3a-whole-cards-aura-graft-will-not-move-an-aura-onto-a-land-consecr.json).
    CanHostSubject
  | -- | CR 701.3a: it could legally be attached to what the surrounding instruction fixes.
    --
    -- Parun.CardSpec rejects it outside a search's filter.
    CanAttachToSubject
  | -- | CR 608.2d: the candidate could be put onto the battlefield under some player.
    CanEnterBattlefield
  | -- | CR 205.2a / 303.4b: the surrounding attach's subject is now attached to this card type.
    --
    -- The candidate's half is HasCardType, paired per type by the card.
    -- Vacuously False outside an attach, where Parun.FilterPositionLintSpec
    -- rejects it.
    HostOfSubjectHasCardType CardType.CardType
  | -- | CR 111.6: it is a token, which is no characteristic (CR 109.3).
    IsToken
  | -- | CR 108.2: it is a card, which a token, a copy and an ability are not (CR 108.2b, 707.10).
    IsCard
  | -- | CR 903.3: it is one of the cards its owner designated as a commander.
    IsCommander
  | -- | It is a silver-bordered or acorn card, as Parun.Types.Card.unCard says of the card itself.
    --
    -- (docs/decisions/which-cards-are-un-cards.md)
    IsUnCard
  | -- | CR 113.3b: it is an activated ability on the stack, meeting the criteria.
    IsActivatedAbility (ActivationCriteria.ActivationCriteria keyword)
  | -- | CR 113.1c: it is an ability on the stack, of either of CR 113.3's kinds.
    --
    -- As a hexproof quality (CR 702.11d) the candidate is the aiming object.
    IsAbility
  | -- | CR 114.5: it is an emblem.
    IsEmblem
  | -- | CR 113.7 / 113.7a: it is an ability on the stack whose source, as last known, matches.
    FromSource (Filter keyword)
  | -- | CR 110.5: it is tapped.
    IsTapped
  | -- | CR 110.5 / 708.4: it is a face-down permanent or spell, never a card exiled face down.
    IsFaceDown
  | -- | CR 708.12 / 712.1: the card representing it matches, read off that printed side of it.
    --
    -- A token has no card, and only CardSide.Original answers for it.
    --
    -- HasCardType would be vacuous: CR 708.2a leaves every face-down permanent
    -- a creature
    -- (data/scenarios/face-down/cr-708-12-a-manifested-land-card-is-not-a-creature-card-whatever-cr-708-2a-made.json).
    RepresentedByCard CardSide.CardSide (Filter keyword)
  | -- | CR 406.3: it is a card that was exiled face down, whoever may look at it (Parun.ExileSpec).
    IsExiledFaceDown
  | -- | CR 702.185b / 702.143c: it carries this exile mark.
    HasExileMark ExileMark.ExileMark
  | -- | CR 701.27h: it is a double-faced permanent with its back face up, represented by one card.
    --
    -- (data/scenarios/meld/cr-701-27h-a-melded-permanent-is-not-a-transformed-one-and-ignores-an-instruction-to-transform.json)
    -- That a merged permanent with a double-faced component is none (CR 731.2i)
    -- is unproven.
    Transformed
  | -- | CR 712.1: it is represented by a double-faced card or token.
    IsDoubleFaced
  | -- | "Combined creatures": several cards, or a card and a token, represent it (CR 701.42a, 731.2).
    IsCombined
  | -- | It is a card whose printing says this; False for anything with no printing, or face down.
    --
    -- (docs/decisions/what-has-no-printing-for-a-card-that-asks.md)
    Printed PrintedFact.PrintedFact
  | -- | CR 111.1: it is a card that could create a token the filter admits, or for Nothing any token, a copy too.
    --
    -- (docs/decisions/which-tokens-a-card-creates.md)
    CreatesToken (Maybe (Filter keyword))
  | -- | CR 701.54e: it is your Ring-bearer; the surrounding set spells the rule's other conjuncts.
    IsRingBearer
  | -- | CR 702.95b: it is paired.
    IsPaired
  | -- | CR 702.55b: it is on the battlefield and a card in exile haunts it, by any effect.
    IsHaunted
  | -- | CR 702.95b: it is paired with the anchored object; False where nothing fills the anchor.
    IsPairedWith (Anchor.Anchor (Filter keyword))
  | -- | CR 509.1g / 509.1h: it blocks or is blocked by the anchored object, on this side.
    IsBlockPartnerOf (Anchor.Anchor (Filter keyword)) BlockRole.BlockRole
  | -- | CR 702.22c: it is in an attacking band with the source.
    BandmateOfSource
  | -- | It has this designation.
    HasDesignation Designation.Designation
  | -- | It was put to this side of the source, which no rule defines (Object.sides).
    OnSideOfSource SeatSide.SeatSide
  | -- | CR 122.1: its count of counters of this kind relates thus to the operand.
    --
    -- Unprinted: an operand other than Literal, EnclosingAmount or Own; a
    -- Measure-taking one compares the count against that Measure, never another
    -- object's counters. Parun.FilterPositionLintSpec's "no card writes
    -- HasCounters against another object's measure" keeps it out of card data.
    HasCounters Comparison.Comparison Operand.Operand (CounterKind.CounterKind keyword)
  | -- | CR 122.1: it has one or more counters on it, of any kind.
    HasCountersOfAnyKind
  | -- | CR 123.6-123.9: it has a sticker of this kind on it.
    HasSticker StickerKind.StickerKind
  | -- | CR 123.4: it is stickered, any kind, now.
    Stickered
  | -- | CR 602.1: it has an activated ability of this kind (CR 605.1a) whose cost this reaches.
    --
    -- "With a mana ability" is HasAbility's, a triggered ability being one too
    -- (CR 605.1b).
    HasActivatedAbility (Maybe AbilityKind.AbilityKind) ProhibitedCost.ProhibitedCost
  | -- | CR 113.1a / 113.3: it has any ability at all, or for Just one with this trait.
    HasAbility (Maybe AbilityTrait.AbilityTrait)
  | -- | CR 400.1: it is an object in this zone, whosever the zone is.
    --
    -- "In your graveyard" adds a HeldBy Owner conjunct, exact except between an
    -- ownership change and the move that follows it in one resolution
    -- (CR 407.3).
    IsInZone Zone.Zone
  | -- | CR 601.2a: it was cast from this zone, or from any for Nothing.
    --
    -- Names no caster: "you cast it from" adds a HeldBy Caster conjunct
    -- (data/scenarios/twilight-diviner-copies-a-creature-an-opponent-cast-from-a-graveyard.json).
    WasCastFrom (Maybe Zone.Zone)
  | -- | CR 601.2h: mana carrying this production tag (CR 106.3) was among what paid its cost.
    TagWasSpent ProductionTag.ProductionTag
  | -- | CR 106.3 / 601.2h: mana the source produced was among what paid its cost.
    PaidWithManaFromSource
  | -- | CR 601.2b: a cost the designated keywords offer was declared for it.
    Paid (KeywordDesignator.KeywordDesignator keyword)
  | -- | CR 400.7: an ability of a designated keyword put it onto the battlefield, as this object.
    EnteredUsing (KeywordDesignator.KeywordDesignator keyword)
  | -- | CR 719.3c / 719.3d: it is a prototyped spell or permanent, or a copy of one.
    --
    -- Not Paid, which a copy never answers (CR 707.2).
    IsPrototyped
  | -- | CR 723.3c / 723.3d: it is a spell cast as a prepare spell, or a copy of one.
    IsPreparedSpell
  | -- | CR 700.2: it is a modal spell.
    IsModal
  | -- | CR 701.6a: it is a spell whose chosen modes, or any before CR 601.2b, could counter a spell.
    --
    -- (docs/decisions/which-spells-would-counter-a-spell.md)
    WouldCounterSpell
  | -- | CR 716.2a / 721.2a / 723.2a: it has this layout's inset-frame characteristics, used or not.
    HasInsetFrame Layout.Layout
  | And [Filter keyword]
  | Or [Filter keyword]
  | Not (Filter keyword)
  | -- | CR 612.2: the nest, stated without writing its words, so no text change reaches it.
    Unwritten (Filter keyword)
  deriving (Eq, Ord, Show)
