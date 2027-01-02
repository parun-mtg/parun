{-# LANGUAGE Safe #-}

module Parun.Types.NamedHosts where

import qualified Parun.Types.Recipient as Recipient

-- | CR 303.4i / 301.5e: the hosts an effect names for what it mints to enter
-- attached to, none of them for the rules' undefined object.
data NamedHosts = MkNamedHosts
  { hosts :: [Recipient.Recipient],
    -- | Whether it enters attached even where it can't legally be (EntryHost.Specified).
    regardless :: Bool
  }
  deriving (Eq, Ord, Show)
