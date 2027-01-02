{-# LANGUAGE Safe #-}

-- Tokens created by an instruction (CR 111.1, CR 707.2).
module Parun.Oracle.Syntax.Minting where

import qualified Data.Foldable as Foldable
import qualified Data.Text as Text
import qualified Parun.Oracle.Predefined as Predefined
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | One Clue (CR 701.16a).
investigated :: PlayerRef.PlayerRef -> Effect
investigated who = Effect.Create (creating who EntryRiders.defaultValue (Quantity.Literal 1) Predefined.clue) {Create.investigate = True}

-- | So many of a token, created by a player.
creating :: PlayerRef.PlayerRef -> EntryRiders.EntryRiders Quantity.Quantity Ability -> Quantity.Quantity -> Card.Card -> Create.Create Card.Card Ability
creating who riders n card = Create.MkCreate {Create.quantity = n, Create.card = card, Create.riders = riders, Create.slot = Nothing, Create.creator = who, Create.linked = False, Create.investigate = False, Create.die = Nothing, Create.triggeredAbilitiesOf = Nothing, Create.individually = False, Create.also = [], Create.named = False, Create.alsoCommander = False}

-- | Tokens created, which are then "it", "that token" or "them".
minting :: Grammar Effect -> Grammar Effect
minting =
  let get e = case e of
        Effect.Create c -> Create.slot c
        Effect.CreateCopy c -> CreateCopy.slot c
        _ -> Nothing
      set slot e = case e of
        Effect.Create c -> Effect.Create c {Create.slot = slot}
        Effect.CreateCopy c -> Effect.CreateCopy c {CreateCopy.slot = slot}
        _ -> e
      single e = case e of
        Effect.Create c -> Create.quantity c == Quantity.Literal 1 && Foldable.null (Create.also c)
        Effect.CreateCopy c -> CreateCopy.quantity c == Quantity.Literal 1 && (case CreateCopy.original c of CopyOriginal.OfObject (ObjectRef.EachMatching _) -> False; _ -> True)
        _ -> True
   in Reference.noting (\_ s -> s {Scope.minted = True}) . Reference.filling "token" get set (\slot e s -> s {Scope.antecedent = [slot], Scope.called = [Text.pack "token"], Scope.gathered = Nothing, Scope.plural = not (single e)})
