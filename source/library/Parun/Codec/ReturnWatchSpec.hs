{-# LANGUAGE Safe #-}

module Parun.Codec.ReturnWatchSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ReturnWatch as ReturnWatch
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.EntryLink as EntryLink
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ReturnEnding as ReturnEnding
import qualified Parun.Types.ReturnWatch as ReturnWatch
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ReturnWatch" $ do
  -- CR 610.3 as Glorious Protector prints it: a creature exiled from the
  -- battlefield, watching the permanent whose ability exiled it.
  Spec.it s "a watch on a permanent, returning to the battlefield" $
    CommonSpec.assertCodec
      s
      ReturnWatch.codec
      ReturnWatch.MkReturnWatch
        { ReturnWatch.ending = ReturnEnding.Leaves (ObjectId.MkObjectId 3),
          ReturnWatch.zone = Zone.Battlefield,
          ReturnWatch.link = EntryLink.MkEntryLink (ObjectId.MkObjectId 3) Acquisition.Own (ObjectId.MkObjectId 4),
          ReturnWatch.putter = PlayerId.MkPlayerId 1
        }
      " {\"ending\":{\"type\":\"Leaves\",\"value\":3},\"zone\":\"Battlefield\",\"link\":{\"source\":3,\"resolution\":4},\"putter\":1} "
  -- The zone is recorded rather than assumed, so a move out of another zone
  -- round trips as the zone it came from (CR 610.3's "previous zone").
  Spec.it s "a watch on a card that came from a graveyard" $
    CommonSpec.assertCodec
      s
      ReturnWatch.codec
      ReturnWatch.MkReturnWatch
        { ReturnWatch.ending = ReturnEnding.Leaves (ObjectId.MkObjectId 7),
          ReturnWatch.zone = Zone.Graveyard,
          ReturnWatch.link = EntryLink.MkEntryLink (ObjectId.MkObjectId 7) Acquisition.Own (ObjectId.MkObjectId 8),
          ReturnWatch.putter = PlayerId.MkPlayerId 1
        }
      " {\"ending\":{\"type\":\"Leaves\",\"value\":7},\"zone\":\"Graveyard\",\"link\":{\"source\":7,\"resolution\":8},\"putter\":1} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ReturnWatch.codec
