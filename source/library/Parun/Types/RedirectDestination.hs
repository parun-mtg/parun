{-# LANGUAGE Safe #-}

module Parun.Types.RedirectDestination where

import qualified Data.Traversable as Traversable
import qualified Parun.Types.DamageDirection as DamageDirection

-- | CR 614.9: where a redirection effect sends the damage. Card data names the
-- recipient by Parun.Types.ObjectRef, and the installed row holds the
-- Parun.Types.Recipient it settled on.
data RedirectDestination recipient
  = -- | CR 614.9: a recipient settled when the effect is created.
    Fixed recipient
  | -- | CR 108.4a: the event's source's (DealtBy) or recipient's (DealtTo) controller, read then.
    ControllerOf DamageDirection.DamageDirection
  deriving (Eq, Ord, Show)

instance Functor RedirectDestination where
  fmap = Traversable.fmapDefault

instance Foldable RedirectDestination where
  foldMap = Traversable.foldMapDefault

instance Traversable RedirectDestination where
  traverse f destination = case destination of
    Fixed recipient -> Fixed <$> f recipient
    ControllerOf direction -> pure (ControllerOf direction)
