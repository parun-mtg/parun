{-# LANGUAGE Safe #-}

module Parun.Types.CopyStackObject where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyTargets as CopyTargets
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | CR 707.10's "put a copy of it onto the stack", for a spell and both kinds
-- of ability. A copy carries the original's targets unless `targets` says
-- otherwise.
data CopyStackObject ability = MkCopyStackObject
  { ref :: ObjectRef.ObjectRef,
    targets :: CopyTargets.CopyTargets,
    -- | How many copies of each named object; a printed "copy" is one.
    quantity :: Quantity.Quantity,
    -- | CR 707.10: who puts the copy onto the stack, so owns and controls it.
    --
    -- One copy per player where the reference names several, in turn order from
    -- the active player (CR 405.3). The copy's controller is also CR 707.10c's
    -- chooser
    -- (data/scenarios/copy/cr-707-10-the-charlatan-s-copy-is-bob-s-and-bob-chooses-its.json).
    copier :: PlayerRef.PlayerRef,
    -- | CR 707.9's "except ..." clause, written into the copy's copiable snapshot; empty for none.
    --
    -- A copy of an ability takes none: every arm of CopyException writes a
    -- characteristic, and an ability on the stack has no card behind it to
    -- write one onto (CR 405.1).
    exceptions :: [CopyException.CopyException Quantity.Quantity ability],
    -- | The slot the copies made are bound under (data/scenarios/spinerock-tyrant).
    slot :: Maybe SlotName.SlotName,
    -- | The card that itself becomes the copy, moved onto the stack; Nothing mints a cardless one.
    --
    -- (data/scenarios/ertais-meddling)
    carrier :: Maybe ObjectRef.ObjectRef,
    -- | CR 715.2: copy the chapter ability of this number each named card has, rather than the object.
    --
    -- Targets are chosen as it is put on the stack (CR 603.3d). Unprinted:
    -- `targets`, `exceptions` or a `carrier` beside it, which nothing reads;
    -- Parun.CardSpec's "a chapter's copy states no more than how many, whose and
    -- its slot" keeps them out of card data.
    -- (data/scenarios/the-many-deeds-of-belzenlok-*)
    chapter :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)

-- | What a card making one copy writes, and the value the codec elides.
defaultQuantity :: Quantity.Quantity
defaultQuantity = Quantity.Literal 1

-- | CR 707.10: the resolving ability's controller, the value the codec elides.
defaultCopier :: PlayerRef.PlayerRef
defaultCopier = PlayerRef.Relative PlayerRelation.You
