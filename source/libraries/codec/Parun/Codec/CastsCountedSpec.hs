module Parun.Codec.CastsCountedSpec where

import qualified Parun.Codec.CastsCounted as CastsCounted
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.CastsCounted as CastsCounted

spec :: (Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CastsCounted" $ do
  Spec.it s "EachTurn" $
    Common.assertCodec s CastsCounted.codec CastsCounted.EachTurn " {\"type\":\"EachTurn\"} "
  Spec.it s "FromNow" $
    Common.assertCodec s CastsCounted.codec CastsCounted.FromNow " {\"type\":\"FromNow\"} "
  Spec.it s "AfterFirst" $
    Common.assertCodec s CastsCounted.codec (CastsCounted.AfterFirst 3) " {\"type\":\"AfterFirst\",\"value\":3} "
  Spec.it s "has a schema" $
    Common.assertHasSchema s CastsCounted.codec
