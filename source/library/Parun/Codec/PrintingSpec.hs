{-# LANGUAGE Safe #-}

module Parun.Codec.PrintingSpec where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CardSpec as CardSpec
import qualified Parun.Codec.Printing as Printing
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingIdentity as PrintingIdentity

-- | The whole record, spelled once: 'Printing.codec' writes it, and so does
-- 'Printing.reference'\'s Inline arm.
mountainJson :: String
mountainJson = "{\"faces\":[{\"name\":\"Mountain\",\"typeLine\":{\"supertypes\":[\"Basic\"],\"types\":[\"Land\"],\"subtypes\":[\"Mountain\"]}}]}"

-- | A Mountain with lights, which no printing has: the codec does not care what
-- the card is.
litMountain :: Printing.Printing
litMountain = (Printing.ofCard CardSpec.mountainCard) {Printing.lights = Set.fromList [2, 5]}

litMountainJson :: String
litMountainJson = CommonSpec.withMembers mountainJson "\"lights\":[2,5]"

-- | A Mountain with colours circled, which only Cryptic Spires has (CR 207.5).
circledMountain :: Printing.Printing
circledMountain = (Printing.ofCard CardSpec.mountainCard) {Printing.circled = Set.fromList [Color.White, Color.Green]}

circledMountainJson :: String
circledMountainJson = CommonSpec.withMembers mountainJson "\"circled\":[\"White\",\"Green\"]"

-- | A Mountain from a deck list, which names its printing.
printedMountain :: Printing.Printing
printedMountain = (Printing.ofCard CardSpec.mountainCard) {Printing.identity = Just (PrintingIdentity.MkPrintingIdentity (Text.pack "LEA") (Text.pack "292"))}

mountainName :: CardName.CardName
mountainName = CardName.MkCardName (Text.pack "Mountain")

-- | A resolver that knows the one card, which is what makes 'Printing.reference'
-- write a name rather than the record.
knowsMountain :: CardName.CardName -> Maybe Card.Card
knowsMountain name
  | name == mountainName = Just CardSpec.mountainCard
  | otherwise = Nothing

-- | The same NAME, a different card: no type line at all, where
-- 'CardSpec.mountainCard' is a basic land. A resolver answering with this is
-- the case the encoder's equality check exists for.
impostor :: Card.Card
impostor = Card.MkCard Layout.Normal (NonEmpty.singleton (CardSpec.bareFace mountainName)) False

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Printing" $ do
  -- A printing with no lights writes exactly Card's own keys, so
  -- 'CardSpec.mountainCard' is reused rather than a second synthetic Card being
  -- built here. The registry-backed round-trip over every real Printing stays in
  -- Parun.CodecIntegrationSpec, which this layer sits above.
  Spec.it s "a printing with no lights writes Card's own keys" $
    CommonSpec.assertCodec
      s
      Printing.codec
      (Printing.ofCard CardSpec.mountainCard)
      (" " <> mountainJson <> " ")
  -- CR 709.4a: the FIRST face's name, which is a key Parun.Registry.index has,
  -- rather than the joined name, which is a filing convention and a key it does
  -- not have. A single-faced card cannot tell those two apart, so what this case
  -- pins is the tag and the shape; Parun.CodecIntegrationSpec drives the corpus.
  Spec.it s "a printing the resolver knows is written as its name" $
    CommonSpec.assertCodec
      s
      (Printing.reference knowsMountain)
      (Printing.ofCard CardSpec.mountainCard)
      " {\"type\":\"Named\",\"value\":\"Mountain\"} "
  -- The same printing against a resolver that answers for nothing: the whole
  -- record, under the Inline tag. This is the portability knob -- a state
  -- encoded through such a resolver depends on no registry at all.
  Spec.it s "a printing no resolver can reproduce is written out in full" $
    CommonSpec.assertCodec
      s
      (Printing.reference (const Nothing))
      (Printing.ofCard CardSpec.mountainCard)
      (" {\"type\":\"Inline\",\"value\":" <> mountainJson <> "} ")
  -- The pair to the case above, differing in exactly one thing: the resolver
  -- ANSWERS, and with the wrong card. Writing the name would decode to the
  -- impostor, so the encoder compares what came back and inlines instead.
  Spec.it s "a name the resolver answers differently for is written out in full" $
    CommonSpec.assertCodec
      s
      (Printing.reference (const (Just impostor)))
      (Printing.ofCard CardSpec.mountainCard)
      (" {\"type\":\"Inline\",\"value\":" <> mountainJson <> "} ")
  -- CR 718.1: lights sit beside the card's keys.
  Spec.it s "a printing's lights are written beside the card" $
    CommonSpec.assertCodec
      s
      Printing.codec
      litMountain
      (" " <> litMountainJson <> " ")
  -- A name resolves to a card and not to a printing of it, so the lit printing
  -- is inlined even though the resolver knows the card.
  Spec.it s "a printing with lights is written out in full" $
    CommonSpec.assertCodec
      s
      (Printing.reference knowsMountain)
      litMountain
      (" {\"type\":\"Inline\",\"value\":" <> litMountainJson <> "} ")
  -- CR 207.5: circled colours sit beside the card's keys, and inline the
  -- printing for the lights' reason.
  Spec.it s "a printing's circled colours are written beside the card" $
    CommonSpec.assertCodec
      s
      Printing.codec
      circledMountain
      (" " <> circledMountainJson <> " ")
  Spec.it s "a printing with circled colours is written out in full" $
    CommonSpec.assertCodec
      s
      (Printing.reference knowsMountain)
      circledMountain
      (" {\"type\":\"Inline\",\"value\":" <> circledMountainJson <> "} ")
  -- Every card a deck list brought says its printing, so a saved state writes
  -- it as a name still.
  Spec.it s "a printing's identity is written beside its name" $
    CommonSpec.assertCodec
      s
      (Printing.reference knowsMountain)
      printedMountain
      " {\"type\":\"Printed\",\"value\":{\"name\":\"Mountain\",\"identity\":{\"set\":\"LEA\",\"number\":\"292\"}}} "
  Spec.it s "a printing's identity is written beside a card no resolver can reproduce" $
    CommonSpec.assertCodec
      s
      (Printing.reference (const Nothing))
      printedMountain
      (" {\"type\":\"Inline\",\"value\":" <> CommonSpec.withMembers mountainJson "\"identity\":{\"set\":\"LEA\",\"number\":\"292\"}" <> "} ")
  -- Not a round trip: a Named printing the resolver cannot answer for has no
  -- card to decode to, and guessing is the one thing this format exists to
  -- prevent.
  Spec.it s "a Named printing fails to decode when the resolver cannot answer" $
    Spec.assertBool
      s
      (either (const True) (const False) (Codec.decode (Printing.reference (const Nothing)) (Common.tagged "Named" (Just (Value.text (Text.pack "Mountain"))))))
      "an unknown name must fail rather than decode to something else"
  -- And the resolver that DOES answer decodes to what it answered, so the case
  -- above fails for the missing name rather than for the arm being unreachable.
  Spec.it s "a Named printing decodes to whatever the resolver answers" $
    Spec.assertEq
      s
      (Codec.decode (Printing.reference knowsMountain) (Common.tagged "Named" (Just (Value.text (Text.pack "Mountain")))))
      (Right (Printing.ofCard CardSpec.mountainCard))
