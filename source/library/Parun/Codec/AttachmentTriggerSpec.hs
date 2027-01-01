{-# LANGUAGE Safe #-}

module Parun.Codec.AttachmentTriggerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttachmentTrigger as AttachmentTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttachDirection as AttachDirection
import qualified Parun.Types.AttachmentEnd as AttachmentEnd
import qualified Parun.Types.AttachmentTrigger as AttachmentTrigger
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttachmentTrigger" $ do
  -- Bramble Elemental's "whenever an Aura becomes attached to this creature".
  Spec.it s "MkAttachmentTrigger, every key" $
    CommonSpec.assertCodec
      s
      AttachmentTrigger.codec
      (AttachmentTrigger.MkAttachmentTrigger AttachmentEnd.Host AttachDirection.Attaches (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)))
      " {\"end\":{\"type\":\"Host\"},\"direction\":\"Attaches\",\"other\":{\"type\":\"HasSubtype\",\"value\":\"Aura\"}} "
