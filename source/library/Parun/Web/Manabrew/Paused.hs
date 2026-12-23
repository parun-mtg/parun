{-# LANGUAGE Safe #-}

-- | A computation that stops to ask its caller something and goes on from the
-- answer: a game over an interface that is called once per answer.
module Parun.Web.Manabrew.Paused where

import qualified Control.Monad as Monad

-- | A computation over `m` that is done, or waits on an `r` for its `q`.
newtype Paused q r m a = MkPaused
  { resume :: m (Status q r m a)
  }

data Status q r m a
  = MkDone a
  | MkWaiting q (r -> Paused q r m a)

instance (Functor m) => Functor (Paused q r m) where
  fmap f =
    let over status = case status of
          MkDone a -> MkDone (f a)
          MkWaiting q k -> MkWaiting q (fmap f . k)
     in MkPaused . fmap over . resume

instance (Monad m) => Applicative (Paused q r m) where
  pure = MkPaused . pure . MkDone
  pf <*> px = do
    f <- pf
    fmap f px

instance (Monad m) => Monad (Paused q r m) where
  paused >>= f = MkPaused $ do
    status <- resume paused
    case status of
      MkDone a -> resume (f a)
      MkWaiting q k -> pure (MkWaiting q (k Monad.>=> f))

ask :: (Applicative m) => q -> Paused q r m r
ask q = MkPaused (pure (MkWaiting q (MkPaused . pure . MkDone)))

lift :: (Functor m) => m a -> Paused q r m a
lift = MkPaused . fmap MkDone
