{-# LANGUAGE Safe #-}

module Parun.Types.LastKnown where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardIdentity as CardIdentity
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
import qualified Parun.Types.ModeChoice as ModeChoice
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.TrackerPlace as TrackerPlace
import qualified Parun.Types.Zone as Zone

-- | CR 608.2h: what an object WAS, filed under the id it had while it existed,
-- from the same pre-move state the GameEvent.Moved snapshot is taken against.
--
-- Every field STRICT (!): entries are never pruned, so an unforced field would
-- be a thunk retaining the whole pre-move GameState for the rest of the game.
data LastKnown = MkLastKnown
  { characteristics :: !ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 110.2 / 613.1b: the PROJECTED controller as it left, who gets its trigger (CR 603.3a).
    controller :: !PlayerId.PlayerId,
    -- | CR 108.3: who OWNED it as it ceased.
    --
    -- (data/scenarios/condition's "the entrant killed between the two checks")
    owner :: !PlayerId.PlayerId,
    -- | CR 608.2h: the same Object.source the live object carried.
    source :: !Source.Source,
    -- | CR 122.1: its counters, which `characteristics` folds into power and toughness (CR 613.4c).
    counters :: !(Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural),
    -- | CR 123.1: the stickers that were on it, which are not copiable.
    --
    -- (data/scenarios/sticker/cr-608-2h-balls-of-fire-destroyed-in-response-still-deals-bob-1-for-otter.json)
    stickers :: !(Seq.Seq StickerPlacement.StickerPlacement),
    -- | The artist and the expansion symbol an effect had given it, no characteristics (CR 109.3).
    --
    -- (data/scenarios/brushstroke-paintermage-s-artist-is-still-a-creature-s-as-it-dies.json)
    printedChanges :: !(Map.Map PrintedQuality.PrintedQuality Text.Text),
    -- | CR 707.2: the COPIABLE values as the object left.
    --
    -- Not derivable from the projection, whose counters and pumps are not
    -- copied, nor from `source`, which knows neither which face was up nor
    -- whether the object was ITSELF a copy.
    copiable :: !ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 707.8a: its other face's copiable values, for a token copying it after it has left.
    turned :: !(Maybe ProjectedCharacteristics.ProjectedCharacteristics),
    -- | CR 707.8a: the face it showed; Nothing for its front face, and where `turned` is.
    face :: !(Maybe CardName.CardName),
    -- | CR 303.4b / 301.5a: the permanents attached TO it as it left, each as it stood then.
    --
    -- On the HOST because the SBA batch that kills it buries an Aura
    -- (CR 704.5m) and clears an Equipment's link (CR 704.5n) before CR 117.5
    -- places any trigger, and the Equipment, still standing, files no record of
    -- its own.
    -- (data/scenarios/leaves-trigger/cr-704-5f-the-printed-1-1-kills-the-equipped-creature-and-the-trigger-still-fires.json,
    -- data/scenarios/aura's Rhuk, Hexgold
    -- Nabber scenario)
    attached :: !(Map.Map ObjectId.ObjectId ObjectSnapshot.ObjectSnapshot),
    -- | CR 303.4b: the object or player it was attached to as it left.
    --
    -- (data/scenarios/aura's Bewitching Leechcraft scenario)
    host :: !(Maybe Recipient.Recipient),
    -- | CR 607.2d: the choices made for it. (Parun.EntryReplacementSpec's Stuffy Doll case)
    chosen :: !ObjectChoices.ObjectChoices,
    -- | CR 608.2h: Object.tracker as it left.
    --
    -- (data/scenarios/a-second-instant-finds-bucket-list-already-full-and-draws-one-more.json)
    tracker :: !(Map.Map Acquisition.Acquisition (Map.Map (TrackerPlace.TrackerPlace PlayerId.PlayerId Natural.Natural) Natural.Natural)),
    -- | CR 607.5: the acquisition of the abilities it had as it left.
    acquisition :: !Acquisition.Acquisition,
    -- | CR 508.1k: was it attacking as it left, even attacking nothing (CR 506.4c).
    attacking :: !Bool,
    -- | CR 506.5 / 506.6 / 608.2h: among which attackers it was attacking alone as it left.
    attackingAlone :: !(Set.Set AloneAmong.AloneAmong),
    -- | CR 702.49c: WHAT it was attacking as it left, if anything (CR 506.4c).
    --
    -- (data/scenarios/battle/cr-506-4c-whole-cards-a-ninja-returning-a-piker-whose-siege-was-stolen-attacks-not.json)
    attackTarget :: !(Maybe AttackTarget.AttackTarget),
    -- | CR 509.1g: the attackers it was blocking as it left; Nothing when it was not blocking.
    --
    -- Empty when every attacker it blocked had left combat
    -- (Combat.blockingNothing).
    blocking :: !(Maybe (Set.Set ObjectId.ObjectId)),
    -- | CR 506.5 / 608.2h: was it blocking alone as it left.
    blockingAlone :: !Bool,
    -- | CR 702.22c: the creatures still attacking in its band as it left.
    --
    -- Read before the object ceased: Combat.bands cannot tell that departure
    -- from an earlier removal (CR 702.22f).
    -- (urzas-engine-destroyed-in-response-still-gives-trample-to-its-band)
    bandmates :: !(Set.Set ObjectId.ObjectId),
    -- | CR 310.9a: which player protected it as it left; Nothing for everything but a battle.
    protector :: !(Maybe PlayerId.PlayerId),
    -- | CR 400.7d: the optional additional costs paid for the spell that became it.
    paidCosts :: !(Map.Map Keyword.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Natural)),
    -- | CR 400.7d / 608.2h: the keyword whose cost the spell that became it was cast for.
    --
    -- (data/scenarios/karai-future-of-the-foot-still-returns-the-card-to-the-battlefield-after-she-dies.json)
    castUsing :: !(Maybe Keyword.Keyword),
    -- | CR 601.2a / 608.2h: the zone it, or the spell that became it (CR 400.7d), was cast from.
    --
    -- (data/scenarios/emrakul-the-world-anew-takes-no-damage-from-a-gone-permanent-cast-this-turn.json)
    castFrom :: !(Maybe CastOrigin.CastOrigin),
    -- | CR 702.47a / 608.2h: the cards spliced onto the spell it was (CR 702.47e).
    --
    -- (data/scenarios/minamos-meddling-discards-every-card-sharing-a-name-spliced-onto-the-countered-spell.json)
    spliced :: !(Seq.Seq PrintingId.PrintingId),
    -- | CR 115.1 / 608.2h: its targets by slot as it left the stack; empty off the stack.
    --
    -- (imodane-the-pyrohammer-triggers-for-damage-its-countered-spell-still-deals)
    targets :: !(Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)),
    -- | CR 400.7 / 608.2h: the keyword whose ability put it onto the battlefield.
    enteredUsing :: !(Maybe Keyword.Keyword),
    -- | CR 719.3d: was it a prototyped permanent; face down, its `characteristics` cannot say.
    prototyped :: !Bool,
    -- | CR 107.3m: the X announced for the spell that became it.
    announcedX :: !(Maybe Natural.Natural),
    -- | CR 601.2h / 608.2h: the mana spent to cast it.
    --
    -- (data/scenarios/muse-seeker-reads-the-mana-spent-on-a-countered-spell.json)
    manaSpent :: !Mana.Mana,
    -- | CR 107.3 / 608.2h: Object.manaSpentOnX as it left.
    manaSpentOnX :: !(Maybe Mana.Mana),
    -- | CR 700.2b / 113.7a: the modes its abilities had chosen, still barred to a later trigger.
    chosenModes :: !(Map.Map (Acquisition.Acquisition, StackedAbility.StackedAbility) (Map.Map ModeIndex.ModeIndex (Set.Set ModeChoice.ModeChoice))),
    -- | CR 702.30a: how far each player's echo window had run on it, for CR 608.2a's re-check.
    controlClock :: !(Map.Map PlayerId.PlayerId ControlClock.ControlClock),
    -- | CR 400.1: the zone it was in as it ceased.
    zone :: !Zone.Zone,
    -- | CR 113.6 / 113.6p: where its abilities that state no zone functioned as it ceased.
    home :: !Zone.Zone,
    -- | CR 400.1: whose library, hand or graveyard held it as it ceased; Nothing off those zones.
    pile :: !(Maybe PlayerId.PlayerId),
    -- | CR 611.3a / 608.2h: its granted abilities' "as long as" clauses that failed as it left.
    --
    -- `characteristics` carries each ability with its clause unasked.
    -- (data/scenarios/zone-trigger's Synthetic Hollow Audit pair)
    lapsedGrants :: !(Set.Set Condition.Condition),
    -- | CR 110.5: was it tapped as it left; a status, so no characteristic (CR 109.3).
    tapped :: !Bool,
    -- | CR 110.5 / 708.2: was it a face-down permanent. (data/scenarios/cryptic-pursuit)
    faceDown :: !Bool,
    -- | CR 608.2h / 701.60b: the designations it had.
    --
    -- (data/scenarios/agency-coroner-draws-two-for-a-suspected-sacrifice-and-one-otherwise.json)
    designations :: !(Set.Set Designation.Designation),
    -- | CR 701.37c / 608.2h: the value each designation was set with.
    --
    -- (data/scenarios/counter-keyword-trigger/cr-608-2h-hydra-broodmaster-destroyed-in-response-still-makes-two-2-2-hydras.json)
    designationValues :: !(Map.Map Designation.Designation Natural.Natural),
    -- | CR 701.15b / 608.2h: Object.goadedBy as it left, not PC.goadedBy.
    --
    -- (data/scenarios/goad's Baeloth Barrityl scenario)
    goadedBy :: !(Set.Set PlayerId.PlayerId),
    -- | CR 903.3 / 608.2h: the commanders it was; several for a melded or merged permanent.
    --
    -- (data/scenarios/archenemy's My Champion Stands Supreme scenario)
    commanders :: !(Set.Set CardIdentity.CardIdentity),
    -- | CR 103.2a: whose starting deck its card was from.
    startingDeckOf :: !(Maybe PlayerId.PlayerId),
    -- | CR 400.7d / 702.82b: what its bindings recorded of costs paid and creatures devoured.
    record :: !(Map.Map SlotName.SlotName Binding.Binding),
    -- | CR 106.7 / 608.2h: the types of mana the permanent could produce as it left.
    --
    -- An ability's "if" and its count ask the board it was on, so no field
    -- above gives them
    -- (docs/decisions/when-a-departed-lands-could-produce-is-measured.md).
    couldProduce :: !(Set.Set ManaType.ManaType),
    -- | Alchemy's "perpetually": the stored effects that followed it, now on what it became.
    perpetual :: ![ContinuousEffect.ContinuousEffect Card.Card],
    -- | CR 701.24a: what this library card became where it lay; Nothing if it left its zone.
    remintedAs :: !(Maybe ObjectId.ObjectId)
  }
  deriving (Eq, Ord, Show)
