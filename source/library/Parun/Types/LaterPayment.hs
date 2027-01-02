{-# LANGUAGE Safe #-}

module Parun.Types.LaterPayment where

import qualified Data.Sequence as Seq
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Uses as Uses

-- | CR 116.2c: "for this long, you may pay this; if you do, this happens", an
-- action a resolution leaves a player (Guardian Angel).
data LaterPayment effect = MkLaterPayment
  { duration :: Duration.Duration,
    cost :: Cost.Cost Keyword.Keyword,
    -- | Who may pay, sampled once, and whom `effects` read as "you" (CR 109.5).
    payer :: PlayerRef.PlayerRef,
    -- | What each payment does, without the stack (CR 116.1).
    effects :: Seq.Seq effect,
    -- | Whether one payment uses the offer up.
    uses :: Uses.Uses
  }
  deriving (Eq, Ord, Show)
