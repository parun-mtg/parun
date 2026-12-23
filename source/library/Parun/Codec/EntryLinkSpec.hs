{-# LANGUAGE Safe #-}

module Parun.Codec.EntryLinkSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntryLink as EntryLink
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.EntryLink as EntryLink
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Timestamp as Timestamp

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryLink" $ do
  Spec.it s "MkEntryLink, the source's own abilities" $
    CommonSpec.assertCodec
      s
      EntryLink.codec
      (EntryLink.MkEntryLink {EntryLink.source = ObjectId.MkObjectId 7, EntryLink.acquisition = Acquisition.Own, EntryLink.resolution = ObjectId.MkObjectId 9})
      " {\"source\":7,\"resolution\":9} "

  Spec.it s "MkEntryLink, abilities a copy effect gave it" $
    CommonSpec.assertCodec
      s
      EntryLink.codec
      (EntryLink.MkEntryLink {EntryLink.source = ObjectId.MkObjectId 7, EntryLink.acquisition = Acquisition.Copied (Timestamp.MkTimestamp 3), EntryLink.resolution = ObjectId.MkObjectId 9})
      " {\"source\":7,\"acquisition\":{\"type\":\"Copied\",\"value\":3},\"resolution\":9} "

  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s EntryLink.codec
