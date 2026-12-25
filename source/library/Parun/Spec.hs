{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}

module Parun.Spec where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified GHC.Stack as Stack

-- | An abstract specification parameterized by two monads:
--
-- - @m@: assertions (individual test actions)
-- - @n@: test structure (grouping and registration)
data Spec m n = MkSpec
  { assertFailure :: forall x. (Stack.HasCallStack) => String -> m x,
    describe :: String -> n () -> n (),
    it :: String -> m () -> n ()
  }

-- | Asserts that a condition holds, failing with the given message. Every other
-- assertion is built on this one, and each freezes the call stack at its
-- caller's frame, so a failure's stack names no frame inside this module.
assertBool :: (Stack.HasCallStack, Applicative m) => Spec m n -> Bool -> String -> m ()
assertBool s b m = Stack.withFrozenCallStack (Monad.unless b (assertFailure s m))

-- | Prefixes a failure with the caller's message, when there is one.
prefixed :: String -> String -> String
prefixed m t = if Foldable.null m then t else m <> ": " <> t

-- | Asserts that a binary relation holds between the actual value and the
-- expected one, naming each on a line of its own when it does not.
assertOp :: (Stack.HasCallStack, Applicative m, Show a) => Spec m n -> String -> String -> (a -> a -> Bool) -> a -> a -> m ()
assertOp s m op f x y = Stack.withFrozenCallStack (assertBool s (f x y) . prefixed m $ "expected actual " <> op <> " expected\n  actual:   " <> show x <> "\n  expected: " <> show y)

-- | Asserts that the actual value, given first, equals the expected one.
assertEq :: (Stack.HasCallStack, Applicative m, Eq a, Show a) => Spec m n -> a -> a -> m ()
assertEq s = Stack.withFrozenCallStack (assertEqWith s "")

-- | 'assertEq' with a message.
assertEqWith :: (Stack.HasCallStack, Applicative m, Eq a, Show a) => Spec m n -> String -> a -> a -> m ()
assertEqWith s m = Stack.withFrozenCallStack (assertOp s m "==" (==))

-- | Asserts that two values are not equal.
assertNe :: (Stack.HasCallStack, Applicative m, Eq a, Show a) => Spec m n -> a -> a -> m ()
assertNe s = Stack.withFrozenCallStack (assertNeWith s "")

-- | 'assertNe' with a message.
assertNeWith :: (Stack.HasCallStack, Applicative m, Eq a, Show a) => Spec m n -> String -> a -> a -> m ()
assertNeWith s m = Stack.withFrozenCallStack (assertOp s m "/=" (/=))

-- | Asserts that the first value is less than the second.
assertLt :: (Stack.HasCallStack, Applicative m, Ord a, Show a) => Spec m n -> a -> a -> m ()
assertLt s = Stack.withFrozenCallStack (assertLtWith s "")

-- | 'assertLt' with a message.
assertLtWith :: (Stack.HasCallStack, Applicative m, Ord a, Show a) => Spec m n -> String -> a -> a -> m ()
assertLtWith s m = Stack.withFrozenCallStack (assertOp s m "<" (<))

-- | Asserts that the first value is less than or equal to the second.
assertLe :: (Stack.HasCallStack, Applicative m, Ord a, Show a) => Spec m n -> a -> a -> m ()
assertLe s = Stack.withFrozenCallStack (assertLeWith s "")

-- | 'assertLe' with a message.
assertLeWith :: (Stack.HasCallStack, Applicative m, Ord a, Show a) => Spec m n -> String -> a -> a -> m ()
assertLeWith s m = Stack.withFrozenCallStack (assertOp s m "<=" (<=))

-- | Asserts that the first value is greater than the second.
assertGt :: (Stack.HasCallStack, Applicative m, Ord a, Show a) => Spec m n -> a -> a -> m ()
assertGt s = Stack.withFrozenCallStack (assertGtWith s "")

-- | 'assertGt' with a message.
assertGtWith :: (Stack.HasCallStack, Applicative m, Ord a, Show a) => Spec m n -> String -> a -> a -> m ()
assertGtWith s m = Stack.withFrozenCallStack (assertOp s m ">" (>))

-- | Asserts that the first value is greater than or equal to the second.
assertGe :: (Stack.HasCallStack, Applicative m, Ord a, Show a) => Spec m n -> a -> a -> m ()
assertGe s = Stack.withFrozenCallStack (assertGeWith s "")

-- | 'assertGe' with a message.
assertGeWith :: (Stack.HasCallStack, Applicative m, Ord a, Show a) => Spec m n -> String -> a -> a -> m ()
assertGeWith s m = Stack.withFrozenCallStack (assertOp s m ">=" (>=))

-- | A pool too long for one case to walk, in parts, each a name and the slugs in
-- it: every slug, a card's or not, is in just one.
-- Enough that a part's first case, which pays for what the rest share, stays far
-- from the suite's timeout on a slow machine.
parts :: [(String, String -> Bool)]
parts =
  let count = 16 :: Int
      within part slug = mod (Foldable.sum (fmap Char.ord slug)) count == part
   in fmap (\part -> ("part " <> show (part + 1) <> " of " <> show count, within part)) [0 .. count - 1]
