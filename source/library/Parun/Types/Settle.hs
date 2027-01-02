{-# LANGUAGE Safe #-}

module Parun.Types.Settle where

import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.Game as Game
import qualified Parun.Types.LandedThrow as LandedThrow
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PayOffer as PayOffer
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Throw as Throw

-- | What code below Parun.Engine.Resolve in the module graph reaches of the
-- resolver, built by Parun.Engine.Resolve.Effect.settleWith.
data Settle = MkSettle
  { -- | CR 614.11a: run what a replacement queued in an event's place.
    queued :: Game.Game (),
    -- | CR 614.1c / 616.1f / 616.1g: run now the queued entry effects whose EntryRun it admits.
    entryEffects :: (EntryRun.EntryRun -> Bool) -> Game.Game (),
    -- | CR 706.1: throw and record a roll, answering the kept results; Nothing if no thrower.
    throwRecorded :: Maybe (Throw.Throw -> Game.Game (LandedThrow.LandedThrow [Natural.Natural])),
    -- | CR 706.1: roll and record a die of this many sides, for its result; Nothing if no thrower.
    rollDie :: PlayerId.PlayerId -> Natural.Natural -> Game.Game (Maybe Natural.Natural),
    -- | CR 705.1: the reflip window over these coins, those places told apart; the ones to reflip.
    reflipWindow :: PlayerId.PlayerId -> NonEmpty.NonEmpty (Maybe Recipient.Recipient, CoinFace.CoinFace) -> [Natural.Natural] -> Game.Game [Natural.Natural],
    -- | CR 610.3 / 610.4: observe what the event just over ends or returns, before the next one.
    observed :: Game.Game (),
    -- | CR 607.1: run once as an object enters, before its replacements apply; notes for them.
    entering :: ObjectId.ObjectId -> Game.Game (),
    -- | CR 701.22a: offer a scryer the casts scrycast allows among the cards they look at.
    scrycast :: PlayerId.PlayerId -> [ObjectId.ObjectId] -> Game.Game (),
    -- | CR 701.34a: this object's proliferation, this many times in turn, by this player.
    proliferate :: ObjectId.ObjectId -> PlayerId.PlayerId -> Natural.Natural -> Game.Game (),
    -- | CR 608.2g: offer a player these objects' prices as one cost; whether none is left unpaid.
    payMana :: PayOffer.PayOffer -> PlayerId.PlayerId -> [(ObjectId.ObjectId, ManaCost.ManaCost)] -> Game.Game Bool
  }

-- | Reaches no resolver; an event is observed at the next settle instead.
none :: Settle
none =
  MkSettle
    { queued = pure (),
      entryEffects = \_ -> pure (),
      throwRecorded = Nothing,
      rollDie = \_ _ -> pure Nothing,
      reflipWindow = \_ _ _ -> pure [],
      observed = pure (),
      entering = \_ -> pure (),
      scrycast = \_ _ -> pure (),
      proliferate = \_ _ _ -> pure (),
      payMana = \_ _ prices -> pure (Foldable.null prices)
    }
