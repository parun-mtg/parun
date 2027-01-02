{-# LANGUAGE Safe #-}

module Parun.Types.ShortcutPick where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Set as Set
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementEntry as ReplacementEntry
import qualified Parun.Types.TriggerEntry as TriggerEntry

-- | CR 733.2a: what an answer by index chose from its question's offer, in the
-- answer's order.
data ShortcutPick
  = -- | CR 603.3b: triggered abilities, the first put on the stack first.
    Triggers [TriggerEntry.TriggerEntry]
  | -- | CR 616.1: the replacement or prevention effect applied first.
    Replacement ReplacementEntry.ReplacementEntry
  | -- | CR 700.2: modes, of an object with these names.
    Modes (Set.Set CardName.CardName) [Mode.Mode Card.Card (GrantedAbility.GrantedAbility Card.Card)]
  | -- | CR 608.2d: an instruction of a mode, of an object with these names.
    Branch (Set.Set CardName.CardName) (Mode.Mode Card.Card (GrantedAbility.GrantedAbility Card.Card)) ClauseIndex.ClauseIndex
  | -- | CR 608.2f: players and objects, the first handled first.
    Recipients [Recipient.Recipient]
  | Objects [ObjectId.ObjectId]
  | -- | CR 601.2h: parts of a cost, the first paid first.
    CostParts [NonEmpty.NonEmpty (CostComponent.CostComponent Keyword.Keyword)]
  | -- | CR 208.2b: the shape an object enters with.
    Shape (EntryOption.EntryOption (GrantedAbility.GrantedAbility Card.Card))
  | -- | CR 614.1a: a kind of token, by name.
    TokenKind CardName.CardName
  | Printings [PrintingId.PrintingId]
  deriving (Eq, Ord, Show)
