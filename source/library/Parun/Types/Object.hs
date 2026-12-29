{-# LANGUAGE Safe #-}

module Parun.Types.Object where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CastOrigin as CastOrigin
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.ControlClock as ControlClock
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.ExileLooker as ExileLooker
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Pairing as Pairing
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RevealWindow as RevealWindow
import qualified Parun.Types.RoomHalf as RoomHalf
import qualified Parun.Types.RoomIndex as RoomIndex
import qualified Parun.Types.ShownDie as ShownDie
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.StoredResult as StoredResult
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.Zone as Zone

data Object = MkObject
  { -- | CR 108.3: who owns it. Written at construction, by CR 407.3's
    -- ownership changers and by CR 407.2's payout, through Game.setOwner alone.
    owner :: PlayerId.PlayerId,
    -- | CR 108.3: which card this is and who began the game owning it, kept
    -- across CR 400.7; Nothing for an object no card represents (CR 111.6).
    identity :: Maybe CardIdentity.CardIdentity,
    -- | The player this incarnation arrived under the control of, by DEFAULT,
    -- the base a CR 613.1b layer-2 effect overrides: CR 110.2's battlefield
    -- entry and CR 405.4 / 601.2a's cast (#83). Nothing falls back to the
    -- owner, which is right for a token (CR 111.2) and an ability (CR
    -- 113.8); Game.setOwner pins it before an ownership change, so control
    -- stays put.
    --
    -- NOT a control-changing EFFECT: CR 800.4c tells the two apart, so CR
    -- 616.1b's rewrite of an entry's taker (Gather Specimens) is written here
    -- rather than as a layer-2 effect.
    enteredUnder :: Maybe PlayerId.PlayerId,
    source :: Source.Source,
    -- | CR 400.1. A placeholder for an object outside the game
    -- (GameState.outsideCopies), which Parun.Engine.Game.zoneOf answers for.
    zone :: Zone.Zone,
    tapped :: TapState.TapState,
    -- | CR 110.5: face up or face down. FaceDown SUBSTITUTES the object's
    -- printed characteristics at Parun.Engine.Game.faceOf for the ones CR
    -- 708.2 lists, CR 613.2b's layer 1b done at the seed since those are the
    -- object's copiable values.
    --
    -- Reaches a SPELL as well as a permanent (CR 708.4), and
    -- Event.changeZoneCasting carries it across that rule's one move;
    -- otherwise reset to FaceUp (CR 110.5b, CR 708.9).
    --
    -- Who may look is CR 708.5's (Parun.Engine.Visibility.sees), and a seat's
    -- answerer gets the printing only through that
    -- (Parun.Engine.Driver.seated).
    facing :: Facing.Facing,
    -- | CR 710.2: flipped or unflipped, substituted by
    -- Parun.Engine.Game.resolveFaceFor through Parun.Engine.Card.flippedFace. A
    -- merged or copying permanent goes around that seam, so
    -- Parun.Engine.Projection.View.stampedSnapshotOf reads this field too (CR
    -- 731.2h, 707.3).
    --
    -- A Bool and not a face name: the flipped read keeps the front half's colour
    -- and mana cost (CR 710.1c).
    --
    -- One way: only newIncarnation clears it (CR 710.4). Takes no new timestamp,
    -- unlike `facing` and `face` (CR 613.7f-g).
    flipped :: Bool,
    -- | CR 406.3: this card was "exiled face down", which has no correlation
    -- to `facing` above (CR 110.5d). Parun.Engine.Target offers the card
    -- itself only to a player Parun.Engine.Exile.mayLookAt names, and
    -- everybody else the pile it is sorted into (CR 406.4).
    --
    -- CR 406.3a's "no characteristics" is
    -- Parun.Engine.Projection.View.baseCharacteristics'. The exile scenario
    -- "CR 406.3a the flashback card exiled face down has no flashback to be
    -- targeted by" proves it.
    exiledFaceDown :: Bool,
    -- | CR 406.3's exception to `exiledFaceDown`: who may look at this card. An
    -- ExileLooker rather than a PlayerId, CR 702.75a naming whoever controls the
    -- exiling permanent, a live read. Only grows while the card is exiled: the
    -- permission outlives the instruction, so no sweep is owed.
    --
    -- Per-incarnation (CR 400.7).
    exileLookers :: Set.Set ExileLooker.ExileLooker,
    -- | CR 406.3 / 607.2a: the player the exiling instruction instructed to
    -- exile this card (EntryRiders.under), which Holder.Exiler reads -- Shared
    -- Fate's "cards they exiled". Nothing outside exile, and on every road into
    -- exile that names no instructed player (a cost, a plain Event.changeZone).
    --
    -- Per-incarnation: reset by newIncarnation (CR 400.7), written by the
    -- move funnel (Event.changeZoneEntering) as `exiledFaceDown` is.
    exiledBy :: Maybe PlayerId.PlayerId,
    -- | CR 701.20a: every window keeping this card revealed. It is revealed
    -- while any of them is live, so a second reveal never shortens the first.
    --
    -- Per-incarnation: reset by newIncarnation (CR 400.7), which ends every
    -- window when the card changes zones.
    revealed :: Set.Set RevealWindow.RevealWindow,
    -- | CR 701.24a: whether this object's id has reached a seat -- by a
    -- reveal, a look, another logged event naming it
    -- (Parun.Engine.Event.Record.exposeShown), a view, or its place in a
    -- game it came from (Parun.Engine.Setup.toLibraryCard) -- so a shuffle
    -- re-mints it (Parun.Engine.Event.Reveal.forgetShown) and no seat can
    -- follow it through.
    exposed :: Bool,
    -- | CR 120.3e: damage dealt to a creature is MARKED on it: the total, which
    -- CR 704.5g reads, every damage rider being consumed at deal time. Removed
    -- with damageBySource (removeDamage) at cleanup (CR 514.2), by a
    -- regeneration (CR 701.19a) and by a heal (CR 701.69a), and
    -- per-incarnation: reset by newIncarnation.
    damage :: Natural.Natural,
    -- | CR 120.3e: the marked damage by the source that dealt it, which
    -- LethalDamage.DealtByOneSource reads (Ogre Enforcer). Sums to at most
    -- damage: a scenario's placed damage has no source.
    damageBySource :: Map.Map ObjectId.ObjectId Natural.Natural,
    -- | CR 302.6, carrying WHICH player the permanent settled under -- the rule's
    -- subject is a player, not the object. Per-incarnation state: reset by
    -- newIncarnation. Not purely stored: Summoning.checkControlContinuity drops the
    -- claim when the derived controller stops matching it.
    sickness :: Sickness.Sickness,
    -- | CR 702.30a's window, per player: for a seat that has come to control
    -- this permanent, how far "since the beginning of your last upkeep" has
    -- run. A seat with no entry has no open window; see
    -- Parun.Types.ControlClock.
    --
    -- SAMPLED rather than hooked, since control is DERIVED (CR 613.1b) and
    -- nothing announces a change: Event.sampleControl opens a seat's window,
    -- and Engine.advanceControlClock moves it on at the beginning of their
    -- upkeep. Read through Quantity.controlClockOf, which falls back to
    -- Parun.Types.LastKnown.controlClock (CR 608.2h).
    --
    -- Per-incarnation (CR 400.7): echo is owed again.
    controlClock :: Map.Map PlayerId.PlayerId ControlClock.ControlClock,
    -- | CR 601.2: the choices bound while casting, by slot name. Empty for
    -- everything but a spell or ability on the stack. Per-incarnation: reset by
    -- newIncarnation, so CR 400.7 forgets them when the object moves. A
    -- resolution can outlive the object holding them (CR 730.5's subgame case),
    -- which is what GameState.detachedBindings is for.
    bindings :: Map.Map SlotName.SlotName Binding.Binding,
    -- | CR 122.1: counters placed on this permanent, counted per kind.
    -- Persistent where `damage` is not -- cleanup does not clear a counter -- but
    -- per-incarnation all the same, CR 122.2 making counters cease to exist when
    -- an object changes zones. A +1/+1 or -1/-1 count feeds P/T through the
    -- projection (CR 122.1a / 613.4c); both kinds present trigger the CR 704.5q
    -- annihilation SBA.
    counters :: Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural,
    -- | CR 613.7c: when each kind's counters were put on, one timestamp per kind,
    -- because that rule restamps a kind's counters when another of that kind
    -- arrives. A kind missing here falls back to this object's own timestamp, and
    -- a stamp left behind by a removed kind is inert -- `counters` decides what
    -- the projection emits.
    counterTimestamps :: Map.Map (CounterKind.CounterKind Keyword.Keyword) Timestamp.Timestamp,
    -- | The object OR PLAYER this permanent is attached to (CR 303.4b, CR
    -- 301.5a, CR 702.5d). BASE state that no CR 613 layer reads or writes.
    -- One direction only: "what is attached to me" is derived by scanning
    -- the battlefield (Parun.Engine.Filter.View's `attachedViews`), so there
    -- is no reverse index to keep consistent.
    attachedTo :: Maybe Recipient.Recipient,
    -- | CR 607.2d: the choices made for this object, each read back OFF THE
    -- EFFECT'S SOURCE; an emblem starts with its maker's
    -- (Parun.Engine.Game.handChoices). NOT a copiable value, so a copy makes
    -- its own new choice (CR 707.5, CR 707.6). Reset by newIncarnation, save
    -- for CR 400.7d's carry of a cost's choices to the permanent the spell
    -- becomes.
    chosen :: ObjectChoices.ObjectChoices,
    -- | CR 613.7d: when this object entered its current zone. A static ability's
    -- continuous effect shares this timestamp (CR 613.7a); stamped fresh on every
    -- zone change (CR 400.7 makes each a new object). Read by the projection when
    -- ordering layer 6/7.
    timestamp :: Timestamp.Timestamp,
    -- | CR 709.3b / 712.6d / 712.6e: which face this object is showing, where
    -- the rules single one out; see Parun.Engine.Game.faceOf. Nothing for a
    -- ROOM permanent, CR 709.5 giving it both halves at once (unlockedHalves
    -- below), nor for a MERGED one, whose components each show a face of
    -- their own (CR 731.2i, Parun.Types.ShownComponent).
    --
    -- Resolved against the object's STORED card, so CR 612.2a's rename cannot
    -- dangle it, and a name that names no face falls back to the combined
    -- view.
    --
    -- Set again after newIncarnation only by a move that says which face the
    -- object arrives showing (CR 709.3a, CR 712.10); the clear is also CR
    -- 712.6a.
    face :: Maybe CardName.CardName,
    -- | CR 701.27g: WHEN this permanent last turned over. Nothing for a
    -- permanent that never has. Not `timestamp` above, which a transform
    -- refreshes too (CR 613.7g): this one is shared across a batch, so that
    -- CR 701.27g cannot tell two simultaneous victims apart.
    turnedOverAt :: Maybe Timestamp.Timestamp,
    -- | CR 704.5k: WHEN this permanent last became world, which it can long
    -- after it entered (CR 613.1d). SAMPLED by Sba.sampleWorldSince after
    -- every action of a resolution and once per settle pass, before the
    -- state-based-action check reads it, so a permanent that enters world
    -- and one granted the supertype later carry comparable clocks.
    worldSince :: Maybe Timestamp.Timestamp,
    -- | CR 601.3: the standing permissions to play this card, oldest first. A
    -- LIST: a second grant joins the first, and a play names the one it is made
    -- under (Parun.Engine.Cast.chooseHeldPermission).
    --
    -- Per-incarnation, which IS CR 716.3d's "for as long as that card remains
    -- exiled"; a stated duration is swept by Parun.Engine.Expiry. Read in exile
    -- or a graveyard, for a land play and a cast alike.
    playPermissions :: [ExilePlayPermission.ExilePlayPermission],
    -- | CR 702.170a: this exiled card is a PLOTTED card, stamped with the turn
    -- on which it became one, since CR 702.170d scopes the permission by
    -- turn. TurnRegisters.turnNumber counts extra turns too (CR 500.7), so a
    -- strict comparison is that clause exactly.
    plotted :: Maybe Natural.Natural,
    -- | CR 702.143a: this exiled card is a FORETOLD card, stamped with the
    -- turn on which it was foretold.
    --
    -- Object.exiledFaceDown stays a separate field: CR 702.143d can make a
    -- card foretold that was already in exile face up, so neither implies the
    -- other.
    --
    -- Cleared by newIncarnation save for one move: Parun.Engine.Cast carries
    -- it onto the SPELL a foretold card is cast as (CR 702.143c,
    -- Quantity.WasForetold).
    foretold :: Maybe Natural.Natural,
    -- | CR 702.143d: the foretell cost an EFFECT gave this foretold card, as
    -- the amount it takes off the card's own mana cost (Ethereal Valkyrie's
    -- {2}), or Nothing when no effect gave it one: an effect may make a card
    -- foretold and give it no cost, and CR 116.2h's special action gives
    -- none.
    --
    -- THE REDUCTION and not the cost it yields: a modal double-faced card may
    -- be cast as either face (CR 712.8b), so Parun.Engine.Cost prices it per
    -- face, ahead of CR 601.2f. Not carried onto the spell.
    foretellCostReduction :: Maybe ManaCost.ManaCost,
    -- | CR 702.185b: this exiled card is WARPED, stamped with the turn it was
    -- exiled on (CR 702.185a). Separate from `plotted` and `foretold`, whose
    -- costs differ. Per-incarnation (CR 400.7).
    warped :: Maybe Natural.Natural,
    -- | CR 723.3c: the PREPARED PERMANENT this exiled copy was minted for;
    -- Nothing for every other object. An id rather than a Bool: Parun.Engine.Sba
    -- looks at the permanent and Parun.Engine.Cast reads its controller live. On
    -- the copy, not the permanent, so there is nothing to keep in step.
    -- Per-incarnation: the clear is also CR 601.2i's.
    preparedCopyOf :: Maybe ObjectId.ObjectId,
    -- | CR 607.1d: the object whose ability created this emblem, whose exiled
    -- cards the emblem's ExiledPile.OfCreator pile is
    -- (Parun.Engine.Binding.linkAsSeenBy); Nothing for every other object.
    -- data/scenarios/tibalt-cosmic-impostor-s-emblem-plays-what-tibalt-exiled.json
    -- is the proof.
    creator :: Maybe ObjectId.ObjectId,
    -- | CR 701.54b: the Ring-bearer designation, as the player it was made
    -- for, because CR 701.54a ends it when another player gains control
    -- (Parun.Engine.Ring.endOnControlChange).
    --
    -- NOT a copiable value: data/scenarios/ring's "CR 701.54b a Clone of the
    -- Ring-bearer is not a Ring-bearer" proves it.
    ringBearerFor :: Maybe PlayerId.PlayerId,
    -- | CR 901.14a: in a Grand Melee Planechase game, the number of the turn
    -- marker this face-up plane or phenomenon card was turned face up under,
    -- whose planar controller controls it (Parun.Engine.Plane.planarControllerOf).
    -- Nothing in every other game. Per-incarnation: cleared by newIncarnation, a
    -- card turned face down becoming a new object (CR 901.7a).
    planarMarker :: Maybe Natural.Natural,
    -- | CR 310.9: the player designated as this battle's protector, chosen as
    -- the battle enters (CR 310.9a). An Object field and not a projection
    -- because CR 310.9g keeps the designation across the permanent ceasing
    -- to be a battle or becoming a copy of another one.
    --
    -- Nothing is CR 704.5x's state to recover from, and NOT "the controller by
    -- default": CR 310.12a requires a Siege's protector to be an opponent. NOT
    -- a copiable value (CR 707.2, CR 310.9g).
    protector :: Maybe PlayerId.PlayerId,
    -- | CR 309.4: the room this object's venture marker is on, for a dungeon
    -- card in the command zone. CR 309.3's one dungeon per player makes the
    -- object's `owner` the player whose marker it is.
    ventureRoom :: Maybe RoomIndex.RoomIndex,
    -- | CR 717.2b: the LEVEL designation this permanent has, which any
    -- permanent can have. Nothing is "has no level": CR 717.2d's level 1 is
    -- Parun.Types.ClassLevel.defaulted's at the read. NOT a counter (CR
    -- 717.4).
    --
    -- NOT a copiable value: data/scenarios/class/'s
    -- cr-717-2b-levels-are-not-a-copiable scenario proves it.
    classLevel :: Maybe ClassLevel.ClassLevel,
    -- | CR 709.5c: the UNLOCKED DESIGNATIONS this permanent has. By POSITION,
    -- so a permanent that starts copying a different Room keeps its open
    -- doors open: a half's NAME is the copied card's. Empty for a Room that
    -- entered with neither door open (CR 709.5d).
    --
    -- STORED rather than projected: CR 709.5e-g write it, and it feeds the
    -- substitution at Parun.Engine.Game.resolveFaceFor, which sits before
    -- layer 1. NOT a copiable value (CR 709.5).
    --
    -- CR 709.5d re-decides it from the half that was cast every time the
    -- permanent enters.
    unlockedHalves :: Set.Set RoomHalf.RoomHalf,
    -- | Every designation this permanent has (Parun.Types.Designation). STORED,
    -- being neither an ability nor copiable. CR 701.60c's and CR 723.3c's
    -- consequences are read off this set live, so Effect.Undesignate has nothing
    -- to unwind. Per-incarnation (CR 400.7).
    designations :: Set.Set Designation.Designation,
    -- | CR 701.37c: the value of X this permanent became monstrous with, so that
    -- "other abilities of that permanent may also refer to X" have something to
    -- read. Absent for a mark set with no number, which is every one of them but
    -- a "Monstrosity X".
    --
    -- Keyed by the designation, as Effect.Designate is. Per-incarnation.
    designationValues :: Map.Map Designation.Designation Natural.Natural,
    -- | CR 706.8a: the die results stored on this permanent, as a multiset.
    --
    -- KEYED BY THE ACQUISITION of the storing ability (CR 607.5, 706.8c), so a
    -- copy's reading ability sees only what its own storing ability stored,
    -- and the printed pair's results are there again once the copy ends. The
    -- scenarios under data/scenarios/copy/ named for CR 607.5 prove it.
    --
    -- Not a copiable value (CR 707.2).
    storedResults :: Map.Map Acquisition.Acquisition (Map.Map StoredResult.StoredResult Natural.Natural),
    -- | The die this permanent IS and the result it shows: Pippa, Duchess of
    -- Dice's Die creature token, stamped as it is created (Create.die) and
    -- rerolled by Effect.Rethrow at priority; Quantity.ItsDieResult reads it.
    -- Not a copiable value (CR 707.2) and per-incarnation (CR 400.7).
    die :: Maybe (ShownDie.ShownDie Natural.Natural),
    -- | CR 607.5: the acquisition of the abilities its copy binding gives it --
    -- Own for the values it entered with, and Copied for a copy effect with no
    -- duration made since, which Parun.Engine.Game.acquisitionOf answers where
    -- no stored copy effect covers it. Per-incarnation, as the binding is.
    acquisition :: Acquisition.Acquisition,
    -- | CR 601.2b: how many times this SPELL's controller declared each
    -- optional additional cost a keyword offers -- kicker and multikicker (CR
    -- 702.33a/c), squad (CR 702.157a), offspring (CR 702.175a). Stamped by
    -- Parun.Engine.Cast onto the stack incarnation.
    --
    -- KEYED BY THE KEYWORD, and a COUNT per INSTANCE of it (CR 702.33b,
    -- 702.33f, 702.56b, 702.157b). The ith entry in KeywordInstance order is
    -- the ith instance's (KeywordDesignator.OfInstance), the ordinal
    -- Parun.Engine.Keyword.perPayment mints its triggers by; an Own key is a
    -- payment for one of the object's own instances, which CR 607.2i links its
    -- own payoffs to (KeywordDesignator.Printed).
    --
    -- NOT a copiable value (CR 707.2), recording a choice:
    -- data/scenarios/cast's "CR 707.2 a Clone of a paid Mage makes no token"
    -- proves it.
    --
    -- Per-incarnation, save for CR 400.7d's exception, across which
    -- Parun.Engine.Event.Core.changeZoneAttaching carries it;
    -- Parun.Types.LastKnown keeps it for CR 608.2h.
    paidCosts :: Map.Map Keyword.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Natural),
    -- | CR 702.104b: was tribute paid? A Bool and not a count off `counters`:
    -- the rule asks after the DECISION, so an effect that adds or removes
    -- +1/+1 counters afterwards leaves the answer alone. Not in `paidCosts`
    -- above, which records a SPELL controller's CR 601.2b declarations,
    -- where this is an OPPONENT's CR 614.1c as-enters answer. Not copiable
    -- (CR 707.2).
    tributePaid :: Bool,
    -- | CR 702.103b: is this object BESTOWED? Stamped by Parun.Engine.Cast at
    -- CR 601.2b, and read by Parun.Engine.Projection.bestowGathered, which
    -- mints that rule's modifications on every projection, under the object's
    -- own timestamp (CR 613.7a, 702.103a).
    --
    -- Carried across the stack-to-battlefield move by
    -- Parun.Engine.Event.Core.changeZoneAttaching: rule 702.103b's effects last
    -- until the permanent ceases to be bestowed. Cleared by CR 702.103f's
    -- unattachment (Parun.Engine.Event.Caused.detachIn), CR 702.103g's phasing
    -- in unattached (Parun.Engine.Phasing.phaseIn) and CR 702.103e's illegal
    -- target (Parun.Engine.Stack.resolveTopWith).
    --
    -- data/scenarios/copy's "CR 702.103c a copy of a bestowed Rollicker
    -- resolves as a token Aura attached to the same host" and the scenario
    -- phasing/cr-702-103g-a-bestowed-aura-that-phases-in-unattached-is-a-creature-again
    -- prove those rules.
    bestowed :: Bool,
    -- | CR 702.140a: is this SPELL a mutating creature spell? Stamped by
    -- Parun.Engine.Cast at CR 601.2b. SPELL-ONLY: nothing carries it across
    -- a move (CR 702.140c). Cleared where CR 702.140b's "ceases to be a
    -- mutating creature spell" happens
    -- (Parun.Engine.Stack.resolveCardBacked).
    mutating :: Bool,
    -- | CR 719.3: was this object cast as a PROTOTYPED spell? Stamped by
    -- Parun.Engine.Cast at CR 601.2b, and read by
    -- Parun.Engine.Projection.View.withPrototype, which swaps in CR 719.3b's
    -- alternative values from Parun.Types.Keyword's Prototype arm. The swap
    -- happens in the base characteristics, so a copy carries it (CR 719.2a).
    --
    -- CR 719.4 clears it everywhere but the stack and the battlefield, so it
    -- survives exactly that move (Parun.Engine.Event.Core.changeZoneAttaching).
    -- Filter.IsPrototyped reads it, beside the copiable PC.prototyped that
    -- answers for a copy (CR 719.3c / 719.3d).
    prototyped :: Bool,
    -- | CR 723.3d: was this SPELL cast as a prepare spell -- cast from the copy
    -- CR 723.3c mints -- or is it a copy of one? Stamped by Parun.Engine.Cast
    -- onto the stack incarnation, off the `preparedCopyOf` the cast copy carried
    -- before CR 601.2a's move. A spell copy carries it (CR 707.10), which is
    -- rule 723.3d's "the copy is also a prepare spell". Filter.IsPreparedSpell
    -- reads it. Per-incarnation (CR 400.7).
    castPrepared :: Bool,
    -- | CR 702.27a: was this SPELL's buyback cost paid? Stamped by
    -- Parun.Engine.Cast at CR 601.2b onto the stack incarnation.
    -- Parun.Engine.Resolve.finishSpell installs the rewrite as a replacement
    -- row rather than performing it
    -- (Parun.Engine.Replacement.installBuybackReturn), so CR 616.1 orders it
    -- against every other row watching the same move. Nothing carries it
    -- across a zone change.
    boughtBack :: Bool,
    -- | CR 707.2: this SPELL became a copy of something that was not a spell on
    -- the stack, so it announced no targets. Each slot whose text fixes a count
    -- and that is still empty is then an instance of "target" with no legal
    -- target (CR 608.2b), per Transcantation's ruling. Written by
    -- Parun.Engine.Resolve.Common.acquireChoices; nothing carries it across a
    -- zone change.
    unannounced :: Bool,
    -- | CR 702.47a: the cards spliced onto this SPELL, in the order CR 702.47b
    -- has its controller choose. Stamped by Parun.Engine.Cast at CR 601.2b.
    --
    -- The PRINTING, not the card: the card stays in its owner's hand and may
    -- be discarded or cast, and the text the spell gained is the printing's
    -- regardless. Per-incarnation (CR 702.47e).
    spliced :: Seq.Seq PrintingId.PrintingId,
    -- | CR 601.2b with CR 107.4f: how many of the Phyrexian mana symbols in
    -- the cost of the SPELL that became this permanent its controller
    -- announced they would pay 2 life for, which CR 702.150a's compleated
    -- reads. Carried across the one move CR 400.7d admits.
    phyrexianLifePaid :: Natural.Natural,
    -- | CR 107.4h with CR 601.2h and CR 602.2b: the mana that was SPENT to pay
    -- the cost of casting the SPELL that became this object (Berg Strider), or
    -- of activating the ability this object is (Forsworn Paladin). THE UNITS
    -- and not the answer to one question:
    -- Parun.Engine.Filter.View.manaSpentTagColors reads them.
    --
    -- Written by Parun.Engine.Cost.recordPayment, for the caster's payment and
    -- CR 702.132a's assisting player's alike, and only once the payment has
    -- settled, so a rejected cast (CR 734.1) records nothing. An ACTIVATION's
    -- units land on the ability object and never on its source:
    -- data/scenarios/mana-symbol's "CR 602.2a whole card: Forsworn Paladin's
    -- target gains deathtouch" case reads them there. Carried across the one
    -- move CR 400.7d admits, as `paidCosts` is.
    manaSpent :: Mana.Mana,
    -- | CR 107.3m: the value of X chosen for the SPELL that became this
    -- permanent, for its enters-the-battlefield replacement effects and
    -- triggered abilities. Read through
    -- Parun.Engine.Quantity.substituteAnnouncedX (Protean Hydra, CR 306.5b),
    -- Parun.Engine.Projection.printedRowLives (Slumbering Trudge),
    -- Parun.Engine.Resolve.Effect.runEntryEffect (Neverwinter Hydra),
    -- Parun.Engine.Engine.placeBorne (Lost in the Maze) and
    -- Parun.Engine.Condition.interveningAmounts (Jacked Rabbit).
    --
    -- A SNAPSHOT copied across the move by
    -- Parun.Engine.Event.Core.changeZoneAttaching off the departing spell's own
    -- `bindings`. NOT the permanent's own X, which rule 107.3m puts at 0, so
    -- nothing writes it into the permanent's text.
    announcedX :: Maybe Natural.Natural,
    -- | CR 107.3 / 601.2h: the pool of `manaSpent` that paid the spell's or
    -- ability's {X}, what is left once the rest of the total cost is paid
    -- (Mana.xShares), the payer's answer where the payment leaves several
    -- (Parun.Engine.Cost.recordXShares); Nothing for every object nothing paid
    -- for. Illusionary Mask's "the mana you spent on {X}" and Soul Burn's "the
    -- amount of {B} spent on X" are the readers.
    manaSpentOnX :: Maybe Mana.Mana,
    -- | CR 601.2a: the zone this spell was moved to the stack FROM (Aven
    -- Interrupter), read by Parun.Engine.Filter's WasCastFrom atom.
    --
    -- STORED, since CR 400.7 leaves the stack object no memory of the zone it
    -- left. Written TWICE for one cast, both in Parun.Engine.Cast: onto the
    -- pre-move card by `asProposed`, the state the castability gate measures,
    -- and onto the stack incarnation by `stampCastFrom`. The two must agree or
    -- a card's gate and its payment price the same spell differently.
    --
    -- Nothing for every object that was not cast, OutsideTheGame for one cast
    -- from outside the game (CR 400.11, Parun.Engine.Game.zoneOf). Carried
    -- only by CR 400.7d's move.
    castFrom :: Maybe CastOrigin.CastOrigin,
    -- | CR 400.1 / 601.2a: whose hand, library or graveyard `castFrom` was,
    -- written and carried with it: not the owner's for a copy cast from
    -- another player's (CR 707.12, 112.2a). Nothing for a shared zone.
    castFromPileOf :: Maybe PlayerId.PlayerId,
    -- | CR 400.7d / 601.2a: who cast the spell this permanent was, written by
    -- that same carry. Nothing for every other object, a spell's caster being
    -- its enteredUnder. Read by Parun.Engine.Filter's Holder.Caster.
    castBy :: Maybe PlayerId.PlayerId,
    -- | CR 116.2a / 305.1: who played this permanent as a land. Stamped as the
    -- land play's move materializes it (Parun.Engine.Event.Core's
    -- changeZoneAttaching under CarryOver.Played, and
    -- Parun.Engine.Event.Create.playFromOutside), so a CR 614.1d entry
    -- replacement sees it. Nothing for every other object; per-incarnation
    -- and NOT a copiable value (CR 707.2). Read by Holder.PlayedBy.
    landPlayedBy :: Maybe PlayerId.PlayerId,
    -- | CR 601.2b: the keyword ability that offered the cost this SPELL was
    -- cast for -- Parun.Types.CandidateCost's tag, stamped by
    -- Parun.Engine.Cast, an evoke as it was printed (Keyword.paidAsPrinted).
    -- Nothing for a printed or effect-granted cost. Read by Quantity.CastUsing
    -- (CR 702.74a, 702.109a, 702.138b, 702.152a), and once by the rules core
    -- for CR 702.96b's targetless overloaded spell
    -- (Parun.Engine.Keyword.castOverloaded).
    --
    -- `bestowed` and `prototyped` stay apart, each having its own clearing rule
    -- (CR 702.103e/f, CR 719.4).
    --
    -- Per-incarnation, save for CR 400.7d's exception, `paidCosts`'s route;
    -- Parun.Engine.Event.Entry.unlinkLostPayments clears one a copy effect
    -- overwrote as it entered (CR 607.5). NOT a copiable value (CR 707.2). A
    -- copy of the SPELL keeps evoke's, dash's and blitz's record (CR 707.10)
    -- and drops escape's and web-slinging's, not being cast (CR 702.138b,
    -- Parun.Engine.Keyword.copiedCastUsing).
    castUsing :: Maybe Keyword.Keyword,
    -- | CR 702.152b: which of the spell's instances of `castUsing` was paid
    -- for, where Parun.Types.CandidateCost's `instanced` says. Carried,
    -- cleared and copied with `castUsing`. Read by Parun.Engine.Stack's
    -- armBecame and settleEvoke and Parun.Engine.Projection.View's
    -- mintsPaidStatics.
    castInstance :: Maybe KeywordInstance.KeywordInstance,
    -- | CR 400.7: the rule-702 keyword whose ability's effect put this
    -- permanent onto the battlefield -- Malfegor Avatar's "if it was unearthed"
    -- (CR 702.84a). Stamped by Parun.Engine.Resolve.Arms.Zones's
    -- Effect.MoveToZone arm off the resolving ability's own `keyword`; Nothing
    -- for a spell that resolved or a printed ability's move. Per-incarnation and
    -- NOT a copiable value (CR 707.2). Read by Filter.EnteredUsing.
    enteredUsing :: Maybe Keyword.Keyword,
    -- | CR 400.7g: the ability an EFFECT granted this card that ALLOWED it to
    -- be cast. Stamped by Parun.Engine.Cast at CR 601.2b's announcement and
    -- turned back into a layer-6 grant on every projection of the spell by
    -- Parun.Engine.Projection.castGrantGathered, so "a spell with flashback"
    -- finds a Bolt cast under a granted flashback (Altar of the Lost).
    --
    -- Beside it, CR 611.2f's keywords a PlayerEffect.SpellsYouCast row gives
    -- the spell as it is cast (Wand of the Worldsoul's convoke), here for CR
    -- 601.2h's payment, and CR 400.7h's keywords from the exile permission it
    -- was cast under (ExilePlayPermission.keywords). A list, so two Dark
    -- Apostles' rows give two cascades.
    --
    -- Only a GRANTED one (Cast.grantedCastKeyword): a printed permission
    -- projects off the face in every zone, and stamping it here would report
    -- two instances (CR 113.2c).
    --
    -- NOT a copiable value (CR 707.2), and the STACK object's alone:
    -- newIncarnation below clears it.
    castGrants :: [Keyword.Keyword],
    -- | CR 400.7h / 601.2f: the cost changes the CR 601.3 permission this SPELL
    -- was cast under applies to its total once its targets are announced -- Mavinda,
    -- Students\' Advocate\'s "it costs {8} more to cast this way" unless it
    -- targets a creature you control. Stamped by Parun.Engine.Cast and read by
    -- Parun.Engine.Cost.selfSentences; not an ability of the spell, so a
    -- layer-6 wipe leaves it. Per-incarnation like castGrants above.
    castCostChanges :: [CostReduction.CostReduction],
    -- | CR 701.35a: this permanent is DETAINED until the next turn of each
    -- player named here. On the VICTIM, the mark naming no source. The rule
    -- fixes the duration, so the only thing to remember is WHOSE next turn
    -- (CR 109.5); a SET because two detains by different players run to two
    -- different turns. Parun.Engine.Expiry.dropAtTurnOf sweeps it.
    detainedUntil :: Set.Set PlayerId.PlayerId,
    -- | CR 701.15b: the players who have goaded this permanent, each entry
    -- running until that player's next turn (CR 701.15a) unless an effect
    -- ends it first (Parun.Engine.Goad.ungoad). A set for detainedUntil's
    -- reason (CR 701.15c, CR 701.15d). Not a Parun.Types.Designation: those
    -- marks are per-permanent and permanent, where this one is per-PLAYER
    -- and expires.
    goadedBy :: Set.Set PlayerId.PlayerId,
    -- | CR 502.3 / CR 611.2: how many of ITS CONTROLLER's next untap steps
    -- this permanent doesn't untap during (Elvish Hunter's one, Telekinesis'
    -- two); 0 for none. Counted down each such step by Engine.untapAll, for
    -- whoever controls the permanent then (Telekinesis' ruling of
    -- 2007-09-16). CR 701.43a's exert names a PLAYER instead and rides
    -- exertedBy below.
    --
    -- A COUNT of steps rather than a tally of effects: two prohibitions over
    -- the same step expire together, so the writer keeps the larger count.
    doesNotUntapFor :: Natural.Natural,
    -- | CR 701.43a: the players who have EXERTED this permanent. Read and
    -- emptied of a seat by Parun.Engine.Engine.untapAll at that seat's untap
    -- step.
    --
    -- SEPARATE from doesNotUntapFor above because this is keyed to a player
    -- and survives a control change. A SET because CR 701.43b lets a permanent
    -- be exerted more than once.
    exertedBy :: Set.Set PlayerId.PlayerId,
    -- | CR 502.3 / 611.2a: the players during whose next untap step this
    -- permanent returns to its owner's hand (Undiscovered Paradise), whoever
    -- controls it then. Emptied of a seat by Parun.Engine.Engine.untapAll at
    -- that seat's untap step. Keyed to a player because "your" in an
    -- activated ability is its activator (CR 109.5).
    returnsDuringUntap :: Set.Set PlayerId.PlayerId,
    -- | CR 602.5b: how many times each ability carrying
    -- ActivationRestriction.TimesEver has been activated. On the object, so a
    -- change of controller does not reset it, and per-incarnation (CR 400.7).
    --
    -- By VALUE, as Parun.Types.Action's Activate carries it, and COUNTED, so two
    -- equal copies may be spent once each (CR 602.5c, 113.2c). Keyed as printed
    -- before any text change (CR 612.1) and by the acquisition it came with
    -- (Parun.Engine.Projection.activatedAbilityKey).
    activatedOnce :: Map.Map (Acquisition.Acquisition, ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) Natural.Natural,
    -- | The modes each of this object's triggered and activated abilities has
    -- chosen, each with the turn (TurnRegisters.turnNumber) it was last chosen,
    -- for a remembering ModeMemory (CR 700.2b), keyed by the ability by value as
    -- activatedOnce is, as printed before any text change (CR 612.1) and under
    -- the acquisition it came with (CR 607.1c, 607.5). Written as the ability is put
    -- on the stack, so a countered instance still counts; per-incarnation (CR
    -- 400.7).
    chosenModes :: Map.Map (Acquisition.Acquisition, StackedAbility.StackedAbility) (Map.Map ModeIndex.ModeIndex Natural.Natural),
    -- | CR 702.95b: the creature this one is paired with, and the seat the
    -- soulbond ability that paired them was controlled by. Stored on BOTH
    -- creatures; Parun.Engine.Soulbond, the one writer, keeps the two rows
    -- in step.
    --
    -- NOT a copiable value (CR 707.2). newIncarnation's clear is CR 702.95e's
    -- "leaves the battlefield" for the leaver, the sweep supplying it for the
    -- creature left behind.
    paired :: Maybe Pairing.Pairing,
    -- | Alchemy's conjured duplicate (Parun.Types.ConjureCards.Duplicate): the
    -- copiable values the card was conjured with, where they are not its
    -- printing's (Parun.Engine.Event.Mint.markDuplicate). They are the card's own, so
    -- NOT per-incarnation: newIncarnation keeps them, as it keeps `source`.
    -- Read through Parun.Engine.Game.copyStampOf, beneath any copy stamp.
    duplicate :: Maybe ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 123.1: the stickers on this object, oldest first. Per-incarnation,
    -- save for CR 123.5's exception: Parun.Engine.Event.Core.changeZoneWithCause's
    -- mkObj carries them across a move into a public zone. Not copiable (CR
    -- 123.1): no ProjectedCharacteristics holds them.
    stickers :: Seq.Seq StickerPlacement.StickerPlacement
  }
  deriving (Eq, Ord, Show)

