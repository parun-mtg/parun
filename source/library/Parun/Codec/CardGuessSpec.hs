{-# LANGUAGE Safe #-}

module Parun.Codec.CardGuessSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CardGuess as CardGuess
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardGuess as CardGuess
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GuessOver as GuessOver
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CardGuess" $ do
  -- Master of Predicaments' "choose a card in your hand. That player guesses
  -- whether the card's mana value is greater than 4".
  Spec.it s "MkCardGuess" $
    CommonSpec.assertCodec
      s
      CardGuess.codec
      CardGuess.MkCardGuess
        { CardGuess.cards = ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand (PlayerRef.Relative PlayerRelation.You) (Filter.And []) HowMany.one Nothing),
          CardGuess.over = GuessOver.TheCard,
          CardGuess.slot = SlotName.MkSlotName (Text.pack "chosen"),
          CardGuess.proposition = Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.GreaterThan (Operand.Literal 4))
        }
      " {\"cards\":{\"type\":\"ChosenCardInHand\",\"value\":{\"filter\":{\"type\":\"And\",\"value\":[]},\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}},\"over\":\"TheCard\",\"slot\":\"chosen\",\"proposition\":{\"type\":\"Measures\",\"value\":{\"comparison\":\"GreaterThan\",\"measure\":\"ManaValue\",\"operand\":{\"type\":\"Literal\",\"value\":4}}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CardGuess.codec
