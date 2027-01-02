{-# LANGUAGE Safe #-}

module Parun.Codec.Printing where

import qualified Data.Set as Set
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.PrintingFacts as PrintingFacts
import qualified Parun.Codec.PrintingIdentity as PrintingIdentity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Printing as Printing

-- | The whole record, which is what a card FILE holds and what
-- Parun.CardsSpec's honesty round trip over the corpus reads.
--
-- The card's own keys plus CR 718.1's `lights`, CR 207.5's `circled`, the
-- `options` chosen, `filedAs`, CR 903.4b's `chosenColor`, `chosenYear`,
-- `identity` and `facts`, which a card file never writes: Parun.Registry reads
-- files as cards, and each belongs to a printing.
codec :: Codec.Codec Printing.Printing
codec =
  Fields.object $
    Printing.MkPrinting
      <$> Card.fields Printing.card
      <*> Fields.defaulted "lights" Set.empty (Common.set Common.natural) Printing.lights
      <*> Fields.defaulted "circled" Set.empty (Common.set Color.codec) Printing.circled
      <*> Fields.defaulted "options" Set.empty (Common.set Common.text) Printing.options
      <*> Fields.defaulted "filedAs" Nothing (Common.maybe CardName.codec) Printing.filedAs
      <*> Fields.defaulted "chosenColor" Nothing (Common.maybe Color.codec) Printing.chosenColor
      <*> Fields.defaulted "chosenYear" Nothing (Common.maybe Common.natural) Printing.chosenYear
      <*> Fields.defaulted "identity" Nothing (Common.maybe PrintingIdentity.codec) Printing.identity
      <*> Fields.defaulted "facts" Nothing (Common.maybe PrintingFacts.codec) Printing.facts
