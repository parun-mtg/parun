{-# LANGUAGE Safe #-}

module Parun.Extra.Eq where

-- | The value, evaluated all the way down once it is evaluated at all, as
-- comparing it with itself reads the whole of it: so it holds on to nothing
-- it was computed from.
whole :: (Eq a) => a -> a
whole x = seq (x == x) x
