{-# LANGUAGE Safe #-}

module Parun.Types.ChoosePlayer where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName

-- | CR 608.2d: the payload of Parun.Types.Effect's ChoosePlayer arm -- which
-- players a resolving effect offers, and where the answer is bound.
--
-- The SCOPE is what separates Skullwinder's "choose an opponent"
-- (PlayerScope.Related Opponent) from Stadium Vendors' "choose a player"
-- (PlayerScope.Related AnyPlayer, which includes the chooser). It is resolved through
-- Parun.Engine.PlayerEffect.playersInScope, the one fold every player-set read
-- shares, against the player `perspective` names, CR 109.5's "you" -- the
-- resolving controller -- by default.
data ChoosePlayer = MkChoosePlayer
  { scope :: PlayerScope.PlayerScope,
    -- | The player Filter narrowing `scope`, Parun.Types.PlayersWho's `who`
    -- (Boreas Charger's "an opponent who controls more lands than you", CR 608.2d), whose "you" is
    -- the resolving controller whatever `perspective` names (CR 109.5).
    who :: Maybe (Filter.Filter Keyword.Keyword),
    slot :: SlotName.SlotName,
    -- | Players a slot names that are not offered -- Dack Fayden, Helping
    -- Hand's "for each of those permanents, choose a different opponent",
    -- over the loop's Parun.Engine.Binding.chosenForOthers. A slot naming
    -- nobody excludes nobody, as PlayerRef.EachPlayerExcept's does.
    excluding :: Maybe SlotName.SlotName,
    -- | The slot whose objects a player must be able to host to be offered
    -- (CR 701.3a, 608.2d): @self@ for Curse of Leeches' "attach it to a player",
    -- the loop's member for The Unluckiest Planeswalker's "for each Aura".
    attaching :: Maybe SlotName.SlotName,
    -- | CR 607.2d: whether the choice is also written to the source as its
    -- PlayerChoice.ChosenPlayer, which its other abilities read as "the chosen
    -- player" (Imprison This Insolent Wretch).
    linked :: Bool,
    -- | A linked choice made in secret, ChooseQuality.secret's reading (Stalking Leonin).
    --
    -- Unprinted: one that isn't linked. Parun.Codec.ChoosePlayer refuses it.
    secret :: Bool,
    -- | CR 608.2d: who chooses, You by default; Choose Your Champion's "target
    -- opponent chooses a player". The scope is still read against `perspective`.
    chooser :: PlayerRef.PlayerRef,
    -- | CR 109.5: whose "you" the scope is read against, You by default; Shared
    -- Fate's "one of THEIR opponents'" names the drawing player's slot.
    perspective :: PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
