{-# LANGUAGE Safe #-}

module Parun.Types.EntryRefusal where

import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Zone as Zone

-- | Why a permanent that was materialized for its entry loop did not enter
-- after all; each caller of Parun.Engine.Event.Core.runEntry unmakes the entry and
-- then puts the object where the refusing rule says, except a minted Diverted
-- or Merged one, which runEntry has put there.
data EntryRefusal
  = -- | CR 614.1a: an EntryRewrite.PayToEnter went unpaid.
    Unpaid
  | -- | CR 303.4g: it became an Aura as it entered and has nothing legal to enchant.
    Unhosted
  | -- | CR 614.17d: an entry prohibition names it as it would exist on the battlefield.
    Prohibited
  | -- | CR 614.6: a zone-change redirect sends it to this zone and end instead.
    --
    -- Just shuffles that library (CR 701.24a), as the effect it names
    -- (CR 609.1).
    Diverted Zone.Zone LibraryPosition.LibraryPosition (Maybe (Maybe Cause.Cause))
  | -- | CR 731.2b: an EntryRewrite.MergeInto makes it part of this permanent instead.
    Merged ObjectId.ObjectId
  deriving (Eq, Ord, Show)
