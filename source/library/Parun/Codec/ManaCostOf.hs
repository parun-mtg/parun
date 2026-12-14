{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.ManaCostOf where

import qualified Parun.Codec.CostSymbols as CostSymbols
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CostSymbols as CostSymbols
import qualified Parun.Types.ManaCostOf as ManaCostOf

-- | No symbols means every symbol.
codec :: Codec.Codec ManaCostOf.ManaCostOf
codec = Fields.object $ do
  among <- Fields.required "among" (Filter.codec Keyword.codec) ManaCostOf.among
  symbols <- Fields.defaulted "symbols" CostSymbols.EverySymbol CostSymbols.codec ManaCostOf.symbols
  pure ManaCostOf.MkManaCostOf {ManaCostOf.among = among, ManaCostOf.symbols = symbols}
