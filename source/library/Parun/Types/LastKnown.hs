{-# LANGUAGE Safe #-}

module Parun.Types.LastKnown where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CastOrigin as CastOrigin
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.ControlClock as ControlClock
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.Zone as Zone

-- | CR 608.2h: what an object WAS, filed under the id it had while it existed.
-- Written by the one zone-change funnel
-- (Parun.Engine.Event.Core.changeZoneAttaching) as the object ceases, from the
-- same pre-move state the GameEvent.Moved snapshot is taken against.
--
-- More than the projected characteristics, because control, counters,
-- attachments and the rest are not characteristics (CR 109.3) and cannot be
-- recovered from them.
--
-- Every field STRICT (!): entries are never pruned, so an unforced field would
-- be a thunk retaining the whole pre-move GameState for the rest of the game.
data LastKnown = MkLastKnown
  { characteristics :: !ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 110.2 / 613.1b: the PROJECTED controller as the object left, which is
    -- not its owner -- layer 2 can have moved it. A permanent stolen by Control
    -- Magic was controlled by the thief right up to the moment it died, and
    -- CR 603.3a hands that player its trigger.
    controller :: !PlayerId.PlayerId,
    -- | CR 108.3: who OWNED it as it ceased, for an intervening "if" asking
    -- where a permanent came from (Parun.Engine.Quantity's EnteredFrom and
    -- WasCastFrom) of an entrant CR 603.4 re-checks after it has died: CR
    -- 400.3's "your graveyard" is an owner's. data/scenarios/condition's "CR
    -- 608.2i the entrant killed between the two checks still grows the Knight"
    -- proves it is ANSWERABLE; WHICH player it names is a regression fence, the
    -- Knight's clause reading every player's graveyard.
    owner :: !PlayerId.PlayerId,
    -- | CR 608.2h: what KIND of object it was and the card behind it -- the same
    -- Object.source the live object carried, copied as it ceased.
    source :: !Source.Source,
    -- | CR 122.1: the counters that were on it, per kind (Promising Duskmage's
    -- "if it had a +1/+1 counter on it"). Not redundant with `characteristics`,
    -- which folds a +1/+1 counter into power and toughness (CR 613.4c) just as
    -- it does a pump.
    counters :: !(Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural),
    -- | CR 123.1: the stickers that were on it -- the same Object.stickers the
    -- live object carried, resolved by Count.lastKnownView. Not copiable (CR
    -- 123.1), so not in `characteristics`. _____ Balls of Fire destroyed in
    -- response (Parun.StickerSpec) is the proof.
    stickers :: !(Seq.Seq StickerPlacement.StickerPlacement),
    -- | CR 707.2: the COPIABLE values as the object left, for a copy effect
    -- that names a permanent already gone (Watchful Radstag).
    --
    -- Not derivable from the projection, whose counters and pumps are not
    -- copied, nor from `source`, which knows neither which face was up nor
    -- whether the object was ITSELF a copy. A back face's keeps its front's
    -- mana value, for a double-faced token copy
    -- (Parun.Engine.Event.Copy.copiedToken).
    copiable :: !ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 707.8a: its other face's copiable values, which a token copying it
    -- after it has left shows once it turns. Nothing where
    -- Parun.Engine.Event.Copy.liveCopiedToken finds none.
    turned :: !(Maybe ProjectedCharacteristics.ProjectedCharacteristics),
    -- | CR 707.8a: the face it showed, which a token copying it after it has
    -- left enters with up. Nothing for its front face, and where `turned` is.
    face :: !(Maybe CardName.CardName),
    -- | CR 303.4b / 301.5a: the permanents that were attached TO it as it left,
    -- swept off the battlefield by Parun.Engine.Game.attachments as the object
    -- ceased, each beside itself as it stood then, since a bestowed Aura stops
    -- being one as its host leaves (CR 702.103f).
    --
    -- CR 603.10a's look-back for LeavingPermanent.Attached, and CR 608.2h's for
    -- AttachedToBound and Parun.Engine.Count.lastAttached. On the HOST because
    -- the SBA batch that kills it buries an Aura (CR 704.5m) and clears an
    -- Equipment's link (CR 704.5n) before CR 117.5 places any trigger, and the
    -- Equipment, still standing, files no record of its own. Proved by
    -- Parun.ZoneTriggerSpec's Skullclamp and ScreamsFromWithin groups, and by
    -- data/scenarios/aura's Rhuk, Hexgold Nabber and Fumble scenarios.
    attached :: !(Map.Map ObjectId.ObjectId ObjectSnapshot.ObjectSnapshot),
    -- | CR 303.4b: the object or player it was attached to as it left, the
    -- other direction of `attached` above; Nothing where there was none. What
    -- "enchanted creature" and "enchanted player" mean to an ability whose Aura
    -- has already gone (CR 608.2h, 113.7a, 603.10a). data/scenarios/aura's
    -- Bewitching Leechcraft scenario proves it.
    host :: !(Maybe Recipient.Recipient),
    -- | CR 607.2d: the choices made for it, for an ability whose source chose
    -- and then left (Parun.Engine.SourceContext.choicesOf).
    -- Parun.EntryReplacementSpec's Stuffy Doll proves it.
    chosen :: !ObjectChoices.ObjectChoices,
    -- | CR 607.5: the acquisition of the abilities it had as it left --
    -- Game.acquisitionOf, for what a leave trigger refers to.
    acquisition :: !Acquisition.Acquisition,
    -- | CR 508.1k: was it attacking as it left (Game.isAttacking)? CR 506.4
    -- takes a departed creature out of combat, so no live read answers. Garna,
    -- Bloodfist of Keld's "draw a card if it was attacking". What it was
    -- attacking is `attackTarget` below, because CR 506.4c separates the two.
    attacking :: !Bool,
    -- | CR 506.5 / 506.6 / 608.2h: among which attackers it was attacking alone
    -- as it left (Game.attackingAloneAmong).
    attackingAlone :: !(Set.Set AloneAmong.AloneAmong),
    -- | CR 702.49c: WHAT it was attacking as it left, through
    -- Game.attackTargetOf. Nothing when it was not attacking, and Nothing when
    -- it was attacking nothing (CR 506.4c). Parun.BattleSpec's Ninja returning
    -- a Piker whose Siege was stolen proves it.
    attackTarget :: !(Maybe AttackTarget.AttackTarget),
    -- | CR 509.1g: the attackers it was blocking as it left (Game.blockingOf).
    -- Nothing when it was not blocking, and an empty set when every attacker it
    -- blocked had left combat (Combat.blockingNothing). CR 506.4 takes a
    -- departed creature out of combat, so no live read answers Guildsworn
    -- Prowler's intervening "if", nor a dead blocker's (CR 603.10a).
    blocking :: !(Maybe (Set.Set ObjectId.ObjectId)),
    -- | CR 506.5 / 608.2h: was it blocking alone as it left
    -- (Game.isBlockingAlone).
    blockingAlone :: !Bool,
    -- | CR 702.22c: the creatures still attacking in its band as it left,
    -- through Game.bandmatesOf, read off TurnRegisters.combat before the object
    -- ceased: CR 506.4 then takes it out of combat, emptying the live read, and
    -- Combat.bands cannot tell that departure from an earlier removal (CR
    -- 702.22f). The scenario
    -- urzas-engine-destroyed-in-response-still-gives-trample-to-its-band is the
    -- proof.
    bandmates :: !(Set.Set ObjectId.ObjectId),
    -- | CR 310.9a: which player protected it as it left, and Nothing for
    -- everything that is not a battle. CR 508.5's second sentence asks it of a
    -- battle removed from combat (Parun.Engine.Defender.playerOf).
    protector :: !(Maybe PlayerId.PlayerId),
    -- | CR 400.7d: the optional additional costs paid for the spell that became
    -- it -- Object.paidCosts as it left. Not a characteristic, and gone with the
    -- object, but CR 702.175a's trigger still asks after it on resolution.
    paidCosts :: !(Map.Map Keyword.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Natural)),
    -- | CR 400.7d / 608.2h: the keyword whose cost the spell that became it was
    -- cast for -- Object.castUsing as it left, `paidCosts`' sibling.
    -- data/scenarios/karai-future-of-the-foot-still-returns-the-card-to-the-
    -- battlefield-after-she-dies.json is the proof.
    castUsing :: !(Maybe Keyword.Keyword),
    -- | CR 601.2a / 608.2h: the zone it, or the spell that became it (CR 400.7d),
    -- was cast from -- Object.castFrom as it left.
    -- data/scenarios/emrakul-the-world-anew-takes-no-damage-from-a-gone-permanent-cast-this-turn.json
    -- is the proof.
    castFrom :: !(Maybe CastOrigin.CastOrigin),
    -- | CR 702.47a / 608.2h: the cards spliced onto the spell it was --
    -- Object.spliced as it left, which CR 702.47e strips from what follows but
    -- not from what the spell was; Minamo's Meddling's scenario proves it.
    spliced :: !(Seq.Seq PrintingId.PrintingId),
    -- | CR 115.1 / 608.2h: its targets by slot as it left the stack --
    -- Projection.targetSlotsOfStackObject, empty off the stack. What a spell
    -- countered under Sorcerer Class's trigger still aims at as it deals the
    -- damage (DamageEvent.dealtByTargets); the scenario
    -- imodane-the-pyrohammer-triggers-for-damage-its-countered-spell-still-deals
    -- is the proof.
    targets :: !(Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)),
    -- | CR 400.7 / 608.2h: the keyword whose ability put it onto the battlefield
    -- -- Object.enteredUsing as it left, for Malfegor Avatar's "is exiled, if it
    -- was unearthed".
    enteredUsing :: !(Maybe Keyword.Keyword),
    -- | CR 719.3d: was it a permanent that was a prototyped spell --
    -- Object.prototyped as it left. Not a characteristic, so a face-down one's
    -- `characteristics` above cannot say; Count.lastKnownView reads it.
    prototyped :: !Bool,
    -- | CR 107.3m: the X announced for the spell that became it --
    -- Object.announcedX as it left, so an enters-the-battlefield ability whose
    -- source is already gone still reads it (Game.announcedXOf).
    announcedX :: !(Maybe Natural.Natural),
    -- | CR 601.2h / 608.2h: the mana spent to cast it -- Object.manaSpent as it
    -- left, so a cast trigger whose spell was countered still reads it (Muse
    -- Seeker's ruling). data/scenarios/muse-seeker-reads-the-mana-spent-on-a-
    -- countered-spell.json is the proof.
    manaSpent :: !Mana.Mana,
    -- | CR 107.3 / 608.2h: Object.manaSpentOnX as it left, `manaSpent`'s
    -- sibling.
    manaSpentOnX :: !(Maybe Mana.Mana),
    -- | CR 700.2b / 113.7a: the modes its abilities had chosen --
    -- Object.chosenModes as it left, so a trigger whose source is gone before
    -- CR 603.3 places it still bars them (Parun.Engine.Engine.placeBorne).
    chosenModes :: !(Map.Map (Acquisition.Acquisition, StackedAbility.StackedAbility) (Map.Map ModeIndex.ModeIndex Natural.Natural)),
    -- | CR 702.30a: how far each player's echo window had run on it
    -- (Object.controlClock). For CR 608.2a's re-check of echo's intervening
    -- "if": the rule never asks for the permanent to be on the battlefield, so
    -- one that left in response still owes its controller the choice.
    controlClock :: !(Map.Map PlayerId.PlayerId ControlClock.ControlClock),
    -- | CR 400.1: the zone it was in as it ceased, so a reader can tell a
    -- permanent's record (CR 109.2) from a card's or a spell's -- CR 804.2's
    -- ability is a permanent's alone (Parun.Engine.Projection.View).
    zone :: !Zone.Zone,
    -- | CR 113.6 / 113.6p: where its abilities that state no zone functioned as
    -- it ceased (Parun.Engine.Vanguard.homeZoneOf), which `zone` alone cannot say
    -- once the object is gone.
    home :: !Zone.Zone,
    -- | CR 400.1: whose library, hand or graveyard held it as it ceased --
    -- Nothing off those zones. LeavesZoneTrigger's `whose` reads it.
    pile :: !(Maybe PlayerId.PlayerId),
    -- | CR 611.3a / 608.2h: the "as long as" clauses of its granted activated
    -- abilities that did not hold as it left (Parun.Types.ActivatedAbility's
    -- `condition`), so Count.lastKnownView leaves those abilities out. Not
    -- recoverable from `characteristics`, which carries each ability with its
    -- clause unasked, and no board is left afterwards to ask it against.
    -- data/scenarios/zone-trigger's Synthetic Hollow Audit pair, a Villainous
    -- Ogre dying with and without a Demon, is the proof.
    lapsedGrants :: !(Set.Set Condition.Condition),
    -- | CR 110.5: was it tapped -- Game.isTapped as it left. A status, so no
    -- characteristic (CR 109.3); Count.lastKnownView reads it.
    tapped :: !Bool,
    -- | CR 110.5 / 708.2: was it a face-down permanent --
    -- Game.isFaceDownPermanent as it left. A status, `tapped`'s sibling; what
    -- Cryptic Pursuit's "whenever a face-down creature you control dies" asks
    -- (data/scenarios/cryptic-pursuit).
    faceDown :: !Bool,
    -- | CR 608.2h / 701.60b: the designations it had -- Object.designations as
    -- it left. Not a characteristic, and per-incarnation (CR 400.7); what Agency
    -- Coroner's "if the sacrificed creature was suspected" asks
    -- (data/scenarios/agency-coroner-draws-two-for-a-suspected-sacrifice-and-one-otherwise.json).
    designations :: !(Set.Set Designation.Designation),
    -- | CR 701.37c / 608.2h: the value each designation was set with --
    -- Object.designationValues as it left, `designations`' sibling. What Hydra
    -- Broodmaster's trigger reads once the Broodmaster is gone
    -- (data/scenarios/counter-keyword-trigger/cr-608-2h-hydra-broodmaster-destroyed-in-response-still-makes-two-2-2-hydras.json).
    designationValues :: !(Map.Map Designation.Designation Natural.Natural),
    -- | CR 701.15b / 608.2h: the players who had goaded it -- Object.goadedBy as
    -- it left; `characteristics` carries the projected PC.goadedBy. What Baeloth
    -- Barrityl, Entertainer's dies trigger asks (data/scenarios/goad).
    goadedBy :: !(Set.Set PlayerId.PlayerId),
    -- | CR 903.3 / 608.2h: was it a commander -- Parun.Engine.Commander.isCommander
    -- as it left, the designation being the card's and the record holding no
    -- identity. What My Champion Stands Supreme's "when your commander leaves the
    -- battlefield" asks (data/scenarios/archenemy).
    commander :: !Bool,
    -- | CR 400.7d / 702.82b: what its bindings recorded of the costs paid for the
    -- spell it was and of what it devoured -- Binding.permanentRecord as it left,
    -- which an ability it triggers after it is gone carries
    -- (Parun.Engine.Event.Trigger.bearerRecord).
    record :: !(Map.Map SlotName.SlotName Binding.Binding),
    -- | CR 106.7 / 608.2h: the types of mana the permanent could produce as it
    -- left (Parun.Engine.Production.couldProduce), empty off the battlefield.
    -- Not recoverable from the fields above: an ability's "if" and its count ask
    -- the board it was on
    -- (docs/decisions/when-a-departed-lands-could-produce-is-measured.md).
    couldProduce :: !(Set.Set ManaType.ManaType),
    -- | Alchemy's "perpetually": the stored effects that followed it
    -- (Parun.Engine.Expiry.following), oldest first, which have since moved on
    -- to what it became. Parun.Engine.PlayerView.knownHand tells two copies of a
    -- card apart by them.
    perpetual :: ![ContinuousEffect.ContinuousEffect Card.Card],
    -- | CR 701.24a: the object this library card became where it lay
    -- (Parun.Engine.Event.Reveal.remint), which no logged move names; Nothing
    -- for an object that left its zone. Parun.Engine.Game.currentIncarnations
    -- follows it.
    remintedAs :: !(Maybe ObjectId.ObjectId)
  }
  deriving (Eq, Ord, Show)
