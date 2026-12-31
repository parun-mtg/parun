{-# LANGUAGE Safe #-}

module Parun.Codec.CrewerTrigger where

import qualified Parun.Codec.ActingPermanent as ActingPermanent
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.TapKeyword as TapKeyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.CrewerTrigger as CrewerTrigger
import qualified Parun.Types.Filter as Filter.Type

-- | The bearer itself, or anything crewed, writes no key (CrewerTrigger.self).
codec :: Codec.Codec CrewerTrigger.CrewerTrigger
codec =
  Fields.object $
    CrewerTrigger.MkCrewerTrigger
      <$> Fields.required "keyword" TapKeyword.codec CrewerTrigger.keyword
      <*> Fields.defaulted "crewer" ActingPermanent.Self ActingPermanent.codec CrewerTrigger.crewer
      <*> Fields.defaulted "crewed" (Filter.Type.And []) (Filter.codec Keyword.codec) CrewerTrigger.crewed
