{-# LANGUAGE Safe #-}

-- | The page's turns while the engine works through prompts
-- (Parun.Browser.Hotseat.breathing): the page reads its taps only when the
-- game gives it a turn, so one is given at every prompt, whoever answers it,
-- once 'breath' has passed since the last.
module Parun.Web.Breath where

import qualified Parun.Types.PlayerId as PlayerId

-- | Since when, in seconds of the monotonic clock, the page last had a turn;
-- the seat asked at the last prompt, if any, whether a search bot decides
-- it, since when it was asked, and whether the page was drawn waiting on it
-- yet.
data Breath = MkBreath
  { since :: Double,
    deciding :: Maybe PlayerId.PlayerId,
    bot :: Bool,
    asked :: Double,
    drawn :: Bool
  }
  deriving (Eq, Show)

-- | A game starting at `now`, no seat asked yet.
new :: Double -> Breath
new now = MkBreath {since = now, deciding = Nothing, bot = False, asked = now, drawn = False}

-- | Seat `seat` asked at `now`, a search bot's if `isBot`: the page not yet
-- drawn waiting on it.
ask :: PlayerId.PlayerId -> Bool -> Double -> Breath -> Breath
ask seat isBot now b = b {deciding = Just seat, bot = isBot, asked = now, drawn = False}

-- | Whether the page is due a turn at `now`: once 'breath' has passed since
-- it last had one, whoever is asked, a seat answered automatically included.
due :: Double -> Breath -> Bool
due now b = now - since b >= breath

-- | Whether the page's turn at `now` draws the board waiting on the seat
-- asked: only a search bot's, asked 'breath' ago, not drawn yet.
waiting :: Double -> Breath -> Bool
waiting now b = bot b && not (drawn b) && now - asked b >= breath

-- | The page's turn taken at `now`.
taken :: Double -> Breath -> Breath
taken now b = b {since = now, drawn = drawn b || waiting now b}

-- | How long, in seconds, the engine works between the page's turns.
breath :: Double
breath = 0.1
