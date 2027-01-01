{-# LANGUAGE Safe #-}

module Parun.Codec.AttachRestrictionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttachRestriction as AttachRestriction
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AttachRestriction as AttachRestriction
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttachRestriction" $ do
  -- Consecrate Land's second clause (CR 303.4 / CR 101.2), which is also the one
  -- shape in the pool that pairs Affected.Attached with a filter naming the
  -- source -- so this round-trips "other Auras" in the position a card actually
  -- writes it, not only as a bare filter.
  Spec.it s "MkAttachRestriction" $
    CommonSpec.assertCodec
      s
      AttachRestriction.codec
      ( AttachRestriction.MkAttachRestriction
          { AttachRestriction.affected = Affected.Attached,
            AttachRestriction.attachers =
              Filter.And
                [ Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura),
                  Filter.Not Filter.IsSource
                ],
            AttachRestriction.while = Nothing,
            AttachRestriction.spares = Nothing
          }
      )
      " {\"affected\":{\"type\":\"Attached\"},\"attachers\":{\"type\":\"And\",\"value\":[{\"type\":\"HasSubtype\",\"value\":\"Aura\"},{\"type\":\"Not\",\"value\":{\"type\":\"IsSource\"}}]}} "
  -- Guardian Beast's "doesn't remove Auras already attached" (CR 702.16n's
  -- spare on a printed row).
  Spec.it s "spares" $
    CommonSpec.assertCodec
      s
      AttachRestriction.codec
      ( AttachRestriction.MkAttachRestriction
          { AttachRestriction.affected = Affected.Attached,
            AttachRestriction.attachers = Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura),
            AttachRestriction.while = Nothing,
            AttachRestriction.spares = Just (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura))
          }
      )
      " {\"affected\":{\"type\":\"Attached\"},\"attachers\":{\"type\":\"HasSubtype\",\"value\":\"Aura\"},\"spares\":{\"type\":\"HasSubtype\",\"value\":\"Aura\"}} "
