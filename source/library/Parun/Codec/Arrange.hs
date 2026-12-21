{-# LANGUAGE Safe #-}

module Parun.Codec.Arrange where

import qualified Parun.Codec.CardSelection as CardSelection
import qualified Parun.Codec.LibraryPosition as LibraryPosition
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Arrange as Arrange
import qualified Parun.Types.CardSelection as CardSelection.Type
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | @chooser@ defaults to "you", the reading of every printed "put them back in
-- any order" that names nobody (CR 608.2c), @selection@ to the chooser's
-- order; @shuffleFirst@ to no shuffle.
codec :: Codec.Codec Arrange.Arrange
codec =
  Fields.object $
    Arrange.MkArrange
      <$> Fields.required "ref" ObjectRef.codec Arrange.ref
      <*> Fields.defaulted "chooser" (PlayerRef.Relative PlayerRelation.You) PlayerRef.codec Arrange.chooser
      <*> Fields.defaulted "end" Nothing (Common.maybe LibraryPosition.codec) Arrange.end
      <*> Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) Arrange.slot
      <*> Fields.defaulted "selection" CardSelection.Type.ByChoice CardSelection.codec Arrange.selection
      <*> Fields.defaulted "shuffleFirst" Nothing (Common.maybe PlayerRef.codec) Arrange.shuffleFirst
