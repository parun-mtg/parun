{-# LANGUAGE Safe #-}

module Parun.Types.FlipCoin where

import qualified Parun.Types.CoinReading as CoinReading
import qualified Parun.Types.FlipCount as FlipCount
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's FlipCoin arm (CR 705.1): how many
-- coins, which of CR 705.2's two kinds of flip, and the slots the tallies are
-- bound at.
--
-- Unprinted: an until-loss flip read for its faces, which has no loss to stop
-- at (CR 705.2), or flipped by anyone but its controller. Parun.CardSpec's "an
-- until-loss coin flip is a win/lose flip by its controller" keeps both out of
-- card data.
--
-- `slot` counts the flips WON, or the coins that came up HEADS, by `reading`;
-- `misses` binds the OTHER side of the same flips.
--
-- The flippers flip at once (CR 608.2f), choosing in APNAP order (CR 101.4),
-- each calling their own coin (CR 705.2); the tallies sum over them.
--
-- `each` flips one coin per OBJECT or PLAYER, swept once before the first
-- (CR 608.2h). `slot` and `misses` then bind the OWNERS whose coin hit and
-- missed, as groups rather than tallies.
--
-- Unprinted: a per-owner flip of several coins each, or by several flippers for
-- anyone but themselves. Neither says which coin is an owner's;
-- Parun.CardSpec's "a per-owner coin flip is one coin, by its controller or by
-- its owner" keeps them out of card data.
--
-- Construct with BRACE syntax everywhere: positional construction absorbs a new
-- field in argument order with nothing red.
data FlipCoin = MkFlipCoin
  { count :: FlipCount.FlipCount,
    reading :: CoinReading.CoinReading,
    slot :: SlotName.SlotName,
    misses :: Maybe SlotName.SlotName,
    flipper :: PlayerRef.PlayerRef,
    each :: Maybe ObjectRef.ObjectRef
  }
  deriving (Eq, Ord, Show)

-- | What an instruction flipping ONE coin writes, and the value the codec
-- elides.
defaultCount :: FlipCount.FlipCount
defaultCount = FlipCount.Coins (Quantity.Literal 1)

-- | What CR 705.2's win\/lose flip writes, and the value the codec elides.
defaultReading :: CoinReading.CoinReading
defaultReading = CoinReading.Wins

-- | The `each` of an instruction whose every flipper flips one coin of their own.
eachFlipper :: ObjectRef.ObjectRef
eachFlipper = ObjectRef.Players PlayersWho.MkPlayersWho {PlayersWho.players = PlayerRef.Candidate, PlayersWho.who = Nothing, PlayersWho.whose = Nothing}

-- | What an instruction flipped by its controller writes (CR 109.5), and the
-- value the codec elides.
defaultFlipper :: PlayerRef.PlayerRef
defaultFlipper = PlayerRef.Relative PlayerRelation.You
