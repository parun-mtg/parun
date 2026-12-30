{-# LANGUAGE Safe #-}

module Parun.Types.ChoosePlayer where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName

-- | CR 608.2d: which players a resolving effect offers, and where the answer is bound.
data ChoosePlayer = MkChoosePlayer
  { scope :: PlayerScope.PlayerScope,
    -- | Narrows `scope`; its "you" is the resolving controller (CR 109.5), not `perspective`.
    who :: Maybe (Filter.Filter Keyword.Keyword),
    slot :: SlotName.SlotName,
    -- | Players a slot names that are not offered; a slot naming nobody excludes nobody.
    excluding :: Maybe SlotName.SlotName,
    -- | The slot whose objects a player must be able to host to be offered (CR 701.3a, 608.2d).
    attaching :: Maybe SlotName.SlotName,
    -- | CR 607.2d: whether it is also written to the source as its PlayerChoice.ChosenPlayer.
    linked :: Bool,
    -- | A linked choice made in secret, ChooseQuality.secret's reading (Stalking Leonin).
    --
    -- Unprinted: one that isn't linked. Parun.Codec.ChoosePlayer refuses it.
    secret :: Bool,
    -- | CR 608.2d: who chooses, You by default; `scope` is still read against `perspective`.
    chooser :: PlayerRef.PlayerRef,
    -- | CR 109.5: whose "you" the scope is read against, You by default.
    perspective :: PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
