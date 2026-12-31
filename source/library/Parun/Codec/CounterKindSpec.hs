{-# LANGUAGE Safe #-}

module Parun.Codec.CounterKindSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.Keyword as Keyword

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CounterKind" $ do
  Spec.it s "PlusOnePlusOne" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      CounterKind.PlusOnePlusOne
      " {\"type\":\"PlusOnePlusOne\"} "
  Spec.it s "MinusOneMinusOne" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      CounterKind.MinusOneMinusOne
      " {\"type\":\"MinusOneMinusOne\"} "
  -- CR 122.1b's keyword counter carries the keyword it grants.
  Spec.it s "Keyword carries its keyword" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      (CounterKind.Keyword Keyword.Flying)
      " {\"type\":\"Keyword\",\"value\":{\"type\":\"Flying\"}} "
  -- CR 122.1e, the first kind that modifies no characteristic.
  Spec.it s "Loyalty" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      CounterKind.Loyalty
      " {\"type\":\"Loyalty\"} "
  -- CR 715.3, the kind rule 122.1 never lists.
  Spec.it s "Lore" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      CounterKind.Lore
      " {\"type\":\"Lore\"} "
  Spec.it s "Defense" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      CounterKind.Defense
      " {\"type\":\"Defense\"} "
  Spec.it s "Time" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      CounterKind.Time
      " {\"type\":\"Time\"} "
  -- CR 702.32a's kind, which the wire keeps apart from CR 702.63a's above: the
  -- two count the same way and the rules name them apart, so a card that spends
  -- one must not read the other.
  Spec.it s "Fade" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      CounterKind.Fade
      " {\"type\":\"Fade\"} "
  -- CR 702.24a's kind, the one that counts UP: an age counter is added each
  -- upkeep rather than removed, so a card spending one must not read either kind
  -- above.
  Spec.it s "Age" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      CounterKind.Age
      " {\"type\":\"Age\"} "
  -- CR 122.1c, the kind whose count is how many events its pair may still
  -- replace.
  Spec.it s "Shield" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      CounterKind.Shield
      " {\"type\":\"Shield\"} "
  -- CR 122.1h, Shield's sibling: minted from presence, but never spent.
  Spec.it s "Finality" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      CounterKind.Finality
      " {\"type\":\"Finality\"} "
  -- CR 122.1d, Shield's other sibling: minted from presence, and spent on each
  -- application as Shield's is.
  Spec.it s "Stun" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      CounterKind.Stun
      " {\"type\":\"Stun\"} "
  -- CR 711.2, the kind a leveler's level symbols read through a condition.
  Spec.it s "Level" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      CounterKind.Level
      " {\"type\":\"Level\"} "
  -- CR 122.1j, the kind whose +1/+0 lands on the creature the bearer is
  -- attached to rather than on the bearer.
  Spec.it s "Hone" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      CounterKind.Hone
      " {\"type\":\"Hone\"} "
  -- Two by Four's base power 4 counter.
  Spec.it s "BasePowerToughness" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      (CounterKind.BasePowerToughness (Just 4) Nothing)
      " {\"type\":\"BasePowerToughness\",\"value\":[4,null]} "
  -- CR 122.1a's other +X/+Y counters, Frankenstein's Monster's +0/+2.
  Spec.it s "PowerToughness" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      (CounterKind.powerToughness 0 2)
      " {\"type\":\"PowerToughness\",\"value\":[0,2]} "
  -- One spelling per counter: +1/+1 written this way decodes to PlusOnePlusOne.
  Spec.it s "PowerToughness 1 1 is PlusOnePlusOne" $
    Spec.assertEqWith
      s
      "decoded"
      (Codec.decode (CounterKind.codec Keyword.codec) (Codec.encode (CounterKind.codec Keyword.codec) (CounterKind.UnsafePowerToughness 1 1)))
      (Right CounterKind.PlusOnePlusOne)
  -- CR 122.1's unlettered kinds, carrying the name the card prints rather than
  -- one constructor per printing.
  Spec.it s "Named carries the name the card prints" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      (CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "conqueror")))
      " {\"type\":\"Named\",\"value\":\"conqueror\"} "
  Spec.it s "Named, a second name" $
    CommonSpec.assertCodec
      s
      (CounterKind.codec Keyword.codec)
      (CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "luck")))
      " {\"type\":\"Named\",\"value\":\"luck\"} "
  -- CR 122.1: counters with the same name are interchangeable, so a name that
  -- collides with a constructor above would be two Map keys for one rules
  -- object. The decoder is the only door in, so this is where it is refused.
  Spec.it s "Named rejects a spelling CR 122.1b already gives the Keyword arm" $
    Spec.assertBool
      s
      ( Either.isLeft
          ( Common.parse (Text.pack " {\"type\":\"Named\",\"value\":\"flying\"} ")
              >>= Codec.decode (CounterKind.codec Keyword.codec)
          )
      )
      "expected a decode failure"
  Spec.it s "Named rejects a spelling another constructor already has" $
    Spec.assertBool
      s
      ( Either.isLeft
          ( Common.parse (Text.pack " {\"type\":\"Named\",\"value\":\"loyalty\"} ")
              >>= Codec.decode (CounterKind.codec Keyword.codec)
          )
      )
      "expected a decode failure"
