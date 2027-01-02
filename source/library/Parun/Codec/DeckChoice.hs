{-# LANGUAGE Safe #-}

module Parun.Codec.DeckChoice where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.DeckOption as DeckOption
import qualified Parun.Codec.OptionList as OptionList
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DeckChoice as DeckChoice

codec :: (Typeable.Typeable card, Eq card) => Codec.Codec card -> Codec.Codec (DeckChoice.DeckChoice card)
codec cardCodec =
  Fields.object $
    DeckChoice.MkDeckChoice
      <$> Fields.defaulted "fewest" 0 Common.natural DeckChoice.fewest
      <*> Fields.defaulted "atMost" Nothing (Common.maybe Common.natural) DeckChoice.atMost
      <*> Fields.defaulted "every" Nothing (Common.maybe OptionList.codec) DeckChoice.every
      <*> Fields.defaulted "options" [] (Common.list (DeckOption.codec cardCodec)) DeckChoice.options
