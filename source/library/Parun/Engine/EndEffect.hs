{-# LANGUAGE Safe #-}

-- CR 116.2c: the special action that lets a player pay a cost an effect named
-- to end that effect or to stop a delayed triggered ability from triggering.
--
-- Which stored effects a payment reaches is Parun.Engine.Expiry's question. The
-- permission is created by a resolution and not printed, so the price rides the
-- stored effect (Expiry.WhenPaid), or is its source's ransom (`priceOf`), and
-- there is no Parun.Types.SpecialAction arm for it.
module Parun.Engine.EndEffect where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.Game as Game
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaidExpiry as PaidExpiry
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PlayerId as PlayerId

-- What a payment costs right now: the price stated as the offer was made, or
-- the ransom its source has on the battlefield as it is paid. Nothing is no
-- price, which nobody can pay (Squidnapper's 2019-11-12 ruling; CR 702.26b for
-- a phased-out source).
--
-- Unprinted: a source with two ransoms charges the first. Choosing between them
-- would need the action to carry the cost, as Action.Plot does.
-- Parun.EffectLintSpec's "no card has two motivate or two ransom costs" keeps it
-- out of card data.
priceOf :: ObjectId.ObjectId -> PaidExpiry.PaidExpiry -> GameState.GameState -> Maybe (Cost.Type.Cost Keyword.Type.Keyword)
priceOf source offer gs =
  let ransom = do
        Monad.guard (Set.member source (GameState.battlefield gs))
        Maybe.listToMaybe (Keyword.ransomCosts (Map.keysSet (Projection.keywordsOf source gs)))
   in Foldable.asum [PaidExpiry.cost offer, ransom]

-- The offer this resolution stored, if a payment can still end it, beside the
-- effect's source: CR 116.2c's price, and the seat as baked when the effect was
-- stored. Every row one resolution stored states the same offer.
offerToEnd :: ObjectId.ObjectId -> GameState.GameState -> Maybe (ObjectId.ObjectId, PaidExpiry.PaidExpiry)
offerToEnd resolution gs = Foldable.find ((== resolution) . PaidExpiry.resolution . snd) (Expiry.paidExpiries gs)

-- CR 116.2c: may this player end this resolution's effect right now?
--
-- CR 109.5's "you" is the player who activated the ability, or controlled the
-- spell, that stored the effect, not the current controller of the object it is
-- on (PaidExpiry.player;
-- data/scenarios/aura/cr-109-5-the-activator-keeps-the-pay-to-end-offer-after-confiscate-steals-the-an.json).
--
-- No conjunct for priority, since legalActions is asked only of the priority
-- holder, nor for a timing restriction, which no producer states.
--
-- Cost.canPay and not Cost.total's CR 601.2f adjustments: that rule totals the
-- cost of a spell being cast or an ability being activated, and a special
-- action is neither.
canEnd :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
canEnd pid resolution gs = case offerToEnd resolution gs of
  Nothing -> False
  Just (source, offer) -> PaidExpiry.player offer == pid && Foldable.any (\price -> Cost.canPay (PaymentSubject.ForNeither Nothing ManaNarrowing.none) pid source price gs) (priceOf source offer gs)

-- Every offer this player may pay to end right now, each as its source and its
-- resolution, in store order. Read off the stored effects and NOT off the
-- battlefield: the effect outlives its source leaving (CR 611.2).
endable :: PlayerId.PlayerId -> GameState.GameState -> [(ObjectId.ObjectId, ObjectId.ObjectId)]
endable pid gs = filter (\(_, resolution) -> canEnd pid resolution gs) (offers gs)

-- Every live offer, once however many rows its resolution stored.
offers :: GameState.GameState -> [(ObjectId.ObjectId, ObjectId.ObjectId)]
offers = ListUtils.nubOrdOn snd . fmap (Bifunctor.second PaidExpiry.resolution) . Expiry.paidExpiries

-- Which of its source's offers to one seat this is, counting from zero, so that
-- a client can tell two debts from one source apart.
offerIndex :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Int
offerIndex source resolution gs =
  let payerOf r = fmap (PaidExpiry.player . snd) (offerToEnd r gs)
      siblings = fmap snd (filter (\(s, r) -> (s == source) && (payerOf r == payerOf resolution)) (offers gs))
   in Foldable.length (takeWhile (/= resolution) siblings)

-- CR 116.2c. A payment that fails restores the state from before it was
-- attempted and nothing is ended.
endEffect :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Game ()
endEffect perform pid resolution = do
  before <- State.get
  case offerToEnd resolution before of
    Nothing -> pure ()
    Just (source, offer) -> Foldable.for_ (priceOf source offer before) $ \price -> do
      paid <- Cost.payAction perform before (PaymentSubject.ForNeither Nothing ManaNarrowing.none) 0 pid source price
      Foldable.for_ paid $ \_ -> State.modify' (Expiry.sweep (Expiry.PaidFor resolution))
