{-# LANGUAGE Safe #-}

module Parun.Codec.CardGuess where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.GuessOver as GuessOver
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardGuess as CardGuess

-- | A bare object keyed by the record's field names, every one required: no
-- printed guess leaves any of them to a default.
codec :: Codec.Codec CardGuess.CardGuess
codec =
  Fields.object $
    CardGuess.MkCardGuess
      <$> Fields.required "cards" ObjectRef.codec CardGuess.cards
      <*> Fields.required "over" GuessOver.codec CardGuess.over
      <*> Fields.required "slot" SlotName.codec CardGuess.slot
      <*> Fields.required "proposition" (Filter.codec Keyword.codec) CardGuess.proposition
