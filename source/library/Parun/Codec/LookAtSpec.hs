{-# LANGUAGE Safe #-}

module Parun.Codec.LookAtSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.LookAt as LookAt
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LookAt as LookAt
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TopOfLibrary as TopOfLibrary

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LookAt" $ do
  -- Into the Wilds' "look at the top card of your library".
  Spec.it s "MkLookAt" $
    CommonSpec.assertCodec
      s
      LookAt.codec
      ( LookAt.MkLookAt
          (ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1) Nothing LibraryPosition.Top))
          (SlotName.MkSlotName (Text.pack "looked"))
          (PlayerRef.Relative PlayerRelation.You)
      )
      " {\"ref\":{\"type\":\"TopOfLibrary\",\"value\":{\"count\":{\"type\":\"Literal\",\"value\":1},\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}},\"slot\":\"looked\"} "
  -- A non-default looker is written out; nothing in the pool has one yet.
  Spec.it s "MkLookAt, a named looker" $
    CommonSpec.assertCodec
      s
      LookAt.codec
      ( LookAt.MkLookAt
          (ObjectRef.TopOfLibrary (TopOfLibrary.MkTopOfLibrary (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 1) Nothing LibraryPosition.Top))
          (SlotName.MkSlotName (Text.pack "looked"))
          (PlayerRef.Relative PlayerRelation.Opponent)
      )
      " {\"looker\":{\"type\":\"Relative\",\"value\":\"Opponent\"},\"ref\":{\"type\":\"TopOfLibrary\",\"value\":{\"count\":{\"type\":\"Literal\",\"value\":1},\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}},\"slot\":\"looked\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LookAt.codec
