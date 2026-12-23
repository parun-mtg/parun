{-# LANGUAGE Safe #-}

module Parun.Play.Ab.PoolSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Play.Ab.Pool as Pool
import qualified Parun.Play.Match as Match
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbPairing as AbPairing
import qualified Parun.Types.AbPool as AbPool
import qualified Parun.Types.Key as Key

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Play.Ab.Pool" $ do
  let candidate group path size = Pool.MkCandidate {Pool.group = group, Pool.path = path, Pool.size = size}
      key = Match.seedAt (Key.UnsafeKey (Seq.replicate 8 7))
      drawn candidates = Foldable.concatMap (\(one, two) -> [one, two]) (Maybe.mapMaybe (\n -> Pool.draw (key n) candidates) (takeWhile (< 200) (iterate (+ 1) (0 :: Natural.Natural))))
      pair one two = AbPairing.MkAbPairing {AbPairing.one = one, AbPairing.two = two}

  Spec.it s "reads every name it gives" $
    Spec.assertEq s (fmap (Pool.named . Pool.name) [minBound .. maxBound]) (fmap Just [AbPool.Pauper, AbPool.Precon, AbPool.Standard])

  Spec.it s "pairs only decks of one set and one size, 40 to 60 cards, either way round and never one with itself" $
    Spec.assertEq
      s
      (Set.fromList (drawn [candidate "m13" "a" 60, candidate "m13" "b" 60, candidate "m13" "c" 41, candidate "m14" "d" 60, candidate "m14" "e" 40, candidate "m14" "f" 40, candidate "m14" "g" 30, candidate "m14" "h" 30, candidate "m14" "i" 61, candidate "m14" "j" 61]))
      (Set.fromList [pair "a" "b", pair "b" "a", pair "e" "f", pair "f" "e"])

  Spec.it s "draws both a batch's pairings from its key alone" $ do
    let decks = fmap (\path -> candidate "m13" path 60) ["a", "b", "c", "d", "e", "f"]
        draws = fmap (\n -> Pool.draw (key n) decks) [0, 1, 2, 3]
    Spec.assertEqWith s "again" (fmap (\n -> Pool.draw (key n) decks) [0, 1, 2, 3]) draws
    Spec.assertBool s (Set.size (Set.fromList draws) > 1) "another batch, other pairings"
    Spec.assertBool s (Foldable.any (Foldable.any (uncurry (/=))) draws) "two draws, not one twice"

  Spec.it s "draws nothing where no two decks can be paired" $
    Spec.assertEq s (Pool.draw (key 0) [candidate "m13" "a" 60, candidate "m14" "b" 60]) Nothing

  Spec.it s "reads a set's decks, not its list of every card" $
    Spec.assertEq s (fmap Pool.isDeck ["mob-rule.txt", "all.txt", "notes.md"]) [True, False, False]
