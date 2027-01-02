{-# LANGUAGE Safe #-}

module Parun.Codec.DeckOptions where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.DeckChoice as DeckChoice
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DeckOptions as DeckOptions

codec :: (Typeable.Typeable card, Eq card) => Codec.Codec card -> Codec.Codec (DeckOptions.DeckOptions card)
codec cardCodec =
  Fields.object $
    DeckOptions.MkDeckOptions
      <$> Fields.defaulted "newName" False Common.boolean DeckOptions.newName
      <*> Fields.defaulted "commanderOnly" False Common.boolean DeckOptions.commanderOnly
      <*> Fields.required "choices" (Common.list (DeckChoice.codec cardCodec)) DeckOptions.choices
