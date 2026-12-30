{-# LANGUAGE Safe #-}

module Parun.Types.Resolution where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SlotName as SlotName

-- | What an instruction of a resolving spell or ability is followed against
-- (CR 608.2c). Lazy: a caller can leave a field its callee never reads unforced.
data Resolution = MkResolution
  { -- | The object on the stack, which holds the slots bound and the announced X
    -- (CR 601.2b, 603.7c).
    resolving :: ObjectId.ObjectId,
    -- | CR 113.7: the effect's source, which can be gone before it (CR 113.7a).
    source :: ObjectId.ObjectId,
    -- | CR 109.5: the resolving object's controller, never its source's.
    controller :: PlayerId.PlayerId,
    -- | CR 608.2b: the targets still legal, by slot.
    legal :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
  }
  deriving (Eq, Show)

-- | The frame of an object that is its own source, as a spell is.
ofSource :: ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Resolution
ofSource oid pid targets = MkResolution {resolving = oid, source = oid, controller = pid, legal = targets}
