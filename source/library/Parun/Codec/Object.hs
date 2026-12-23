{-# LANGUAGE Safe #-}

module Parun.Codec.Object where

import qualified Numeric.Natural as Natural
import qualified Parun.Codec.Acquisition as Acquisition
import qualified Parun.Codec.ActivatedAbility as ActivatedAbility
import qualified Parun.Codec.Binding as Binding
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.CardIdentity as CardIdentity
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.CastOrigin as CastOrigin
import qualified Parun.Codec.ClassLevel as ClassLevel
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.ControlClock as ControlClock
import qualified Parun.Codec.CostReduction as CostReduction
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Designation as Designation
import qualified Parun.Codec.ExileLooker as ExileLooker
import qualified Parun.Codec.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Codec.Facing as Facing
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordInstance as KeywordInstance
import qualified Parun.Codec.Mana as Mana
import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.Codec.ModeIndex as ModeIndex
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.Pairing as Pairing
import qualified Parun.Codec.PlayerChoice as PlayerChoice
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.PrintingId as PrintingId
import qualified Parun.Codec.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Codec.Recipient as Recipient
import qualified Parun.Codec.RevealWindow as RevealWindow
import qualified Parun.Codec.RoomHalf as RoomHalf
import qualified Parun.Codec.RoomIndex as RoomIndex
import qualified Parun.Codec.ShownDie as ShownDie
import qualified Parun.Codec.Sickness as Sickness
import qualified Parun.Codec.Source as Source
import qualified Parun.Codec.StackedAbility as StackedAbility
import qualified Parun.Codec.StickerPlacement as StickerPlacement
import qualified Parun.Codec.StoredResult as StoredResult
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.TapState as TapState
import qualified Parun.Codec.Timestamp as Timestamp
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CounterKind as CounterKind.Type
import qualified Parun.Types.Designation as Designation.Type
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.Object as Object
import qualified Parun.Types.PlayerId as PlayerId.Type
import qualified Parun.Types.PrintingId as PrintingId.Type
import qualified Parun.Types.Source as Source.Type
import qualified Parun.Types.Timestamp as Timestamp.Type
import qualified Parun.Types.Zone as Zone.Type

-- | CR 701.37c's X for one designation. A pair per mark through
-- 'Common.keyedList', because the key is structured, so it cannot be an object
-- key.
designationValue :: Codec.Codec (Designation.Type.Designation, Natural.Natural)
designationValue =
  Fields.object $
    (,)
      <$> Fields.required "designation" Designation.codec fst
      <*> Fields.required "value" Common.natural snd

-- | One counter kind and CR 613.7c's timestamp for it. A pair per kind through
-- 'Common.keyedList' rather than 'Common.multiset', which pairs a key with a
-- COUNT: the value here is a timestamp, so the shape Parun.Codec.EntryRiders
-- writes is the one that fits.
counterTimestamp :: Codec.Codec (CounterKind.Type.CounterKind Keyword.Type.Keyword, Timestamp.Type.Timestamp)
counterTimestamp =
  Fields.object $
    (,)
      <$> Fields.required "kind" (CounterKind.codec Keyword.codec) fst
      <*> Fields.required "timestamp" Timestamp.codec snd

-- | Object.new, whose four arguments are 'Fields.required' keys and so are never
-- read off it: the one place every defaulted key's default comes from.
defaults :: Object.Object
defaults = Object.new (PlayerId.Type.MkPlayerId 0) (Source.Type.OfCard (PrintingId.Type.MkPrintingId 0)) Zone.Type.Hand (Timestamp.Type.MkTimestamp 0)

-- | `owner`, `source`, `zone`, `timestamp` and `sickness` are 'Fields.required'
-- -- none of them has a value that means "unset" -- and every other field is
-- 'Fields.defaulted' to its value in Object.new (read off `defaults`), so an
-- object that has done nothing writes those keys and nothing else. An absence
-- and the default are the same value in both directions, so the states the type's own haddock distinguishes survive: CR
-- 109.4's object with no controller at all is `enteredUnder` absent, and CR
-- 702.170a's un-plotted card is `plotted` absent against a `"plotted":0` for one
-- plotted on turn 0.
--
-- `counters` is 'Common.multiset', whose entries are key/count objects, so a
-- kind sitting at ZERO survives the round trip: Parun.Engine.Damage takes CR
-- 120.3c's loyalty and CR 120.3h's defense counters off with Map.insert and a
-- saturating subtraction, leaving the entry at 0 rather than pruning it --
-- which is the state CR 704.5i and CR 704.5v then read. `bindings` goes
-- through Parun.Codec.Binding's own 'Binding.codecMap', which is the slot-name
-- keyed object.
codec :: Codec.Codec Object.Object
codec =
  Fields.object $
    Object.MkObject
      <$> Fields.required "owner" PlayerId.codec Object.owner
      <*> Fields.defaulted "identity" (Object.identity defaults) (Common.maybe CardIdentity.codec) Object.identity
      <*> Fields.defaulted "enteredUnder" (Object.enteredUnder defaults) (Common.maybe PlayerId.codec) Object.enteredUnder
      <*> Fields.required "source" Source.codec Object.source
      <*> Fields.required "zone" Zone.codec Object.zone
      <*> Fields.defaulted "tapped" (Object.tapped defaults) TapState.codec Object.tapped
      <*> Fields.defaulted "facing" (Object.facing defaults) Facing.codec Object.facing
      <*> Fields.defaulted "flipped" (Object.flipped defaults) Common.boolean Object.flipped
      <*> Fields.defaulted "exiledFaceDown" (Object.exiledFaceDown defaults) Common.boolean Object.exiledFaceDown
      <*> Fields.defaulted "exileLookers" (Object.exileLookers defaults) (Common.set ExileLooker.codec) Object.exileLookers
      <*> Fields.defaulted "exiledBy" (Object.exiledBy defaults) (Common.maybe PlayerId.codec) Object.exiledBy
      <*> Fields.defaulted "revealed" (Object.revealed defaults) (Common.set RevealWindow.codec) Object.revealed
      <*> Fields.defaulted "exposed" (Object.exposed defaults) Common.boolean Object.exposed
      <*> Fields.defaulted "damage" (Object.damage defaults) Common.natural Object.damage
      <*> Fields.defaulted "damageBySource" (Object.damageBySource defaults) (Common.naturalMap ObjectId.codec Common.natural) Object.damageBySource
      <*> Fields.required "sickness" Sickness.codec Object.sickness
      <*> Fields.defaulted "controlClock" (Object.controlClock defaults) (Common.keyedList ControlClock.entry) Object.controlClock
      <*> Fields.defaulted "bindings" (Object.bindings defaults) Binding.codecMap Object.bindings
      <*> Fields.defaulted "counters" (Object.counters defaults) (Common.multiset (CounterKind.codec Keyword.codec)) Object.counters
      <*> Fields.defaulted "counterTimestamps" (Object.counterTimestamps defaults) (Common.keyedList counterTimestamp) Object.counterTimestamps
      <*> Fields.defaulted "attachedTo" (Object.attachedTo defaults) (Common.maybe Recipient.codec) Object.attachedTo
      <*> Fields.defaulted "chosenColors" (Object.chosenColors defaults) (Common.keyedList (Common.keyValue Acquisition.codec (Common.set Color.codec))) Object.chosenColors
      <*> Fields.defaulted "chosenColorless" (Object.chosenColorless defaults) (Common.keySet Acquisition.codec) Object.chosenColorless
      <*> Fields.defaulted "chosenSubtype" (Object.chosenSubtype defaults) (Common.keyedList (Common.keyValue Acquisition.codec (Common.nonEmpty Subtype.codec))) Object.chosenSubtype
      <*> Fields.defaulted "chosenCardType" (Object.chosenCardType defaults) (Common.keyedList (Common.keyValue Acquisition.codec (Common.nonEmpty CardType.codec))) Object.chosenCardType
      <*> Fields.defaulted "chosenNames" (Object.chosenNames defaults) (Common.keyedList (Common.keyValue Acquisition.codec (Common.naturalMap PlayerId.codec (Common.set CardName.codec)))) Object.chosenNames
      <*> Fields.defaulted "chosenPlayers" (Object.chosenPlayers defaults) (Common.keyedList (Common.keyValue Acquisition.codec (Common.keyedList (Common.keyValue PlayerChoice.codec PlayerId.codec)))) Object.chosenPlayers
      <*> Fields.defaulted "chosenNumber" (Object.chosenNumber defaults) (Common.keyedList (Common.keyValue Acquisition.codec (Common.nonEmpty Common.natural))) Object.chosenNumber
      <*> Fields.defaulted "chosenNumberBy" (Object.chosenNumberBy defaults) (Common.keyedList (Common.keyValue Acquisition.codec (Common.naturalMap PlayerId.codec Common.natural))) Object.chosenNumberBy
      <*> Fields.defaulted "chosenObjects" (Object.chosenObjects defaults) (Common.keyedList (Common.keyValue Acquisition.codec (Common.set ObjectId.codec))) Object.chosenObjects
      <*> Fields.required "timestamp" Timestamp.codec Object.timestamp
      <*> Fields.defaulted "face" (Object.face defaults) (Common.maybe CardName.codec) Object.face
      <*> Fields.defaulted "turnedOverAt" (Object.turnedOverAt defaults) (Common.maybe Timestamp.codec) Object.turnedOverAt
      <*> Fields.defaulted "worldSince" (Object.worldSince defaults) (Common.maybe Timestamp.codec) Object.worldSince
      <*> Fields.defaulted "playPermissions" (Object.playPermissions defaults) (Common.list ExilePlayPermission.codec) Object.playPermissions
      <*> Fields.defaulted "plotted" (Object.plotted defaults) (Common.maybe Common.natural) Object.plotted
      <*> Fields.defaulted "foretold" (Object.foretold defaults) (Common.maybe Common.natural) Object.foretold
      <*> Fields.defaulted "foretellCostReduction" (Object.foretellCostReduction defaults) (Common.maybe ManaCost.codec) Object.foretellCostReduction
      <*> Fields.defaulted "warped" (Object.warped defaults) (Common.maybe Common.natural) Object.warped
      <*> Fields.defaulted "preparedCopyOf" (Object.preparedCopyOf defaults) (Common.maybe ObjectId.codec) Object.preparedCopyOf
      <*> Fields.defaulted "creator" (Object.creator defaults) (Common.maybe ObjectId.codec) Object.creator
      <*> Fields.defaulted "ringBearerFor" (Object.ringBearerFor defaults) (Common.maybe PlayerId.codec) Object.ringBearerFor
      <*> Fields.defaulted "planarMarker" (Object.planarMarker defaults) (Common.maybe Common.natural) Object.planarMarker
      <*> Fields.defaulted "protector" (Object.protector defaults) (Common.maybe PlayerId.codec) Object.protector
      <*> Fields.defaulted "ventureRoom" (Object.ventureRoom defaults) (Common.maybe RoomIndex.codec) Object.ventureRoom
      <*> Fields.defaulted "classLevel" (Object.classLevel defaults) (Common.maybe ClassLevel.codec) Object.classLevel
      <*> Fields.defaulted "unlockedHalves" (Object.unlockedHalves defaults) (Common.set RoomHalf.codec) Object.unlockedHalves
      <*> Fields.defaulted "designations" (Object.designations defaults) (Common.set Designation.codec) Object.designations
      <*> Fields.defaulted "designationValues" (Object.designationValues defaults) (Common.keyedList designationValue) Object.designationValues
      <*> Fields.defaulted "storedResults" (Object.storedResults defaults) (Common.keyedList (Common.keyValue Acquisition.codec (Common.multiset StoredResult.codec))) Object.storedResults
      <*> Fields.defaulted "die" (Object.die defaults) (Common.maybe (ShownDie.codec Common.natural)) Object.die
      <*> Fields.defaulted "acquisition" (Object.acquisition defaults) Acquisition.codec Object.acquisition
      <*> Fields.defaulted "paidCosts" (Object.paidCosts defaults) (Common.keyedList (Common.keyValue Keyword.codec (Common.keyedList (Common.keyValue KeywordInstance.codec Common.natural)))) Object.paidCosts
      <*> Fields.defaulted "tributePaid" (Object.tributePaid defaults) Common.boolean Object.tributePaid
      <*> Fields.defaulted "attachedInDefiance" (Object.attachedInDefiance defaults) Common.boolean Object.attachedInDefiance
      <*> Fields.defaulted "bestowed" (Object.bestowed defaults) Common.boolean Object.bestowed
      <*> Fields.defaulted "mutating" (Object.mutating defaults) Common.boolean Object.mutating
      <*> Fields.defaulted "prototyped" (Object.prototyped defaults) Common.boolean Object.prototyped
      <*> Fields.defaulted "castPrepared" (Object.castPrepared defaults) Common.boolean Object.castPrepared
      <*> Fields.defaulted "boughtBack" (Object.boughtBack defaults) Common.boolean Object.boughtBack
      <*> Fields.defaulted "unannounced" (Object.unannounced defaults) Common.boolean Object.unannounced
      <*> Fields.defaulted "spliced" (Object.spliced defaults) (Common.seq PrintingId.codec) Object.spliced
      <*> Fields.defaulted "phyrexianLifePaid" (Object.phyrexianLifePaid defaults) Common.natural Object.phyrexianLifePaid
      <*> Fields.defaulted "manaSpent" (Object.manaSpent defaults) Mana.codec Object.manaSpent
      <*> Fields.defaulted "announcedX" (Object.announcedX defaults) (Common.maybe Common.natural) Object.announcedX
      <*> Fields.defaulted "manaSpentOnX" (Object.manaSpentOnX defaults) (Common.maybe Mana.codec) Object.manaSpentOnX
      <*> Fields.defaulted "castFrom" (Object.castFrom defaults) (Common.maybe CastOrigin.codec) Object.castFrom
      <*> Fields.defaulted "castFromPileOf" (Object.castFromPileOf defaults) (Common.maybe PlayerId.codec) Object.castFromPileOf
      <*> Fields.defaulted "castBy" (Object.castBy defaults) (Common.maybe PlayerId.codec) Object.castBy
      <*> Fields.defaulted "landPlayedBy" (Object.landPlayedBy defaults) (Common.maybe PlayerId.codec) Object.landPlayedBy
      <*> Fields.defaulted "castUsing" (Object.castUsing defaults) (Common.maybe Keyword.codec) Object.castUsing
      <*> Fields.defaulted "castInstance" (Object.castInstance defaults) (Common.maybe KeywordInstance.codec) Object.castInstance
      <*> Fields.defaulted "enteredUsing" (Object.enteredUsing defaults) (Common.maybe Keyword.codec) Object.enteredUsing
      <*> Fields.defaulted "castGrants" (Object.castGrants defaults) (Common.list Keyword.codec) Object.castGrants
      <*> Fields.defaulted "castCostChanges" (Object.castCostChanges defaults) (Common.list CostReduction.codec) Object.castCostChanges
      <*> Fields.defaulted "detainedUntil" (Object.detainedUntil defaults) (Common.set PlayerId.codec) Object.detainedUntil
      <*> Fields.defaulted "goadedBy" (Object.goadedBy defaults) (Common.set PlayerId.codec) Object.goadedBy
      <*> Fields.defaulted "doesNotUntapFor" (Object.doesNotUntapFor defaults) Common.natural Object.doesNotUntapFor
      <*> Fields.defaulted "exertedBy" (Object.exertedBy defaults) (Common.set PlayerId.codec) Object.exertedBy
      <*> Fields.defaulted "returnsDuringUntap" (Object.returnsDuringUntap defaults) (Common.set PlayerId.codec) Object.returnsDuringUntap
      -- Common.repeats rather than multiset: a spend count never falls to zero,
      -- and one entry per spend is the array this field was before it counted.
      <*> Fields.defaulted "activatedOnce" (Object.activatedOnce defaults) (Common.repeats (ActivatedAbility.codec Card.codec (GrantedAbility.codec Card.codec))) Object.activatedOnce
      <*> Fields.defaulted "chosenModes" (Object.chosenModes defaults) (Common.keyedList (Common.keyValue StackedAbility.codec (Common.naturalMap ModeIndex.codec Common.natural))) Object.chosenModes
      <*> Fields.defaulted "paired" (Object.paired defaults) (Common.maybe Pairing.codec) Object.paired
      <*> Fields.defaulted "duplicate" (Object.duplicate defaults) (Common.maybe ProjectedCharacteristics.codec) Object.duplicate
      <*> Fields.defaulted "stickers" (Object.stickers defaults) (Common.seq StickerPlacement.codec) Object.stickers
