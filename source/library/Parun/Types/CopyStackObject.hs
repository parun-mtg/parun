{-# LANGUAGE Safe #-}

module Parun.Types.CopyStackObject where

import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyTargets as CopyTargets
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's CopyStackObject arm: CR 707.10's "put a
-- copy of it onto the stack" (Twincast, Lithoform Engine). ONE opcode for a
-- spell and both kinds of ability, the executor reading which off the object's
-- Source.
--
-- `targets` is stated by the card: a copy carries the original's targets (CR
-- 707.10) unless the effect says otherwise.
data CopyStackObject ability = MkCopyStackObject
  { ref :: ObjectRef.ObjectRef,
    targets :: CopyTargets.CopyTargets,
    -- | How many copies of each named object: CR 702.40a's "copy it for each
    -- other spell that was cast before it this turn"; a printed "copy" is one.
    quantity :: Quantity.Quantity,
    -- | CR 707.10: who puts the copy onto the stack, and so owns and controls
    -- it -- Meletis Charlatan's "the controller of target instant or sorcery
    -- spell copies it" (PlayerRef.HolderOfBound). CR 109.5's "you" is the value
    -- the codec elides.
    --
    -- PLURAL where the reference names several seats: one copy per named
    -- player, in turn order from the active player (CR 405.3), Curse of Echoes'
    -- "each other player".
    --
    -- The copy's controller is also CR 707.10c's chooser: data/scenarios/copy's
    -- "CR 707.10 the Charlatan's copy is bob's, and bob chooses its new target"
    -- proves it.
    copier :: PlayerRef.PlayerRef,
    -- | CR 707.9's "except ..." clause, empty for a copy effect that states
    -- none (Double Major's "except it isn't legendary"). Applied by
    -- Parun.Engine.Replacement.applyCopyExceptions into the copiable snapshot
    -- the executor stamps on the copy.
    --
    -- A copy of an ABILITY takes none: every arm of CopyException writes a
    -- characteristic, and an ability on the stack has no card behind it to
    -- write one onto (CR 405.1).
    exceptions :: [CopyException.CopyException Quantity.Quantity ability],
    -- | The slot the copies made are bound under, Parun.Types.CreateCopy's
    -- `slot` over CR 707.10's copies -- Spinerock Tyrant's "those spells gain
    -- wither". data/scenarios/spinerock-tyrant proves it.
    slot :: Maybe SlotName.SlotName,
    -- | The card that becomes the copy, moved from its zone onto the stack
    -- rather than a cardless copy minted: Ertai's Meddling's "puts it onto the
    -- stack as a copy of the original spell". Nothing is CR 707.10's ordinary
    -- copy. data/scenarios/ertais-meddling proves it.
    carrier :: Maybe ObjectRef.ObjectRef
  }
  deriving (Eq, Ord, Show)

-- | What a card making one copy writes, and the value the codec elides.
defaultQuantity :: Quantity.Quantity
defaultQuantity = Quantity.Literal 1

-- | CR 707.10's own answer when the effect names nobody else: the copy is put onto
-- the stack by the resolving ability's controller. The value the codec elides.
defaultCopier :: PlayerRef.PlayerRef
defaultCopier = PlayerRef.Relative PlayerRelation.You
