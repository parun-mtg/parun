{-# LANGUAGE Safe #-}

module Parun.Codec.OrElse where

import qualified Parun.Codec.CardSelection as CardSelection
import qualified Parun.Codec.ClauseIndex as ClauseIndex
import qualified Parun.Codec.OrElseLoop as OrElseLoop
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardSelection as CardSelection.Type
import qualified Parun.Types.OrElse as OrElse
import qualified Parun.Types.PlayerRef as PlayerRef.Type
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | Every key but the siblings' ordinals is elided at its unmarked value: the
-- chooser at "you" (CR 405.4), the villainous flag at CR 608.2d's ordinary
-- either-or, and the selection, count, draft and loop at one choice of one branch.
codec :: Codec.Codec OrElse.OrElse
codec =
  Fields.object $
    OrElse.MkOrElse
      <$> Fields.required "siblings" (Common.set ClauseIndex.codec) OrElse.siblings
      <*> Fields.defaulted "chooser" defaultChooser PlayerRef.codec OrElse.chooser
      <*> Fields.defaulted "villainous" False Common.boolean OrElse.villainous
      <*> Fields.defaulted "selection" CardSelection.Type.ByChoice CardSelection.codec OrElse.selection
      <*> Fields.defaulted "count" 1 Common.natural OrElse.count
      <*> Fields.defaulted "drafted" False Common.boolean OrElse.drafted
      <*> Fields.defaulted "forEach" Nothing (Common.maybe OrElseLoop.codec) OrElse.forEach

-- | CR 608.2d: who announces the branch unless the card names somebody else.
defaultChooser :: PlayerRef.Type.PlayerRef
defaultChooser = PlayerRef.Type.Relative PlayerRelation.You
