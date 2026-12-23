{-# LANGUAGE Safe #-}

module Parun.Codec.PrintedCardSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PrintedCard as PrintedCard
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.PrintedCard as PrintedCard
import qualified Parun.Types.PrintingIdentity as PrintingIdentity

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PrintedCard" $ do
  Spec.it s "a card's name and its printing" $
    CommonSpec.assertCodec
      s
      PrintedCard.codec
      (PrintedCard.MkPrintedCard (CardName.MkCardName (Text.pack "Lightning Bolt")) (PrintingIdentity.MkPrintingIdentity (Text.pack "LEA") (Text.pack "161")))
      " {\"name\":\"Lightning Bolt\",\"identity\":{\"set\":\"LEA\",\"number\":\"161\"}} "
