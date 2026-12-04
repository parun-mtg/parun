module Parun.Types.Create where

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
    -- | CR 701.16a: the instruction is "investigate", so each Clue is a
    -- Parun.Types.PlayerAction Investigate by its creator, not a bare "create a
    -- Clue token" (Air Nomad Legacy). Parun.CardSpec pins it to the Oracle text.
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
    triggeredAbilitiesOf :: Maybe ObjectRef.ObjectRef
  }
  deriving (Eq, Ord, Show)
