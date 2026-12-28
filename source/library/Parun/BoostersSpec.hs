{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Boosters and data/boosters: every file reads, names only cards
-- of the pool, each with a rarity, and opens (Parun.Play.Booster).
module Parun.BoostersSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.IO.Class as MonadIO
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Boosters as Boosters
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Ingest as Ingest
import qualified Parun.Play.Booster as Play.Booster
import qualified Parun.Play.CardColors as CardColors
import qualified Parun.Play.Generator as Generator
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Booster as Booster
import qualified Parun.Types.BoosterLayout as BoosterLayout
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Key as Key
import qualified Parun.Types.PrintingEntry as PrintingEntry
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.PrintingTable as PrintingTable

spec :: (Stack.HasCallStack, MonadIO.MonadIO n) => Spec.Spec IO n -> DataRoot.DataRoot -> Registry.Registry IO -> n ()
spec s dataRoot registry = Spec.describe s "Boosters" $ do
  let loaded = do
        paths <- Boosters.listRoot (Boosters.rootIn dataRoot)
        traverse (Boosters.load Monad.>=> either (Spec.assertFailure s . Text.unpack) pure) paths
      table = PrintingTable.printings (Registry.printings registry)
      keyAt (PrintingIdentity.MkPrintingIdentity set number) = PrintingEntry.card <$> (Map.lookup set table >>= Map.lookup number)
      printingsOf booster = Set.unions (fmap (Map.keysSet . Play.Booster.printingsOf) (Map.elems (Booster.sheets booster)))
      sizeOf = Foldable.sum . BoosterLayout.contents

  Spec.it s "every file reads, its layouts filled from sheets that hold enough, all of one size" $ do
    boosters <- loaded
    -- TDM's and ECL's reversible cards resolve, and CON's file has a name of
    -- its own.
    Spec.assertBool s (Foldable.all (\code -> Map.member (Text.pack code) boosters) ["CON", "ECL", "MIR", "TDM", "TRK"]) "listed"
    Spec.assertBool s (Foldable.all (\code -> Map.notMember (Text.pack code) boosters) ["CLB", "CMM", "CMR", "CN2", "CNS"]) "left out"
    Foldable.for_ (Map.toList boosters) $ \(code, booster) -> do
      let held = fmap (Natural.length . Play.Booster.printingsOf) (Booster.sheets booster)
          short = foldMap (Map.filterWithKey (\sheet n -> n > Map.findWithDefault 0 sheet held) . BoosterLayout.contents) (Booster.layouts booster)
      Spec.assertEqWith s (Text.unpack code <> "'s sheets") short Map.empty
      Spec.assertBool s (Set.isSubsetOf (foldMap (Set.singleton . sizeOf) (Booster.layouts booster)) (Set.fromList [14, 15, 16]) && Set.size (foldMap (Set.singleton . sizeOf) (Booster.layouts booster)) == 1) (Text.unpack code <> "'s size")

  Spec.it s "every card is in the pool and has a rarity" $ do
    boosters <- loaded
    cards <- Registry.characteristics registry >>= either (S.brokenCorpus s) pure
    let known = Set.fromList (fmap Ingest.cardKey cards)
    Foldable.for_ (Map.toList boosters) $ \(code, booster) -> do
      let every = printingsOf booster
          rated = Set.fromList (foldMap (\(set, byNumber) -> fmap (PrintingIdentity.MkPrintingIdentity set) (Map.keys byNumber)) (Map.toList (Booster.rarities booster)))
      Spec.assertEqWith s (Text.unpack code <> "'s cards") (Set.filter (maybe True (\key -> Set.notMember key known) . keyAt) every) Set.empty
      Spec.assertEqWith s (Text.unpack code <> "'s rarities") rated every

  Spec.it s "a booster of every set opens, whole and with no card twice from a sheet" $ do
    boosters <- loaded
    cards <- Registry.characteristics registry >>= either (S.brokenCorpus s) pure
    let colours = Map.fromList (fmap (\card -> (Ingest.cardKey card, CardColors.cardColors card)) cards)
        coloured printing = Maybe.fromMaybe Set.empty (keyAt printing >>= \named -> Map.lookup named colours)
        key = Key.UnsafeKey (Seq.replicate 8 15453)
    Foldable.for_ (zip [0 ..] (Map.toList boosters)) $ \(n, (code, booster)) -> do
      let drawn draws = State.evalState draws (Generator.fromKey (Generator.derive key n))
      Spec.assertEqWith s (Text.unpack code <> "'s size") (Set.singleton (Natural.length (drawn (Play.Booster.open coloured booster)))) (foldMap (Set.singleton . sizeOf) (Booster.layouts booster))
      Foldable.for_ (Map.toList (Booster.sheets booster)) $ \(name, sheet) -> do
        let most = Foldable.maximum (fmap (Map.findWithDefault 0 name . BoosterLayout.contents) (Booster.layouts booster))
            pack = drawn (Play.Booster.drawn coloured most sheet)
        Spec.assertEqWith s (Text.unpack code <> "'s " <> Text.unpack name) (Natural.length (Set.fromList pack)) most
