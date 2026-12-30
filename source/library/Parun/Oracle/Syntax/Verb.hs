{-# LANGUAGE Safe #-}

-- What an event says its object does ('Parun.Oracle.Syntax.Befalling.befell').
module Parun.Oracle.Syntax.Verb where

import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TriggerCondition as TriggerCondition

data Verb = MkVerb
  { -- | The words after the object: " attacks alone".
    said :: String,
    -- | Which objects say it here, another grammar saying it of the rest.
    of_ :: [Actor],
    -- | What the object is afterwards, where it is not the source.
    slots :: [SlotName.SlotName],
    -- | How else the scope is changed.
    noted :: Scope.Scope -> Scope.Scope,
    make :: ActingPermanent.ActingPermanent -> TriggerCondition.TriggerCondition,
    match :: TriggerCondition.TriggerCondition -> Maybe ActingPermanent.ActingPermanent
  }

-- | How an event names its object: the source, what the source is attached to, a
-- description of permanents, or one of any source of damage (CR 120.1).
data Actor
  = Itself
  | Attached
  | Described
  | Damager
  deriving (Eq, Show)
