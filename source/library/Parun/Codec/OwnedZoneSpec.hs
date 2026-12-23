{-# LANGUAGE Safe #-}

module Parun.Codec.OwnedZoneSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.OwnedZone as OwnedZone
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.OwnedZone" $ do
  -- God-Eternal Oketra's "exile", the owner defaulted.
  Spec.it s "MkOwnedZone, any owner" $
    CommonSpec.assertCodec
      s
      OwnedZone.codec
      (OwnedZone.MkOwnedZone {OwnedZone.zone = Zone.Exile, OwnedZone.owner = PlayerRelation.AnyPlayer})
      " {\"zone\":\"Exile\"} "
  -- Enigma Sphinx's "your graveyard".
  Spec.it s "MkOwnedZone, yours" $
    CommonSpec.assertCodec
      s
      OwnedZone.codec
      (OwnedZone.MkOwnedZone {OwnedZone.zone = Zone.Graveyard, OwnedZone.owner = PlayerRelation.You})
      " {\"owner\":\"You\",\"zone\":\"Graveyard\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s OwnedZone.codec
