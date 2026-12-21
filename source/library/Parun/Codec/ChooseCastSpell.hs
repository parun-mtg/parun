{-# LANGUAGE Safe #-}

module Parun.Codec.ChooseCastSpell where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChooseCastSpell as ChooseCastSpell

-- | A bare object keyed by the record's field names, all required.
codec :: Codec.Codec ChooseCastSpell.ChooseCastSpell
codec =
  Fields.object $
    ChooseCastSpell.MkChooseCastSpell
      <$> Fields.required "filter" (Filter.codec Keyword.codec) ChooseCastSpell.filter
      <*> Fields.required "player" SlotName.codec ChooseCastSpell.player
      <*> Fields.required "spell" SlotName.codec ChooseCastSpell.spell
