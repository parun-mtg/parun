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
import qualified Parun.Types.ExiledCopy as ExiledCopy
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Foretelling as Foretelling
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ModeChoice as ModeChoice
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
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.ShownDie as ShownDie
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.StoredResult as StoredResult
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TrackerPlace as TrackerPlace
import qualified Parun.Types.Zone as Zone

data Object = MkObject
  { -- | CR 108.3: who owns it. Change it through Game.setOwner, which pins control first.
    owner :: PlayerId.PlayerId,
    -- | CR 108.3: which card this is, across CR 400.7; Nothing if no card represents it (CR 111.6).
    --
    -- A token an effect made a commander has one too (Parun.Engine.Commander.designateToken).
    identity :: Maybe CardIdentity.CardIdentity,
    -- | CR 110.2: the player it arrived under the control of, by default; Nothing is the owner.
    --
    -- The base a CR 613.1b effect overrides, never such an effect itself
    -- (CR 800.4c): CR 616.1b's rewrite of an entry's taker is written here.
    enteredUnder :: Maybe PlayerId.PlayerId,
    source :: Source.Source,
    -- | CR 400.1. A placeholder outside the game, where Parun.Engine.Game.zoneOf answers.
    zone :: Zone.Zone,
    tapped :: TapState.TapState,
    -- | CR 110.5: face up or face down, a spell too (CR 708.4), with CR 708.2's characteristics.
    --
    -- A seat gets the printing only through Parun.Engine.Visibility.sees
    -- (CR 708.5).
    facing :: Facing.Facing,
    -- | CR 710.2: flipped or unflipped, for as long as it is this object (CR 710.4).
    --
    -- Parun.Engine.Projection.View.stampedSnapshotOf reads it too: a merged or
    -- copying permanent goes around Parun.Engine.Game.resolveFaceFor
    -- (CR 731.2h, 707.3).
    flipped :: Bool,
    -- | CR 406.3: exiled face down, which is not `facing` (CR 110.5d).
    --
    -- (data/scenarios/exile/cr-406-3a-the-flashback-card-exiled-face-down-has-no-flashback-to-be-targeted-by.json)
    exiledFaceDown :: Bool,
    -- | CR 406.3: who may look at it while exiled face down, a CR 702.75a controller read live.
    exileLookers :: Set.Set ExileLooker.ExileLooker,
    -- | CR 406.3 / 607.2a: the player instructed to exile this card, Nothing where no one was.
    exiledBy :: Maybe PlayerId.PlayerId,
    -- | CR 701.20a: every window keeping this card revealed, which it is while any of them is live.
    revealed :: Set.Set RevealWindow.RevealWindow,
    -- | CR 701.24a: whether this object's id has reached a seat, so that a shuffle re-mints it.
    exposed :: Bool,
    -- | CR 120.3e: the damage marked on it, which CR 704.5g reads.
    --
    -- Remove it through removeDamage, which clears `damageBySource` with it.
    damage :: Natural.Natural,
    -- | CR 120.3e: the marked damage by its source, if it has one, so at most `damage` in sum.
    damageBySource :: Map.Map ObjectId.ObjectId Natural.Natural,
    -- | CR 302.6: the player it settled under, dropped when its derived controller stops matching.
    sickness :: Sickness.Sickness,
    -- | CR 702.30a: per player who came to control it, how far their window has run, if open.
    --
    -- Sampled, since control is derived (CR 613.1b) and nothing announces a
    -- change. Read it through Quantity.controlClockOf, which falls back to last
    -- known information (CR 608.2h).
    controlClock :: Map.Map PlayerId.PlayerId ControlClock.ControlClock,
    -- | CR 601.2: the choices bound while casting, by slot name; empty off the stack.
    --
    -- A resolution can outlive the object holding them:
    -- GameState.detachedBindings (CR 730.5).
    bindings :: Map.Map SlotName.SlotName Binding.Binding,
    -- | CR 122.1: the counters on this permanent, counted per kind.
    counters :: Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural,
    -- | CR 613.7c: when each kind's counters were last put on; a missing kind has `timestamp`.
    counterTimestamps :: Map.Map (CounterKind.CounterKind Keyword.Keyword) Timestamp.Timestamp,
    -- | CR 303.4b / 301.5a / 702.5d: the object or player this permanent is attached to.
    attachedTo :: Maybe Recipient.Recipient,
    -- | CR 607.2d: the choices made for this object, which a copy makes anew (CR 707.5, CR 707.6).
    chosen :: ObjectChoices.ObjectChoices,
    -- | CR 613.7d: this object's timestamp, which its static abilities' effects share (CR 613.7a).
    timestamp :: Timestamp.Timestamp,
    -- | CR 709.3b / 712.6d / 712.6e: which face it is showing, where the rules single one out.
    --
    -- Nothing for a Room permanent (CR 709.5: `unlockedHalves`), and for a
    -- merged one, whose components each show a face of their own (CR 731.2i).
    face :: Maybe CardName.CardName,
    -- | CR 701.27g: when it last turned over, one stamp per batch, unlike `timestamp` (CR 613.7g).
    turnedOverAt :: Maybe Timestamp.Timestamp,
    -- | CR 704.5k: when it last became world, maybe long after it entered (CR 613.1d).
    --
    -- Parun.Engine.Sba.sampleWorldSince must run before the state-based-action
    -- check reads it.
    worldSince :: Maybe Timestamp.Timestamp,
    -- | CR 601.3: the standing permissions to play this card, oldest first.
    playPermissions :: [ExilePlayPermission.ExilePlayPermission],
    -- | CR 702.170a: the turn this exiled card became plotted; a cast comes later (CR 702.170d).
    plotted :: Maybe Natural.Natural,
    -- | CR 702.143a: when this exiled card was foretold, carried onto the spell (CR 702.143c).
    --
    -- Apart from `exiledFaceDown`: a card already exiled face up can become
    -- foretold (CR 702.143d).
    foretold :: Maybe Foretelling.Foretelling,
    -- | CR 702.143d: what a foretell cost an effect gave takes off its mana cost; Nothing for none.
    --
    -- The reduction and not the cost, which Parun.Engine.Cost prices for the
    -- face cast (CR 712.8b).
    foretellCostReduction :: Maybe ManaCost.ManaCost,
    -- | CR 702.185b: the turn this warped card was exiled on (CR 702.185a).
    warped :: Maybe Natural.Natural,
    -- | CR 704.5e: what keeps this exiled copy of a card in existence; Nothing for any other object.
    exiledCopy :: Maybe ExiledCopy.ExiledCopy,
    -- | CR 607.1d: the object whose ability created this emblem.
    --
    -- (data/scenarios/tibalt-cosmic-impostor-s-emblem-plays-what-tibalt-exiled.json)
    creator :: Maybe ObjectId.ObjectId,
    -- | CR 701.54b: the player this is the Ring-bearer for, till control changes (CR 701.54a).
    --
    -- (data/scenarios/ring/cr-701-54b-a-clone-of-the-ring-bearer-is-not-a-ring-bearer.json)
    ringBearerFor :: Maybe PlayerId.PlayerId,
    -- | CR 901.14a: in a Grand Melee, the turn marker this plane or phenomenon was turned up under.
    planarMarker :: Maybe Natural.Natural,
    -- | CR 310.9: this battle's protector, whatever the permanent becomes (CR 310.9g).
    --
    -- Nothing is CR 704.5x's state to recover from, never the controller:
    -- CR 310.12a wants an opponent.
    protector :: Maybe PlayerId.PlayerId,
    -- | CR 309.4: the room this dungeon's venture marker is on, its `owner`'s marker (CR 309.3).
    ventureRoom :: Maybe RoomIndex.RoomIndex,
    -- | CR 717.2b: this permanent's level; Nothing is none, which is read as 1 (CR 717.2d).
    --
    -- (data/scenarios/class/cr-717-2b-levels-are-not-a-copiable-characteristic.json)
    classLevel :: Maybe ClassLevel.ClassLevel,
    -- | CR 709.5c: the halves unlocked, by position: a name would change with the Room copied.
    unlockedHalves :: Set.Set RoomHalf.RoomHalf,
    -- | Every designation this permanent has, neither abilities nor copiable.
    designations :: Set.Set Designation.Designation,
    -- | CR 701.37c: the X this permanent became monstrous with, absent for a mark with no number.
    designationValues :: Map.Map Designation.Designation Natural.Natural,
    -- | The side of each permanent its controller put this creature to (Problematic Volcano).
    sides :: Map.Map ObjectId.ObjectId SeatSide.SeatSide,
    -- | CR 706.8a: the die results stored on it, by the storing ability's acquisition (CR 706.8c).
    --
    -- (data/scenarios/copy/cr-607-5-vesuvan-doppelganger-recopying-a-centaur-sees-none-of-its-stored-results.json)
    storedResults :: Map.Map Acquisition.Acquisition (Map.Map StoredResult.StoredResult Natural.Natural),
    -- | The marks on the tracker printed on it, by the marking ability's acquisition (CR 607.5).
    --
    -- (data/scenarios/bucket-list-copied-by-mirage-mirror-starts-with-an-empty-list-each-time.json)
    tracker :: Map.Map Acquisition.Acquisition (Map.Map (TrackerPlace.TrackerPlace PlayerId.PlayerId Natural.Natural) Natural.Natural),
    -- | The die this permanent is and the result it shows (Pippa, Duchess of Dice).
    die :: Maybe (ShownDie.ShownDie Natural.Natural),
    -- | CR 607.5: the acquisition of its copy binding's abilities, Own for those it entered with.
    acquisition :: Acquisition.Acquisition,
    -- | CR 601.2b: how often each instance of a keyword's optional additional cost was paid.
    --
    -- The ith entry in KeywordInstance order is the ith instance's, the ordinal
    -- Parun.Engine.Keyword.perPayment mints its triggers by (CR 702.33b,
    -- CR 702.157b).
    --
    -- (data/scenarios/cast/cr-707-2-a-clone-of-a-paid-mage-makes-no-token.json)
    paidCosts :: Map.Map Keyword.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Natural),
    -- | CR 702.104b: whether tribute was paid, whatever later becomes of the +1/+1 counters.
    tributePaid :: Bool,
    -- | CR 702.103b: whether it is bestowed, whose modifications every projection mints anew.
    --
    -- Every ending must clear it: CR 702.103e's illegal target, CR 702.103f's
    -- unattachment and CR 702.103g's phasing in.
    --
    -- (data/scenarios/copy/cr-702-103c-a-copy-of-a-bestowed-rollicker-resolves-as-a-token-aura-attached-to-.json,
    -- data/scenarios/phasing/cr-702-103g-a-bestowed-aura-that-phases-in-unattached-is-a-creature-again.json)
    bestowed :: Bool,
    -- | CR 702.140a: whether this spell is a mutating creature spell still (CR 702.140b).
    mutating :: Bool,
    -- | CR 719.3: whether it was cast prototyped, on the stack or the battlefield alone (CR 719.4).
    --
    -- A copy answers by its copiable ProjectedCharacteristics.prototyped
    -- instead (CR 719.3c / 719.3d).
    prototyped :: Bool,
    -- | CR 723.3d: whether this spell was cast as a prepare spell or is a copy of one.
    castPrepared :: Bool,
    -- | CR 702.27a: whether this spell's buyback cost was paid.
    boughtBack :: Bool,
    -- | CR 707.2: it copied a nonspell, so an empty fixed-count slot is illegal (CR 608.2b).
    unannounced :: Bool,
    -- | CR 702.47a: the printings spliced onto this spell, in the order chosen (CR 702.47b).
    spliced :: Seq.Seq PrintingId.PrintingId,
    -- | CR 101.2 / 500.7: the player this spell can't cause to take extra turns (CastOffer.withoutExtraTurns).
    extraTurnsWithheldFrom :: Maybe PlayerId.PlayerId,
    -- | CR 601.2b: how many of its spell's Phyrexian symbols (CR 107.4f) life was announced for.
    phyrexianLifePaid :: Natural.Natural,
    -- | CR 601.2h / 602.2b: the mana spent on this spell or ability, or on the spell it was.
    --
    -- An activation's units land on the ability object, never on its source.
    --
    -- (data/scenarios/mana-symbol/cr-602-2a-whole-card-forsworn-paladin-s-target-gains-spending.json)
    manaSpent :: Mana.Mana,
    -- | CR 107.3m: the X chosen for the spell that became this permanent, for its enters abilities.
    --
    -- Not the permanent's own X, which is 0: never write it into the
    -- permanent's text.
    announcedX :: Maybe Natural.Natural,
    -- | CR 107.3 / 601.2h: the part of `manaSpent` that paid {X}, Nothing where nothing was paid.
    manaSpentOnX :: Maybe Mana.Mana,
    -- | CR 601.2a: the zone this spell was cast from, or that its permanent's was (CR 400.7d).
    --
    -- Parun.Engine.Cast writes it twice for one cast, in `asProposed` and
    -- `stampCastFrom`: the two must agree, or the castability gate and the
    -- payment price the spell differently.
    castFrom :: Maybe CastOrigin.CastOrigin,
    -- | CR 400.1 / 601.2a: whose hand, library or graveyard `castFrom` was, Nothing if shared.
    castFromPileOf :: Maybe PlayerId.PlayerId,
    -- | CR 400.7d / 601.2a: who cast the spell this permanent was; for a spell, `enteredUnder`.
    castBy :: Maybe PlayerId.PlayerId,
    -- | CR 601.2: how each player's cards changed in number as this spell was cast, less the 0s.
    --
    -- Counted by Parun.Engine.CardAdvantage.
    cardsOverCast :: Map.Map PlayerId.PlayerId Integer,
    -- | CR 116.2a / 305.1: who played this permanent as a land.
    landPlayedBy :: Maybe PlayerId.PlayerId,
    -- | CR 601.2b: the keyword ability whose cost this spell was cast for, if a keyword's.
    castUsing :: Maybe Keyword.Keyword,
    -- | CR 702.152b: which of the spell's instances of `castUsing` was paid for.
    castInstance :: Maybe KeywordInstance.KeywordInstance,
    -- | CR 400.7: the keyword whose ability's effect put this permanent onto the battlefield.
    enteredUsing :: Maybe Keyword.Keyword,
    -- | CR 400.7g: the keywords effects granted it as it was cast (CR 611.2f, CR 400.7h).
    --
    -- A list, since two equal grants give two instances.
    --
    -- Only granted ones: a printed permission projects off the face in every
    -- zone, and stamping it here would report two instances (CR 113.2c).
    castGrants :: [Keyword.Keyword],
    -- | CR 400.7h / 601.2f: the cost changes of the CR 601.3 permission this spell was cast under.
    castCostChanges :: [CostReduction.CostReduction],
    -- | CR 701.35a: the players until whose next turn this permanent is detained.
    detainedUntil :: Set.Set PlayerId.PlayerId,
    -- | CR 701.15b: the players who have goaded it, each until their next turn (CR 701.15a).
    goadedBy :: Set.Set PlayerId.PlayerId,
    -- | Keyword.Motivate: the players who have paid its motivate cost, for as long as it stays.
    motivatedBy :: Set.Set PlayerId.PlayerId,
    -- | CR 502.3 / CR 611.2: how many of its controller's next untap steps it doesn't untap in.
    --
    -- Steps and not effects: two prohibitions over one step expire together, so
    -- keep the larger count. Whoever controls it at each step (Telekinesis'
    -- ruling, 2007-09-16).
    doesNotUntapFor :: Natural.Natural,
    -- | CR 701.43a: the players who have exerted it, each until their next untap step.
    exertedBy :: Set.Set PlayerId.PlayerId,
    -- | CR 502.3 / 611.2a: the players in whose next untap step it returns to its owner's hand.
    returnsDuringUntap :: Set.Set PlayerId.PlayerId,
    -- | CR 602.5b: how often each TimesEver ability was activated, by its printed value (CR 612.1).
    activatedOnce :: Map.Map (Acquisition.Acquisition, ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) Natural.Natural,
    -- | CR 700.2b: the modes each ability has chosen and when, keyed as `activatedOnce` is.
    --
    -- Written as the ability is put on the stack, so a countered instance still
    -- counts.
    chosenModes :: Map.Map (Acquisition.Acquisition, StackedAbility.StackedAbility) (Map.Map ModeIndex.ModeIndex (Set.Set ModeChoice.ModeChoice)),
    -- | CR 702.95b: the permanent it is paired with, and whose soulbond ability paired them.
    --
    -- Stored on both permanents: only Parun.Engine.Soulbond may write it.
    paired :: Maybe Pairing.Pairing,
    -- | A conjured duplicate's or a specialized card's own copiable values, beneath any copy stamp; kept across CR 400.7.
    duplicate :: Maybe ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 123.1: the stickers on it, oldest first, kept on a move into a public zone (CR 123.5).
    stickers :: Seq.Seq StickerPlacement.StickerPlacement
  }
  deriving (Eq, Ord, Show)

