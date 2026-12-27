{-# LANGUAGE Safe #-}

module Parun.Codec.ReplacedEventSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ReplacedEvent as ReplacedEvent
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ReplacedEvent as ReplacedEvent
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ReplacedEvent" $ do
  let trips = CommonSpec.assertCodec s ReplacedEvent.codec
  Spec.it s "Damage" $ trips ReplacedEvent.Damage "{\"type\":\"Damage\"}"
  Spec.it s "Destruction" $ trips ReplacedEvent.Destruction "{\"type\":\"Destruction\"}"
  Spec.it s "TappedForMana" $ trips ReplacedEvent.TappedForMana "{\"type\":\"TappedForMana\"}"
  Spec.it s "ZoneChange" $ do
    trips (ReplacedEvent.ZoneChange Nothing) "{\"type\":\"ZoneChange\",\"value\":null}"
    trips (ReplacedEvent.ZoneChange (Just Zone.Graveyard)) "{\"type\":\"ZoneChange\",\"value\":\"Graveyard\"}"
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ReplacedEvent.codec
