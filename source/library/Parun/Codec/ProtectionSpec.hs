{-# LANGUAGE Safe #-}

module Parun.Codec.ProtectionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.Protection as Protection
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.Subtype as Subtype

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (Protection.Protection Keyword.Keyword)
codec = Protection.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Protection" $ do
  -- CR 702.16a's quality alone, which is what all but one printing states.
  Spec.it s "MkProtection" $
    CommonSpec.assertCodec
      s
      codec
      Protection.MkProtection {Protection.quality = Filter.HasColor Color.Black, Protection.spares = Nothing}
      " {\"quality\":{\"type\":\"HasColor\",\"value\":\"Black\"},\"spares\":null} "
  -- CR 702.16n: Spectra Ward's "this effect doesn't remove Auras".
  Spec.it s "MkProtection carries CR 702.16n's exception" $
    CommonSpec.assertCodec
      s
      codec
      Protection.MkProtection {Protection.quality = Filter.HasColor Color.Blue, Protection.spares = Just (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura))}
      " {\"quality\":{\"type\":\"HasColor\",\"value\":\"Blue\"},\"spares\":{\"type\":\"HasSubtype\",\"value\":\"Aura\"}} "
