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

-- | The payload of Parun.Types.Effect's FlipCoin arm (CR 705.1): how many coins
-- one instruction flips, which of CR 705.2's two kinds of flip they are, and
-- the slots the tallies are bound at for a later effect of the same resolution
-- to read as Parun.Types.Quantity's InSlot.
--
-- Unprinted: an until-loss flip read for its faces, which has no loss to stop
-- at (CR 705.2), or flipped by anyone but its controller. Parun.CardSpec's "an
-- until-loss coin flip is a win/lose flip by its controller" keeps both out of
-- card data.
--
-- `reading` picks CR 705.2's kind, and so what `slot` counts: how many of the
-- flips the flipper WON, or how many coins came up HEADS.
--
-- `misses` binds the OTHER side of the same flips, for a card that reads both
-- (Mutalith Vortex Beast). Bound from the flips made rather than derived as
-- `count` less `slot`, which a later board could change.
--
-- A flip as a permanent enters does not come here: Parun.Types.EntryRewrite's
-- ChoiceByCoinFlip consumes the face on the spot.
--
-- `flipper` is a PlayerRef, because the seat can be a target (Mana Clash). The
-- flippers flip at once (CR 608.2f), choosing in APNAP order (CR 101.4); each
-- calls their own coin (CR 705.2) and is the player Krark's Thumb's "you"
-- watches (CR 614.1a); the tallies sum over them.
--
-- `each` is "flip a coin for each" OBJECT or PLAYER, where the coin belongs to
-- them (Rakdos, the Showstopper). Swept once before the first coin (CR 608.2h),
-- one coin per owner, and then `slot` and `misses` bind the OWNERS whose coin
-- hit and missed, as groups, rather than tallies; Quantity.BoundCount recovers
-- a tally. `eachFlipper` is a flip whose coin belongs to whoever flipped it.
--
-- Unprinted: a per-owner flip of several coins each, or by several flippers for
-- anyone but themselves. Neither says which coin is an owner's;
-- Parun.CardSpec's "a per-owner coin flip is one coin, by its controller or by
-- its owner" keeps them out of card data.
--
-- Construct with BRACE syntax everywhere: positional construction absorbs a new
-- field in argument order with nothing red (#2009, #2021).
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
