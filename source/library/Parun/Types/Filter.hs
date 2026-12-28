{-# LANGUAGE Safe #-}

module Parun.Types.Filter where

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
import qualified Parun.Types.LibraryDeparture as LibraryDeparture
import qualified Parun.Types.Lookback as Lookback
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.NameChooser as NameChooser
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.ParityOperand as ParityOperand
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.ProducedType as ProducedType
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.Zone as Zone

-- | A first-order predicate over one candidate -- an object, or (CR 115.1) a
-- player, since a target may be either -- expressed as data and evaluated by one
-- generic matcher (Parun.Engine.Filter.matches) that never learns which effect
-- produced it. Its atoms case on CHARACTERISTICS, and on a handful of things CR
-- 109.3 says are not characteristics but that the closed half owns just as
-- squarely: combat status, attachment, what a permanent is represented by, and
-- what happened earlier this turn.
--
-- Flat, not layered: the atoms and the And/Or/Not combinators are sibling arms of
-- one type, and `And []` is the trivial predicate.
--
-- PARAMETRIC in the keyword, and only to break a module cycle: HasKeyword below
-- names Parun.Types.Keyword, and that module already names this one.
data Filter keyword
  = HasCardType CardType.CardType -- CR 205 / 300: the object's card types include this one.
  | HasSupertype Supertype.Supertype -- CR 205.4: the object's supertypes include this one.
  | HasColor Color.Color -- CR 105.2: the object's colours include this one.
  | -- | The candidate shares this trait with the anchored object (CR 105.2 /
    -- 205.3i / 205.3m / 709.4a), as Parun.Engine.Filter.sharesAnchored reads each
    -- pair.
    --
    -- Unprinted: a pair the Context carries no anchored values for (Owner,
    -- Controller or Sector at Bound, anything but CreatureType at a Bound
    -- narrowed to the candidate's controller, anything at one narrowed to its
    -- owner, Owner, Sector or a card type, land type or mana value at Evaluated,
    -- Controller at Source, Attacked at any but Source, Owner or Sector at
    -- AnyObject, EachMember at any
    -- AnyObject pool but BoundAt, MostCommon or CommonToEach at any but
    -- Permanents,
    -- LatestMember at any but SpellsCastThisTurn,
    -- anything but Controller at Host), which answers False and
    -- Parun.FilterPositionLintSpec keeps out of card data.
    Shares Trait.Trait (Anchor.Anchor (Filter keyword))
  | HasSubtype Subtype.Subtype -- CR 205.3: the object's subtypes include this one.
  | -- | CR 305.6: one of the candidate's basic land types has an intrinsic mana
    -- ability adding a colour of the object bound at this slot, read off the
    -- land types rather than the abilities (Dakkon
    -- Blackblade Avatar's "can produce mana of one of the card's colors").
    ProducesColorOf SlotName.SlotName
  | -- | CR 106.7: the candidate could produce mana of this type.
    CouldProduceTypeOf ProducedType.ProducedType
  | -- | CR 201.2: the object's names include this LITERAL one. Membership, as CR
    -- 709.4a states the test -- a split card off the stack and a Room with both
    -- doors unlocked each show two names at once. The printed name, never a
    -- chosen one, which is HasChosenName below. A graveyard card counting as
    -- this name for its spells' effects matches too (CR 113.6b; Pardic Firecat).
    HasName CardName.CardName
  | -- | CR 206.3: one of the object's names is a name that rule says was
    -- originally printed in this expansion -- City in a Bottle's "with a name
    -- originally printed in the Arabian Nights expansion".
    --
    -- HasName's membership test against a set the RULE defines rather than a
    -- literal the card gives, so a reprint matches, a copy or a name change can
    -- change the answer, and an object showing several names matches on any one
    -- of them. Parun.Types.Expansion.catalog is the set; an expansion it does not
    -- name cannot reach this atom, Parun.Codec.Expansion.make refusing the code.
    HasNameOriginallyPrintedIn Expansion.Expansion
  | -- | CR 123.6a: the object's names together have at least this many words,
    -- a blank not being one (Angelic Harold).
    NameWordsAtLeast Natural.Natural
  | -- | CR 702.1: the object HAS this keyword ability. Membership of the WRITTEN
    -- instance, so `HasKeyword (Toxic 2)` asks about toxic 2 specifically and
    -- Quagmire's swampwalk does not reach islandwalk; HasKeywordFamily below is
    -- the other question, and Parun.FilterSpec pins the pair apart. Read through
    -- the CR 613 projection, in every zone.
    HasKeyword keyword
  | -- | CR 702.1: the object has SOME keyword ability of this family, whatever
    -- its payload -- toxic 1 and toxic 3 alike (CR 702.164a). A sibling of
    -- HasKeyword above rather than a widening of it, and answered off the
    -- projection for that atom's reason.
    HasKeywordFamily KeywordFamily.KeywordFamily
  | -- | CR 702.5a: the object has an enchant ability written "Enchant [card
    -- type]" and nothing more -- Tallowisp's "Aura card with enchant creature".
    -- See docs/decisions/an-aura-with-enchant-creature-names-no-qualifier.md.
    HasEnchant CardType.CardType
  | -- | CR 702.16a: the object has protection from this colour (Eight-and-a-Half-Tails Avatar).
    HasProtectionFrom Color.Color
  | -- | CR 208.1 / 202.3: the candidate's measure relates thus to the operand;
    -- see Parun.Engine.Filter.matches for an absent number.
    Measures Measures.Measures
  | -- | CR 202.3 / 208.1: the candidate's measure read for its PARITY rather
    -- than against a bound (Void Winnower's mana value, Zimone's Hypothesis's
    -- power).
    MeasureParity Measure.Measure ParityOperand.ParityOperand
  | -- | CR 107.4 / 202.1: some mana symbol appears more than once in the
    -- candidate's mana cost (Jegantha, the Wellspring).
    ManaCostRepeatsSymbol
  | -- | CR 107.3 / 107.4g: a symbol of this kind appears in the candidate's mana
    -- cost, or an activated ability's activation cost (CR 602.2b) (Zaxara, the
    -- Exemplary's {X}, Rage Extractor's {H}, Glava, Five-Advents Mage's {X}).
    ManaCostHasSymbol ManaSymbolKind.ManaSymbolKind
  | -- | CR 202.1: the candidate's mana cost is this one, symbol for symbol in any
    -- order; one with no mana cost has none to match (CR 202.1b) (Maelstrom
    -- Archangel Avatar's "the same mana cost as that creature", baked per
    -- creature).
    HasManaCost ManaCost.ManaCost
  | -- | CR 108.3 / 108.4 / 110.2: the candidate's holder relates thus to the
    -- perspective, or is the player the source enchants (CR 303.4b); False
    -- where it has none (CR 108.4, 109.1).
    HeldBy Holder.Holder ControllerRelation.ControllerRelation
  | -- | CR 109.4: the candidate's controller is also this holder of it -- its
    -- owner, or whose hand it was cast from (Ghostly Pilferer's "their hand").
    ControllerIs Holder.Holder
  | -- | CR 102.1 / 508.5: the candidate's controller holds this role -- an active
    -- player (Nettling Imp's "the active player has controlled"; every member of
    -- the active team under CR 805.4a) or the defending player for the object the
    -- evaluation comes from (CR 702.39a's provoke), or for the attacking
    -- creature a static ability of a source with no attack applies to (CR
    -- 508.5a, Snowblind), any defending player for a source with no attack
    -- (CR 802.2a, Yare), or whoever has a designation (CR 726.3, Azure Fleet
    -- Admiral). Vacuously False where the Context
    -- holds no such player.
    ControlledByRole PlayerRole.PlayerRole
  | -- | CR 603.2 / 115.1: the candidate's holder is the PLAYER BOUND at this
    -- slot -- Trygon Predator's "that player controls", Hurkyl's Recall's
    -- "artifacts target player owns". Answered by rewriting
    -- (Parun.Engine.Filter.bakeBound) or off the Context's slotPlayers, and
    -- vacuously False where neither names one player.
    HeldByBound Holder.Holder SlotName.SlotName
  | -- | The atom above with its player resolved: the candidate's holder IS this
    -- player. Runtime-only -- Parun.CardSpec lints the pool against a card
    -- authoring one, a baked player in printed text being meaningless (#199).
    HeldByPlayer Holder.Holder PlayerId.PlayerId
  | -- | The candidate's holder is the player the surrounding effect is
    -- CURRENTLY BEING APPLIED TO -- Biorhythm's "the number of creatures THEY
    -- control", Flux's "discards any number of cards, then draws THAT MANY". Not
    -- CR 109.5's "you", which is the spell's controller, and vacuously False
    -- outside a per-recipient effect's quantity and a damage pattern's
    -- whatSource, where it is the player dealt the damage or controlling the
    -- permanent dealt it (Bitter Feud). Inside a per-member quantity
    -- of a fold over players it is that member, PlayerRef.Candidate's reading
    -- (Jace's Archivist's "a player discarded this way").
    HeldByRecipient Holder.Holder
  | -- | CR 108.3 / 110.2: the candidate's holder is a player the nested
    -- player Filter admits -- Admiral Beckett Brass's "controlled by a player
    -- who was dealt combat damage by three or more Pirates this turn". False
    -- where it has none (CR 108.4).
    HeldByMatching Holder.Holder (Filter keyword)
  | -- | The candidate IS the evaluation's source object. @Not IsSource@ is how
    -- a printed "another" and a continuous effect's own "each other" card text
    -- are both written -- one relation, one spelling (#163).
    IsSource
  | -- | CR 400.7 / 201.5: the candidate IS the object the evaluation's source
    -- was before the move this turn that made it -- Alania, Divergent Storm's
    -- "other than Alania" asked of the spell that resolved into it.
    BecameSource
  | -- | The candidate IS this object, named outright rather than related to the
    -- evaluation's source. Runtime-only, HeldByPlayer's posture --
    -- Parun.Engine.Cost.candidateCostsGiven bakes CR 702.119c's chosen victim into
    -- the emerge candidate's sacrifice criterion, and Parun.FilterPositionLintSpec
    -- lints the pool against a card authoring one, a baked object in printed text
    -- being meaningless (#199).
    IsObject ObjectId.ObjectId
  | -- | CR 115.1: the candidate, a stack object, has the evaluation's source
    -- among its CR 601.2c targets (heroic's "a spell that targets this
    -- creature"); IsSource's posture, vacuously False off the stack.
    TargetsSource
  | -- | CR 115.1 / 601.2c narrowed by "only": the candidate, a stack object,
    -- targets exactly one thing, however many "target" words chose it, and this
    -- Filter matches that one target (Leyline of Resonance's "a spell that
    -- targets only a single creature you control"; Zada, Hedron Grinder's
    -- "targets only Zada" is the nest IsSource). Vacuously False where the
    -- candidate targets nothing.
    --
    -- The nest is matched against the TARGET's own view, so what CR 601.2c wrote
    -- on the spell's slot does not narrow it: a "target permanent" spell aimed at
    -- a creature matches `TargetsOnlyOne (HasCardType Creature)` exactly as a
    -- "target creature" spell does, which is what the printed template asks. A
    -- player target answers a player view (Parun.Engine.Count.playerView), so
    -- "a single player" is IsPlayer and needs no separate arm.
    TargetsOnlyOne (Filter keyword)
  | -- | CR 115.9b: the candidate, a stack object, targets at least one thing
    -- this Filter matches (Rebuff the Wicked's "spell that targets a permanent
    -- you control"). TargetsOnlyOne without the arity.
    TargetsMatching (Filter keyword)
  | -- | CR 115.1 / 608.2h: TargetsMatching's converse, the candidate is a target of a stack object this Filter matches, one a slot names being read after it has left (Orvar, the All-Form).
    TargetedBy (Filter keyword)
  | -- | CR 115.1 / 115.10a: the candidate has a player in this relation to the
    -- perspective among its targets, a ToPlayer alone counting (Shell of the
    -- Last Kappa's "spell that targets you").
    TargetsPlayer PlayerRelation.PlayerRelation
  | -- | CR 701.8a: the candidate, a stack object, would destroy a permanent this
    -- Filter matches if it resolved now, with no choice made (Equinox's "spell
    -- if it would destroy a land you control"). Answered only in a clause's if,
    -- which Parun.FilterPositionLintSpec holds the pool to.
    WouldDestroy (Filter keyword)
  | -- | The candidate IS an object or player the resolution bound in this
    -- slot: Into the Wilds' "if it's a land card", where the clause before it
    -- looked at the top card of the library, and Cone of Flame's "another
    -- target". Membership where CR 115.10a's group binding names several, and
    -- vacuously False where the slot names neither.
    IsBound SlotName.SlotName
  | -- | CR 115.1 / 601.2c: the candidate is a target of the spell or ability
    -- whose cost is being paid -- "a creature that isn't a target of that
    -- spell" (Synthetic Spiteful Edict) -- or, in a damage recipient's
    -- qualifier, of the damage's source as it dealt it (Imodane, the
    -- Pyrohammer's "that creature"), whatever its target slots are named.
    IsTarget
  | -- | CR 115.1 / 707.10e: the spell or ability this slot holds could have the
    -- candidate as its every target (Beamsplitter Mage's "other creatures that
    -- spell could target").
    CouldBeTargetedBy SlotName.SlotName
  | -- | CR 110.2 asked of TWO objects: the candidate's controller stands in this
    -- relation (CR 102.2 / 102.3) to the controller of the object this slot
    -- holds, to the player it holds (Portal Manipulator's "their opponents
    -- control"), or under Hop.Host of the permanent that object is attached to (CR
    -- 303.4b), that controller taking the relation's "you" -- Bioshift's "another
    -- target creature with the same controller" is You Itself, Necrotic Plague's
    -- "target creature one of their opponents controls" Opponent Itself, and
    -- Simic Guildmage's "another permanent with the same controller" You Host,
    -- whose 2006-05-01 ruling settles the antecedent as the host.
    --
    -- The vacuous direction where the slot names no object is the HOP's. Itself
    -- is VACUOUSLY TRUE, alone among these atoms: CR 601.2c's offer is made
    -- before either target is chosen, so Parun.Engine.Target.legalSetsGiven
    -- widens and selectionLegal's joint check narrows, exactly as CR 608.2b will
    -- at resolution. Host is VACUOUSLY FALSE, as it is for an object attached to
    -- nothing, to a player or to a host no longer on the battlefield: the host is
    -- read as the ability resolves, and no joint check stands behind an attach
    -- destination to narrow a widened offer. Parun.FilterPositionLintSpec's "CR
    -- 110.2 no card asks ControllerRelatesToBound outside a mode's target slot,
    -- an attach destination, a stored class, an effect's object, a clause's if
    -- or a resolution's amount" and "CR 110.2
    -- no card asks a hopped ControllerRelatesToBound outside a resolution's own
    -- positions" keep each to the positions that fill it.
    ControllerRelatesToBound PlayerRelation.PlayerRelation Hop.Hop SlotName.SlotName
  | -- | CR 201.4: the candidate has a name the SOURCE has chosen earlier in the
    -- same resolution (CR 608.2c) -- Ancient Vendetta's "cards with that name" --
    -- by the chooser the NameChooser names. Set intersection, for CR 201.4g's
    -- interchangeable names as much as CR 709.4a's, and vacuously False where
    -- that chooser has chosen no name.
    HasChosenName NameChooser.NameChooser
  | -- | CR 905.2b: a name, colour or creature type of the candidate's is one the perspective player noted during the draft for cards of this name.
    Noted CardName.CardName
  | -- | CR 105.2: the candidate's colours include the one the SOURCE chose as it
    -- entered (CR 614.1c), the two abilities linked by CR 607.2d -- Gauntlet of
    -- Power's "creatures of the chosen color" -- or, given an anchor, the colours
    -- Shares reads off it do (Call to Arms' "the chosen color is the most common
    -- color among nontoken permanents the chosen player controls"). HasColor
    -- above with the colour read off the source instead of written on the card,
    -- and vacuously False where the source has chosen none.
    HasChosenColor (Maybe (Anchor.Anchor (Filter keyword)))
  | -- | CR 205.3: the candidate's subtypes include one the SOURCE chose,
    -- the reading saying which of its choices, as it entered (CR 614.1c), the
    -- two abilities linked by CR 607.2d -- Obelisk of
    -- Urd's "creatures you control of the chosen type" and Pillar of Origins'
    -- "creature spell of the chosen type" -- or earlier in the same resolution
    -- (CR 608.2d, Kindred Judgment, and Harsh Mercy's any player's). HasSubtype above with the subtype read
    -- off the source instead of written on the card, and vacuously False where the
    -- source has chosen none.
    HasChosenSubtype ChoiceReading.ChoiceReading
  | -- | CR 205.2a: the candidate's card types include the one the SOURCE chose,
    -- the ordinal saying which of its choices, as it entered (CR 614.1c, 607.2d;
    -- Umori, the Collector's "spells you cast of the chosen type") or earlier in
    -- the same resolution (CR 608.2d, Rite of Ruin). Vacuously False where the
    -- source has chosen none.
    HasChosenCardType ChoiceOrdinal.ChoiceOrdinal
  | -- | CR 607.2a / 607.2b: the candidate is a card in exile in one of the
    -- source's linked piles (Mimeoplasm, Revered One's "target creature card
    -- exiled with it").
    IsExiledWithSource ExiledPile.ExiledPile
  | -- | CR 607.2a: the candidate is the last card exiled with the source, as
    -- baked onto a mana unit at production (ManaUnit.sourceLastExiled; Ice
    -- Cauldron's "only to cast the last card exiled with this artifact").
    IsLastExiledWithSource
  | -- | CR 607.2d: the candidate is an object the SOURCE last chose (ObjectChoices.objects; Scheming Fence's "the chosen permanent").
    IsChosenObject
  | -- | CR 702.16k / 607.2d: the candidate is the chosen player's, by
    -- OfSpecificPlayer's three readings (True-Name Nemesis). Baked to it as a
    -- grant applies or is stored; vacuously False unbaked.
    OfChosenPlayer
  | -- | CR 702.16a / 123.6: a name of the candidate's starts with the same letter as a name sticker on the protection carrier, spaces and punctuation ignored (Knight in _____ Armor).
    NameStartsLikeCarrierSticker
  | -- | CR 702.16i / 702.16k: the candidate is an object a player relating thus
    -- to the perspective controls, or owns while no player controls it, or that
    -- an aiming spell or ability such a player controls is aimed from.
    OfRelatedPlayer PlayerRelation.PlayerRelation
  | -- | CR 702.16k: the candidate is this player's, by the atom above's three
    -- readings. Runtime-only, HeldByPlayer's posture.
    OfSpecificPlayer PlayerId.PlayerId
  | -- | CR 702.16k / 608.2h: the candidate is the player's a slot binds, by
    -- OfSpecificPlayer's three readings (Eon Frolicker's "that player"). Baked
    -- to OfSpecificPlayer as a resolution stores it; vacuously False unbaked.
    OfBoundPlayer SlotName.SlotName
  | -- | CR 115.1: the candidate is a PLAYER who relates thus to the perspective
    -- -- "target opponent" -- or whom the source names (CR 303.4b, "target
    -- enchanted player"). Separate from HeldBy, which asks who holds
    -- an object candidate rather than who the candidate is (CR 109.1, CR 108.4).
    IsPlayer ControllerRelation.ControllerRelation
  | -- | CR 102.1 / 115.1: the candidate is a PLAYER holding this role (Cmdr. Troi's "target opponent whose turn it is").
    IsPlayerInRole PlayerRole.PlayerRole
  | -- | The candidate PLAYER is the controller of the object a slot names --
    -- Spikeshell Harrier's "each OTHER player". Answered by rewriting at
    -- Parun.Engine.Count.bakePerspective, and vacuously False outside a filter
    -- Parun.Engine.Count.playerMatches judges.
    IsControllerOfBound SlotName.SlotName
  | -- | CR 110.2: the candidate PLAYER controls at least the margin's number of
    -- permanents matching the filter, outright (Disorder's "each player who
    -- controls a white creature") or beyond the perspective player's count (CR
    -- 109.5; Oreskos Explorer's "more lands than you", Surveyor's Scope's "at
    -- least two more") or each other player's (Thoughtbound Primoc's "more
    -- Wizards than each other player"). Answered by rewriting at
    -- Parun.Engine.Count.bakePerspective, and vacuously False where no player
    -- filter is baked.
    Controls ControlMargin.ControlMargin (Filter keyword)
  | -- | CR 400.1: the candidate PLAYER's own zone of this kind holds cards the
    -- filter admits by the margin (Keeper of the Mind's "at least two more
    -- cards in hand than you"); baked like Controls, and vacuously False if it
    -- survives to Parun.Engine.Filter.matches.
    CardsInZone Zone.Zone ControlMargin.ControlMargin (Filter keyword)
  | -- | CR 119.1: the candidate PLAYER's life total compares by the margin (Keeper of the Flame's "more life than you"); baked like Controls.
    HasLife ControlMargin.ControlMargin
  | -- | CR 109.5: the candidate matches the filter with this perspective's
    -- player as its "you": a slot's for a PLAYER candidate (Oath of Mages' "more
    -- life than they do and is their opponent"; baked like Controls, and
    -- vacuously False unbaked), or an OBJECT candidate's own (Become the Pilot's
    -- "attacking its owner"). False where that names no one player.
    FromPerspective FilterPerspective.FilterPerspective (Filter keyword)
  | -- | CR 108.3 / 108.4 / 608.2h: the candidate PLAYER is the holder of at least
    -- this many of the slot's objects the filter admits, each read as the
    -- BoundReading says; baked like Controls.
    HoldsBoundAtLeast (HoldsBound.HoldsBound (Filter keyword))
  | -- | CR 106.12: the candidate PLAYER tapped a permanent the nested Filter
    -- admits, as it was then, for mana earlier this turn -- Desolation's "each
    -- player who tapped a land for mana this turn"; baked like Controls.
    TappedForManaThisTurn (Filter keyword)
  | -- | CR 508.6: the candidate PLAYER is being attacked by a creature the nested
    -- Filter admits (Undercellar Sweep's "a player you're attacking"); baked
    -- like Controls.
    IsAttackedBy (Filter keyword)
  | -- | CR 508.1k: the candidate is an ATTACKING creature, not since removed from
    -- combat (CR 506.4), and with Just, attacking alone among the attackers the
    -- AloneAmong names (CR 506.5 / 506.6). Reading combat status breaches
    -- nothing: it is a rules concept the closed half owns, so the read is the
    -- same kind of act as reading a card type.
    IsAttacking (Maybe AloneAmong.AloneAmong)
  | -- | CR 508.1b: the candidate is an attacking creature AND the player it is
    -- attacking is the one the relation names: in a relation to the perspective
    -- (CR 109.5), the player the source enchants (CR 303.4b, Curse of
    -- Hospitality), or the one a resolution's or trigger's slot binds (Namor,
    -- Atlantean King; Ramses, Assassin Lord). Strictly CR 508.1b's player and never CR 508.5's defending
    -- player, which CR 509.1a and CR 802.4a spell apart as three subjects -- a
    -- creature attacking a planeswalker you control does not match
    -- @IsAttackingPlayer (Related You)@. Present tense, so CR 506.4's removal
    -- from combat makes it False, except of an EventShape.AttackerDeclared
    -- member, seen as it was declared (CR 608.2i).
    IsAttackingPlayer ControllerRelation.ControllerRelation
  | -- | CR 508.1b: the candidate is an attacking creature AND the CONTROLLER of
    -- the planeswalker it is attacking stands in this relation to the perspective
    -- (CR 109.5), the second subject of CR 509.1a's and CR 802.4a's list.
    -- data/scenarios/planeswalker-combat/cr-508-1b-whole-card-soul-snare-* is what
    -- proves it reads the controller and not CR 108.3's owner.
    IsAttackingPlaneswalker PlayerRelation.PlayerRelation
  | -- | CR 508.1b: the candidate is an attacking creature AND this holder of
    -- the battle it is attacking stands in this relation to the perspective (CR
    -- 109.5). The Protector is the third subject of CR 509.1a's and CR 802.4a's
    -- list; the Controller is Become the Pilot's "a permanent its owner controls".
    -- data/scenarios/battle's "CR 310.9d whole card: Synthetic Bulwark Snare reaches a
    -- creature attacking a battle you PROTECT" is what proves it reads CR 310.9d's
    -- protector and not the battle's controller.
    IsAttackingBattle Holder.Holder PlayerRelation.PlayerRelation
  | -- | CR 508.3b: the candidate -- a player, planeswalker or battle -- was
    -- DECLARED ATTACKED this combat phase, the mirror of
    -- DeclaredAttackerThisCombat below. A look-back read of
    -- Combat.declaredAttacked, so CR 508.4's creature put onto the battlefield
    -- attacking never makes it True and CR 506.4's removal never makes it False;
    -- CR 511.3 clears the record with the rest of the combat phase's. With a
    -- slot, only a declaration by an attacking player the slot binds counts (CR
    -- 805.10c): Firemane Commando's "none of those creatures attacked you".
    DeclaredAttackedThisCombat (Maybe SlotName.SlotName)
  | -- | CR 509.1g: the candidate is a BLOCKING creature, not since removed under
    -- CR 506.4, and with Just, blocking an attacker the nest admits (Sisters of
    -- Stone Death Avatar's "blocking a creature you control"). Not the question
    -- HasBlockStatus below asks: CR 509.1h keeps a creature blocked once every
    -- blocker has left combat.
    IsBlocking (Maybe (Filter keyword))
  | -- | CR 509.1h: the candidate is an attacking creature with this status.
    -- "Unblocked" is not @Not@ "blocked": before blockers are declared an
    -- attacker has neither.
    HasBlockStatus BlockStatus.BlockStatus
  | -- | CR 508.1a: the candidate was DECLARED as an attacker THIS COMBAT PHASE,
    -- read off Combat.declaredAttackers, which CR 511.3 clears. Not IsAttacking:
    -- CR 506.4a leaves a removed attacker's declaration standing, and CR 508.1k
    -- makes the chosen creatures attacking only after CR 508.1j's payment.
    DeclaredAttackerThisCombat
  | -- | CR 509.1a: the candidate was DECLARED as a blocker THIS COMBAT PHASE. Not
    -- IsBlocking, for the atom above's reasons with CR 509.1g in place of CR
    -- 508.1k -- CR 509.1f pays while CR 509.1g has not run, so a fellow creature
    -- chosen in the same declaration is not blocking yet.
    DeclaredBlockerThisCombat
  | -- | CR 506.7: the candidate "had to attack" this combat phase, read off
    -- Combat.hadToAttack. The data/scenarios cases named for Firkraag, Cunning
    -- Instigator prove it.
    HadToAttackThisCombat
  | -- | CR 701.15b: the candidate is goaded, by any player.
    IsGoaded
  | -- | CR 608.2i: the candidate ATTACKED (CR 508.1a), ENLISTED (CR 702.154c),
    -- BLOCKED (CR 509.3a) or was BLOCKED (CR 509.1h) earlier this turn --
    -- Relentless Assault's "all creatures that attacked this turn". A look-back
    -- read of the turn-scoped GameEvent log, which outlives CR 511.3's wipe of
    -- the combat record;
    -- declared, so a creature put onto the battlefield attacking or blocking (CR
    -- 508.4, 509.3a) never did.
    -- An attack's announced kind is read off the declaration (CR 508.1b), so CR
    -- 506.4's removal, or the battle's leaving under CR 704.5v, leaves it standing.
    -- A block partner is likewise asked as it was at the block (CR 509.3f).
    -- ThisCombat narrows the log to the combat phase in progress (CR 506.1,
    -- 511.3): Ride Down's "blocked by that creature this combat". A player
    -- candidate attacked as the attacking player declaring one (CR 506.2):
    -- Fire and Brimstone's "target player who attacked this turn".
    DeclaredThisTurn AttackWindow.AttackWindow (DeclaredRole.DeclaredRole PlayerRelation.PlayerRelation (Filter keyword))
  | -- | CR 508.1a: the candidate was declared as an attacker during its controller's most recent turn.
    AttackedInControllersLastTurn
  | -- | CR 508.1a-d: the candidate could have been declared as an attacker in
    -- one of this turn's declare attackers steps -- Season of the Witch's
    -- "creatures that couldn't attack", negated. Read off
    -- TurnRegisters.couldAttackThisTurn.
    CouldAttackThisTurn
  | -- | The candidate is a card that left a library this way earlier this turn
    -- (CR 121.1, 701.17a, 701.25a). Matches the incarnation that left (CR 400.7), so a card
    -- that has moved again does not answer. Proved by the scenarios under
    -- sylvan-library, jandors-ring and eye-of-duskmantle and the scenario
    -- cr-701-17a-a-card-milled-to-pay-a-cost-was-milled-this-turn.
    LeftLibraryThisTurn LibraryDeparture.LibraryDeparture
  | -- | CR 702.122d / 702.196b: an effect in force says this candidate can't
    -- pay this part of a keyword's cost ("can't crew Vehicles", "can't be beamed
    -- up"). Read off the surrounding evaluation's context rather than off the
    -- candidate, since a prohibition is another permanent's static ability
    -- (Parun.Engine.KeywordCostRestriction gathers them) -- so it is vacuously
    -- False wherever no caller supplies the set, the posture IsBound takes.
    --
    -- Not printed by any card: the keyword's cost builders are the only minters
    -- (Parun.Engine.Keyword's `crew`, Parun.Engine.Cost.candidateCostsGiven's
    -- `beamedUp`), writing
    -- @Not (CantPayKeywordCost part)@ into the keyword's cost criterion, which is
    -- what confines each rule to its keyword's cost -- the same cost components
    -- are printable outside one (data/cards/synthetic-crewed-battery.json,
    -- Meloku the Clouded Mirror). Parun.FilterPositionLintSpec's "no card asks
    -- CantPayKeywordCost" is what keeps a card out of the position.
    CantPayKeywordCost KeywordCostPart.KeywordCostPart
  | -- | CR 702.122c / 702.110b: the actor crewed or exploited the other end
    -- earlier this turn -- the candidate the source (Subterranean Schooner's), or
    -- the source the candidate (Balthier and Fran's, Silumgar Scavenger's).
    ActedOnThisTurn ActedOn.ActedOn
  | -- | CR 702.51c: the candidate is a creature that CONVOKED the SOURCE earlier
    -- this turn -- Venerated Loxodon's "each creature that convoked it", read
    -- back off GameEvent.Convoked. ActedOnThisTurn's relation one keyword
    -- over, and one hop longer: that event names the SPELL, which CR 400.7 ends
    -- as it resolves, so Parun.Engine.Count.convokedThisTurn follows
    -- it onto the permanent that spell became -- CR 400.7d, which lets an ability
    -- of a permanent reference what costs were paid to cast the spell it was.
    ConvokedSourceThisTurn
  | -- | CR 602.2b / 601.2h: the candidate was tapped earlier this turn to pay
    -- the cost of an activated ability of the SOURCE (Vodalian War Machine's
    -- "tapped this turn to pay for its abilities"), with Just, that keyword's
    -- (CR 702.171c: Giant Beaver's "target creature that saddled it this
    -- turn"); read back off GameEvent.TappedToPay.
    TappedToPaySourceThisTurn (Maybe KeywordFamily.KeywordFamily)
  | -- | CR 120.1 / 608.2i: the candidate -- an object or a player, since CR 120.1
    -- has damage dealt to both -- was DEALT DAMAGE earlier this turn.
    -- DeclaredThisTurn's look-back read one event arm over
    -- (GameEvent.DamageDealt), and not Object.damage being positive: a wither or
    -- infect source marks nothing at all (CR 120.3d). Just a kind admits only
    -- that damage (CR 510.2's combat damage, Blitzball), Just a filter only
    -- damage from a source it matched as it dealt the damage, True only
    -- damage with a CR 120.10 excess (Maarika, Brutal Gladiator), and the
    -- count is how many distinct sources dealt it at least (Admiral Beckett
    -- Brass's "by three or more Pirates"; CR 120.1, one source counts once).
    -- The window is how far back: AsThisObject is the whole game for a player
    -- (Gollum, Obsessed Stalker).
    --
    -- Unprinted: a ThisCombat window, which the codec refuses.
    DealtDamageThisTurn (Maybe DamageKind.DamageKind) (Maybe (Filter keyword)) Bool Natural.Natural Lookback.Lookback
  | -- | CR 119.3 / 608.2i: the candidate PLAYER lost life earlier this turn --
    -- Rix Maadi Guildmage's "target player who lost life this turn".
    LostLifeThisTurn
  | -- | CR 700.10: the candidate was the source of an ability activated this
    -- turn, read off TurnRegisters.activationsThisTurn.
    ActivatedThisTurn
  | -- | CR 603.2 / 400.7: the candidate, as the object it is now, performed this action earlier this turn.
    ActedThisTurn PermanentAction.PermanentAction
  | -- | CR 120.1 / 608.2i: the candidate, or the source, DEALT damage to this
    -- party earlier this turn, or ever as this object -- Brine Hag's "each creature
    -- that dealt damage to it this turn".
    DealtDamageTo DealtDamageTo.DealtDamageTo
  | -- | CR 400.7 / 608.2i: the candidate ENTERED this zone, from one of these
    -- zones, within this window, as the object it is now -- Octomancer's "target
    -- creature token that entered the battlefield this turn", No Rest for the
    -- Wicked's "creature cards in your graveyard that were put there from the
    -- battlefield this turn". Read off the log's zone changes, so phasing in (CR
    -- 702.26d) and turning face up (CR 708.8) never count.
    EnteredThisTurn EnteredZone.EnteredZone
  | -- | CR 122: counters of this kind, or of any kind for Nothing, moved this
    -- way on the candidate earlier this turn, as the object it is now (CR
    -- 400.7); a put names its putter (CR 122.6a), a removal may name its remover.
    CountersMovedThisTurn CounterMotion.CounterMotion (Maybe (CounterKind.CounterKind keyword))
  | -- | CR 302.6: the candidate's CONTROLLER has controlled it continuously since
    -- their most recent turn began -- Total War's "creatures the player hasn't
    -- controlled continuously since the beginning of the turn", negated. Reads
    -- Object.sickness, the same field CR 302.6 gates attacking and the tap symbol
    -- on, so a creature that changed control this turn is False whichever
    -- direction the change went.
    --
    -- Rocket Launcher prints what this atom answers, on any player's turn. Total
    -- War and Nettling Imp print "since the beginning of the turn", which
    -- coincides for the ACTIVE player, the only seat they ask about: CR 508.1 lets
    -- only an active player declare attackers (CR 805.10a), and Nettling Imp names
    -- the active player outright.
    ControlledSinceTurnBegan
  | -- | CR 303.4b / 701.3a: the candidate is ATTACHED to something the nested
    -- Filter admits -- Crown of the Ages' "target Aura attached to a creature".
    -- The nest asks about the HOST's characteristics against the OUTER context,
    -- so @AttachedTo (HeldBy Controller You)@ is "attached to something you control".
    -- False for a candidate attached to a player, and for one whose host has left
    -- the battlefield (CR 704.5m).
    AttachedTo (Filter keyword)
  | -- | CR 400.7 / 608.2h: the nest admits the object the candidate was before the
    -- move that made it, read off that object's last known information against the
    -- outer context. Deadly Brew's "another permanent card". False for a candidate
    -- no move made this turn, and for a departure no record was filed for.
    BeforeMove (Filter keyword)
  | -- | CR 303.4b's "enchanted" and CR 301.5a's "equipped", asked of the HOST:
    -- something the nested Filter admits is attached TO the candidate -- A Tale
    -- for the Ages' "enchanted creatures you control". The mirror of AttachedTo
    -- above, neither expressing the other, attachment being directed. Any, not
    -- all (CR 303.4b), and narrowed to attachers on the battlefield.
    --
    -- CR 303.4b's other enchantable is a PLAYER candidate: vacuously False where
    -- this reaches a match unbaked, Controls' posture, since a bare
    -- player View holds no board to find the attachers on. Answered by rewriting
    -- at Parun.Engine.Count.bakePerspective.
    HasAttached (Filter keyword)
  | -- | CR 701.3a / 301.5a: the candidate is attached to the anchored object --
    -- Kemba's Legion's "for each Equipment attached to this creature" at Source,
    -- Bruenor Battlehammer's "for each Equipment attached to it" at Evaluated,
    -- Fiery Annihilation's "target Equipment attached to that creature" at Bound,
    -- and at Bound the player it holds (CR 303.4b, Curse of Surveillance).
    -- Host IDENTITY and not a host quality, so it reads the host off the
    -- candidate's own view; vacuously False where the candidate is attached to
    -- nothing, and where nothing fills the anchor, but for Bound's unanswered
    -- slot (Parun.Engine.Filter.attachedAnchored).
    IsAttachedTo (Anchor.Anchor (Filter keyword))
  | -- | CR 613.4c: the candidate IS the object the surrounding QUANTITY is
    -- evaluated against -- Coat of Arms' "each other creature" is @Not
    -- IsEvaluated@. IsSource's question about IsAttachedTo Evaluated's object.
    IsEvaluated
  | -- | CR 303.4b's "enchanted": the candidate is what the evaluation's SOURCE is
    -- attached to -- Ray of Frost's "enchanted creature", the third attachment
    -- direction. Vacuously False where the source is attached to nothing or to a
    -- player; Parun.CardSpec's position lint keeps a card to the positions that
    -- fill the field.
    IsHostOfSource
  | -- | CR 400.7: the candidate, as this object, was put onto the battlefield by
    -- an effect of the evaluation's SOURCE -- Animate Dead's "creature put onto
    -- the battlefield with this Aura", Dance of Many's "the token", Tetravus'
    -- "tokens created with this creature" -- or was assimilated by one (CR
    -- 701.72c, The Best of Both Worlds' "assimilated with this Saga"). Read off
    -- GameState.enteredWith.
    EnteredWithSource
  | -- | CR 607.1 / 400.7: an effect of the evaluation's SOURCE moved counters
    -- this way on the candidate, as this object -- Cyclopean Tomb's "a land
    -- that a mire counter was put onto with this artifact". Read off
    -- GameState.counteredWith.
    CounterLinkedToSource (CounterLinked.CounterLinked keyword)
  | -- | CR 702.16p / 613.7e: the candidate was attached to what the SOURCE
    -- enchants when the source's effect started to apply -- Benevolent
    -- Blessing's "already attached to it". Parun.Engine.Keyword.grantedBy bakes it
    -- into the ids it names; vacuously False anywhere else.
    AttachedNoLaterThanSource
  | -- | CR 701.3a's last sentence: the candidate is one the SUBJECT of the
    -- surrounding attach could legally be attached to -- Aura Graft's "another
    -- permanent IT CAN ENCHANT". Answered by Parun.Engine.Attach.attachmentFor, so
    -- CR 303.4's other limits arrive with the subject's own enchant ability --
    -- Parun.AuraSpec's "Aura Graft will not move an Aura onto a land Consecrate
    -- Land protects" is what proves the two arrive together. Parun.CardSpec
    -- rejects the atom outside an attach's destination.
    CanHostSubject
  | -- | CR 701.3a from the other side: could THIS CANDIDATE legally be attached
    -- to the object the surrounding instruction fixes? Auratouched Mage's "an
    -- Aura card that could enchant it", the mirror of CanHostSubject above.
    -- Answered by Parun.Engine.Attach.attachableWithLastKnown, whose other half is
    -- CR 608.2h's last-known read of a host that has left the battlefield;
    -- Parun.CardSpec rejects the atom outside a search's filter. WHICH object or
    -- player is fixed is Parun.Types.Search.subject: the searching ability's own
    -- source (Auratouched Mage) or a slot the resolution bound (Sovereigns of
    -- Lost Alara's "that creature").
    CanAttachToSubject
  | -- | CR 608.2d: the candidate could be put onto the battlefield under some player.
    CanEnterBattlefield
  | -- | CR 205.2a with CR 303.4b: the permanent the SUBJECT of the surrounding
    -- attach is currently attached to has this card type -- Enchantment
    -- Alteration's "attached to a creature or land . . . another permanent of
    -- that type", where the antecedent is the HOST's type and not the
    -- candidate's.
    --
    -- Says nothing about the candidate, which is the whole shape of it: "of that
    -- type" is a conjunction of two independent reads, and the candidate's half
    -- is HasCardType above. A card pairs them per type -- @Or [And [HasCardType
    -- Creature, HostOfSubjectHasCardType Creature], And [HasCardType Land,
    -- HostOfSubjectHasCardType Land]]@ -- rather than intersecting the two
    -- type sets, which would let an artifact land and an artifact creature match
    -- on a type the card never named.
    --
    -- VACUOUSLY FALSE outside an attach, CanHostSubject's posture: there is no
    -- subject for the question to be about, and Parun.FilterPositionLintSpec
    -- rejects the atom in every Filter position but an attach's destination.
    HostOfSubjectHasCardType CardType.CardType
  | -- | CR 111.6: the candidate is a token; "nontoken" is @Not IsToken@ (#163).
    -- Not a characteristic (CR 109.3), so no CR 613 layer writes it, which is what
    -- lets
    -- Parun.Engine.Projection.filterReads declare it as reading nothing.
    IsToken
  | -- | CR 108.2: the candidate is a card, which a token, a copy and an ability
    -- are not (CR 108.2b, 707.10). Uncharacteristic and immutable for IsToken's
    -- reason.
    IsCard
  | -- | CR 903.3: the candidate is one of the cards its OWNER designated as a
    -- commander -- Raised by Giants' "commander creatures you own".
    -- Uncharacteristic and immutable for IsToken's reason, and more strongly: CR
    -- 903.3's designation is made before the game begins and no rule rewrites it.
    IsCommander
  | -- | CR 113.3b: the candidate is an ACTIVATED ability on the stack, not CR
    -- 113.3c's triggered one, meeting the criteria -- Squelch's "target
    -- activated ability", Chandra's Regulator's "a loyalty ability" (CR 606.2),
    -- Frenzied Raider's "a boast ability" (CR 702.142b). Uncharacteristic and
    -- immutable for IsToken's reason.
    IsActivatedAbility (ActivationCriteria.ActivationCriteria keyword)
  | -- | CR 113.1c: the candidate is an ability on the stack, of either of CR
    -- 113.3's two kinds -- IsActivatedAbility above widened to take the triggered
    -- one as well. Uncharacteristic and immutable for IsToken's reason. As a
    -- hexproof quality (CR 702.11d) the candidate is the aiming object.
    IsAbility
  | -- | CR 114.5: the candidate is an emblem -- "neither a card nor a permanent".
    -- Uncharacteristic and immutable for IsToken's reason, and more strongly: CR
    -- 114.3 gives an emblem no characteristics at all but its abilities, so there
    -- is nothing here for a CR 613 layer to have written.
    IsEmblem
  | -- | CR 113.7 / 113.7a: the candidate is an ability on the stack whose SOURCE,
    -- read with last known information, matches the nested filter (Green Slime).
    FromSource (Filter keyword)
  | -- | CR 110.5: the candidate is tapped; "untapped" is @Not IsTapped@ (#163). A
    -- STATUS rather than a characteristic, so nothing in CR 613 projects it.
    IsTapped
  | -- | CR 110.5 / 708.4: the candidate is a FACE-DOWN permanent or spell --
    -- the other value of the same status category IsTapped reads one of, and
    -- "face up" is @Not IsFaceDown@ (#163). Zone-free like HasCardType, so "a
    -- face-down creature" confines itself by its pool or scope. Never CR
    -- 110.5d's face-down EXILED card, which IsExiledFaceDown below reads.
    IsFaceDown
  | -- | CR 708.12: the CARD REPRESENTING the candidate matches the nested filter,
    -- read off that card's printed face with nothing in CR 613 applied
    -- (Hauntwoods Shrieker's "if it's a creature card"). A plain HasCardType
    -- would be vacuous, CR 708.2a leaving every face-down permanent a 2/2
    -- creature; data/scenarios/face-down's CR 708.12 scenarios are the boards
    -- that separate them.
    RepresentedByCard (Filter keyword)
  | -- | CR 406.3: the candidate is a card that was exiled FACE DOWN; "face-up
    -- exiled card" is @Not IsExiledFaceDown@ (#163). A separate atom from
    -- IsFaceDown above, which CR 110.5d says in as many words.
    --
    -- Not CR 406.4's permission to look, which the rules core answers instead
    -- (Parun.Engine.Target.piledOffer): Parun.ExileSpec's Augury Raven group proves
    -- a player offered their own foretold card by that rule is still refused it
    -- by Riftsweeper's own words.
    IsExiledFaceDown
  | -- | CR 702.185b / 702.143c: the candidate carries this exile mark (a warped
    -- card, a foretold card or spell).
    HasExileMark ExileMark.ExileMark
  | -- | CR 701.27h: the candidate is a "transformed permanent" -- a double-faced
    -- permanent on the battlefield with its back face up. Both of the rule's
    -- exclusions are in the answer: a permanent showing its front face is never
    -- transformed however it turned before, and neither is one represented by
    -- more than one card.
    --
    -- The second exclusion's other half, CR 731.2's merged permanent, is the
    -- same read: Parun.Engine.Game.componentsOf answers for both. Parun.MeldSpec's
    -- "CR 701.27h a melded permanent is not a transformed permanent" is what
    -- proves the melded half; no board in the suite puts a double-faced
    -- component under a merged permanent, so the merged half is a regression
    -- fence rather than a proof.
    Transformed
  | -- | CR 712.1: the candidate is represented by a double-faced card or token
    -- (Overgrown Pest's "a land or double-faced card").
    IsDoubleFaced
  | -- | CR 701.54e: the candidate "is your Ring-bearer", asked of the Context's
    -- perspective (CR 109.5). ONE of the rule's three conjuncts -- "on the
    -- battlefield under your control" is spelled by the surrounding set.
    -- Uncharacteristic, CR 701.54b making Ring-bearer a designation rather than a
    -- copiable value.
    IsRingBearer
  | -- | CR 702.95b's "whether a creature is paired", asked of the CANDIDATE.
    -- Uncharacteristic for IsRingBearer's reason: CR 702.95b makes pairing a
    -- record on the permanent rather than a copiable value.
    IsPaired
  | -- | CR 702.95b: the candidate is paired with the anchored object -- Wolfir
    -- Silverheart's "those creatures" at Source, Joint Assault's "the creature
    -- it's paired with" at Bound. IsAttachedTo's comparison one relation over;
    -- vacuously False where the candidate is unpaired, and where nothing fills
    -- the anchor (Parun.Engine.Filter.objectAnchored).
    IsPairedWith (Anchor.Anchor (Filter keyword))
  | -- | CR 509.1g / 509.1h: the candidate and the anchored object are in one
    -- blocking relation, the candidate on this side of it: Serene Master's
    -- "target creature it's blocking" (Source, Attacker), Trial's "blocked by
    -- target creature" (Bound, Attacker).
    IsBlockPartnerOf (Anchor.Anchor (Filter keyword)) BlockRole.BlockRole
  | -- | CR 702.22c: the candidate is in an attacking band with the evaluation's
    -- SOURCE: Urza's Engine's "attacking creatures banded with this creature".
    BandmateOfSource
  | -- | Does the CANDIDATE have this designation? Aragorn, Hornburg Hero's
    -- "renowned creature you control" and Rune-Brand Juggler's "suspected
    -- creature". Not Parun.Types.Quantity.HasDesignation, which asks the same
    -- designation of the object an evaluation is aimed at, and not what CR
    -- 701.60c hangs off a designation. Uncharacteristic for IsRingBearer's reason.
    HasDesignation Designation.Designation
  | -- | CR 122.1: the CANDIDATE's count of counters of this kind relates thus to
    -- the operand (Runadi, Behemoth Caller's "three or more", Figure of Destiny
    -- Avatar's "fewer than X"). Uncharacteristic: CR 109.3's list has no
    -- counters in it, and the P/T a +1/+1 counter grants is CR 613.4c's, applied
    -- over the top of this.
    --
    -- Unprinted: an operand other than Literal, EnclosingAmount or Own; a
    -- Measure-taking one compares the count against that Measure, never
    -- another object's counters. Parun.FilterPositionLintSpec's "no card writes
    -- HasCounters against another object's measure" keeps it out of card data.
    HasCounters Comparison.Comparison Operand.Operand (CounterKind.CounterKind keyword)
  | -- | CR 122.1 again, kind-agnostic: does the CANDIDATE have one or more
    -- counters on it of ANY kind? Not spellable as an Or over the kinds, CR
    -- 122.1b's keyword counters making CounterKind unenumerable, and a separate
    -- nullary atom rather than a Maybe payload on HasCounters above, see #994.
    HasCountersOfAnyKind
  | -- | CR 123.6-123.9: does the CANDIDATE have a sticker of this kind on it
    -- (Proficient Pyrodancer's "with an art sticker on it")? Uncharacteristic,
    -- HasCounters' reason.
    HasSticker StickerKind.StickerKind
  | -- | CR 123.4: is the CANDIDATE stickered, any kind, now?
    Stickered
  | -- | CR 602.1: does the CANDIDATE have one or more activated abilities of
    -- this CR 605.1a kind, of any kind for Nothing, whose CR 602.1a activation
    -- cost the ProhibitedCost reaches? Zirda, the Dawnwaker's "has an
    -- activated ability", Tsabo's Web's "an activated ability that isn't a mana
    -- ability", Magewright's Stone's "an activated ability with {T} in its
    -- cost" (CR 107.5). A bare "with a mana ability" is HasAbility's, a
    -- triggered ability being one too (CR 605.1b). The abilities it reads
    -- are the ones the object HAS, which CR 702.29b and CR 702.77b keep in
    -- existence outside the zone they can be activated from. Characteristic,
    -- unlike the atoms above it: CR 613.1f writes abilities, so Humility stops it
    -- matching.
    HasActivatedAbility (Maybe AbilityKind.AbilityKind) ProhibitedCost.ProhibitedCost
  | -- | CR 113.1a / 113.3: does the CANDIDATE have any ability at all, or for
    -- Just one with this trait?
    -- Characteristic, HasActivatedAbility's reason.
    HasAbility (Maybe AbilityTrait.AbilityTrait)
  | -- | CR 400.1: the candidate OBJECT is in this zone; "from anywhere other than
    -- their hands" is @Not (IsInZone Hand)@ (#163). A cast gate reads it before
    -- CR 601.2a moves the card to the stack, which is what CR 601.2's "take it
    -- from where it is" asks for. Names a zone and not whose -- "in your
    -- graveyard" is a HeldBy Owner conjunct beside this atom, exact except between an
    -- ownership change and the move that follows it in one resolution (CR
    -- 407.3). Vacuously False where
    -- there is no OBJECT to ask (CR 109.1).
    IsInZone Zone.Zone
  | -- | CR 601.2a: which zone the candidate SPELL was moved to the stack from --
    -- Patrician Geist's "spells you cast from your graveyard". Remembered in
    -- Parun.Types.Object.castFrom precisely because CR 400.7 leaves the spell no
    -- memory of it, so it is never IsInZone above, which reads where the object
    -- is now. Nothing is a bare "if you cast it": cast from anywhere,
    -- outside the game included (CR 400.11). Vacuously False for everything that
    -- was never cast. Names no caster: "you cast it from" is a HeldBy Caster
    -- conjunct beside this atom. The scenarios
    -- twilight-diviner-copies-a-creature-an-opponent-cast-from-a-graveyard and
    -- witherbloom-the-balancer-gives-garth-one-eyes-cast-copy-affinity prove it.
    WasCastFrom (Maybe Zone.Zone)
  | -- | CR 601.2h read RETROSPECTIVELY off the candidate: mana carrying this
    -- production tag (CR 106.3) was among what paid the candidate's cost --
    -- Shadow the Hedgehog's "if mana from an artifact was spent to cast it".
    -- Parun.Types.Quantity's TagWasSpent is the same read of the same record
    -- (Parun.Types.Object.manaSpent) asked of the object an evaluation is AIMED
    -- at; this atom is the per-candidate one a static ability's Affected filter
    -- needs. Vacuously False for a player and for everything nothing paid for.
    TagWasSpent ProductionTag.ProductionTag
  | -- | CR 106.3 / 601.2h: mana the evaluating ability's SOURCE produced was
    -- among what paid the candidate's cost -- Tecutlan, the Searing Rift's
    -- "using mana produced by Tecutlan". Read off Parun.Types.ManaUnit.producer;
    -- vacuously False where no source frames the match.
    PaidWithManaFromSource
  | -- | CR 601.2b: a cost the designated keywords offer was declared for the
    -- candidate, Quantity.TimesPaid's read at least once or Quantity.CastUsing's
    -- -- Hallar's "if that spell was kicked", Unblinking Observer's "to pay a
    -- disturb cost".
    Paid (KeywordDesignator.KeywordDesignator keyword)
  | -- | CR 400.7: the candidate, as this object, was put onto the battlefield by
    -- an ability of a keyword the designator names -- Malfegor Avatar's "if it
    -- was unearthed" (CR 702.84a). Read off Object.enteredUsing.
    EnteredUsing (KeywordDesignator.KeywordDesignator keyword)
  | -- | CR 719.3c / 719.3d: the candidate is a prototyped spell or a permanent
    -- that was one, a copy of either included. Not Paid above: a Clone of a
    -- kicked permanent was not kicked (CR 707.2), where CR 719.3d makes a copy
    -- of a prototyped permanent answer as one.
    IsPrototyped
  | -- | CR 723.3c / 723.3d: the candidate is a spell cast as a prepare spell, a
    -- copy of one included -- Codie, Ravenous Codex's "a prepared spell".
    IsPreparedSpell
  | -- | CR 700.2: the candidate is a modal spell (Riku of Many Paths).
    IsModal
  | -- | CR 716.2a / 721.2a / 723.2a: the candidate has the alternative
    -- characteristics this layout's inset frame prints, whether or not it uses them.
    HasInsetFrame Layout.Layout
  | And [Filter keyword]
  | Or [Filter keyword]
  | Not (Filter keyword)
  | -- | The nested filter, which the card states without writing its words --
    -- CR 702.16h's "protection from each color" -- so no CR 612.2 text change
    -- reaches it.
    Unwritten (Filter keyword)
  deriving (Eq, Ord, Show)
