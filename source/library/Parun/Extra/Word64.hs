{-# LANGUAGE Safe #-}

module Parun.Extra.Word64 where

import Data.Bits ((.&.))
import qualified Data.Bits as Bits
import qualified Data.Maybe as Maybe
import qualified Data.Word as Word
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Integer as Integer

-- | Converts a 'Word.Word64' into a 'Natural.Natural'. This is total: every
-- 'Word.Word64' is a natural number.
toNatural :: Word.Word64 -> Natural.Natural
toNatural = Integer.toNaturalSaturating . toInteger

-- | Splits a 'Word.Word64' into its low and high 32 bits.
toWord32s :: Word.Word64 -> (Word.Word32, Word.Word32)
toWord32s w =
  let half :: Word.Word64 -> Word.Word32
      half = Maybe.fromMaybe 0 . Bits.toIntegralSized . (.&. 0xffffffff)
   in (half w, half (Bits.shiftR w 32))

-- | The SplitMix64 finalizer: a bijection that spreads every input bit over
-- the whole output, for hashing rather than for secrecy.
mix :: Word.Word64 -> Word.Word64
mix w0 =
  let w1 = (w0 `Bits.xor` Bits.shiftR w0 30) * 0xbf58476d1ce4e5b9
      w2 = (w1 `Bits.xor` Bits.shiftR w1 27) * 0x94d049bb133111eb
   in w2 `Bits.xor` Bits.shiftR w2 31

-- | Folds a word into a running hash, so the result depends on the order the
-- words come in.
combine :: Word.Word64 -> Word.Word64 -> Word.Word64
combine h w = mix (h `Bits.xor` w)
