{-# LANGUAGE Safe #-}

-- One number that several instructions of a sentence read: "you draw X cards
-- and you lose X life, where X is ...". It is worked out once, ahead of them
-- all (CR 608.2h), since the first may change what a second count would find.
module Parun.Oracle.SharedAmount where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Functor.Identity as Identity
import qualified Data.Maybe as Maybe
import qualified Data.Monoid as Monoid
import qualified Data.Text as Text
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.Count as Count
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.Create as Create
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.SlotName as SlotName

-- | The amounts an instruction on players, or of damage, counters, tokens or
-- mana, states.
-- Any other instruction shares none.
amounts :: (Applicative f) => (Quantity.Quantity -> f Quantity.Quantity) -> Effect.Effect card ability -> f (Effect.Effect card ability)
amounts f effect = case effect of
  Effect.AddMana x -> fmap (\q -> Effect.AddMana x {ManaAddition.count = q}) (f (ManaAddition.count x))
  Effect.Create x -> fmap (\q -> Effect.Create x {Create.quantity = q}) (f (Create.quantity x))
  Effect.DealDamage x -> fmap (\ps -> Effect.DealDamage x {DealDamage.parts = ps}) (traverse (\p -> fmap (\q -> p {DamagePart.quantity = q}) (f (DamagePart.quantity p))) (DealDamage.parts x))
  Effect.Discard (Discard.Counted x) -> fmap (\q -> Effect.Discard (Discard.Counted x {CountedDiscard.quantity = q})) (f (CountedDiscard.quantity x))
  Effect.Draw x -> fmap (\q -> Effect.Draw x {Draw.quantity = q}) (f (Draw.quantity x))
  Effect.GainLife x -> fmap (\q -> Effect.GainLife x {PlayerQuantity.quantity = q}) (f (PlayerQuantity.quantity x))
  Effect.LoseLife x -> fmap (\q -> Effect.LoseLife x {LifeLoss.quantity = q}) (f (LifeLoss.quantity x))
  Effect.Mill x -> fmap (\q -> Effect.Mill x {Mill.quantity = q}) (f (Mill.quantity x))
  Effect.PutCounters x -> fmap (\q -> Effect.PutCounters x {PutCounters.quantity = q}) (f (PutCounters.quantity x))
  Effect.Scry x -> fmap (\q -> Effect.Scry x {PlayerQuantity.quantity = q}) (f (PlayerQuantity.quantity x))
  _ -> pure effect

-- | The one amount the instructions state, if it is no plain number.
stated :: [Effect.Effect card ability] -> Maybe Quantity.Quantity
stated effects = case Foldable.concatMap (Const.getConst . amounts (Const.Const . pure)) effects of
  [Quantity.Literal _] -> Nothing
  [q] -> Just q
  _ -> Nothing

-- | A quantity and, for arithmetic, the quantities it is worked out from.
within :: Quantity.Quantity -> [Quantity.Quantity]
within quantity =
  quantity : case quantity of
    Quantity.Arithmetic a -> Foldable.concatMap within a
    Quantity.AtMost a -> Foldable.concatMap within a
    _ -> []

-- | Whether an instruction reads the quantity.
uses :: Quantity.Quantity -> Effect.Effect card ability -> Bool
uses quantity = Monoid.getAny . Const.getConst . amounts (Const.Const . Monoid.Any . Foldable.elem quantity . within)

-- | An instruction with one quantity in place of another.
replacing :: Quantity.Quantity -> Quantity.Quantity -> Effect.Effect card ability -> Effect.Effect card ability
replacing old new =
  let go quantity
        | quantity == old = new
        | otherwise = case quantity of
            Quantity.Arithmetic a -> Quantity.Arithmetic (fmap go a)
            Quantity.AtMost a -> Quantity.AtMost (fmap go a)
            _ -> quantity
   in Identity.runIdentity . amounts (Identity.Identity . go)

-- | Whether a quantity counts the board as it stands, so that an instruction
-- may change it for the next. One read off a slot is not judged: "the
-- sacrificed creature's power" is last known information, and fixed. Nor is
-- each player's own, which no one number is.
standing :: Quantity.Quantity -> Bool
standing quantity = case quantity of
  Quantity.Arithmetic a -> Foldable.any standing a
  Quantity.AtMost a -> Foldable.any standing a
  Quantity.Count c -> case Count.scope c of
    Scope.InZone _ -> not (ofRecipient (Count.filter c))
    _ -> False
  Quantity.Devotion _ -> True
  Quantity.LifeTotal _ -> True
  Quantity.ObjectCounters _ -> True
  Quantity.ObjectCountersOfAnyKind -> True
  Quantity.PartySize _ -> True
  Quantity.PlayerCounters _ -> True
  Quantity.Speed _ -> True
  _ -> False

-- | Whether a filter asks whose an object is of whoever the instruction is
-- applied to.
ofRecipient :: Filter.Filter keyword -> Bool
ofRecipient f = case f of
  Filter.And fs -> Foldable.any ofRecipient fs
  Filter.HeldByRecipient _ -> True
  _ -> False

-- | The numbers counted off the board by two or more of the instructions.
recounted :: [Effect.Effect card ability] -> [Quantity.Quantity]
recounted effects =
  let every = Foldable.concatMap (Const.getConst . amounts (Const.Const . within)) effects
   in filter (\q -> standing q && Foldable.length (filter (uses q) effects) > 1) every

-- | The slot a number read out of text is bound in, which no words name.
counted :: SlotName.SlotName
counted = SlotName.MkSlotName (Text.pack "counted")

-- | The instructions with a number that two or more of them count bound ahead
-- of the first.
bind :: SlotName.SlotName -> Quantity.Quantity -> [Effect.Effect card ability] -> [Effect.Effect card ability]
bind slot quantity effects =
  let (before, after) = break (uses quantity) effects
   in if standing quantity && Foldable.length (filter (uses quantity) effects) > 1
        then before <> (Effect.BindAmount (BindAmount.MkBindAmount quantity slot) : fmap (replacing quantity (Quantity.InSlot slot)) after)
        else effects

-- | A number bound for two or more of the instructions after it, and those
-- instructions counting it themselves, as the words do.
unbound :: BindAmount.BindAmount -> [Effect.Effect card ability] -> Maybe [Effect.Effect card ability]
unbound (BindAmount.MkBindAmount quantity slot) effects = do
  Monad.guard (Foldable.length (filter (uses (Quantity.InSlot slot)) effects) > 1)
  Just (fmap (replacing (Quantity.InSlot slot) quantity) effects)

-- | What 'bind' was given, if it bound a number.
unbind :: (Eq card, Eq ability) => [Effect.Effect card ability] -> Maybe (Quantity.Quantity, [Effect.Effect card ability])
unbind effects = case break isBinding effects of
  (before, Effect.BindAmount bound : after) -> do
    counting <- fmap (before <>) (unbound bound after)
    Monad.guard (bind (BindAmount.slot bound) (BindAmount.quantity bound) counting == effects)
    Just (BindAmount.quantity bound, counting)
  _ -> Nothing

-- | Whether this is a number bound for the two instructions after it and nothing
-- more: longer runs with one in them are too many to word each way.
paired :: (Eq card, Eq ability) => [Effect.Effect card ability] -> Bool
paired effects = case effects of
  [first, _, _] | isBinding first -> Maybe.isJust (unbind effects)
  _ -> False

isBinding :: Effect.Effect card ability -> Bool
isBinding effect = case effect of
  Effect.BindAmount _ -> True
  _ -> False
