{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE TypeOperators #-}

module Parun.Extra.Generics where

import qualified GHC.Generics as Generics

-- | Every value of a type whose constructors' fields are all 'Bounded' and
-- 'Enum', in constructor order: @[minBound .. maxBound]@ for a sum whose
-- constructors carry payloads.
every :: (Generics.Generic a, Every (Generics.Rep a)) => [a]
every = fmap Generics.to everyRep

-- | A generic representation whose values can be listed.
class Every f where
  everyRep :: [f p]

instance Every Generics.V1 where
  everyRep = []

instance Every Generics.U1 where
  everyRep = [Generics.U1]

instance (Bounded c, Enum c) => Every (Generics.K1 i c) where
  everyRep = fmap Generics.K1 [minBound .. maxBound]

instance (Every f) => Every (Generics.M1 i c f) where
  everyRep = fmap Generics.M1 everyRep

instance (Every f, Every g) => Every (f Generics.:+: g) where
  everyRep = fmap Generics.L1 everyRep <> fmap Generics.R1 everyRep

instance (Every f, Every g) => Every (f Generics.:*: g) where
  everyRep = do
    x <- everyRep
    y <- everyRep
    pure (x Generics.:*: y)