-- | CR 400.7: a new object with "no memory of, or relation to, its previous
-- existence", owned by the given player (CR 108.3), made from the given source,
-- and in the given zone since the given timestamp. Every other field holds its
-- no-memory value, so a site that builds an object writes only what it means, and
-- a field added to Object gets its neutral value here and nowhere else.
new :: PlayerId.PlayerId -> Source.Source -> Zone.Zone -> Timestamp.Timestamp -> Object
new o s z t =
  MkObject
    { owner = o,
      identity = Nothing,
      source = s,
      zone = z,
      timestamp = t,
      duplicate = Nothing,
      tapped = TapState.Untapped,
      -- CR 110.5b for a battlefield entry, CR 708.9 for a departure from one;
      -- Event.changeZoneCasting is the "otherwise".
      facing = Facing.FaceUp,
      -- CR 710.4; EntryRiders.flipped sets it anew.
      flipped = False,
      -- CR 406.3: exiled cards are kept face up by default, and every other zone
      -- is face up outright. Event.changeZoneEntering is the "exiled face down".
      exiledFaceDown = False,
      exileLookers = Set.empty,
      exiledBy = Nothing,
      revealed = Set.empty,
      exposed = False,
      damage = 0,
      damageBySource = Map.empty,
      sickness = Sickness.Sick,
      -- CR 702.30a read straight: the object that comes back came under its
      -- controller's control on that move, so the clock starts over.
      controlClock = Map.empty,
      bindings = Map.empty,
      counters = Map.empty,
      counterTimestamps = Map.empty,
      attachedTo = Nothing,
      enteredUnder = Nothing,
      chosen = ObjectChoices.empty,
      face = Nothing,
      turnedOverAt = Nothing,
      worldSince = Nothing,
      playPermissions = [],
      plotted = Nothing,
      foretold = Nothing,
      foretellCostReduction = Nothing,
      warped = Nothing,
      preparedCopyOf = Nothing,
      creator = Nothing,
      ringBearerFor = Nothing,
      planarMarker = Nothing,
      protector = Nothing,
      ventureRoom = Nothing,
      classLevel = Nothing,
      unlockedHalves = Set.empty,
      designations = Set.empty,
      designationValues = Map.empty,
      storedResults = Map.empty,
      die = Nothing,
      acquisition = Acquisition.Own,
      paidCosts = Map.empty,
      -- CR 702.104b's record is written back by nothing: rule 702.104a's ability
      -- functions only as the creature ENTERS, and the permanent it produces is
      -- the incarnation the answer was stamped on.
      tributePaid = False,
      -- CR 702.103b's record is written back by
      -- Parun.Engine.Event.Core.changeZoneAttaching's mkObj for the one move that
      -- keeps it, `paidCosts` above's route.
      bestowed = False,
      -- CR 702.140a's record is written back by nothing: rule 702.140a's ability
      -- functions only while the spell is on the stack, and CR 702.140c leaves
      -- no permanent for it to be true of.
      mutating = False,
      -- CR 719.3's record is written back by
      -- Parun.Engine.Event.Core.changeZoneAttaching's mkObj for the one move CR 719.4
      -- keeps it across, `bestowed` above's route.
      prototyped = False,
      castPrepared = False,
      -- CR 702.27a's record is written back by nothing: the move it replaces ENDS
      -- in the hand, so the card that arrives there is a new object that was
      -- never bought back.
      boughtBack = False,
      -- CR 707.2's record is written back by nothing: only a spell on the stack
      -- can become a copy that announced nothing.
      unannounced = False,
      -- CR 702.47e: "the spell loses any splice changes once it leaves the
      -- stack for any reason", and nothing writes it back.
      spliced = Seq.empty,
      -- CR 601.2b's record is written back by
      -- Parun.Engine.Event.Core.changeZoneAttaching's mkObj.
      phyrexianLifePaid = 0,
      -- CR 400.7d's exception is written back by
      -- Parun.Engine.Event.Core.changeZoneAttaching's mkObj.
      manaSpent = Mana.MkMana [],
      -- CR 107.3m's exception is written back by the move that carries it, in
      -- Parun.Engine.Event.Core.changeZoneAttaching's mkObj.
      announcedX = Nothing,
      -- An ability object never changes zones, so nothing writes it back.
      manaSpentOnX = Nothing,
      -- Nothing writes it back: no permanent reads it.
      castFrom = Nothing,
      castFromPileOf = Nothing,
      castBy = Nothing,
      -- The land play's move writes it back (Parun.Engine.Event.Core's mkObj).
      landPlayedBy = Nothing,
      -- CR 400.7d's exception is written back by
      -- Parun.Engine.Event.Core.changeZoneAttaching's mkObj.
      castUsing = Nothing,
      castInstance = Nothing,
      enteredUsing = Nothing,
      -- CR 400.7g's carry ends with the spell: the rule names the object the
      -- card became ON THE STACK, and nothing writes it back.
      castGrants = [],
      castCostChanges = [],
      -- CR 701.35a: the detained permanent that comes back is a new object, and
      -- nothing detained that one.
      detainedUntil = Set.empty,
      -- CR 701.15b: goaded is a designation a permanent has, and the object that
      -- returns is a different permanent.
      goadedBy = Set.empty,
      -- Nothing writes it back: the effect named a permanent, and the object
      -- that returns is not that permanent.
      doesNotUntapFor = 0,
      -- CR 701.43c: nobody exerted the object that comes back.
      exertedBy = Set.empty,
      -- Nothing writes it back: the effect named a permanent, and the object
      -- that returns is not that permanent.
      returnsDuringUntap = Set.empty,
      -- CR 400.7 over CR 602.5b: the object that comes back has activated
      -- nothing, so its once-only abilities are available again.
      activatedOnce = Map.empty,
      chosenModes = Map.empty,
      -- CR 702.95e's third ending said for the leaver: a creature that leaves the
      -- battlefield is unpaired, and the object that comes back was never paired
      -- with anything. Parun.Engine.Soulbond.endWhenBroken supplies the same
      -- ending for the creature LEFT BEHIND, which no incarnation of its own
      -- clears.
      paired = Nothing,
      -- CR 123.5's exception is written back by
      -- Parun.Engine.Event.Core.changeZoneWithCause's mkObj, for a public destination.
      stickers = Seq.empty
    }

