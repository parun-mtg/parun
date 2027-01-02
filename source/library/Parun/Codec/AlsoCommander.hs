{-# LANGUAGE Safe #-}

module Parun.Codec.AlsoCommander where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AlsoCommander as AlsoCommander

codec :: Codec.Codec AlsoCommander.AlsoCommander
codec =
  Fields.object $
    AlsoCommander.MkAlsoCommander
      <$> Fields.required "matching" (Filter.codec Keyword.codec) AlsoCommander.matching
      <*> Fields.defaulted "maximumIdentity" Nothing (Common.maybe Common.natural) AlsoCommander.maximumIdentity
      <*> Fields.defaulted "becomesLegendary" False Common.boolean AlsoCommander.becomesLegendary
