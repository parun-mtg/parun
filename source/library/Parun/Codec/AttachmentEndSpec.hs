{-# LANGUAGE Safe #-}

module Parun.Codec.AttachmentEndSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttachmentEnd as AttachmentEnd
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttachmentEnd as AttachmentEnd
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttachmentEnd" $ do
  Spec.it s "Host" $
    CommonSpec.assertCodec s AttachmentEnd.codec AttachmentEnd.Host " {\"type\":\"Host\"} "
  Spec.it s "Attachment" $
    CommonSpec.assertCodec s AttachmentEnd.codec AttachmentEnd.Attachment " {\"type\":\"Attachment\"} "
  Spec.it s "Neither" $
    CommonSpec.assertCodec
      s
      AttachmentEnd.codec
      (AttachmentEnd.Neither (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)))
      " {\"type\":\"Neither\",\"value\":{\"type\":\"HasSubtype\",\"value\":\"Aura\"}} "
