{-# LANGUAGE Safe #-}

module Parun.Types.Settle where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.Game as Game
import qualified Parun.Types.LandedThrow as LandedThrow
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Throw as Throw

-- | What the roads below Parun.Engine.Resolve reach of the resolver: the
-- zone-change funnel, CR 614's loop and every instruction under them. A
-- PARAMETER rather than an import because Resolve sits above them in the module
-- graph, Parun.Types.ManaAbilityPerformer's reason; that record carries one for
-- the payment path.
--
-- Built by Parun.Engine.Resolve.Effect.settleWith around CR 730.1a's subgame
-- runner. A road with no resolver to reach passes `none`.
data Settle = MkSettle
  { -- | CR 614.11a: run what a replacement queued in an event's place
    -- (Resolve.runReplacementEffects).
    queued :: Game.Game (),
    -- | CR 614.1c with CR 616.1g's Voice of All example: run the effects the
    -- entries so far queued whose EntryRun the predicate admits
    -- (Resolve.runEntryEffects), so a member of a batch acts as it enters,
    -- before the next member's entry applies; the rest wait, and
    -- EntryRun.ThenByPutter's while an event is open.
    --
    -- Called too as each EntryRun.AsEnters rewrite applies (CR 616.1f,
    -- Parun.Engine.Event.Entry.runEntryEffectNow).
    entryEffects :: (EntryRun.EntryRun -> Bool) -> Game.Game (),
    -- | CR 706.1: throw a roll settled below Resolve -- Pokey, the
    -- Scallywagg's instead of a coin flip (CR 614.6), the planar die (CR 901.9)
    -- -- recording it and answering the kept results as its last step. Nothing
    -- where no thrower reaches, which keeps Pokey's substitution out of the
    -- offer (Parun.Engine.Event.Core.proposeFlips).
    throwRecorded :: Maybe (Throw.Throw -> Game.Game (LandedThrow.LandedThrow [Natural.Natural])),
    -- | CR 706.1: roll one die with this many sides for this player, as a cost
    -- does (Clay Golem), recorded; answers its final result (CR 706.2), Nothing
    -- where no thrower reaches.
    rollDie :: PlayerId.PlayerId -> Natural.Natural -> Game.Game (Maybe Natural.Natural),
    -- | CR 705.1: the window Goblin Bookie's reflip is activated in, over
    -- every coin the flipper flipped at once, each beside the member it is for,
    -- and the places of those told apart;
    -- answers the place of the coin to flip again, Nothing for none.
    reflipWindow :: PlayerId.PlayerId -> NonEmpty.NonEmpty (Maybe Recipient.Recipient, CoinFace.CoinFace) -> [Natural.Natural] -> Game.Game (Maybe Natural.Natural),
    -- | CR 610.3 / 610.4: what the event just over ends or returns, observed
    -- before the next one (Resolve.Common.observeAction) -- as each part of a
    -- cost paid outside a resolution is, and the untap step's phasing.
    observed :: Game.Game (),
    -- | CR 607.1: what the road notes of the object it puts onto the
    -- battlefield before the entry's replacements apply, for the as-enters
    -- effects that read it (Apex Observatory's craft materials). Run once, by
    -- Parun.Engine.Event.Core.runEntry, which hands an entry nested in that one
    -- none.
    entering :: ObjectId.ObjectId -> Game.Game ()
  }

-- | A road that reaches no resolver: nothing queued runs, no roll is thrown and
-- no reflip window opens, and an event is observed at the next settle.
none :: Settle
none =
  MkSettle
    { queued = pure (),
      entryEffects = \_ -> pure (),
      throwRecorded = Nothing,
      rollDie = \_ _ -> pure Nothing,
      reflipWindow = \_ _ _ -> pure Nothing,
      observed = pure (),
      entering = \_ -> pure ()
    }
