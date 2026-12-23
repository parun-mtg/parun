{-# LANGUAGE Safe #-}

module Parun.Codec.IfTakenSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified GHC.Stack as Stack
import qualified Parun.Codec.IfTaken as IfTaken
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.IfTaken as IfTaken

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.IfTaken" $ do
  -- CR 118.12: Worms of the Earth's "if a player does either", both ordinals.
  Spec.it s "AnyTaken" $
    CommonSpec.assertCodec
      s
      IfTaken.codec
      (IfTaken.AnyTaken (ClauseIndex.MkClauseIndex 0 :| [ClauseIndex.MkClauseIndex 1]))
      " {\"type\":\"AnyTaken\",\"value\":[0,1]} "
  -- CR 608.2c / 118.12a: Development's "unless any opponent has you draw a card".
  Spec.it s "NoneTaken" $
    CommonSpec.assertCodec
      s
      IfTaken.codec
      (IfTaken.NoneTaken (NonEmpty.singleton (ClauseIndex.MkClauseIndex 2)))
      " {\"type\":\"NoneTaken\",\"value\":[2]} "
  -- CR 118.12: Lich's "If you can't".
  Spec.it s "Couldnt" $
    CommonSpec.assertCodec
      s
      IfTaken.codec
      (IfTaken.Couldnt (NonEmpty.singleton (ClauseIndex.MkClauseIndex 0)))
      " {\"type\":\"Couldnt\",\"value\":[0]} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s IfTaken.codec
