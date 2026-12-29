{-# LANGUAGE Safe #-}

module Parun.Types.SlotName where

import qualified Data.Text as Text

-- | The name of a binding slot: an effect references a slot by name, and
-- casting fills it. Targets, modes, X and a cost payment's own bindings
-- (Parun.Engine.Binding's sacrificedPermanent and tappedPermanent) all share
-- this one namespace. The dataflow lint checks every reference resolves. A slot
-- a Create bound to a whole group of tokens is read by every ObjectRef-taking
-- opcode; the opcodes that still take a bare SlotName project its single
-- target.
newtype SlotName = MkSlotName
  { unwrap :: Text.Text
  }
  deriving (Eq, Ord, Show)
