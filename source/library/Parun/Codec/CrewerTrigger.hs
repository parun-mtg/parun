{-# LANGUAGE Safe #-}

module Parun.Codec.CrewerTrigger where

import qualified Parun.Codec.ActingPermanent as ActingPermanent
import qualified Parun.Codec.KeywordFamily as KeywordFamily
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.CrewerTrigger as CrewerTrigger

-- | The bearer itself writes no key (CrewerTrigger.self).
codec :: Codec.Codec CrewerTrigger.CrewerTrigger
codec =
  Fields.object $
    CrewerTrigger.MkCrewerTrigger
      <$> Fields.required "keyword" KeywordFamily.codec CrewerTrigger.keyword
      <*> Fields.defaulted "crewer" ActingPermanent.Self ActingPermanent.codec CrewerTrigger.crewer
