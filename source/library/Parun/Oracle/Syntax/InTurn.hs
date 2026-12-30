{-# LANGUAGE Safe #-}

-- | What each player does in turn order from you: "starting with you, each player
-- may pay any amount of mana".
module Parun.Oracle.Syntax.InTurn where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Picking as Picking
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Selecting as Selecting
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PaidResource as PaidResource
import qualified Parun.Types.PayAny as PayAny
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RepeatIf as RepeatIf
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Zone as Zone

type Effect = Picking.Effect

type Grammar = Reference.Grammar

-- | One thing each player does, all of it before the next player does.
each :: Effect -> Effect
each e = case Selecting.loopingIn Selecting.fromYou PlayerRelation.AnyPlayer playerSlot [e] of
  Effect.ForEach f -> Effect.ForEach f {ForEach.individually = True}
  loop -> loop

playerSlot :: SlotName.SlotName
playerSlot = SlotName.MkSlotName (Text.pack "player")

-- | "Starting with you, each player may pay any amount of mana",
-- whose sum is "the total amount of mana paid this way".
paying :: Grammar Effect
paying =
  let slot = SlotName.MkSlotName (Text.pack "paid")
      paid = each (Effect.PayAny PayAny.MkPayAny {PayAny.resource = PaidResource.Mana (ManaCost.MkManaCost [ManaSymbol.Generic 1]), PayAny.slot = slot, PayAny.linked = False, PayAny.payer = PlayerRef.InSlot playerSlot, PayAny.upTo = Nothing})
   in Reference.noting (\_ -> Scope.tallying False ("total amount of mana paid", "") (Quantity.InSlot slot)) . Reference.forgetting $
        Grammar.choice
          [ Grammar.exactly "starting with you, each player may pay any amount of mana" paid,
            Scope.rarely (Grammar.exactly "each player starting with you may pay any amount of mana" paid)
          ]

-- | "Starting with you, each player may put a permanent card from their hand onto
-- the battlefield. Repeat this process until no one puts a card onto the
-- battlefield."
putting :: Grammar Effect
putting =
  let slot = SlotName.MkSlotName (Text.pack "put")
      put f =
        Effect.MoveToZone
          MoveToZone.MkMoveToZone
            { MoveToZone.ref = ObjectRef.ChosenCardInHand ChosenCardInHand.MkChosenCardInHand {ChosenCardInHand.player = PlayerRef.InSlot playerSlot, ChosenCardInHand.filter = f, ChosenCardInHand.count = HowMany.UpTo (Just (Quantity.Literal 1)), ChosenCardInHand.onePer = Nothing},
              MoveToZone.zone = Zone.Battlefield,
              MoveToZone.riders = EntryRiders.defaultValue {EntryRiders.under = EntryController.EachOwner},
              MoveToZone.slot = Just slot,
              MoveToZone.origin = Nothing,
              MoveToZone.placement = LibraryPlacement.defaultValue,
              MoveToZone.duration = Nothing,
              MoveToZone.piling = Piling.Unpiled
            }
      make f = Effect.RepeatIf RepeatIf.MkRepeatIf {RepeatIf.process = Seq.singleton (each (put f)), RepeatIf.condition = Comparing.least 1 (Quantity.BoundCount slot), RepeatIf.ifHolds = Seq.empty, RepeatIf.across = Set.singleton slot}
      match e = do
        Effect.RepeatIf r <- Just e
        [Effect.ForEach f] <- Just (Foldable.toList (RepeatIf.process r))
        [Effect.MoveToZone m] <- Just (Foldable.toList (ForEach.body f))
        ObjectRef.ChosenCardInHand c <- Just (MoveToZone.ref m)
        Monad.guard (make (ChosenCardInHand.filter c) == e) *> Just (ChosenCardInHand.filter c)
   in Reference.forgetting . Grammar.embed make match $
        Grammar.before "starting with you, each player may put " (Grammar.after (Cost.articled Noun.Card) " from their hand onto the battlefield. repeat this process until no one puts a card onto the battlefield")
