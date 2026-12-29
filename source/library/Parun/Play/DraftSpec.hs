{-# LANGUAGE Safe #-}

module Parun.Play.DraftSpec where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Play.Draft as Draft
import qualified Parun.Spec as Spec
import qualified Parun.Types.PrintingIdentity as PrintingIdentity

-- | A card of a set nobody prints, by its number.
marked :: String -> PrintingIdentity.PrintingIdentity
marked = PrintingIdentity.MkPrintingIdentity (Text.pack "TST") . Text.pack

-- | A draft of four-card packs marked with their round and seat: "2-7-1" is
-- a card of the pack seat 7 opens in round 2.
small :: Draft.Draft
small = Draft.new (fmap (\seat -> fmap (\r -> fmap (\card -> marked (List.intercalate "-" (fmap show [r, seat, card]))) [0 .. 3 :: Int]) [1 .. 3]) [0 .. 7])

-- | The draft before each answer, the player answering as a bot would, and
-- once it is over.
played :: Draft.Cards -> Draft.Draft -> [Draft.Draft]
played cards draft = case Draft.asked cards draft of
  Just asking ->
    let you = Maybe.fromMaybe (Draft.seated []) (Maybe.listToMaybe (Draft.seats (Draft.during asking)))
        answer = Draft.deciding cards you (Draft.question asking) (Draft.options asking)
     in draft : played cards (Draft.answered cards (Maybe.fromMaybe 0 (List.elemIndex answer (Draft.options asking))) draft)
  Nothing -> [draft]

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Play.Draft" $ do
  Spec.it s "CR 905.1b passes to the left in rounds 1 and 3, and to the right in round 2" $ do
    let every = played Map.empty small
        yours = fmap Draft.picks (Maybe.listToMaybe (Draft.seats (Foldable.foldl' (\_ x -> x) small every)))
        opened = fmap (fmap (Text.unpack . Text.dropEnd 2 . PrintingIdentity.number)) yours
    Spec.assertEqWith s "whose packs you pick from" opened (Just ["1-0", "1-7", "1-6", "1-5", "2-0", "2-1", "2-2", "2-3", "3-0", "3-7", "3-6", "3-5"])
    Spec.assertEqWith s "rounds" (fmap Draft.roundNumber (take 12 every)) (Foldable.concatMap (replicate 4) [1, 2, 3])
    Spec.assertEqWith s "directions" (fmap Draft.direction (take 12 every)) (Foldable.concatMap (replicate 4) [Draft.MkLeft, Draft.MkRight, Draft.MkLeft])
    Spec.assertEqWith s "over" (fmap Draft.over every) (replicate 12 False <> [True])

  Spec.it s "picks only a card of the pack in front of you, and one copy of it" $ do
    let twice = Draft.new (replicate 8 [[marked "1", marked "1"]])
    Spec.assertEqWith s "another's" (Draft.picking Map.empty (marked "1-3-0") small) small
    Spec.assertEqWith s "one copy" (fmap (Foldable.length . Draft.pack) (Draft.seats (Draft.picking Map.empty (marked "1") twice))) (replicate 8 1)

  Spec.it s "round-trips in the middle of a round" $
    CommonSpec.assertValuesCodec s Draft.codec (played Map.empty small)