-- | CR 400.7: a new object with no memory of a previous existence. A field
-- added to Object gets its neutral value here and nowhere else.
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
      facing = Facing.FaceUp,
      flipped = False,
      exiledFaceDown = False,
      exileLookers = Set.empty,
      exiledBy = Nothing,
      revealed = Set.empty,
      exposed = False,
      damage = 0,
      damageBySource = Map.empty,
      sickness = Sickness.Sick,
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
      exiledCopy = Nothing,
      creator = Nothing,
      ringBearerFor = Nothing,
      planarMarker = Nothing,
      protector = Nothing,
      ventureRoom = Nothing,
      classLevel = Nothing,
      unlockedHalves = Set.empty,
      designations = Set.empty,
      designationValues = Map.empty,
      sides = Map.empty,
      storedResults = Map.empty,
      tracker = Map.empty,
      die = Nothing,
      acquisition = Acquisition.Own,
      paidCosts = Map.empty,
      tributePaid = False,
      bestowed = False,
      mutating = False,
      prototyped = False,
      castPrepared = False,
      boughtBack = False,
      unannounced = False,
      spliced = Seq.empty,
      extraTurnsWithheldFrom = Nothing,
      phyrexianLifePaid = 0,
      manaSpent = Mana.MkMana [],
      announcedX = Nothing,
      manaSpentOnX = Nothing,
      castFrom = Nothing,
      castFromPileOf = Nothing,
      castBy = Nothing,
      cardsOverCast = Map.empty,
      landPlayedBy = Nothing,
      castUsing = Nothing,
      castInstance = Nothing,
      enteredUsing = Nothing,
      castGrants = [],
      castCostChanges = [],
      detainedUntil = Set.empty,
      goadedBy = Set.empty,
      motivatedBy = Set.empty,
      doesNotUntapFor = 0,
      exertedBy = Set.empty,
      returnsDuringUntap = Set.empty,
      activatedOnce = Map.empty,
      chosenModes = Map.empty,
      paired = Nothing,
      stickers = Seq.empty
    }

