{-# LANGUAGE Safe #-}

-- | Random bytes from @/dev/urandom@, on POSIX.
module Parun.Entropy.Draw where

import qualified Data.ByteString as ByteString
import qualified System.IO as IO

-- | Up to this many bytes from @/dev/urandom@.
draw :: Int -> IO ByteString.ByteString
draw count = IO.withBinaryFile "/dev/urandom" IO.ReadMode $ \handle -> ByteString.hGet handle count
