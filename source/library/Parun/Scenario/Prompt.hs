{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- What a prompt is called in a scenario's failure message, a reading the engine
-- does not supply.
module Parun.Scenario.Prompt where

import qualified Data.Text as Text
import qualified Parun.Engine.KindOf as KindOf
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.PromptKind as PromptKind

-- The prompt's name, for failure messages. Total for
-- Parun.Engine.AskedOf.deciderOf's reason.
kindOf :: Prompt.Prompt r -> Text.Text
kindOf = nameOf . KindOf.promptKindOf

-- | The name a scenario file answers the kind by: its constructor's.
nameOf :: PromptKind.PromptKind -> Text.Text
nameOf = Text.pack . show
