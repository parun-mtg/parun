{-# LANGUAGE Safe #-}

module Parun.Codec.DeckOptions where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.DeckOption as DeckOption
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DeckOptions as DeckOptions

codec :: (Typeable.Typeable card, Eq card) => Codec.Codec card -> Codec.Codec (DeckOptions.DeckOptions card)
codec cardCodec =
  Fields.object $
    DeckOptions.MkDeckOptions
      <$> Fields.defaulted "exactlyOne" False Common.boolean DeckOptions.exactlyOne
      <*> Fields.required "options" (Common.list (DeckOption.codec cardCodec)) DeckOptions.options
