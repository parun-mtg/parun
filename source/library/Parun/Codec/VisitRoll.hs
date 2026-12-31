{-# LANGUAGE Safe #-}

module Parun.Codec.VisitRoll where

import qualified Data.Set as Set
import qualified Parun.Codec.DieResult as DieResult
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.VisitRoll as VisitRoll

codec :: Codec.Codec VisitRoll.VisitRoll
codec =
  Fields.object $
    VisitRoll.MkVisitRoll
      <$> Fields.required "rolled" (DieResult.codec PlayerId.codec) VisitRoll.rolled
      <*> Fields.defaulted "visited" Set.empty (Common.set ObjectId.codec) VisitRoll.visited
