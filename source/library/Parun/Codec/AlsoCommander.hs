{-# LANGUAGE Safe #-}

module Parun.Codec.AlsoCommander where

import qualified Data.Set as Set
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.Supertype as Supertype
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AlsoCommander as AlsoCommander

codec :: Codec.Codec AlsoCommander.AlsoCommander
codec =
  Fields.object $
    AlsoCommander.MkAlsoCommander
      <$> Fields.defaulted "subtypes" Set.empty (Common.set Subtype.codec) AlsoCommander.subtypes
      <*> Fields.defaulted "names" Set.empty (Common.set CardName.codec) AlsoCommander.names
      <*> Fields.defaulted "supertypes" Set.empty (Common.set Supertype.codec) AlsoCommander.supertypes
