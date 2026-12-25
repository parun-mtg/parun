{-# LANGUAGE Safe #-}

module Parun.Codec.MoveToZoneSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.MoveToZone as MoveToZone
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.MoveDuration as MoveDuration
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Zone as Zone

target :: ObjectRef.ObjectRef
target = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))

-- Every optional field at its default, so only the two required keys are
-- written. Unsummon's shape.
bare :: MoveToZone.MoveToZone Text.Text
bare =
  MoveToZone.MkMoveToZone
    { MoveToZone.ref = target,
      MoveToZone.zone = Zone.Hand,
      MoveToZone.riders = EntryRiders.defaultValue,
      MoveToZone.slot = Nothing,
      MoveToZone.origin = Nothing,
      MoveToZone.placement = LibraryPlacement.defaultValue,
      MoveToZone.duration = Nothing,
      MoveToZone.piling = Piling.Unpiled
    }

tapped :: EntryRiders.EntryRiders Quantity.Quantity Text.Text
tapped = EntryRiders.defaultValue {EntryRiders.tapped = TapState.Tapped}

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.MoveToZone" $ do
  Spec.it s "every optional key elided" $
    CommonSpec.assertCodec
      s
      (MoveToZone.codec Common.text)
      bare
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"zone\":\"Hand\"} "
  -- The case @moveTail@ existed for, and the one it could only just handle: an
  -- origin zone and the riders are BOTH objects, so the positional tail had to
  -- try the zone codec first and fall back to riders, because EntryRiders would
  -- have accepted either and silently returned the defaults. As named keys
  -- neither can be taken for the other, in any order.
  Spec.it s "riders and an origin zone together, which moveTail had to order" $
    CommonSpec.assertCodec
      s
      (MoveToZone.codec Common.text)
      bare
        { MoveToZone.zone = Zone.Battlefield,
          MoveToZone.riders = tapped,
          MoveToZone.origin = Just Zone.Graveyard
        }
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"zone\":\"Battlefield\",\"riders\":{\"tapped\":\"Tapped\"},\"origin\":\"Graveyard\"} "
  -- Every optional key but the shuffle at once, which no card in the corpus
  -- writes: the longest form moveTail accepted was six elements and it had to
  -- reject a repeat of any of them by hand. Griptide's Top rather than Bottom,
  -- since Bottom is LibraryPosition's default and would elide the key.
  Spec.it s "every optional key but the shuffle at once" $
    CommonSpec.assertCodec
      s
      (MoveToZone.codec Common.text)
      bare
        { MoveToZone.zone = Zone.Library,
          MoveToZone.riders = tapped,
          MoveToZone.slot = Just (SlotName.MkSlotName (Text.pack "moved")),
          MoveToZone.origin = Just Zone.Exile,
          MoveToZone.placement = LibraryPlacement.Stated LibraryPosition.Top,
          MoveToZone.duration = Just (MoveDuration.UntilLeavesTheBattlefield Nothing),
          MoveToZone.piling = Piling.Unpiled
        }
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"zone\":\"Library\",\"riders\":{\"tapped\":\"Tapped\"},\"slot\":\"moved\",\"origin\":\"Exile\",\"placement\":{\"type\":\"Stated\",\"value\":\"Top\"},\"duration\":{\"type\":\"UntilLeavesTheBattlefield\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (MoveToZone.codec Common.text)
  -- Ghastly Conscription's manifest of a shuffled face-down pile.
  Spec.it s "a shuffled pile" $
    CommonSpec.assertCodec
      s
      (MoveToZone.codec Common.text)
      bare {MoveToZone.zone = Zone.Battlefield, MoveToZone.piling = Piling.Shuffled}
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"zone\":\"Battlefield\",\"piling\":\"Shuffled\"} "