-- | 'new' for an object built directly onto the stack or into the command zone,
-- stamped settled under its owner. No CR 302.6 claim: every reader of
-- `sickness` is battlefield-gated.
newSettled :: PlayerId.PlayerId -> Source.Source -> Zone.Zone -> Timestamp.Timestamp -> Object
newSettled o s z t = (new o s z t) {sickness = Sickness.Settled o}

-- | CR 514.2 / 701.19a / 701.69a: the object with no damage marked on it.
removeDamage :: Object -> Object
removeDamage object = object {damage = 0, damageBySource = Map.empty}

-- | CR 728.1: a permanent left on the battlefield as the game restarts, less what
-- effects of the old game that are stored on it were still doing.
endEffects :: Object -> Object
endEffects object =
  object
    { playPermissions = [],
      revealed = Set.empty,
      detainedUntil = Set.empty,
      goadedBy = Set.empty,
      doesNotUntapFor = 0,
      exertedBy = Set.empty,
      returnsDuringUntap = Set.empty
    }

-- | CR 400.7's forgetting: 'new', keeping what is not per-incarnation
-- (CR 108.3) and the `zone` and `timestamp` the caller decides. A field added
-- to Object is reset here by default; one that survives a move is carried in
-- Parun.Engine.Event.Core's mkObj, for CR 400.7d or CR 123.5.
newIncarnation :: Object -> Object
newIncarnation object =
  (new (owner object) (source object) (zone object) (timestamp object))
    { identity = identity object,
      duplicate = duplicate object
    }
