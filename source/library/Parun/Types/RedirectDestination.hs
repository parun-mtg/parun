{-# LANGUAGE Safe #-}

module Parun.Types.RedirectDestination where

import qualified Data.Traversable as Traversable
import qualified Parun.Types.DamageDirection as DamageDirection

-- | CR 614.9: where a redirection effect sends the damage. Parametric in the
-- recipient: card data names one by Parun.Types.ObjectRef, and the row the
-- resolution installs holds the Parun.Types.Recipient it settled on.
data RedirectDestination recipient
  = -- | CR 614.9: a recipient settled when the effect is created (Turn the Tables).
    Fixed recipient
  | -- | CR 614.9 / 108.4a: the controller of the damage event's source (DealtBy, Aegis of Honor) or of its permanent recipient (DealtTo, Treacherous Link), read at the damage event.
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
