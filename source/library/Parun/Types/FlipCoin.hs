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
-- one instruction flips, which of CR 705.2's two kinds of flip they are, and the
-- slots the tallies are bound at for a later effect of the same resolution to
-- read as Parun.Types.Quantity's InSlot.
--
-- `count` holds a Quantity because the printed instructions are not all
-- numerals: Ral Zarek's "flip five coins" is a literal and Flock of Rabid
-- Sheep's "flip X coins" is the announced X. Nothing in rule 705 bounds it. One
-- is the value the codec elides, which is nearly every flip in data/cards/.
-- Mirror March's "flip a coin until you lose a flip" fixes no number at all,
-- which is Parun.Types.FlipCount's other arm.
--
-- Unprinted: an until-loss flip read for its faces, which has no loss to stop
-- at (CR 705.2), or flipped by anyone but its controller. Parun.CardSpec's "an
-- until-loss coin flip is a win/lose flip by its controller" keeps both out of
-- card data.
--
-- `reading` picks which of CR 705.2's two kinds this is, and so what `slot`
-- counts: how many of the flips the flipper WON, or how many coins came up
-- HEADS. One field beside one slot rather than a slot apiece, because the rule's
-- two kinds are exclusive -- see Parun.Types.CoinReading.
--
-- `misses` binds the OTHER side of the same flips -- the flips lost under Wins,
-- the coins that came up tails under Heads -- for a card that reads both from
-- one instruction: Mutalith Vortex Beast's "for each flip you win, draw a card.
-- For each flip you lose, this creature deals 3 damage to that player". A second
-- slot on the instruction rather than a third CoinReading, because a lost flip
-- is not a third KIND of flip: CR 705.2 gives the win\/lose flip two exclusive
-- outcomes, and a card reading both cannot flip twice. Bound from the flips
-- actually made rather than left to the card as `count` less `slot`, so it
-- cannot go stale against a count re-read off a later board. Nothing, and
-- elided on the wire, for the cards that read one tally.
--
-- `slot` binds a COUNT and not a yes-or-no, which for the one-coin instruction
-- Winter Sky prints is the 1 or 0 this record used to bind. Quantity's
-- vocabulary is numeric -- IsMonarch, IsStartingPlayer and IsActivePlayer each
-- say so at their own sites -- so a card asking "did I win" arrives there as a
-- comparison against a 0 or a 1, and no new Quantity arm is owed.
--
-- CR 705.2's first-sentence flip also has an ENTRY-REWRITE shape, which does not
-- come here at all: Parun.Types.EntryRewrite's ChoiceByCoinFlip asks
-- Prompt.FlipCoin as a permanent enters and consumes the face on the spot, where
-- this opcode binds a tally for a later effect to read.
--
-- `flipper` is CR 705.2's player or players the instruction is aimed at: You
-- for every printing but Mana Clash's "you and target opponent each" and Goblin
-- Assassin's "each player". A PlayerRef rather than Parun.Types.RollDie's
-- PlayerScope, because the seat can be a target. The flippers flip at once (CR
-- 608.2f), choosing in APNAP order (CR 101.4); each calls their own coin (CR
-- 705.2's last sentence) and is the player Krark's Thumb's "you" watches (CR
-- 614.1a); the tallies sum over them.
--
-- `each` is CR 705's "flip a coin for each" an OBJECT or PLAYER, where the coin
-- belongs to them: Rakdos, the Showstopper's "flip a coin for each creature that
-- isn't a Demon, Devil, or Imp. Destroy each creature whose coin comes up
-- tails", and Mutalith Vortex Beast's "for each opponent you have". Swept once
-- before the first coin (CR 608.2h), one coin per owner, and then `slot` and
-- `misses` bind the OWNERS whose coin hit and missed, as groups, rather than
-- tallies -- Destroy's `permanents` beside its `slot`, one instruction's two
-- readings; Quantity.BoundCount recovers a tally. `eachFlipper` is a flip whose
-- coin belongs to whoever flipped it. Nothing for every flip whose coins belong
-- to nothing, and elided on the wire.
--
-- Not implemented: the questions over such a coin (Prompt.ChooseCoinResult,
-- Prompt.Rethrow) naming its owner (#14962).
--
-- Unprinted: a per-owner flip of several coins each, or by several flippers
-- for anyone but themselves. Neither says which coin is an owner's;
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
