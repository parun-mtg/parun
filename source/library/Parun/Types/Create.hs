{-# LANGUAGE Safe #-}

module Parun.Types.Create where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.CreatePart as CreatePart
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.ShownDie as ShownDie
import qualified Parun.Types.SlotName as SlotName

-- | CR 111.1's token creation: who creates them, how many, of what card,
-- entering how, and under what name the rest of the instruction list may read
-- them.
data Create card ability = MkCreate
  { quantity :: Quantity.Quantity,
    card :: card,
    -- | How the tokens enter; no riders is CR 110.5b's default.
    riders :: EntryRiders.EntryRiders Quantity.Quantity ability,
    -- | The slot the created tokens are bound to, for a later effect in the same list to read.
    slot :: Maybe SlotName.SlotName,
    -- | CR 111.2: who creates, so owns, the tokens; several each do, in APNAP order (CR 608.2f).
    creator :: PlayerRef.PlayerRef,
    -- | CR 607.2c: does another ability of the source refer to these tokens?
    --
    -- (data/scenarios/tetravus-*.json)
    linked :: Bool,
    -- | CR 701.16a: the instruction says "investigate" (pinned to Oracle text by Parun.CardSpec).
    investigate :: Bool,
    -- | The die each token IS, its number settled off the pre-effect board (CR 608.2h).
    die :: Maybe (ShownDie.ShownDie Quantity.Quantity),
    -- | CR 111.3: the objects whose triggered abilities join the token's, read as this executes.
    triggeredAbilitiesOf :: Maybe ObjectRef.ObjectRef,
    -- | CR 608.2c: the instruction is performed `quantity` times, each its own creation.
    --
    -- (docs/decisions/whether-a-token-keyword-action-performed-several-times-is-one-creation.md)
    individually :: Bool,
    -- | CR 608.2f: the other kinds of token this one instruction makes, in the same action.
    --
    -- A second "create" is its own Create
    -- (docs/decisions/whether-two-create-instructions-joined-by-and-are-one-creation.md).
    --
    -- Unprinted: further kinds beside `investigate`, `individually`, `named`,
    -- `die`, `triggeredAbilitiesOf`, or riders that define characteristics,
    -- which Parun.Codec.Create refuses. A host the riders name is for the
    -- kinds that can be attached (CR 303.4h).
    also :: [CreatePart.CreatePart card],
    -- | CR 111.3: the creator makes up the token's name before it is made ("and name it").
    --
    -- (docs/decisions/when-a-token-its-creator-names-is-named.md)
    --
    -- Unprinted: several tokens named by one instruction, which
    -- Parun.Codec.Create refuses.
    named :: Bool,
    -- | CR 101.1 / 903.3: if the source is their creator's commander, each of these tokens is too.
    --
    -- (docs/decisions/whether-each-jimothy-is-your-commander.md)
    --
    -- Unprinted: another kind of token made beside one, which
    -- Parun.Codec.Create refuses.
    alsoCommander :: Bool
  }
  deriving (Eq, Ord, Show)

-- | Every kind the instruction makes, its own first.
parts :: Create card ability -> NonEmpty.NonEmpty (CreatePart.CreatePart card)
parts create = CreatePart.MkCreatePart (quantity create) (card create) NonEmpty.:| also create
