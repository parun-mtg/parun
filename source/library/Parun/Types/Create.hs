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

-- | CR 111.1's token creation: WHO creates them, how many, of what card,
-- entering how, and under what name the rest of the instruction list may read
-- them.
--
-- Parametric in @card@ for 'Parun.Types.Effect.Effect'\'s reason: the token's
-- card is card DATA nested inside card data, and the parameter is what keeps
-- 'Parun.Types.Effect' from naming a concrete card type; @ability@ is the
-- riders' (EntryRiders).
data Create card ability = MkCreate
  { quantity :: Quantity.Quantity,
    card :: card,
    -- | CR 110.5b's default is no riders at all, which is most tokens, so the
    -- key is elided rather than written.
    riders :: EntryRiders.EntryRiders Quantity.Quantity ability,
    -- | The slot the created tokens are bound to, when a later effect in the
    -- same list reads them. Absent when nothing does.
    slot :: Maybe SlotName.SlotName,
    -- | CR 111.2: "the player who creates a token is its owner. The token enters
    -- the battlefield under that player's control." CR 109.5's "you" is the
    -- default and covers almost every printing, so the key is elided; a card
    -- says otherwise when the creator is somebody the sentence identifies --
    -- Rampage of the Clans' "for each permanent destroyed this way, ITS
    -- CONTROLLER creates a 3/3 green Centaur creature token", where the
    -- reference is a PlayerRef.HolderOfBound over the loop's own member.
    --
    -- A PlayerRef and not a PlayerId: only a resolution knows a seat. A
    -- reference naming SEVERAL players creates the tokens for each of them, in
    -- APNAP order (CR 608.2f); one naming nobody creates none (CR 101.3).
    creator :: PlayerRef.PlayerRef,
    -- | CR 607.2c: does another ability of the source refer to these tokens?
    -- Parun.Types.CreateCopy's `linked`. Tetravus' scenarios prove it.
    linked :: Bool,
    -- | CR 701.16a: the instruction says "investigate", not "create a Clue
    -- token"; Parun.CardSpec pins it to the Oracle text.
    investigate :: Bool,
    -- | The die each token IS, showing the number this settles to off the
    -- pre-effect board (CR 608.2h) -- Pippa, Duchess of Dice's "it becomes a
    -- green Die creature token", whose rulings have the token represented by the
    -- die just rolled. Nothing for every other token.
    die :: Maybe (ShownDie.ShownDie Quantity.Quantity),
    -- | CR 111.3: the objects whose triggered abilities join the token's
    -- effect-defined text, read as the effect executes (The Book of Vile
    -- Darkness's "all triggered abilities of the exiled cards", copiable values
    -- by its ruling). Nothing for every other token.
    triggeredAbilitiesOf :: Maybe ObjectRef.ObjectRef,
    -- | CR 608.2c: the instruction makes one token and is performed `quantity`
    -- times, each its own creation: "incubate 2 twice" (CR 701.53a), Glissa,
    -- Herald of Predation. `investigate` says so by itself. ForEach's
    -- `individually`, for a count
    -- (docs/decisions/whether-a-token-keyword-action-performed-several-times-is-one-creation.md).
    individually :: Bool,
    -- | CR 608.2f: the other kinds of token this one instruction makes, in the
    -- same action, by the same creators and under the same riders: Bestial
    -- Menace's "a 2/2 green Wolf creature token, and a 3/3 green Elephant
    -- creature token". Empty for one kind. A second "create" is its own Create
    -- (docs/decisions/whether-two-create-instructions-joined-by-and-are-one-creation.md).
    --
    -- Unprinted: further kinds beside `investigate`, `individually`, `die`,
    -- `triggeredAbilitiesOf`, or riders that define characteristics or name a
    -- host, which Parun.Codec.Create refuses.
    also :: [CreatePart.CreatePart card]
  }
  deriving (Eq, Ord, Show)

-- | Every kind the instruction makes, its own first.
parts :: Create card ability -> NonEmpty.NonEmpty (CreatePart.CreatePart card)
parts create = CreatePart.MkCreatePart (quantity create) (card create) NonEmpty.:| also create
