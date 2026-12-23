{-# LANGUAGE Safe #-}

module Parun.Types.Consequence where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Types.Game as Game
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SlotName as SlotName

-- | CR 118.12: what follows from the answers to an offer, `answered` being those
-- answers as the offer hands them back.
data Consequence answered = MkConsequence
  { -- | Whether it is part of the payments' one event
    -- (Parun.Engine.Resolve.Common.joinsPayments), or runs after it.
    joins :: Bool,
    -- | The choices in it, made under these slots without acting on them
    -- (Parun.Engine.Resolve.Common.announces).
    announce :: Maybe (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Game ()),
    -- | Carry it out.
    perform :: answered -> Game.Game ()
  }
