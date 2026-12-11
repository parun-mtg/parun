{-# LANGUAGE DeriveGeneric #-}
{-# LANGUAGE Safe #-}

module Parun.Extra.GenericsSpec where

import qualified GHC.Generics as Generics
import qualified GHC.Stack as Stack
import qualified Parun.Extra.Generics as Generics
import qualified Parun.Spec as Spec

data Sample
  = MkNone
  | MkOne Bool
  | MkTwo Bool Ordering
  deriving (Eq, Show, Generics.Generic)

spec :: (Stack.HasCallStack, Applicative m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Extra.Generics" $ do
  Spec.describe s "every" $ do
    Spec.it s "lists an enumeration as minBound .. maxBound does" $ do
      Spec.assertEq s Generics.every [minBound .. maxBound :: Ordering]

    Spec.it s "lists every constructor and every payload, in order" $ do
      Spec.assertEq
        s
        Generics.every
        ( [MkNone, MkOne False, MkOne True]
            <> fmap (MkTwo False) [LT, EQ, GT]
            <> fmap (MkTwo True) [LT, EQ, GT]
        )
