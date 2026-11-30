{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.CreateCopy where

import qualified Data.Data as Data
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's CreateCopy arm (#1305).
--
-- The quantity is how many copies. Rite of Replication is the only producer
-- above one, and its five enter SIMULTANEOUSLY, which is what CR 614.12's entry
-- loop and CR 616.1g's containment are asked about.
data CreateCopy card ability = MkCreateCopy
  { quantity :: Quantity.Quantity,
    -- | What each token copies: the objects a ref names, or a card outside the
    -- game -- the Oracle reference's by name or at random (CR 707.13), or one
    -- the effect defines. BecomeCopy's type, so both opcodes read an original
    -- one way.
    original :: CopyOriginal.CopyOriginal card,
    -- | CR 110.5b's default is no riders at all, which is every copy token in
    -- data/cards but Littjara Mirrorlake's, so the key is elided rather than
    -- written.
    --
    -- The SAME record Create and MoveToZone carry, rather than a bare counter
    -- map of this opcode's own: CR 122.6 does not care which door an object
    -- arrives by, and Littjara Mirrorlake's "except it enters with an additional
    -- +1/+1 counter on it" is the same sentence Eyes of Gitaxias writes over a
    -- Create. `counters`, `tapped`, `attacking`, `blocking` and `attachedTo`
    -- are read here; Parun.EffectLintSpec lints that no CreateCopy in the pool
    -- sets any of the others.
    riders :: EntryRiders.EntryRiders Quantity.Quantity ability,
    -- | CR 603.7c: the slot the minted token is bound under, Create.slot's
    -- shape -- Flamerush Rider's "Exile the token at end of combat".
    slot :: Maybe SlotName.SlotName,
    -- | CR 707.9's "except ..." clause, empty for a copy effect that states none.
    -- The SAME list EntryRewrite.AsCopy and Parun.Types.BecomeCopy carry, applied
    -- by the same fold (Parun.Engine.Replacement.applyCopyExceptions) into the
    -- snapshot the token is minted from, which is CR 707.9b's requirement that
    -- the excepted value join the copiable values -- Multiversal Recruitment's
    -- "except it isn't legendary".
    --
    -- NOT the same clause as `riders` above, though both reach the token: an
    -- exception modifies the copiable values (CR 707.2), while an entry rider is
    -- CR 122.6's counters written onto the object. Littjara Mirrorlake's "except
    -- it enters with an additional +1/+1 counter on it" prints as an exception
    -- and is a rider, which is CR 707.9e's distinction rather than a spelling
    -- choice.
    exceptions :: [CopyException.CopyException ability],
    -- | CR 111.2: who creates the copies, so who owns and controls them;
    -- Parun.Types.Create's `creator`, defaulted and elided the same way.
    -- Echocasting Symposium's "target player creates" is a PlayerRef.InSlot.
    creator :: PlayerRef.PlayerRef,
    -- | CR 607.1: does a later ability of the source refer to this token? Files
    -- it in GameState.enteredWith for Filter.EnteredWithSource; opt-in, since a
    -- row keeps two otherwise identical mana sources from being interchangeable
    -- (Parun.Engine.Interchangeable.namedByRelation). Dance of Many's scenarios
    -- prove it.
    linked :: Bool,
    -- | CR 607.1d / 607.2a: the slot holding the cards this ability exiled that
    -- the token's granted ability calls "the exiled card" (ExiledPile.OfCreator);
    -- their links join the token. Hofri Ghostforge's scenarios prove it.
    linkExiled :: Maybe SlotName.SlotName
  }
  deriving (Data.Data, Eq, Ord, Show)

-- | What a card minting a single copy writes, and the value the codec elides.
defaultQuantity :: Quantity.Quantity
defaultQuantity = Quantity.Literal 1
