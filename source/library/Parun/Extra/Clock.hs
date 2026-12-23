{-# LANGUAGE Safe #-}

-- | The monotonic clock, from the one module that reads it off GHC.
module Parun.Extra.Clock
  ( Clock.getMonotonicTime,
    Clock.getMonotonicTimeNSec,
  )
where

import qualified GHC.Clock as Clock
