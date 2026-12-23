{-# LANGUAGE Safe #-}

module Parun.Codec.RevealAnyNumberSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RevealAnyNumber as RevealAnyNumber
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CoEntering as CoEntering
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.RevealAnyNumber as RevealAnyNumber
import qualified Parun.Types.Trait as Trait

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RevealAnyNumber" $ do
  Spec.it s "MkRevealAnyNumber, a card filter (Arsenal Thresher)" $
    CommonSpec.assertCodec
      s
      RevealAnyNumber.codec
      ( RevealAnyNumber.MkRevealAnyNumber
          { RevealAnyNumber.filter = Filter.HasCardType CardType.Artifact,
            RevealAnyNumber.each = 1,
            RevealAnyNumber.coEntering = CoEntering.Revealable
          }
      )
      " {\"coEntering\":\"Revealable\",\"each\":1,\"filter\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}} "
  -- CR 702.38a's amplify 2: the multiplier is on the wire, and so is the
  -- creature-type offer.
  Spec.it s "MkRevealAnyNumber, amplify's offer and multiplier" $
    CommonSpec.assertCodec
      s
      RevealAnyNumber.codec
      ( RevealAnyNumber.MkRevealAnyNumber
          { RevealAnyNumber.filter = Filter.Shares Trait.CreatureType Anchor.Source,
            RevealAnyNumber.each = 2,
            RevealAnyNumber.coEntering = CoEntering.Unrevealable
          }
      )
      " {\"coEntering\":\"Unrevealable\",\"each\":2,\"filter\":{\"type\":\"Shares\",\"value\":{\"anchor\":{\"type\":\"Source\"},\"trait\":{\"type\":\"CreatureType\"}}}} "
