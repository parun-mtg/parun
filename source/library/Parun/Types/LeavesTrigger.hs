{-# LANGUAGE Safe #-}

module Parun.Types.LeavesTrigger where

import qualified Data.Set as Set
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Zone as Zone

-- | CR 603.6c: a permanent leaving the battlefield -- which one, for which
-- zones, and per permanent or per batch (CR 603.2c).
data LeavesTrigger = MkLeavesTrigger
  { permanent :: LeavingPermanent.LeavingPermanent,
    -- | The destinations admitted, any one sufficing; empty for any departure,
    -- CR 603.6c's leaving the game included.
    destinations :: Set.Set OwnedZone.OwnedZone,
    -- | The destinations refused, whatever `destinations` admits; CR 700.4's
    -- graveyard for "without dying", where leaving the game still counts.
    excluded :: Set.Set OwnedZone.OwnedZone,
    batching :: Batching.Batching,
    -- | CR 602.2: only a departure made while the trigger's controller is
    -- activating an ability of this rule-702 keyword (Moved.whileActivating) --
    -- Market Gnome's "while you're activating a craft ability". Nothing for
    -- every departure.
    whileActivating :: Maybe (KeywordDesignator.KeywordDesignator Keyword.Keyword),
    -- | CR 701.8a / 701.8b: True admits only a destruction (Moved.destroyed),
    -- not a sacrifice or another departure -- Karmic Justice's "destroys a
    -- noncreature permanent you control". False for every departure.
    destroyed :: Bool
  }
  deriving (Eq, Ord, Show)

-- | "When this leaves the battlefield": the source, for anywhere, once per
-- permanent. The codec's defaults.
defaultValue :: LeavesTrigger
defaultValue =
  MkLeavesTrigger
    { permanent = LeavingPermanent.Self,
      destinations = Set.empty,
      excluded = Set.empty,
      batching = Batching.EachOccurrence,
      whileActivating = Nothing,
      destroyed = False
    }

-- | CR 700.4's "dies": the permanent is put into a graveyard, anyone's.
dies :: LeavingPermanent.LeavingPermanent -> LeavesTrigger
dies subject = defaultValue {permanent = subject, destinations = Set.singleton (OwnedZone.MkOwnedZone Zone.Graveyard PlayerRelation.AnyPlayer)}

-- | "Leaves the battlefield without dying": CR 603.6c's every departure but
-- CR 700.4's, leaving the game (CR 800.4a) included.
withoutDying :: LeavingPermanent.LeavingPermanent -> LeavesTrigger
withoutDying subject = defaultValue {permanent = subject, excluded = Set.singleton (OwnedZone.MkOwnedZone Zone.Graveyard PlayerRelation.AnyPlayer)}
