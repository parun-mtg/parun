{-# LANGUAGE Safe #-}

module Parun.Types.CreateCopy where

import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Zone as Zone

-- | The payload of Parun.Types.Effect's CreateCopy arm. Several copies enter
-- simultaneously (CR 614.12, CR 616.1g).
data CreateCopy card ability = MkCreateCopy
  { quantity :: Quantity.Quantity,
    -- | What each token copies: the objects a ref names, or a card outside the game (CR 707.13).
    original :: CopyOriginal.CopyOriginal card,
    -- | How the tokens enter (CR 122.6); no riders is CR 110.5b's default.
    --
    -- Only `counters`, `countersOf`, `tapped`, `attacking`, `blocking` and
    -- `attachedTo` are read here (Parun.EffectLintSpec).
    riders :: EntryRiders.EntryRiders Quantity.Quantity ability,
    -- | CR 603.7c: the slot the minted token is bound under.
    slot :: Maybe SlotName.SlotName,
    -- | CR 707.9's "except ..." clause, joining the copiable values (CR 707.9b); empty for none.
    --
    -- An exception that adds counters is one of the `riders` instead
    -- (CR 707.9e).
    exceptions :: [CopyException.CopyException Quantity.Quantity ability],
    -- | CR 111.2: who creates the copies, so who owns and controls them.
    creator :: PlayerRef.PlayerRef,
    -- | CR 607.1: does a later ability of the source refer to this token (Links.enteredWith)?
    --
    -- Opt-in, since a row keeps two otherwise identical mana sources from being
    -- interchangeable (data/scenarios/dance-of-many-*.json).
    linked :: Bool,
    -- | CR 607.1d / 607.2a: the slot of the exiled cards the token's granted ability refers to.
    --
    -- (data/scenarios/hofri-ghostforge-*.json)
    linkExiled :: Maybe SlotName.SlotName,
    -- | CR 101.1: where the copies are created: the battlefield, or exile, where each stays while it has suspend.
    --
    -- (docs/decisions/what-tokens-created-in-exile-are.md)
    zone :: Zone.Zone
  }
  deriving (Eq, Ord, Show)

-- | What a card minting a single copy writes, and the value the codec elides.
defaultQuantity :: Quantity.Quantity
defaultQuantity = Quantity.Literal 1
