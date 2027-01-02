{-# LANGUAGE Safe #-}

module Parun.Codec.EntryRiders where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.EntryAttack as EntryAttack
import qualified Parun.Codec.EntryBlock as EntryBlock
import qualified Parun.Codec.EntryController as EntryController
import qualified Parun.Codec.EntryHost as EntryHost
import qualified Parun.Codec.EntrySticker as EntrySticker
import qualified Parun.Codec.FaceDownState as FaceDownState
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.Modification as Modification
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.TapState as TapState
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Quantity as Quantity.Type

-- | Every field is defaulted, so riders equal to 'EntryRiders.defaultValue'
-- write the empty object -- and their own key is then elided by whichever
-- effect carries them.
codec :: (Typeable.Typeable ability, Eq ability) => Codec.Codec ability -> Codec.Codec (EntryRiders.EntryRiders Quantity.Type.Quantity ability)
codec abilityCodec =
  Fields.object $
    EntryRiders.MkEntryRiders
      <$> Fields.defaulted "tapped" (EntryRiders.tapped EntryRiders.defaultValue) TapState.codec EntryRiders.tapped
      <*> Fields.defaulted "attacking" (EntryRiders.attacking EntryRiders.defaultValue) (Common.maybe EntryAttack.codec) EntryRiders.attacking
      <*> Fields.defaulted "blocking" (EntryRiders.blocking EntryRiders.defaultValue) (Common.maybe EntryBlock.codec) EntryRiders.blocking
      <*> Fields.defaulted "transformed" (EntryRiders.transformed EntryRiders.defaultValue) Common.boolean EntryRiders.transformed
      <*> Fields.defaulted "counters" (EntryRiders.counters EntryRiders.defaultValue) (Common.keyedList counter) EntryRiders.counters
      <*> Fields.defaulted "under" (EntryRiders.under EntryRiders.defaultValue) EntryController.codec EntryRiders.under
      <*> Fields.defaulted "exiledFaceDown" (EntryRiders.exiledFaceDown EntryRiders.defaultValue) Common.boolean EntryRiders.exiledFaceDown
      <*> Fields.defaulted "attachedTo" (EntryRiders.attachedTo EntryRiders.defaultValue) (Common.maybe EntryHost.codec) EntryRiders.attachedTo
      <*> Fields.defaulted "faceDown" (EntryRiders.faceDown EntryRiders.defaultValue) (Common.maybe (FaceDownState.codec abilityCodec)) EntryRiders.faceDown
      <*> Fields.defaulted "flipped" (EntryRiders.flipped EntryRiders.defaultValue) Common.boolean EntryRiders.flipped
      <*> Fields.defaulted "noted" (EntryRiders.noted EntryRiders.defaultValue) Common.boolean EntryRiders.noted
      <*> Fields.defaulted "characteristics" (EntryRiders.characteristics EntryRiders.defaultValue) (Common.seq (Modification.codec abilityCodec)) EntryRiders.characteristics
      <*> Fields.defaulted "admitsInstantOrSorcery" (EntryRiders.admitsInstantOrSorcery EntryRiders.defaultValue) Common.boolean EntryRiders.admitsInstantOrSorcery
      <*> Fields.defaulted "countersOf" (EntryRiders.countersOf EntryRiders.defaultValue) (Common.maybe SlotName.codec) EntryRiders.countersOf
      <*> Fields.defaulted "tappedIf" (EntryRiders.tappedIf EntryRiders.defaultValue) (Common.maybe (Filter.codec Keyword.codec)) EntryRiders.tappedIf
      <*> Fields.defaulted "stickers" (EntryRiders.stickers EntryRiders.defaultValue) (Common.list EntrySticker.codec) EntryRiders.stickers

-- | One kind, the entrant it is conditioned on, and its count: WithCounters'
-- kind/count pair (Parun.Codec.WithCounters.counter) plus an elided `onlyIf`
-- (CR 614.12), so an unconditional rider keeps WithCounters' spelling.
counter :: Codec.Codec (EntryCounter.EntryCounter, Quantity.Type.Quantity)
counter =
  Fields.object $
    ( \kind onlyIf count ->
        (EntryCounter.MkEntryCounter {EntryCounter.kind = kind, EntryCounter.onlyIf = onlyIf}, count)
    )
      <$> Fields.required "kind" (CounterKind.codec Keyword.codec) (EntryCounter.kind . fst)
      <*> Fields.defaulted "onlyIf" Nothing (Common.maybe (Filter.codec Keyword.codec)) (EntryCounter.onlyIf . fst)
      <*> Fields.required "count" Quantity.codec snd
