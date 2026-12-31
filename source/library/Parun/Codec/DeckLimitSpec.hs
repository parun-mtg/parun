{-# LANGUAGE Safe #-}

module Parun.Codec.DeckLimitSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DeckLimit as DeckLimit
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DeckLimit as DeckLimit
import qualified Parun.Types.EventTeam as EventTeam

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DeckLimit" $ do
  -- CR 100.2a: Nazgûl's "up to nine".
  Spec.it s "UpTo" $
    CommonSpec.assertCodec s DeckLimit.codec (DeckLimit.UpTo 9) " {\"type\":\"UpTo\",\"value\":9} "
  -- CR 100.2a: Relentless Rats' "any number".
  Spec.it s "AnyNumber" $
    CommonSpec.assertCodec s DeckLimit.codec DeckLimit.AnyNumber " {\"type\":\"AnyNumber\"} "
  Spec.it s "NotInStartingDeck" $
    CommonSpec.assertCodec s DeckLimit.codec DeckLimit.NotInStartingDeck " {\"type\":\"NotInStartingDeck\"} "
  Spec.it s "NotOnEventTeam" $
    CommonSpec.assertCodec s DeckLimit.codec (DeckLimit.NotOnEventTeam EventTeam.SpeedDemons) " {\"type\":\"NotOnEventTeam\",\"value\":\"SpeedDemons\"} "