-- | 'new' for an object built directly onto the stack or into the command zone
-- (an ability, an emblem, a dungeon), stamped settled under its owner, who
-- controls it. Inert rather than a CR 302.6 claim: every reader of `sickness`
-- is battlefield-gated.
newSettled :: PlayerId.PlayerId -> Source.Source -> Zone.Zone -> Timestamp.Timestamp -> Object
newSettled o s z t = (new o s z t) {sickness = Sickness.Settled o}

-- | CR 514.2 / 701.19a / 701.69a: the object with no damage marked on it.
removeDamage :: Object -> Object
removeDamage object = object {damage = 0, damageBySource = Map.empty}

-- | CR 400.7's forgetting, as one function: 'new', keeping `owner`,
-- `identity`, `source` and `duplicate`, which are not per-incarnation at all
-- (CR 108.3), and `zone` and `timestamp`, which the caller is DECIDING
-- rather than forgetting. A field added to Object is therefore reset here by
-- default; one that survives the move must be carried across below. A caller
-- overrides the rest the same way: CR 110.5b's "enters tapped", CR 708.4's
-- face-down status and CR 303.4 / 301.5e's attach-on-entry.
newIncarnation :: Object -> Object
newIncarnation object =
  (new (owner object) (source object) (zone object) (timestamp object))
    { identity = identity object,
      duplicate = duplicate object
    }
