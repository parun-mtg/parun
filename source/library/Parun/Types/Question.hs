{-# LANGUAGE Safe #-}

module Parun.Types.Question where

import qualified Data.Text as Text
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Reply as Reply

-- | CR 724.5: a prompt as the seat answering it is shown it.
data Question = MkQuestion
  { seat :: PlayerId.PlayerId,
    -- | The prompt's constructor; for CR 103.1, PlayOrDraw (two seats) or ChooseStarter (more).
    kind :: Text.Text,
    -- | What the prompt offers, in its answer's vocabulary.
    offer :: Reply.Reply,
    -- | CR 724.1: the player the seat chooses for while controlling them; Nothing otherwise.
    for :: Maybe PlayerId.PlayerId,
    -- | CR 734.1: the reply taking back what the seat is announcing; Nothing at any other prompt.
    withdraw :: Maybe Reply.Reply
  }
  deriving (Eq, Show)
